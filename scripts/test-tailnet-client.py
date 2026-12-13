"""Local protocol tests. These do not attest to tailnet connectivity."""
import http.client
import pathlib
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

    def test_requests(self):
        with patch.object(http.client, "HTTPSConnection") as connection, patch("builtins.print"):
            session = connection.return_value
            def response(status, data):
                reply = Mock(status=status)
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
