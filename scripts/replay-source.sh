#!/bin/bash
# Run in a fresh extracted corresponding-source directory on macOS.
set -euo pipefail
shasum -a 256 -c SHA256SUMS
test ! -e HomePad || { echo 'Use a new extraction directory' >&2; exit 1; }
for archive in *.tar.gz; do tar -xzf "$archive"; done
mv flyingfox FlyingFox
python3 - <<'PY'
from pathlib import Path
import re
for root in ['HomePad', 'swift-nio-ssh', 'swift-nio', 'swift-crypto']:
    manifest = Path(root, 'Package.swift')
    source = manifest.read_text()
    def local(match):
        name = match[1]
        if not Path(name,'Package.swift').exists():
            raise SystemExit('Missing source for ' + name)
        return '.package(path: "../' + name + '")'
    updated, count = re.subn(r'\.package\(url: "https://github.com/(?:apple|swhitty)/(swift-asn1|swift-crypto|swift-nio-ssh|swift-nio|swift-system|swift-atomics|swift-collections|FlyingFox)\.git", [^)]+\)', local, source)
    if count != (1 if root=='swift-crypto' else 3):
        raise SystemExit('Check manifest pins for ' + root)
    manifest.write_text(updated)
PY
mv HomePad source
cd source
mv Package.resolved ../swiftpm-original.lock
mv HomePad.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved ../xcode-original.lock
case "${1:-base}" in
  test) python3 scripts/test-variant.py "$(head -1 ../revision.txt)" ;;
  base) ;;
  *) exit 2 ;;
esac
xcodebuild -project HomePad.xcodeproj -scheme HomePad -configuration Release \
    -destination generic/platform=iOS -derivedDataPath ../Rebuilt \
    -disablePackageRepositoryCache -skipPackageUpdates \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO COMPILER_INDEX_STORE_ENABLE=NO build
