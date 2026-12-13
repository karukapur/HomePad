# HomePad

Use an iPad as a foreground server for a private health dashboard, optional file sharing, static websites and foreground scripts. The iPad hosts the web UI and API itself. After installation the Mac can disconnect. Based on [Homedroid](https://github.com/sudiptacmd/homedroid), GPL-3.0. See [notices](THIRD_PARTY.md).

**Development only. HTTP exposes your password to network observers.** Use isolated trusted Wi-Fi. Never forward the port or expose it to the internet. WebDAV, shell access, application installation and background service are unavailable.

## Build

Use a Mac with full Xcode, Swift 6.2 or later and iOS platform support. Tested with Xcode 27.2 and Swift 6.4.2. Minimum iPadOS 16 for SwiftUI NavigationStack. SwiftPM fetches the pinned dependency on first build. No bootstrap needed.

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
2. In Xcode settings add your Apple Account. Select the HomePad target → Signing & Capabilities → Automatically manage signing. Select your Personal Team and set a unique bundle identifier. A [free Personal Team](https://developer.apple.com/support/compare-memberships/) supports testing on your own device. Expect to rebuild and reinstall when the short-lived provisioning profile expires.
3. Select the HomePad scheme and your iPad as destination. Press Command-R. Allow Local Network if prompted. If the developer is untrusted, review Settings → General → VPN & Device Management on the iPad.
4. On private Wi-Fi, choose Start server. Enable Server mode to prevent automatic lock. Reveal the password, then hide it after login. Keep the app open.

The default password is randomly generated. For isolated development only, stop the server and enable **Use admin as password** to use `admin` for both fields. Anyone who can reach HomePad can guess this login. The setting persists on the device. Disable it while stopped to restore the Keychain password.

## Verify from another computer

Open the exact URL displayed in HomePad in a private browser window. Log in as **admin**. Check uptime changes, select a theme, open Server logs and confirm the dashboard-open event. To check the API without putting the password in shell history, run in zsh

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

Use isolated local Wi-Fi only. HomePad does not offer remote HTTPS, Tailscale connectivity, SSH, SFTP or Homedroid Desktop pairing. Never forward these HTTP ports. See the [connectivity review](docs/REUSE_DECISIONS.md).

## App catalogue

Open **App catalogue** in the dashboard. The default filter shows supported services with live iPad status and links to their controls. Search by name or feature. Choose **All entries** to include capability assessments and the 21 upstream Homedroid packages. Unavailable entries have no install or launch action. File and script permissions remain on the iPad.

## Play music and video

Share a folder on the iPad, then connect in **Files**. Select the play icon next to a nonempty MP4, WebM, MP3, M4A, WAV or OGG file. Selecting the filename still downloads it. Playback works for read-only shares too. Use the browser controls to seek. The browser must support the file’s codecs. HomePad streams the original bytes without transcoding.

Only one player per client IP can request more data at a time, with up to eight client IPs per share. Closing the player releases its ticket when the iPad receives the close request. Stop sharing on the iPad to revoke all streams. A browser may still play bytes already buffered. Keep playback URLs private. Use only test media on isolated Wi-Fi.

The optional Chrome test includes a generated WAV. For video coverage also set HOMEPAD_TEST_MP4 to a local browser-compatible test video longer than two seconds.

The signed iPad development build was checked with a temporary loopback test harness. It exercised dashboard and catalogue delivery, a byte-range response from a synthetic media file, share revocation, two scheduled MicroPython results one minute apart and an infinite-loop timeout. The harness was removed for the normal build. This check did not exercise remote connectivity or media decoding over physical Wi-Fi.

Chrome on macOS verified catalogue search, launch links, disabled package entries, WAV and H.264 MP4 playback and seeking against the loopback server. The normal signed app was installed and launched on the physical iPad after removing the diagnostic harness.
