"""Verify unsigned release candidates without accessing an installed application."""
import hashlib
from pathlib import Path
import plistlib
import sys
import zipfile

folder = Path(sys.argv[1])
rev = (folder / "revision.txt").read_text().splitlines()[0]
baseline = None
for build in ("101", "102"):
    path = folder / f"HomePad-Test-{build}.ipa"
    with zipfile.ZipFile(path) as z:
        if z.testzip() or len(set(z.namelist())) != len(z.namelist()):
            sys.exit("Invalid ZIP")
        root = "Payload/HomePad.app/"
        entries = {n: z.read(n) for n in z.namelist() if not n.endswith("/")}
        for name in entries:
            if (not name.startswith(root) or ".." in name.split("/") or "_CodeSignature" in name
                    or name.lower().endswith((".mobileprovision", ".wasm", ".mjs", ".key", ".p12", ".pfx", ".gguf"))):
                sys.exit("Unexpected package content")
        meta = plistlib.loads(entries.pop(root + "Info.plist"))
        if (meta.get("CFBundleIdentifier") != "org.homepad.isolatedtest.a17c9b"
                or meta.get("CFBundleDisplayName") != "HomePad Test"
                or meta.get("HomePadTestRevision") != rev or meta.pop("CFBundleVersion") != build
                or meta.get("UIDeviceFamily") != [2] or meta.get("MinimumOSVersion") != "16.0"):
            sys.exit("Unexpected signing input")
        app = entries[root + "HomePad"]
        for key in ("https","dashboard","database","ssh","server.identity.v1"):
            if ("HomePad.Test." + key).encode() not in app or ("HomePad." + key).encode() in app:
                sys.exit("Review credential namespace")
        fingerprint = (meta, {n: hashlib.sha256(b).digest() for n, b in entries.items()})
        if baseline and baseline != fingerprint:
            sys.exit("The upgrade control changed more than the build number")
        baseline = fingerprint
        print(path.name, len(entries) + 1, "verified entries", rev)
