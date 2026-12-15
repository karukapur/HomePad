# HomePad — Your old iPad. Your new home server.

HomePad is an open-source personal server platform for compatible Apple devices, without jailbreaking. The current app runs on iPad. Keep it open and use a browser on another device to check its health, move a file or run a small local prediction. The Mac can disconnect after installation.

**Developer preview · iPadOS 16+ · foreground only.** Build with Xcode on a Mac. Free Personal Team provisioning expires after **seven days**. Plan to reinstall in place. No public IPA or verified AltStore install yet. Never expose the server to the public internet.

[Get started](#first-connection) · [Installation and troubleshooting](docs/INSTALL.md) · [16-second screen tour](docs/media/tour.gif) · [Device evidence](docs/COMPATIBILITY_MATRIX.md) · [Release gates](docs/RELEASE.md)

![HomePad on a physical iPad showing its loopback server, the circular stop control and sampled metrics](docs/media/overview.png)

## First connection

1. Download the source, open `HomePad.xcodeproj` and let Xcode resolve packages. [Select your team, set a unique bundle ID and run on the iPad](#install-on-your-ipad).
2. In **Remote Access**, [configure HTTPS](#set-up-https) with a trusted identity and the approved client's exact IPv4. Leave the weak password shortcut off. For a short smoke test without a certificate, use only isolated development Wi-Fi and disposable HTTP credentials. HTTP exposes passwords, grants and data.
3. On **Overview**, hold Start server for five seconds. Keep HomePad visible. In **Security**, reveal the password briefly. Open the displayed address on that client and sign in as `admin`. Stop at any certificate warning.
4. Watch uptime change. Stop the server on the iPad and confirm the browser disconnects. Close the private browser window. To try a transfer, restart and [share a disposable folder](#personal-nas).

|What you can try|Evidence and limits|
|---|---|
|Supported in this preview|Native dashboard, bounded monitoring history, browser health and local controls. [iPad screens](docs/DEMO.md) and [host tests](docs/IMPLEMENTATION_STATUS.md).|
|Development features|File sharing, media, static websites and foreground scripts. Chrome fixture tests cover the browser flow. **Published websites are public on the reachable LAN**, independent of dashboard login.|
|Experimental, physically exercised|Exact-peer HTTPS, restricted SSH/SFTP, encrypted SQLite records, rear camera, Core ML, cellular tailnet access and Mac-to-iPad scalar jobs. Some checks used isolated harnesses.|
|Optional builds|llama.cpp text generation, iPadOS 17+ MLX dense inference and a single-use LinuxRunner diagnostic. [Physical measurements](docs/BENCHMARKS.md). No pretrained weights included.|
|Planned or untested|Broader hardware coverage, VPN recovery and multiple physical workers. [Roadmap](ROADMAP.md).|
|Unsupported|Always-on background hosting, general shell, guest packages, WebDAV, iPhone and App Store distribution.|

Tested on an 11-inch iPad Pro (3rd generation, M1). The minimum deployment target is a build constraint. Older iPads and iPadOS 16 hardware still need testing.

![Storage volume chart on the review iPad](docs/media/storage.png)

### How it works

SwiftUI controls a [service manager](docs/ARCHITECTURE.md) on the iPad. FlyingFox serves the bundled dashboard and JSON API. Network.framework terminates TLS. Local grants limit sensitive features, Keychain stores device secrets and SQLite snapshots use AES-GCM. Shared files have different protections. [Read the security boundaries](SECURITY.md) before sharing anything.

[Contribute](CONTRIBUTING.md) · [Starter issues](docs/ISSUES.md) · [Changelog](CHANGELOG.md) · [Demo and FAQ](docs/DEMO.md)

HomePad includes adapted dashboard assets, catalogue entries and tests from [Homedroid](https://github.com/sudiptacmd/homedroid). The optional interpreter builds from [LinuxRunner](https://github.com/mxhm11cr/LinuxRunner). Distributed under [GNU GPL version 3](LICENSE). See [third-party credits and licenses](THIRD_PARTY.md).

## Native administration

Open **Remote Access** to set the port, client restriction, HTTPS identity and optional tunnel binding. Manage the browser password in **Security**. Start from **Overview** and share the displayed address only with an approved client. A tunnel address alone does not establish remote reachability.

Use **Services** to find a feature, open its controls or revoke access. A running grant means the feature can accept work. It does not establish that a client is connected. Restarting the dashboard closes grants. For file transfers up to 8 MiB, enable sharing in **Storage and Files** and open an item menu. Use **Databases** with an active grant to verify the schema, export a device-bound backup or restore it under the same name. Writes require a read-write grant.

**System Monitor** shows HomePad process CPU as a fraction of all logical cores, sampled physical footprint and the HTTPS relay’s traffic. The default interval is five seconds. Change it under **Settings**. Session history is in memory and bounded to 1,920 samples. **Logs and Diagnostics** filters the last 80 events. **Server mode** keeps the display awake in the foreground and samples every 30 seconds. Return to management to restore Auto-Lock.

## Build

Use a Mac with full Xcode, Swift 6.2 or later and iOS platform support. Tested with Xcode 27.2 and Swift 6.4.2. Minimum iPadOS 16 for SwiftUI NavigationSplitView and Swift Charts. SwiftPM fetches the pinned dependencies on first build. No bootstrap needed.

From the checkout root run

```sh
swift test
node --test scripts/dashboard.test.cjs
xcodebuild -project HomePad.xcodeproj -scheme HomePad -destination 'generic/platform=iOS' -derivedDataPath .build/ipad CODE_SIGNING_ALLOWED=NO build
open HomePad.xcodeproj
```

Node 20+ is only needed for the dashboard checks. The generic build is unsigned and cannot be installed directly.

## Install on your iPad

1. Connect and unlock the iPad, trust the Mac and pair in Xcode. Under Settings → Privacy & Security on the iPad, enable [Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device), restart and confirm.
2. In Xcode settings add your Apple Account. Select the HomePad target → Signing & Capabilities → Automatically manage signing. Select your Personal Team and set a unique bundle identifier. A [free Personal Team](https://developer.apple.com/support/compare-memberships/) supports testing on your own device. Rebuild and install in place within seven days.
3. Select the HomePad scheme and your iPad as destination. Press Command-R. Allow Local Network if prompted. If the developer is untrusted, review Settings → General → VPN & Device Management on the iPad.
4. After configuring HTTPS or isolating a development network, hold the green Start server circle for five seconds. Release early to cancel. Enable Server mode to prevent automatic lock. Reveal the password, then hide it after login. Keep the app open.

The default password is randomly generated. For isolated development only, stop the server and enable **Use admin as password** to use `admin` for both fields. Anyone who can reach HomePad can guess this login. The setting persists on the device. Disable it while stopped to restore the Keychain password.

## Verify from another computer

Open the exact URL displayed in HomePad in a private browser window. Log in as **admin**. Check uptime changes, toggle light and dark with the sun or moon in the header, open Server logs and confirm the dashboard-open event. To check the API without putting the password in shell history, run in zsh

```sh
read 'url?Dashboard URL including http and port: '
curl -i "${url%/}/api/status"
curl --fail --user admin "${url%/}/api/overview"
```

Expect 401 then JSON after entering the password. Stop the server and confirm the browser disconnects. Restart, background the app and check that the server stops. Change Wi-Fi and verify that a new start shows the new IP. Change the port while stopped and relaunch to check persistence. Close all private windows when done.

If unavailable, check Local Network permission, private IPv4, port conflicts and router client isolation. Reopen the app and restart after a network change. Use the exact IP, no proxy or hostname. If signing fails, check the selected team, unique identifier and device readiness.

## Personal NAS

1. Start the dashboard. Under Personal NAS on the iPad, tap **Share HomePad Files** for writable private storage, or **Choose folder** to share a selected folder read-only. Only share local, non-sensitive test data. The browser can access all visible descendants.
2. On your Mac refresh the dashboard, open **Files** and enter the separate 12-character code shown on the iPad. The dashboard login alone cannot access files.
3. Try New folder, Upload, click a filename to download, then compare both copies. Hover over a row for rename and delete. Delete is permanent and folders must be empty. Files in private storage persist across launches but deleting HomePad removes them. Keep backups.
4. Disconnect clears the code in that tab. Use **Stop sharing** on iPad to revoke access for everyone. Sharing expires after 30 minutes, including active transfers. Start a new share to get another code.

One upload at a time, 4 GiB per file, 256 MiB free-space reserve checked before upload, 5,000 entries per directory and 32 path components. No overwrite or resume. Hidden items, links and unsupported names are excluded. Selected folders must support local descriptor access. Cloud-only files and some providers may be unavailable. Disconnect external storage only after stopping sharing.

## Host your first website

1. Start HomePad and share **HomePad Files** in read/write mode. Connect in the dashboard’s **Files** tab with the temporary code.
2. In **Websites**, click **Upload site folder** and select [examples/hello-ipad](examples/hello-ipad). Or open an existing NAS subfolder with an index.html and choose **Deploy folder**.
3. Choose a lowercase site name and unused port from 8000 through 9999, excluding the dashboard port. Enable single-page routing only if a client-side router needs it. Click **Deploy copy**.
4. Click **Start**, confirm LAN exposure and open the displayed URL. The example shows the iPad address and a sunrise illustration. Click Refresh in Websites for recent request logs.
5. To update, stop that site, select Redeploy, supply the updated folder and deploy under the same name. Start it again. Other sites continue running. Remove deletes only the deployed copy. Each folder upload creates a new source folder in HomePad Files.

**Anyone who can reach the site on the private network can read its published files.** Ending file sharing leaves running sites online. Use Stop all websites on the iPad or stop the dashboard to take them offline. Keep HomePad in the foreground. After a restart, saved sites are stopped.

Publish the built output with index.html at the root. HTML, CSS, JS modules, JSON, common images, fonts, PDF, text, XML, web manifests, Wasm, MP3 and MP4 are supported. Unrecognized extensions, links and hidden entries are skipped. Maximum 12 sites, 256 MiB of assets and 2,000 entries per deployment. Allow room for both source and copy. No server-side scripts, package installation, HTTPS or public tunnels.

## Verification scope

The unsigned iPadOS build and macOS loopback XCTest suite passed. Host checks cover listener policy, authentication, dashboard delivery, rejected paths and writes, 16 concurrent requests, status JSON, shutdown and restart. Node checks cover theme tokens and dashboard rendering against a minimal DOM fixture. No simulator runtime was installed. The developer confirmed a signed launch on an iPad. Chrome and the authenticated status API reached the physical iPad over Wi-Fi. File transfers have been checked on macOS loopback with a 16 MiB plus three byte round trip and a separate Chrome workflow. The user confirmed a 4.5 MB iPad upload. Physical downloads, picker behavior, memory under multi-GB transfers and reconnect still require device testing. Static sites were verified on loopback with two concurrent listeners and a Chrome folder deployment. On a physical iPad, the sample site rendered over Wi-Fi and both index.html and style.css matched the Mac originals byte for byte.

Optional real-browser test with Google Chrome installed

```sh
qa=$(mktemp -d)
npm install --prefix "$qa" --ignore-scripts playwright-core@1.56.1
NODE_PATH="$qa/node_modules" HOMEPAD_BROWSER_TEST=1 swift test
```

See [architecture](docs/ARCHITECTURE.md), [API](docs/API_COMPATIBILITY.md), [limits](docs/PLATFORM_LIMITATIONS.md), [audit](docs/UPSTREAM_AUDIT.md), [reuse decisions](docs/REUSE_DECISIONS.md), [dependencies](docs/DEPENDENCIES.md) and [roadmap](docs/ROADMAP.md).

## Scripts

1. Start the dashboard on the iPad. Under Scripts tap **Allow scripts for 30 minutes**. Only enable this on isolated Wi-Fi with trusted devices.
2. In the dashboard open **Scripts** and enter the separate script code. Try **Run** with the sample or use `print(status)` to see all available readings. Optional values such as battery may be missing.
3. Choose **Command** for one of `date`, `uptime`, `df -h`, `uname`, `echo TEXT` or `help`. These are iPad equivalents. Uptime measures the dashboard. Pipes, redirection and shell expansion are unavailable.
4. Choose a repeat interval and **Start schedule** to run immediately and every 1, 5 or 15 minutes. One job can run at a time. **Stop schedule** cancels it. Disconnecting the browser leaves the schedule running. **Turn off scripts** on iPad revokes access and clears the last ten results. Backgrounding HomePad, stopping the server or reaching 30 minutes also ends access.

Each MicroPython run starts fresh. Use print for output. Keep source and standard output within 8 KiB each. Runs time out after five seconds. No drafts or schedules are saved across sessions. Use only trusted scripts. See [runtime limitations](docs/PLATFORM_LIMITATIONS.md).

## Dashboard access

Before starting the server, expand **Dashboard access** on iPad. Optionally enter the Mac’s private Wi-Fi IPv4 address. Only requests from that address can then reach dashboard routes, including Files and Scripts. The login remains required. Clear the field while stopped if the address changes. This setting leaves separately published websites accessible on the LAN.

Use development HTTP only on isolated local Wi-Fi. HTTPS has separate credentials and requires an approved peer. Homedroid Desktop pairing remains unavailable. Never forward HTTP ports. See the [connectivity review](docs/REUSE_DECISIONS.md).

## App catalogue

Open **App catalogue** in the dashboard. The default filter shows supported services with live iPad status and links to their controls. Search by name or feature. Choose **All entries** to include capability assessments and the 21 upstream Homedroid packages. Unavailable entries have no install or launch action. File and script permissions remain on the iPad.

## Play music and video

Share a folder on the iPad, then connect in **Files**. Select the play icon next to a nonempty MP4, WebM, MP3, M4A, WAV or OGG file. Selecting the filename still downloads it. Playback works for read-only shares too. Use the browser controls to seek. The browser must support the file’s codecs. HomePad streams the original bytes without transcoding.

Only one player per client IP can request more data at a time, with up to eight client IPs per share. Closing the player releases its ticket when the iPad receives the close request. Stop sharing on the iPad to revoke all streams. A browser may still play bytes already buffered. Keep playback URLs private. Use only test media on isolated Wi-Fi.

The optional Chrome test includes a generated WAV. For video coverage also set HOMEPAD_TEST_MP4 to a local browser-compatible test video longer than two seconds.

The signed iPad development build was checked with a temporary loopback test harness. It exercised dashboard and catalogue delivery, a byte-range response from a synthetic media file, share revocation, two scheduled MicroPython results one minute apart and an infinite-loop timeout. The harness was removed for the normal build. This check did not exercise remote connectivity or media decoding over physical Wi-Fi.

Chrome on macOS verified catalogue search, launch links, disabled package entries, WAV and H.264 MP4 playback and seeking against the loopback server. The normal signed app was installed and launched on the physical iPad after removing the diagnostic harness.

## Private services

Live camera appears first. Enter the 16-character camera code and tap **View live**. The preview replaces the entry form. **Disconnect** clears the local preview and code. **Stop camera** revokes sharing on the iPad. Use the header sun or moon to switch appearance, or open the navigation menu and choose **Theme** for all 15 palettes.

Keep HomePad in the foreground. Enable services only with trusted clients. To repeat the advanced host checks install OpenSSL 3 or later, then run `sh scripts/test-https.sh` and `node --test scripts/dashboard.test.cjs`. The shell script creates a temporary loopback certificate for curl and the worker test. Plain `swift test` skips that integration case. Use `python3 scripts/check-dependencies.py` to check public component pins against OSV.

### Set up HTTPS

1. Obtain a password-protected PKCS#12 file containing a unique server identity and private key, at most 64 KiB. Use an IP subject alternative name for the iPad's actual IPv4 address and serverAuth usage. Have the issuing CA trusted by the client. Transfer the file securely to local Files. Keep the passphrase separate. Never commit either. Use a leaf issued by a CA your client already trusts or explicitly validate a private test certificate out of band.
2. Stop HomePad. Disable **Use admin as password**, turn on **HTTPS · one approved client**, enter the PKCS#12 password and import the identity. Expand Dashboard access and enter the client’s exact IPv4. Start the server. Check the displayed IP and port, reveal the separate HTTPS password and sign in as admin. Stop if the browser reports a certificate error.
3. Check that `curl -i https://IP:8800/api/status` returns 401 and `curl --user admin https://IP:8800/api/overview` prompts for the password then returns JSON. Substitute the actual endpoint. With a private CA add `--cacert /path/to/ca.pem`. A different peer must fail to connect. Never use insecure certificate bypasses.
4. Open **Private services**. Each grant is independent, lasts up to 30 minutes and requires local approval. Stop the dashboard to revoke all. For reuse after relaunch, choose **Remember identity on this iPad** in Remote Access after import. Otherwise import again on each launch. Stop the listener and use **Forget saved identity** before replacing a saved certificate. Remembering a key does not enable automatic restoration or renew expired certificates. No services start at boot. Restoring the listener never restores service grants.

For a tailnet trial, connect both devices using the [official Tailscale app](https://tailscale.com/docs/install/ios), restrict access to the required peer and ports, then choose **VPN address only**. Compare the displayed tunnel candidate to the iPad address in Tailscale. Use that IP for certificate and URL, and the client’s tailnet IPv4 for the allowed address. Repeat the checks from outside local Wi-Fi. An address in shared IPv4 space does not establish reachability or identify the VPN. No Serve, Funnel, public forwarding or embedded daemon. Website hosting remains LAN-only.

### Test each service

* **SQLite** — Choose `notes` on the iPad, turn off read-only and approve. In the browser enter its code. Run Create database once, Save record with a key and value, then Browse with a blank key. Export an encrypted backup, change the record, select Restore backup and choose the exported file. Check the original value. Reopen with a read-only grant and verify changes are unavailable. Backups need this device's Keychain key and the same database name.
* **Local AI** — Load the linear regression demo on iPad. Enter its code, select Model details and predict with `{"x":7}`. Expect y near 15. Unload and verify the old grant fails. A trusted single-file .mlmodel up to 16 MiB with scalar Double inputs and outputs may also be selected. CPU only and all compute units are preferences.
* **Camera** — Set orientation and choose camera, resolution and JPEG rate. Optionally enable local face count. Tap Share live camera and grant iPadOS permission. Check the visible red stop button. Enter the camera code and select View live in the browser. Try a wrong code first. Stop locally and verify frames cease. Test denial and interruption separately. No audio or recording. Viewers can save frames.
* **SSH and SFTP** — Use `ssh-keygen -t ed25519 -f ~/.ssh/homepad-test` with an unused path. Paste only the .pub line on the iPad, choose a port such as 2222, enable commands and/or SFTP and authorize. From the approved client use `ssh -o IdentitiesOnly=yes -i ~/.ssh/homepad-test -p 2222 homepad@IP help`. Compare the SHA256 host fingerprint to the iPad before accepting. Only the six built-in utilities are supported. For SFTP enable writes to test `sftp -o IdentitiesOnly=yes -i ~/.ssh/homepad-test -P 2222 homepad@IP`. Try mkdir, put, ls, rename, get, rm and rmdir. Upload a new name under 4 MiB. Repeat in read-only mode. Revoke locally and confirm a new connection fails.
* **Cluster** — Use separate identities on two iPads. On the worker approve the coordinator’s IP. On the coordinator approve the browser IP. Start both HTTPS listeners. Load the demo on the worker and enable worker access. Enter its IP, port, displayed certificate SHA-256 and temporary worker code directly on the coordinator. Verify and connect. Enter the new coordinator code in the browser’s Cluster panel. Check device and model, then run the sample input. Revoke on the worker and verify a new job fails. Remove on the coordinator. To exercise scheduling add up to four distinct workers with the same model. Re-enter the rotated coordinator code after each addition. Repeated requests cycle through the approved addresses. A failed attempt returns 502 without automatic replay.

See [API](docs/API_COMPATIBILITY.md), [security](docs/SECURITY_ARCHITECTURE.md), [risks](docs/THREAT_MODEL.md), [measurements](docs/BENCHMARKS.md) and [implementation status](docs/IMPLEMENTATION_STATUS.md).

### Optional local text generation

On an Apple silicon development Mac with Xcode, Git and CMake, run `bash scripts/build-llama.sh` from the project root before opening Xcode. It fetches pinned source and builds a local static XCFramework. Reopen the project and resolve packages after adding or moving the framework. A clean checkout builds without it. No trained weights ship with HomePad.

For a reproducible smoke test, use a Python environment with the pinned source tree’s gguf-py requirements installed. Run these commands from the checkout.

```sh
PYTHONPATH="$PWD/.build/llama/source/gguf-py" python3 scripts/make-gguf-fixture.py /tmp/homepad-test.gguf
HP_GGUF=/tmp/homepad-test.gguf sh scripts/test-https.sh
shasum -a 256 /tmp/homepad-test.gguf
```

Transfer the fixture to Files. Start HTTPS as above. In **Local AI**, paste the 64-character digest, select context 512 and choose that GGUF. In **Private services**, enter the temporary code, use prompt `hello`, temperature 0 and 8 tokens. Generate, then unload. Repeat with CPU only turned off to request Metal. Expect meaningless output from these random weights. For real use verify the license and obtain the digest independently from the publisher. Only open trusted single-file text decoders. Native parsers run inside HomePad and malformed or oversized models can terminate it.

### Unsigned iPad IPA

On an Apple silicon Mac with the full Xcode toolchain selected, run `bash scripts/package-ipa.sh` from a Git checkout. The script archives the committed sources at HEAD, uses the committed SwiftPM lockfile and builds the base Release variant for iPadOS 16+. It excludes local engines and workstation signing changes. Check `cd .build/distribution && shasum -a 256 -c HomePad.ipa.sha256`. [User-side signing](docs/INSTALL.md) remains unverified. The manual workflow runs the same build and retains an artifact in Actions only when explicitly dispatched. No releases or automatic uploads on push. Reproducibility here means traceable sources and build steps. Toolchain differences and ZIP timestamps can change the hash.

### Optional MLX scalar inference

With Xcode and its Metal toolchain installed, run `bash scripts/prepare-mlx.sh`. Open the printed disposable project, select your development team and sign for iPadOS 17 or later. This variant is separate from the iOS 16 base and the local GGUF build. Start HTTPS, select Load MLX dense demo and predict with `{"x":-7}` in Private services. Expect y = -13. The CPU toggle controls the MLX device preference. The worker API accepts the same inputs.

To import a trusted dense network, use the JSON layout in HomePad/Core/Models/Linear.hpmlx. The file contains ordered input and output names and 1–8 layers. Each layer stores flat float32 weights in input-major order and one bias per output. Hidden layers use ReLU and the final layer is linear. Maximum 1 MiB, 64 named inputs and outputs, 256 units per layer. This adapter covers dense inference only. Language model generation uses the separate llama.cpp variant.

### Optional LinuxRunner diagnostic

On Apple silicon install Meson and Ninja, then run these from the project root with an unused checkout path.

```sh
git clone https://github.com/mxhm11cr/LinuxRunner.git .build/LinuxRunner
git -C .build/LinuxRunner checkout --detach f97a5264a55344002222c26d5fa8732aac3c6f6c
bash scripts/build-linux.sh .build/LinuxRunner
```

Reopen Xcode and build for a physical iPad. Start HTTPS and choose **Run fixed Linux guest once**. A passing result requires the embedded ARM64 ELF to check its guest PID and Linux uname and return status 42. The dashboard displays the result. Relaunch for a new boot. This build cannot accept guest binaries, run a shell or host guest services. Move LocalEngines/HomePadLinux.xcframework outside LocalEngines and re-resolve packages for a simulator build.

### Verify the tailnet from a separate connection

Install [Tailscale on iPad](https://tailscale.com/docs/install/ios) and [Tailscale on Android](https://tailscale.com/docs/install/android). Sign into the same tailnet and allow each VPN. Leave the iPad on Wi-Fi and turn Android Wi-Fi and tethering off. Verify Android has working cellular data and can reach the iPad in Tailscale. Keep HomePad foregrounded. In HTTPS mode select **VPN address only** and verify the candidate matches Tailscale on the iPad. Use a trusted PKCS#12 identity whose IP SAN covers this candidate, and approve only the Android Tailscale IPv4 address. Start the dashboard and the scalar linear demo. Use the displayed HTTPS URL in Android’s browser. Verify trust before signing in, run the demo and revoke it locally. Check that the old grant no longer works.

On a remote client with Python 3, the read-only equivalent is `python3 scripts/check-tailnet.py IP --port 8800 --ca /path/to/public-ca.pem --demo`. Substitute the iPad Tailscale IP. The script prompts for the admin password and optional grant privately. It checks default denial, dashboard HTML, reported tunnel address, wrong grant rejection and demo output. It cannot determine whether the client is using cellular data. Record that separately. No public port forwarding is needed. Run the private service tests above on the approved endpoint. Keep static website hosting on the isolated LAN.

### Confirming critical actions on iPad

Hold the circle continuously for five seconds. The ring and seconds show progress. Release early or move away to cancel. Green starts the dashboard, red stops it and orange restarts it. Restart is under Services → Dashboard → Server actions and revokes current grants.

The ellipsis beside the label opens a confirmation dialog without a hold. VoiceOver announces this button by action name. With Full Keyboard Access, focus it and press Space, then choose the action or Cancel. Camera shutdown, load cancellation and automatic safety stops remain immediate.

Reuse `CircularHoldButton` in HomePad/App with a title, SF Symbol name, semantic style and async action. Supply `isEnabled` for prerequisites and `isExecuting` for work shared with other controls. The default hold is five seconds. The interactive previews cover all three styles, disabled and busy states.
