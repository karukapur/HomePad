# HomePad on an iPad

**Short description** — Your old iPad. Your new home server. Open HomePad to share a test folder or check a local workload from a browser while the iPad stays awake.

**Technical description** — A SwiftUI control panel manages a foreground Swift service on stock iPadOS. FlyingFox serves an offline dashboard, Network.framework handles HTTPS and SwiftNIO SSH supports restricted commands and scoped SFTP. A local scalar model demonstrates Core ML. See [tested boundaries](COMPATIBILITY_MATRIX.md).

## Dark mode gallery

[Overview](media/overview.png) · [System Monitor](media/monitor.png) · [Storage and Files](media/storage.png) · [Services](media/services.png) · [Web dashboard](media/catalogue.png)

The [README gallery](../README.md#demo) uses new captures from the public source at `8a081dc`. The earlier screenshot archive remains excluded.

- **iPad** — A separately signed review build on an 11-inch M1 iPad Pro selected the native screens in dark mode. The app sampled real process CPU and memory over five minutes while a local client requested status in bursts. The address shown is the standard loopback address on the device. Remote access requires [HTTPS](GUIDE.md#set-up-https).
- **Browser** — Chrome on macOS opened the bundled dashboard against the public build’s loopback test server. The catalogue shows the available browser tools. This capture does not demonstrate a remote connection.

The iPad images show the main pane of each original capture. Cropping removes the distorted sidebar and incomplete rows at the bottom. The browser capture is unchanged. No camera footage, personal files, sign-in data or historic dashboard artwork is included.

### Record a one-minute live walkthrough

Use an empty demo identity, an isolated network and an approved HTTPS client with trusted IP SAN. Turn off notifications. Prepare a random disposable file. Keep certificate setup, passwords, host details, pairing and grant entry off camera. Use iPad screen recording without microphone. Review every frame before sharing. No live camera demonstration.

1. Launch the normal signed app. Show stopped status, hold the circle for five seconds and wait for Running. Show the monitor and data volume chart.
2. Cut to the authenticated dashboard. Show the changing uptime and the theme switch. Do not record the address bar or real device name.
3. With a temporary SFTP grant and verified host fingerprint, run the [OpenSSH steps](GUIDE.md#test-each-service). Show help, upload, rename, download and local byte comparison. Remove the file and revoke. For a safe host-only rehearsal run `swift test --filter SSHTests.testStandardClient`. Its temporary server checks the authorized key, rejects another key and compares 131,079 transferred bytes. The independent [physical round trip](COMPATIBILITY_MATRIX.md#physical-follow-up) used 512 KiB. No new iPad terminal capture is included.
4. Load the bundled Core ML demo, enter its grant off camera and submit x=7. Show the actual response near 15. Unload and stop. Check the client disconnects. Keep the host rehearsal and device footage clearly labelled.

### FAQ

**Can I close the app?** No. Server mode keeps the screen awake while HomePad is active. It does not grant background execution.

**Does it replace a NAS?** Use disposable data. Storage and recovery depend on the app container and device keys.

**Does it need the Mac?** Xcode needs macOS for building and signing. The installed server runs on the iPad until stopped or suspended. Free signing needs refresh within seven days.

|Area|HomePad preview|[Pinned Homedroid](UPSTREAM_AUDIT.md)|
|---|---|---|
|Runtime|SwiftUI foreground app|Android foreground service with process supervision|
|Dashboard|Adapted shell, themes and capability-filtered catalogue|Original web dashboard and Android module catalogue|
|Compute|Native services and optional fixed guest diagnostic|Android-specific native modules and Linux tooling|

Suggested repository description is “A native-first, open-source personal server for iPadOS.” Suggested topics are ipad, ipados, swiftui, self-hosted, swift-nio, sftp, coreml. The [wordmark](media/wordmark.svg) identifies this source preview. See [branding](BRANDING.md) before using it for a launch.
