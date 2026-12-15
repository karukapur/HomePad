# HomePad private preview lab · 0.1.0-alpha.1

**Owner-only rehearsal. External testing is on hold.** Use an empty test iPad, not the one with your working installation. If only the working iPad is available, stop before signing. Never revoke an existing certificate, replace an app, deactivate a working installation, switch its team or delete its data. Cancel any such prompt. Use a separate test account if signing could affect existing profiles. Keep your credentials on your own devices.

The base target is arm64 iPadOS 16+. Prior device evidence covers only the 11-inch iPad Pro (3rd generation), including iPadOS 27.2.1. The hardened IPA has passed archive and unsigned build checks only. No simulator, minimum-version hardware or fresh-user success claimed. Foreground only. No background server, unrestricted shell, optional engines or trained weights. Never forward ports. Use disposable data and trusted scripts only. Leave camera off.

## Verify the candidate

On the Mac, in the candidate folder run `shasum -a 256 -c SHA256SUMS` and `unzip -tq HomePad.ipa`. Confirm the revision and digest independently. The hardened test IPA uses de09e051d50d87e3125f82962c8713941d506147 and SHA-256 `7fa6abd61362c7dc9565bf52eb437940fe97c99e4c4cb761a22b71016489e37d`. The old 9534f5e IPA passed ZIP and hash checks but permits weak login and cleartext. Retain it for archival comparison only. Do not expose it to the network.

## AltStore Classic on a test iPad · manual, unverified

1. On the Mac use the [official Mac guide](https://faq.altstore.io/altstore-classic/how-to-install-altstore-macos) and download AltServer from [AltStore Classic](https://altstore.io/). Move AltServer to Applications, launch it and allow local network access. Keep it running. Use Classic, avoiding the PAL marketplace.
2. Connect the unlocked test iPad by USB. Trust the computer and enter the passcode on the device. In Finder select the iPad, open General, enable showing the iPad on Wi-Fi and Apply. Keep USB connected initially. Confirm Mac and iPad can communicate on the same private network.
3. In the AltServer menu bar choose Install AltStore and select the test device. Complete account authentication yourself in the official UI. Cancel any signing conflict. Wait for success. On iPad open Settings → General → VPN & Device Management, select your own developer profile and trust it. Enable Privacy & Security → Developer Mode, restart and confirm. Do not trust someone else's profile.
4. Launch Classic, grant Local Network and use Settings to sign in with that same account. Transfer only the verified IPA to Files → On My iPad, for example via AirDrop. In Classic open My Apps → +, choose the IPA and wait for completion. Record the effective app ID privately, build, remaining days and time. If signing asks to remove capabilities or replace another install, cancel and investigate.
5. Launch HomePad. Check Local Network permission when prompted on first listen. No VPN entitlement, background mode, app group, JIT or camera permission is needed for this test. The unsigned payload contains usage descriptions. The signing tool supplies the profile and actual Keychain entitlements. Verify behavior after signing below. Never share profiles or keys.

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
- **Expiry control** on a disposable install only, record a fresh signing time, keep AltServer unreachable and confirm the expiry display counts down without renewal. Try a cold launch just before and just after seven real days. Do not adjust clocks. Record refusal or continued operation. Reconnect via USB, reinstall Classic in place with the same account if needed and refresh HomePad. Abort if removal or a different identity is required. Repeat the baseline. No free-team lifetime claim until observed.
- **Upgrade** when a distinct approved higher build is available, stop writers, back up disposable content and verify team and effective ID continuity. Use My Apps → + on the replacement IPA. Require an in-place update and the new build marker. Verify the full baseline. A same-version refresh cannot prove upgrade compatibility.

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
