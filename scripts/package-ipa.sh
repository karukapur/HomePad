#!/bin/bash
# Build only committed sources, never local signing settings or test resources.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
rev=$(git rev-parse HEAD)
root="$PWD/.build/distribution"
bundle=org.homepad.localserver
case "${1:-base}" in
  base) ;;
  test)
    root="$PWD/.build/altstore-test"
    bundle=org.homepad.isolatedtest.a17c9b
    ;;
  *) echo "Usage: bash scripts/package-ipa.sh [test]" >&2; exit 2 ;;
esac
mkdir -p "$root"
stage=$(mktemp -d "$root/build.XXXXXXXX")
mkdir "$stage/source" "$stage/Payload"
git archive "$rev" HomePad HomePad.xcodeproj Package.swift Package.resolved scripts/sbom.py scripts/test-variant.py docs/DEPENDENCIES.md THIRD_PARTY.md LICENSE | tar -xf - -C "$stage/source"
cd "$stage/source"
if [[ ${1:-base} == test ]]; then python3 scripts/test-variant.py "$rev"; fi
python3 scripts/sbom.py "$rev" > "$stage/HomePad.cdx.json"
cp Package.resolved docs/DEPENDENCIES.md THIRD_PARTY.md LICENSE "$stage/"
xcodebuild -project HomePad.xcodeproj -scheme HomePad -configuration Release \
    -destination generic/platform=iOS -derivedDataPath "$stage/DerivedData" \
    -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
    COMPILER_INDEX_STORE_ENABLE=NO build
app="$stage/Payload/HomePad.app"
ditto "$stage/DerivedData/Build/Products/Release-iphoneos/HomePad.app" "$app"
test -x "$app/HomePad"
test "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = "$bundle"
test "$(plutil -extract MinimumOSVersion raw "$app/Info.plist")" = 16.0
lipo "$app/HomePad" -verify_arch arm64
if find "$app" \( -iname '*.wasm' -o -iname 'micropython*' -o -iname '*.gguf' -o -iname '*.p12' -o -iname '*.mobileprovision' -o -iname '*.pem' -o -iname '*.key' -o -iname '*.pfx' -o -iname '*.sqlite*' -o -iname '*.log' -o -name _CodeSignature \) | grep -q .; then
    echo 'Unexpected model, signing or identity material in app' >&2
    exit 1
fi
if codesign -d "$app" 2>/dev/null; then
    echo "Unexpected signed executable" >&2
    exit 1
fi
# Generic device builds can keep absolute object paths in local symbols.
xcrun strip -S -x "$app/HomePad"
lipo "$app/HomePad" -verify_arch arm64
if LC_ALL=C grep -arlF '/Users/' "$app"; then
    echo "Local user path in app" >&2
    exit 1
fi
cd "$stage"
ditto -c -k --norsrc --noextattr --keepParent Payload HomePad.ipa
unzip -tq HomePad.ipa
printf '%s\n' "$rev" > revision.txt
xcodebuild -version >> revision.txt
if [[ ${1:-base} == test ]]; then
    test "$(plutil -extract CFBundleDisplayName raw "$app/Info.plist")" = "HomePad Test"
    test "$(plutil -extract HomePadTestRevision raw "$app/Info.plist")" = "$rev"
    for n in 101 102; do
        plutil -replace CFBundleVersion -string "$n" "$app/Info.plist"
        ditto -c -k --norsrc --noextattr --keepParent Payload "HomePad-Test-$n.ipa"
        unzip -tq "HomePad-Test-$n.ipa"
    done
    shasum -a 256 HomePad-Test-*.ipa HomePad.cdx.json revision.txt Package.resolved DEPENDENCIES.md THIRD_PARTY.md LICENSE > SHA256SUMS
    shasum -a 256 -c SHA256SUMS
    mv HomePad-Test-*.ipa HomePad.cdx.json revision.txt Package.resolved DEPENDENCIES.md THIRD_PARTY.md LICENSE SHA256SUMS "$root/"
    exit 0
fi
shasum -a 256 HomePad.ipa > HomePad.ipa.sha256
shasum -a 256 HomePad.ipa HomePad.cdx.json revision.txt Package.resolved DEPENDENCIES.md THIRD_PARTY.md LICENSE > SHA256SUMS
shasum -a 256 -c SHA256SUMS
mv HomePad.ipa HomePad.ipa.sha256 HomePad.cdx.json revision.txt Package.resolved DEPENDENCIES.md THIRD_PARTY.md LICENSE SHA256SUMS "$root/"
