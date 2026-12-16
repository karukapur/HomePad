# PadDock private preview lab · 0.1.0-alpha.1

These checks refer to the original private HomePad Test pair only. Current builds use PadDock Test and different artifact names. Never substitute a new build for the pinned pair.

**Only install HomePad Test.** The existing iPad may be used if the following checks pass. Keep the original app installed. Back up important data first. Encrypted records depend on their original Keychain key. Never uninstall, deactivate or re-sign the working app. If its Apple Account is also used for Xcode signing, use a separate test signing account you control to avoid certificate revocation. Stop at any certificate revocation, app replacement, capacity or entitlement conflict. If isolation is uncertain, use a spare device.

The test app has a new identifier org.homepad.isolatedtest.a17c9b, display name HomePad Test, no shared containers or Keychain groups and separate HomePad.Test services for login, SSH, database and saved identity. iPadOS assigns private storage by signed identity. No import, shared folder, migration or production credential is required. Do not select any existing HomePad directory. Use a fresh certificate, SSH key, test account and private browser window. Choose port 8800 only if unused, otherwise use another port throughout. Never reuse the working app's secrets.

The unsigned package checks cannot guarantee the identifier, entitlements or certificate chosen by a third-party signer. Before signing, privately record the working bundle ID and development team from Xcode and check your existing active apps. If the tool does not show the final identifier beforehand, use a different test team and verify the resulting identity after installation. If you cannot establish distinct signing identities, use a spare device. A distinct ID avoids a container collision but cannot prevent a signing certificate conflict. No demonstration of coexistence has been performed.

The base target is arm64 iPadOS 16+. Prior device evidence covers only the 11-inch iPad Pro (3rd generation), including iPadOS 27.2.1. The isolated IPAs have passed archive and unsigned build checks only. No simulator, minimum-version hardware or fresh-user success claimed. Foreground only. No background server, unrestricted shell, optional engines or trained weights. Never forward ports. Use disposable data and trusted scripts only. Leave camera off.

## Verify the candidate

From the extracted HomePad-Test folder run

```sh
shasum -a 256 -c SHA256SUMS
for n in 101 102; do
  unzip -tq "HomePad-Test-$n.ipa"
  unzip -p "HomePad-Test-$n.ipa" Payload/HomePad.app/Info.plist | plutil -p -
done
```

Require HomePad Test, org.homepad.isolatedtest.a17c9b, minimum OS 16.0, build 101 or 102, and HomePadTestRevision 874767019dc23b242099bb545d4bb71ef724a2c4. Neither the old hardened IPA nor any plain HomePad.ipa is a side-by-side test. Do not install either.

- 101 SHA-256 `8151ce4545d58f333811b294b1f76c1a2e3805f2152aa6173f666a4e5ca293b8`
- 102 SHA-256 `dc94ca9247d51d585dd3b0cdb3c9674b858a893a3209fe688a372c13670b0623`

## AltStore Classic on a test iPad · manual, unverified

