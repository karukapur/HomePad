"""Read-only HTTPS test for one approved HomePad tailnet endpoint."""
import argparse
import base64
import getpass
import http.client
import ipaddress
import json
import ssl


def check(host, port, context, password, grant=None, connect=None):
    if ipaddress.IPv4Address(host) not in ipaddress.ip_network("100.64.0.0/10"):
        raise ValueError("Expected the iPad's Tailscale IPv4 address")
    if not 1024 <= port <= 65535 or not context.check_hostname or context.verify_mode != ssl.CERT_REQUIRED:
        raise ValueError("Invalid port or TLS verification policy")
    origin = f"https://{host}:{port}"

    def request(path, status, auth=True, code=None, payload=None):
        connection = http.client.HTTPSConnection(host, port, context=context, timeout=15)
        headers = {"Origin": origin, "Connection": "close"}
        if auth:
            token = base64.b64encode(("admin:" + password).encode()).decode()
            headers["Authorization"] = "Basic " + token
        if code:
            headers["X-HomePad-Code"] = code
        try:
            if connect:
                connection.sock = context.wrap_socket(connect(host, port), server_hostname=host)
            connection.request("POST" if payload else "GET", path, payload, headers)
            response = connection.getresponse()
            if response.status != status:
                raise RuntimeError(f"{path} expected {status}, received {response.status}")
            expected = response.length
            if expected is not None and expected > 1_048_576:
                raise RuntimeError("Response too large")
            data = response.read(1_048_577)
            if expected is not None and len(data) != expected:
                raise RuntimeError(f"{path} truncated response, expected {expected} bytes, received {len(data)}")
            if status == 200 and not data:
                raise RuntimeError(f"{path} returned an empty body")
            if len(data) > 1_048_576:
                raise RuntimeError("Response too large")
            print(path, status)
            return data
        finally:
            connection.close()

    request("/api/status", 401, auth=False)
    if b"renderOverview" not in request("/", 200):
        raise RuntimeError("Unexpected dashboard")
    info = json.loads(request("/api/overview", 200))
    if info["status"]["ips"] != [host] or not all(info["catalogue"][k] for k in ("secure", "tunnel")):
        raise RuntimeError("HomePad did not report a secure tunnel listener")
    if grant:
        request("/api/v1/predict", 403, code="incorrect", payload="{}")
        data = request("/api/v1/predict", 200, code=grant, payload='{"inputs":{"x":7}}')
        if not abs(json.loads(data)["outputs"]["y"] - 15) < 0.1:
            raise RuntimeError("Unexpected regression output")
        print("Demo prediction passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ip")
    parser.add_argument("--port", type=int, default=8800)
    parser.add_argument("--ca", help="Trusted PEM certificate or CA")
    parser.add_argument("--demo", action="store_true", help="Check the locally approved linear demo")
    args = parser.parse_args()
    check(args.ip, args.port, ssl.create_default_context(cafile=args.ca),
          getpass.getpass("HTTPS password: "),
          getpass.getpass("Demo grant: ") if args.demo else None)
