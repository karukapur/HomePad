# Install and recover

**Free provisioning lasts seven days.** See [Apple's membership comparison](https://developer.apple.com/support/compare-memberships/). Reserve a stable team and bundle identifier. Set a reminder for day six.

## Xcode on macOS

For the current PadDock source, clone the default branch into a fresh directory. The [original alpha](https://github.com/karukapur/PadDock/releases/tag/v0.1.0-alpha.1) still uses `HomePad.xcodeproj` and the HomePad scheme. Follow the instructions inside that tag to reproduce it.

```sh
git clone https://github.com/karukapur/PadDock.git PadDock
cd PadDock
open PadDock.xcodeproj
```

The GitHub source ZIP also works for an Xcode build. Extract it before opening the project. Use a separate bundle ID for testing alongside an existing installation.

1. Install full Xcode with iOS support and Swift 6.2+. Select it under Settings → Locations. Use a clean checkout without LocalEngines. Open PadDock.xcodeproj. The first build requires access to the pinned packages.
2. Sign in under Xcode → Settings → Accounts. Select the PadDock target → Signing & Capabilities → Automatically manage signing. Choose your own team and a unique reverse-domain ID. Keep this edit local.
3. Connect the unlocked iPad by USB, trust the Mac, pair and enable [Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) if prompted. Select the physical iPad, press Command-R, allow Local Network and follow [HTTPS setup](GUIDE.md#set-up-https) and [connection checks](GUIDE.md#verify-from-another-computer).
4. To refresh, use the same identity and Run again before expiry. After expiry try signing and reinstalling in place. Never delete the app as a first troubleshooting step.

## Unsigned IPA lab only

Use the [step-by-step test guide](TESTER.md) for the original isolated QA builds. Never install a base IPA over an existing installation. Record refresh and expiry separately.

Run `bash scripts/package-ipa.sh` from a clean Git checkout. In `.build/distribution`, run `shasum -a 256 -c SHA256SUMS` and compare revision.txt to the intended commit. A matching checksum verifies bytes against the manifest. Verify its origin separately. The unsigned archive cannot launch directly.

There is no verified Windows build or Windows installation path. To **test** user signing on macOS or Windows, follow [AltServer setup](https://faq.altstore.io/altstore-classic/altserver) for your OS on an isolated test device. Install Classic, transfer the checked IPA to Files and try My Apps → +. Use only the vendor's signing UI. Follow [Classic's refresh guide](https://faq.altstore.io/altstore-classic/your-altstore) with AltServer reachable before expiry. Record the OS, tool versions, installed ID, first launch, HTTPS smoke, refresh and in-place upgrade. No successful PadDock Classic install is claimed. Never send account credentials to maintainers or a signing website.

## Upgrade without losing data

Stop writers and services. Export hosted files and scripts separately, copy SFTP data and website sources, then export each encrypted database and test restore on disposable data. Backups depend on the original device key and database name. There is no portable database recovery guarantee. Keep the previous source revision and signing details privately. Rebuild under the same team and ID without uninstalling. Check files, host fingerprint, HTTPS identity, read-only records and revoked grants before reopening writes. Stop if data disappears or a fingerprint changes. Check identity and container before any rollback. Downgrades and cross-team migrations are untested.

|Symptom|Check|
|---|---|
|No build destination|iPadOS 16+, installed platform support, pairing and Developer Mode|
|Signing failed|Team, unique bundle ID, profile lifetime and Apple device limits|
|Missing optional modules|Use a clean base checkout or rebuild the optional frameworks locally|
|No connection|Keep foreground active, check LAN permission, exact IP/port, peer allowlist and router isolation|
|Certificate warning|Stop. Validate issuer, expiration and exact IP SAN out of band. Reissue after address changes.|
|401 / 403 / 423|Check current protocol's login, exact origin and grant, then local service state. Reauthorize on iPad.|
|Stopped after sleep|Reopen, verify network and restart manually. Server mode only prevents automatic lock.|
