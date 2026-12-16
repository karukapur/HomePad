# PadDock source and historical build reproduction

For current PadDock outputs see [Build and test](BUILD.md). The steps below preserve the original private QA filenames and paths.

The unsigned verification builds use 874767019dc23b242099bb545d4bb71ef724a2c4. Use that revision for the original build. The subsequent review kit changes tests, documentation and helper tools only. Check the release manifests before building. Original working branches and previous IPA archives are outside the release.

## From the source repository

On macOS with Xcode 27.2 (27B52), arm64 host, iOS SDK, Swift 6.4.2, Python 3.10+ and Git, select full Xcode in Settings → Locations. Keep LocalEngines absent. In a clean checkout use the checked-in lockfiles. For the tagged source-only preview build directly from that tag. For the exact QA archives use the revision above.

```sh
git checkout --detach 874767019dc23b242099bb545d4bb71ef724a2c4
sh scripts/test-https.sh
bash scripts/package-ipa.sh
bash scripts/package-ipa.sh test
(cd .build/distribution && shasum -a 256 -c SHA256SUMS)
(cd .build/altstore-test && shasum -a 256 -c SHA256SUMS)
```

Package scripts use Git HEAD. A downloaded source ZIP has no Git metadata. For direct builds open the extracted Xcode project or use the [Xcode build command](BUILD.md#build). In the kit use the replay method below. No external engine, WebAssembly, signing identity, certificate or model download is required. The synthetic training recipe is scripts/train-demo.swift. Use the included fixture for verification.

## From the source kit

Extract the trusted CorrespondingSource archive into a fresh directory. Verify its external digest and consult LICENSE, THIRD_PARTY.md and docs/DEPENDENCIES.md inside the HomePad tree. Check the inner SHA256SUMS. From that directory run `bash replay-source.sh test` or `bash replay-source.sh base` in separate extractions. This expands the full app Git tree and eight source tarballs at pinned revisions, changes only dependency resolution to sibling paths, sets aside remote lockfiles, applies the test transformation only when requested and compiles without signing. No external SwiftPM checkout should appear in Rebuilt/SourcePackages/checkouts. Use the stock Xcode SDK and system frameworks. Preserve all source archives, nested notices, headers and installation information.

Output is Rebuilt/Build/Products/Release-iphoneos/HomePad.app. To regenerate the unsigned test pair from a test replay, in the extraction root run

```sh
set -eu
mkdir Payload
ditto Rebuilt/Build/Products/Release-iphoneos/HomePad.app Payload/HomePad.app
xcrun strip -S -x Payload/HomePad.app/HomePad
for n in 101 102; do
  plutil -replace CFBundleVersion -string "$n" Payload/HomePad.app/Info.plist
  ditto -c -k --norsrc --noextattr --keepParent Payload "HomePad-Test-$n.ipa"
  unzip -tq "HomePad-Test-$n.ipa"
done
```

For the base replay keep its plist unchanged and package Payload once. Timestamps, compiler metadata and archive order can change checksums. Compare package revisions, resource bytes, plist identity, architecture, executable behavior and test results. No claim of byte-for-byte deterministic IPA output.

Only approved binaries may be conveyed. Provide the matching source kit at the same place and cost, retain access, notices and applicable installation instructions. Rebuild the kit if the binary revision changes. The app uses no publisher signing key for installation. See TESTER.md for user signing and INSTALL.md for Xcode. Keep signing credentials private.

For the supplied test kit use the current TESTER.md at its root. Historical gates, hashes and old installation examples inside the exact revision archive are superseded. The unmodified source archives are preserved for traceability. The final replay matched every resource byte and parsed plist value. The stripped executable differed. This is a functional build recipe without a deterministic binary guarantee.
