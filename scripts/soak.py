"""Read-only Mac observer for PadDock Test. Only aggregate readings leave memory."""
import argparse
import base64
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
import getpass
import hashlib
import http.client
import ipaddress
import json
import os
from pathlib import Path
import re
import ssl
import time


class Stop(Exception):
    pass


def fetch(host, port, path, context, auth=None):
    client = http.client.HTTPSConnection(host, port, timeout=8, context=context)
    headers = {"Connection": "close"}
    if auth:
        headers["Authorization"] = auth
    try:
        client.request("GET", path, headers=headers)
        response = client.getresponse()
        if response.status != 200:
            if auth and response.status in (401, 403, 429):
                raise Stop("authentication")
            return response.status, None
        expected = response.length
        body = response.read(1048577)
        if not body or len(body) > 1048576 or expected is not None and expected != len(body):
            return "invalidLength", None
        return 200, body
    except ssl.SSLCertVerificationError:
        raise Stop("certificate")
    except (OSError, http.client.HTTPException) as error:
        return type(error).__name__, None
    finally:
        client.close()


class Trial:
    def __init__(self, revision, build, digest):
        self.revision, self.build, self.digest = revision, build, digest
        self.previous = None
        self.down = None
        self.failures = 0
        self.warm = None
        self.peak = 0

    def record(self, elapsed, status, site):
        row = dict(seconds=round(elapsed, 2), dashboard=status[0], site=site[0])
        row["fileOK"] = site[1] is not None and hashlib.sha256(site[1]).hexdigest() == self.digest
        if status[1] is not None:
            data = json.loads(status[1])
            if data.get("revision") != self.revision or data.get("build") != self.build:
                raise Stop("wrongBuild")
            uptime, memory = data["uptime"], data["footprintBytes"]
            if not (type(uptime) is int and uptime >= 0 and type(memory) is int and memory > 0
                    and data.get("running") is True and isinstance(data["processRun"], str)):
                raise Stop("invalidStatus")
            if self.previous:
                last, up, run = self.previous
                row["processChanged"] = run != data["processRun"]
                row["listenerReset"] = uptime < up or abs(uptime - up - (elapsed - last)) > 5
            self.previous = elapsed, uptime, data["processRun"]
            if self.warm is None and elapsed >= 900:
                self.warm = memory
            self.peak = max(self.peak, memory)
            thermal = str(data.get("thermal", "")).lower()
            row.update(uptime=uptime, footprintBytes=memory, peakBytes=self.peak,
                       growthBytes=None if self.warm is None else memory - self.warm,
                       thermal=thermal if thermal in ("nominal","fair","serious","critical") else None,
                       battery=data.get("battery") if type(data.get("battery")) is int else None,
                       charging=data.get("charging") if type(data.get("charging")) is bool else None)
        if status[0] != 200 or not row["fileOK"]:
            if self.down is None:
                self.down = elapsed
        elif self.down is not None:
            row["recoveredAfterSeconds"] = round(elapsed - self.down, 2)
            self.down = None
        if (self.down is not None or row.get("processChanged") or row.get("listenerReset")
                or any(row.get(k) is None for k in ("thermal", "battery", "charging"))
                or (row.get("growthBytes") or 0) > 64 * 1048576):
            self.failures += 1
        return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("host", type=ipaddress.IPv4Address)
    parser.add_argument("--port", type=int, default=8800)
    parser.add_argument("--site", type=int, default=8801)
    parser.add_argument("--ca", type=Path, required=True)
    parser.add_argument("--revision", required=True)
    parser.add_argument("--build", choices=["101","102"], required=True)
    parser.add_argument("--hours", type=int, choices=[24,72], required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    if not any(args.host in ipaddress.ip_network(n) for n in ("10.0.0.0/8","172.16.0.0/12","192.168.0.0/16")):
        parser.error("Use the approved private LAN IPv4")
    if not (1024 <= args.port <= 65535 and 8000 <= args.site <= 9999 and args.site != args.port
            and re.fullmatch("[a-f0-9]{40}", args.revision)):
        parser.error("Check ports and the full test revision")
    ctx = ssl.create_default_context(cafile=str(args.ca))
    ctx.minimum_version = ssl.TLSVersion.TLSv1_2
    marker = Path(__file__).resolve().parents[1] / "examples/hello-ipad/index.html"
    digest = hashlib.sha256(marker.read_bytes()).hexdigest()
    trial = Trial(args.revision, args.build, digest)
    auth = "Basic " + base64.b64encode(("admin:" + getpass.getpass("PadDock Test password: ")).encode()).decode()
    duration = args.hours * 3600
    os.umask(0o077)
    with args.out.open("x") as log, ThreadPoolExecutor(max_workers=2) as pool:
        def write(event, **fields):
            print(json.dumps(dict(utc=datetime.now(timezone.utc).isoformat(), revision=args.revision,
                                  build=args.build, event=event, **fields)), file=log, flush=True)
            os.fsync(log.fileno())

        write("start", hours=args.hours, expectedSHA256=digest)
        start = time.monotonic()
        last = None
        try:
            while True:
                tick = time.monotonic()
                now = time.time()
                if last is not None and now - last > 40:
                    write("samplingGap", seconds=round(now-last, 2))
                    trial.failures += 1
                last = now
                api = pool.submit(fetch, str(args.host), args.port, "/api/status", ctx, auth)
                site = pool.submit(fetch, str(args.host), args.site, "/index.html", ctx)
                row = trial.record(tick-start, api.result(), site.result())
                write("sample", **row)
                if row.get("thermal") in ("serious", "critical"):
                    raise Stop("thermal")
                if tick-start >= duration:
                    break
                time.sleep(max(0, min(start+duration, tick+30) - time.monotonic()))
        except (Stop, KeyboardInterrupt, ValueError, KeyError, TypeError, AttributeError) as exc:
            write("incomplete", reason=str(exc) if isinstance(exc, Stop) else type(exc).__name__)
            return 2
        write("finished", flaggedSamplesOrGaps=trial.failures, seconds=time.monotonic()-start)
        return int(trial.failures > 0)


if __name__ == "__main__":
    raise SystemExit(main())
