"""Stage private source review material. This is not a cleared distribution."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys


def git(directory, *args):
    return subprocess.check_output(["git", "-C", directory, *args]).decode().strip()


def archive(repo, revision, label):
    git(repo, "cat-file", "-e", revision + "^{commit}")
    target = out / f"{label}-{revision}.tar.gz"
    subprocess.run(["git", "-C", repo, "archive", "--format=tar.gz",
                    "--prefix=" + label + "/", "--output=" + str(target), revision], check=True)
    return target


if len(sys.argv) != 3:
    sys.exit("Usage: python3 scripts/stage-source.py DISTRIBUTION CHECKOUTS")
dist, checkouts = (Path(arg).resolve(strict=True) for arg in sys.argv[1:])
revision = (dist / "revision.txt").read_text().splitlines()[0]
if git(".", "rev-parse", "HEAD") != revision:
    sys.exit("Run from the exact signed-off source revision")
if (dist / "Package.resolved").read_bytes() != Path("Package.resolved").read_bytes():
    sys.exit("Lock mismatch")
subprocess.run(["shasum", "-a", "256", "-c", "SHA256SUMS"], cwd=dist, check=True)
out = dist.parent / ("private-source-review-" + revision)
out.mkdir(mode=0o700)
sources = [archive(".", revision, "HomePad")]
for pin in json.loads(Path("Package.resolved").read_text())["pins"]:
    name = pin["identity"]
    repo = next(d for d in checkouts.iterdir() if d.name.lower() == name)
    sources.append(archive(repo, pin["state"]["revision"], name))
with (out / "SHA256SUMS").open("w") as manifest:
    for file in sources:
        print(hashlib.sha256(file.read_bytes()).hexdigest(), file.name, sep="  ", file=manifest)
print("Private review only. MicroPython upstream build inputs and rights review outstanding.")
