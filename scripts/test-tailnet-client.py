"""Local protocol tests. These do not attest to tailnet connectivity."""
import http.client
import pathlib
import socket
import subprocess
import tempfile
import threading
import runpy
import ssl
import unittest
from unittest.mock import patch, Mock

check = runpy.run_path(str(pathlib.Path(__file__).with_name("check-tailnet.py")))["check"]


class ClientTests(unittest.TestCase):
    def test_policy(self):
        with patch.object(http.client, "HTTPSConnection") as connection:
            for ip in ["100.63.255.255", "100.128.0.0", "127.0.0.1", "example.org"]:
                with self.assertRaises(ValueError):
                    check(ip, 8800, ssl.create_default_context(), "fixture")
            connection.assert_not_called()

    def test_relay_validates_ip_before_sending_credentials(self):
        with tempfile.TemporaryDirectory() as folder:
            crt = str(pathlib.Path(folder, "test.crt"))
            key = str(pathlib.Path(folder, "test.key"))
            subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
                            "-subj", "/CN=100.64.0.1", "-addext", "subjectAltName=IP:100.64.0.1",
                            "-keyout", key, "-out", crt], check=True, stderr=subprocess.DEVNULL)
            server = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            server.load_cert_chain(crt, key)
            ctx = ssl.create_default_context(cafile=crt)
            received = []

            def serve(sock):
                try:
                    with server.wrap_socket(sock, server_side=True) as tls:
                        req = tls.recv(4096)
                        received.append(req)
                        tls.sendall(b"HTTP/1.1 401 Unauthorized\r\nContent-Length: 0\r\n\r\n")
                except ssl.SSLError:
                    pass  # The peer rejects the fixture for a different IP.

            def relay(host, port):
                client, peer = socket.socketpair()
                client.settimeout(3)
                peer.settimeout(3)
                threading.Thread(target=serve, args=(peer,), daemon=True).start()
                return client

            with self.assertRaises(ssl.SSLCertVerificationError):
                check("100.64.0.2", 8800, ctx, "fixture", connect=relay)
            self.assertEqual(received, [])
            with patch("builtins.print"), self.assertRaisesRegex(RuntimeError, "expected 200, received 401"):
                check("100.64.0.1", 8800, ctx, "fixture", connect=relay)
            self.assertEqual(len(received), 2)
            self.assertNotIn(b"Authorization:", received[0])
            self.assertIn(b"Authorization: Basic", received[1])

    def test_truncated_dashboard(self):
        with patch.object(http.client, "HTTPSConnection") as connection, patch("builtins.print"):
            denial = Mock(status=401, length=0)
            denial.read.return_value = b""
            partial = Mock(status=200, length=4096)
            partial.read.return_value = b"renderOverview"
            connection.return_value.getresponse.side_effect = [denial, partial]
            with self.assertRaisesRegex(RuntimeError, "truncated response"):
                check("100.64.0.1", 8800, ssl.create_default_context(), "fixture")
            self.assertEqual(connection.return_value.close.call_count, 2)

    def test_requests(self):
        with patch.object(http.client, "HTTPSConnection") as connection, patch("builtins.print"):
            session = connection.return_value
            def response(status, data):
                reply = Mock(status=status, length=len(data))
                reply.read.return_value = data
                return reply
            session.getresponse.side_effect = [
                response(401, b""), response(200, b"renderOverview"),
                response(200, b'{"status":{"ips":["100.64.0.1"]},"catalogue":{"secure":true,"tunnel":true}}'),
                response(403, b""), response(200, b'{"outputs":{"y":15}}')]
            check("100.64.0.1", 8800, ssl.create_default_context(), "fixture", "grant")
            requests = session.request.call_args_list
            self.assertNotIn("Authorization", requests[0].args[3])
            self.assertEqual(requests[-1].args[3]["Origin"], "https://100.64.0.1:8800")
            self.assertEqual(requests[-1].args[3]["X-HomePad-Code"], "grant")
            self.assertEqual(session.close.call_count, 5)


if __name__ == "__main__":
    unittest.main()
