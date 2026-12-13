"""Check public upstream revisions only. OSV coverage varies by repository."""
import json
import re
import sys
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
revisions = {p["identity"]: p["state"]["revision"] for p in json.loads((root / "Package.resolved").read_text())["pins"]}
revisions.update(llama="4a32c88fe947583bd873da67a441138944e690a8", homedroid="122e8da16694f19eadca675f9478f63242351218", citadel="ae8562f895de06ccb86fdb1cbb65fd99c8976e12")
revisions.update({pin["identity"]: pin["state"]["revision"] for pin in json.loads((root / "scripts/MLX.resolved").read_text())["pins"] if pin["identity"] not in revisions})
revisions.update(linuxrunner="f97a5264a55344002222c26d5fa8732aac3c6f6c",
                 mlx="cfc675e9e59cb6ee29a647cf8fe87ef844eff879",
                 mlx_c="663004b70284a9b0dae055bd7e6391224446d7d9")
if not all(re.fullmatch("[0-9a-f]{40}", commit) for commit in revisions.values()):
    sys.exit("Invalid public revision")
queries = [{"commit": commit} for commit in revisions.values()]
queries.append({"package": {"name": "@micropython/micropython-webassembly-pyscript", "ecosystem": "npm"}, "version": "1.27.0"})
response = subprocess.run(["curl", "--fail", "--silent", "--show-error", "--max-time", "30",
                           "-H", "Content-Type: application/json", "--data-binary", "@-", "https://api.osv.dev/v1/querybatch"],
                          input=json.dumps({"queries": queries}).encode(), stdout=subprocess.PIPE, check=True)
results = json.loads(response.stdout)["results"]
if len(results) != len(queries):
    sys.exit("Incomplete response from OSV")
found = False
for name, result in zip([*revisions, "micropython"], results):
    ids = [item["id"] for item in result.get("vulns", [])]
    print(name, ", ".join(ids) or "no matching advisory")
    found |= bool(ids)
sys.exit(int(found))