1. On the Mac use the [official Mac guide](https://faq.altstore.io/altstore-classic/how-to-install-altstore-macos) and download AltServer from [AltStore Classic](https://altstore.io/). Move AltServer to Applications, launch it and allow local network access. Keep it running. Use Classic, avoiding the PAL marketplace.
2. Connect the unlocked test iPad by USB. Trust the computer and enter the passcode on the device. In Finder select the iPad, open General, enable showing the iPad on Wi-Fi and Apply. Keep USB connected initially. Confirm Mac and iPad can communicate on the same private network.
3. In the AltServer menu bar choose Install AltStore and select the test device. Complete account authentication yourself in the official UI. Cancel any signing conflict. Wait for success. On iPad open Settings → General → VPN & Device Management, select your own developer profile and trust it. Enable Privacy & Security → Developer Mode, restart and confirm. Do not trust someone else's profile.
4. Launch Classic, grant Local Network and use Settings to sign in with that same account. Transfer only HomePad-Test-101.ipa to Files → On My iPad, for example via AirDrop. In Classic open My Apps → +, choose the IPA and wait for completion. Record the effective app ID privately, build, remaining days and time. If signing asks to remove capabilities or replace another install, cancel and investigate.
5. Confirm both icons remain. In Classic inspect My Apps and View App IDs where available. Verify HomePad Test has a separate identity. Launch HomePad Test only. Require Overview to say HomePad Test build 101, empty private storage, no remembered identity and no grants. If anything is shared, stop without changing any settings. Check Local Network permission when prompted on first listen. No VPN entitlement, background mode, app group, JIT or camera permission is needed for this test. The unsigned payload contains usage descriptions. The signing tool supplies the profile and actual Keychain entitlements. Verify behavior after signing below. Never share profiles or keys.

**Xcode fallback** has prior signed hardware evidence and a fresh unsigned build. On a spare device only, open HomePad.xcodeproj from a clean checkout without LocalEngines using Xcode 27.2 with iOS support. Add your account in Xcode Settings, select HomePad → Signing & Capabilities, enable automatic signing and choose your test team. Use a distinct local test identifier for a new installation only. Select the paired test iPad, enable Developer Mode, then Command-R. Use the same test team and identifier on every subsequent Run. Never treat Xcode signing as proof of Classic refresh.

## First connection

1. In iPad Wi-Fi details record the IPv4 privately. On the Mac check System Settings → Network → Wi-Fi → Details → TCP/IP for the client IPv4. Keep addresses stable. Obtain a unique serverAuth identity with that **iPad IP SAN** from an issuer trusted by the client. Alternatively on a disposable Mac account with OpenSSL 3, in a fresh private directory outside the repo, create a temporary test leaf. Substitute the real iPad address. Use strong unique passphrases when prompted.

```sh
umask 077
cd "$(mktemp -d)"
IP=192.168.1.25
openssl req -x509 -newkey rsa:2048 -days 14 -subj "/CN=$IP" \
  -addext "subjectAltName=IP:$IP" -addext extendedKeyUsage=serverAuth \
  -addext basicConstraints=critical,CA:FALSE -keyout server.key -out server.crt
openssl pkcs12 -export -inkey server.key -in server.crt -out server.p12 \
  -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1
openssl x509 -in server.crt -noout -fingerprint -sha256
```

2. Keep the private key off shared storage. Transfer the password-protected P12 (≤64 KiB) securely to local iPad Files. In Remote Access enter its passphrase and import it. Choose Remember identity for the persistence test. Leave VPN address only off. Expand Dashboard access, enter the **Mac IPv4**, set port 8800. Hold Start server for five seconds. Allow Local Network. Compare the SHA-256 in Security with the original on the Mac, ignoring separators and case. Stop on mismatch. Remove the temporary P12 from Files after successful import.
3. From the same directory run `curl --cacert server.crt -i "https://$IP:8800/api/status"` expecting 401. Reveal the generated password under Security. Run `curl --cacert server.crt --user admin "https://$IP:8800/api/overview"` and enter it at the prompt. Expect JSON. For an existing trusted CA use the appropriate CA file. Never disable verification.
4. For the temporary leaf only, import **server.crt only** into the test Mac login keychain using Keychain Access, verify its fingerprint, expand Trust and explicitly trust that leaf for SSL only. Restart the browser. Remove this test trust after testing. Open the exact HTTPS URL in a private window, verify no warning and log in as admin. Hide the password. Confirm uptime updates. Stop on any certificate error. Check a second client is refused. Keep the iPad foregrounded.

## Smoke, lifecycle and recovery

- Enable writable HomePad Files under Storage. Use the temporary code in Files. Upload a fresh 1 MiB test file, download and compare with `shasum -a 256`. Stop sharing and confirm old access fails. Leave the marker for upgrade checks. Publish only public content on static ports, as the allowed address can read it without login.
- In Databases use a new name such as preview1, allow writes, grant access, and open Private services → SQLite databases and enter the grant code. Select Create database → Run. Select Save record, enter key marker and a unique value and choose Run. Record it privately. Stop and reopen read-only with a fresh grant. Use Find key to verify the value and confirm write controls are unavailable.
- Run `ssh-keygen -t ed25519 -f ./preview-key` in the fresh directory. Paste only preview-key.pub in Remote Access, choose 2222 and authorize commands and writable SFTP. Run `ssh -o IdentitiesOnly=yes -i ./preview-key -p 2222 homepad@$IP help`. Compare the displayed host fingerprint to the iPad before accepting. Run `sftp -o IdentitiesOnly=yes -i ./preview-key -P 2222 homepad@$IP`, put a new file below 4 MiB, list and get to a different name. Compare hashes. Revoke SSH and verify refusal.
- Stop services, close all private windows, relaunch, restart, and reauthorize. Verify the password, remembered identity, SSH fingerprint, two file stores and database survive. Check stale grants fail. Record this baseline again after every step below. If data or keys change, stop. Preserve the container. Do not uninstall.
- **Day 0** record real time, OS and tool versions and both expiry displays. **Days 1–5** note automatic refreshes daily. **Day 6** with AltServer reachable choose My Apps → Refresh All. Verify both expiry displays advance, relaunch and repeat the baseline. **Day 7 and day 8** relaunch after the original deadline and repeat. Record actual observed intervals, including any earlier renewals. See [Classic refresh](https://faq.altstore.io/altstore-classic/your-altstore).
- **Expiry control** on a spare iPad only, record a fresh signing time, keep AltServer unreachable and confirm the expiry display counts down without renewal. Try a cold launch just before and just after seven real days. Do not adjust clocks. Record refusal or continued operation. Reconnect via USB, reinstall Classic in place with the same account if needed and refresh HomePad. Abort if removal or a different identity is required. Repeat the baseline. No free-team lifetime claim until observed.
- **Upgrade** after the refresh check, stop writers, back up disposable content and verify team and effective ID continuity. Use My Apps → + on HomePad-Test-102.ipa under the same test signing account. Confirm the update targets only HomePad Test. Require one Test icon, build 102 on Overview and the original HomePad icon still present. This is a higher CFBundleVersion with the same executable, so it exercises provisioning and container continuity only. Verify the full baseline. A same-version refresh cannot prove upgrade compatibility.

The results apply only to these test builds. The final public IPA requires its own checks on a clean test environment. Do not assume portability of signing, storage, Keychain or upgrades across identifiers.

If AltServer is missing, try USB, Finder trust, Wi-Fi sync, Local Network permission and firewall settings. For startup failures check the IP SAN, identity passphrase, free port and peer. For 401 verify login, 403 origin and grant, 423 local authorization, 429 wait a minute. If Wi-Fi changes, verify addresses and reissue the identity as necessary. Never bypass trust. Record any step that required help.

## Feedback and sanitized diagnostics

Use Logs and Diagnostics to read the relevant events. Manually transcribe only event category, relative time, status code and aggregate readings into a new text file. There is no verified automatic redaction export. Remove usernames, addresses, IDs, fingerprints, paths, names of files and databases, content, tokens and credentials. Review offline before sharing privately. No raw logs, screen recordings, profiles, network captures or certificates.

```text
Revision / IPA digest / signing method / tool versions
iPad model family / OS / browser / network type
Elapsed time / first failing step / reproducibility
Expected / observed / redacted status and event category
Refresh before and after / launch after deadline / upgrade build
Marker and fingerprint comparisons (same or changed only)
Recovery steps / remaining blocker / undocumented instructions
```
