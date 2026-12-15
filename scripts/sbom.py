"""Base iPad source inventory, run at the root of the committed source export."""
import hashlib
import json
from pathlib import Path
import sys

pins = json.loads(Path("Package.resolved").read_text())["pins"]
lock = Path("HomePad.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved")
assert pins == json.loads(lock.read_text())["pins"], "Xcode and SwiftPM pins differ"
components = []

def add(name, version, license_id, url=None, path=None):
    item = dict(type="library", name=name, version=version,
                licenses=[{"license": {"id": license_id}}])
    if url:
        item["externalReferences"] = [{"type": "vcs", "url": url}]
    if path:
        item.update(type="file", hashes=[{"alg": "SHA-256", "content":
                    hashlib.sha256(Path(path).read_bytes()).hexdigest()}])
    components.append(item)

for pin in pins:
    name = pin["identity"]
    revision = pin["state"]["revision"]
    add(name, revision, "MIT" if name == "flyingfox" else "Apache-2.0",
        pin["location"].removesuffix(".git") + "/tree/" + revision)
add("homedroid", "122e8da16694f19eadca675f9478f63242351218", "GPL-3.0-only",
    "https://github.com/sudiptacmd/homedroid")
add("Citadel", "ae8562f895de06ccb86fdb1cbb65fd99c8976e12", "MIT",
    "https://github.com/orlandos-nl/Citadel")
for suffix in ["mjs", "wasm"]:
    path = "HomePad/Core/Runtime/micropython." + suffix
    add(path, "1.27.0", "MIT", path=path)
for suffix in ["mlmodel", "hpmlx"]:
    path = "HomePad/Core/Models/Linear." + suffix
    add(path, sys.argv[1], "GPL-3.0-only", path=path)
print(json.dumps(dict(bomFormat="CycloneDX", specVersion="1.5", version=1,
                      metadata={"component": dict(type="application", name="HomePad",
                                                  version=sys.argv[1])},
                      components=components), indent=2))
