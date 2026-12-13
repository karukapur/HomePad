"""Check public upstream revisions only. OSV coverage varies by repository."""
import json
import re
import sys
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
revisions = {p["identity"]: p["state"]["revision"] for p in json.loads((root / "Package.resolved").read_text())["pins"]}
revisions.update(llama="4a32c88fe947583bd873da67a441138944e690a8", homedroid="122e8da16694f19eadca675f9478f63242351218", citadel="ae8562f895de06ccb86fdb1cbb65fd99c8976e12")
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
