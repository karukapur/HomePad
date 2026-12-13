#!/bin/bash
# Build only committed sources, never local signing settings or test resources.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
rev=$(git rev-parse HEAD)
mkdir -p .build/distribution
root="$PWD/.build/distribution"
stage=$(mktemp -d "$root/build.XXXXXXXX")
mkdir "$stage/source" "$stage/Payload"
git archive "$rev" HomePad HomePad.xcodeproj Package.swift Package.resolved | tar -xf - -C "$stage/source"
cd "$stage/source"
xcodebuild -project HomePad.xcodeproj -scheme HomePad -configuration Release \
    -destination generic/platform=iOS -derivedDataPath "$root/DerivedData" \
    -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
    COMPILER_INDEX_STORE_ENABLE=NO build
app="$stage/Payload/HomePad.app"
ditto "$root/DerivedData/Build/Products/Release-iphoneos/HomePad.app" "$app"
test -x "$app/HomePad"
test "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = org.homepad.localserver
test "$(plutil -extract MinimumOSVersion raw "$app/Info.plist")" = 16.0
lipo -verify_arch arm64 "$app/HomePad"
if find "$app" \( -iname '*.gguf' -o -iname '*.p12' -o -iname '*.mobileprovision' -o -iname '*.pem' -o -name _CodeSignature \) | grep -q .; then
    echo 'Unexpected model, signing or identity material in app' >&2
    exit 1
fi
cd "$stage"
ditto -c -k --norsrc --noextattr --keepParent Payload HomePad.ipa
unzip -tq HomePad.ipa
printf '%s\n' "$rev" > revision.txt
xcodebuild -version >> revision.txt
shasum -a 256 HomePad.ipa > HomePad.ipa.sha256
mv HomePad.ipa HomePad.ipa.sha256 revision.txt "$root/"
