import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import soak

REV = "a" * 40
FILE = (Path(__file__).resolve().parents[1] / "examples/hello-ipad/index.html").read_bytes()


def sample(**fields):
    data = dict(revision=REV, build="101", uptime=99, running=True, processRun="private",
                thermal="Nominal", footprintBytes=10**7, battery=53, charging=False)
    data.update(fields)
    return 200, json.dumps(data).encode()


class SoakTests(unittest.TestCase):
    def setUp(self):
        self.trial = soak.Trial(REV, "101", hashlib.sha256(FILE).hexdigest())

    def test_outage_and_restart(self):
        self.trial.record(0, sample(), (200, FILE))
        self.trial.record(30, ("TimeoutError", None), (503, None))
        row = self.trial.record(60, sample(processRun="new", uptime=3), (200, FILE))
        self.assertEqual(row["recoveredAfterSeconds"], 30)
        self.assertTrue(row["processChanged"] and row["listenerReset"])
        self.assertEqual(self.trial.failures, 2)

    def test_corruption_and_growth(self):
        self.trial.record(900, sample(), (200, b"changed"))
        row = self.trial.record(930, sample(uptime=129, footprintBytes=10**8), (200, FILE))
        self.assertEqual(row["growthBytes"], 90000000)
        self.assertEqual(self.trial.failures, 2)

    def test_build(self):
        with self.assertRaises(soak.Stop):
            self.trial.record(0, sample(build="102"), (200, FILE))

    def test_redacted_thermal_stop(self):
        def read(host, port, path, ctx, auth=None):
            if path == "/index.html":
                self.assertIsNone(auth)
                return 200, FILE
            self.assertTrue(auth.startswith("Basic "))
            return sample(thermal="Critical", ips=[host])

        with tempfile.TemporaryDirectory() as root:
            log = Path(root) / "test.jsonl"
            args = ["soak.py", "192.168.1.23", "--ca", "fixture", "--revision", REV,
                    "--build", "101", "--hours", "24", "--out", str(log)]
            with patch("sys.argv", args), patch("soak.fetch", read), patch("ssl.create_default_context"), \
                    patch("getpass.getpass", return_value="sensitive"):
                self.assertEqual(soak.main(), 2)
            data = log.read_text()
            rows = [json.loads(line) for line in data.splitlines()]
            self.assertEqual(rows[-1]["reason"], "thermal")
            self.assertTrue(all(r["revision"] == REV and r["utc"] for r in rows))
            for text in ["private", "192.168", "sensitive", "Basic "]:
                self.assertNotIn(text, data)


if __name__ == "__main__":
    unittest.main()
