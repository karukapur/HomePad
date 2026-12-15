# Compatibility and evidence

The app targets iPadOS 16. Host checks used Apple M2 macOS and Swift 6.4.2. Generic iOS means an unsigned arm64 build. See the physical follow-up below for signed testing. No simulator or two-iPad run. See BENCHMARKS for separate llama.cpp GPU evidence.

|Capability|Host evidence|Device evidence and remaining checks|
|---|---|---|
|Dashboard, Files, sites, Scripts|XCTest, Node and Chrome loopback|Recheck existing workflows after adding TLS|
|HTTPS and Tailscale companion|TLS curl 401/200, trust mismatch and address policy|Physical IP SAN trust and tunnel binding passed from Android cellular. Path changes and reconnect pending|
|Restricted SSH and scoped SFTP|ssh, ssh-keygen, sftp and modern scp|Keychain persistence, interruption, memory and repeated sessions|
|SQLite|Encrypted images, HTTPS access policy and restores|Physical Data Protection passed. Verify relaunch|
|Core ML|CPU-only demo prediction and cancellation|Local imports and hardware profiling|
|Camera|JPEG encode/decode, Vision on synthetic image, locked API|Physical consent, VGA and remote stop passed. Verify denial, interruption and heat|
|Manual worker|Host coordinator and two workers with rotation, disconnect and scheduling|Mac to physical iPad passed. Verify two iPads|
|Linux|Fixed ARM64 guest checked uname and PID 1, returned status 42|Physical iPad ran the optional diagnostic and refused a second boot. No general-purpose guest|
|MLX Swift|Optional iOS 17+ build, bounded dense JSON shape checks|Signed iPad13,4 demo output -13 on CPU and GPU requests. No MLX LM or GPU trace for MLX.|
|Optional llama.cpp|arm64 macOS CPU and Metal requests, digest mismatch, cancellation, HTTPS JSON and SSE. Built arm64 simulator library only|iPad13,4 generated eight tokens per preference with synthetic weights. Pretrained SmolLM2 tested. Metal System Trace confirmed GPU compute. See BENCHMARKS|

## Physical follow-up

Signed development build installed in place on a connected iPad Pro 11-inch 3rd generation (iPad13,4). The opt-in debug check used temporary storage, a random in-memory key, a fresh SQLite actor per operation, the bundled CPU-only model and synthetic frames. Restore passed, x=7 returned 15.0250576 and JPEG decoding and Vision zero-face check passed. A temporary test-only listener using the app’s RestrictedSSH, SFTPStorage and FileStore with ephemeral keys and an isolated directory accepted the exact Mac IP over Wi-Fi. OpenSSH verified the supplied host key. Exec help, SFTP mkdir/put/rename/get/rm/rmdir and scp download passed with 524288-byte random data and matching bytes. OpenSSH warned about non-post-quantum key exchange. This bypassed the UI for test setup only. No production Keychain, live camera, user identity import, VPN, cluster or sustained memory claims. The temporary transfer harness was removed.

Live follow-up on iPad13,4 with temporary debug setup over Wi-Fi. Rear VGA portrait at 3 fps produced four distinct 480×640 JPEG frames decoded on the Mac, with per-frame Vision results. Remote stop and denial after revocation passed. No face detection accuracy, sustained fps, front camera or permission-denied claim. A separate macOS HomePadCore coordinator using its own HTTPS identity paired to the physical HomePad worker by certificate pin and ephemeral worker grant. A browser-equivalent HTTPS POST through the coordinator to the worker returned 200. After coordinator revocation the old code returned 423. No distributed model execution.

### Native management, 2026-12-14

Unsigned arm64 deployment target 16 built. Signed development variant with local MLX, llama.cpp and LinuxRunner (target 17) launched on an 11-inch iPad Pro. Temporary app-only review code selected detail pages, started a random-password loopback listener and sampled local requests. Observed dark and light landscape layouts, monitor graphs, restricted features without HTTPS, log filters, active and stopped states and dedicated display. Selection was programmatic. No claim of touch coverage, physical rotation, camera permission denial, VPN reachability, energy profile or accelerator execution. No simulator runtime available.

### Cellular tailnet verification, December 14

Both devices were signed into Tailscale. Android reported the approved shared IPv4 address, Wi-Fi off and mobile data enabled. A temporary test build of the updated split-view app on the iPad selected the utun address and bound the regular HomePad TLS gateway to it with the phone as its only peer. ADB carried bytes between the Mac test harness and Android toybox nc. TCP connections originated on Android, with the Mac verifying the iPad IP SAN and trusting just the short-lived fixture certificate for the test. TLS was never disabled. The harness checked dashboard HTML, address, HTTPS and tunnel fields, 401 without admin login, 200 for the authenticated dashboard and overview, 403 with a wrong prediction grant and the expected Core ML output near 15 for x=7. This tests connectivity and API behavior. Browser rendering on the phone, Android system certificate trust and automatic reconnection remain separate checks. No camera access during this test.

A second run used persistent HTTPS connections for encrypted SQLite create, write, list, backup, delete and restore with content comparison. After a successful stop, replay returned 423. Read-only file listing, a scalar worker prediction and a restricted script command passed. The standard SSH client checked the fixture host key and ran uptime. SFTP uploaded, renamed, downloaded and removed a 65,536-byte random file. Downloaded bytes matched exactly. All service roots and grants were temporary. This single worker check exercises a remote request, without partitioning a model across devices.

After correcting the gateway close sequence, the same Android relay passed four consecutive cycles using five new TLS connections per cycle. Each included a 401 status check, full dashboard HTML and overview, 403 prediction denial and a valid prediction. The client checked advertised body lengths. The isolated listener reported shutdown and the normal signed build was reinstalled and launched.

### Native circular confirmation checks

The base target uses SwiftUI long press and TimelineView on iOS 16. Optional success feedback uses sensoryFeedback on iOS 17+ with supporting hardware. Test the interactive previews in HomePad/App/CircularHoldButton.swift before exercising a real service.

- Release after four seconds, then hold again. The second hold must start at five. Moving more than 22 points, navigating away and backgrounding must cancel.
- Hold past five seconds without lifting. Expect one callback and no repeat. Try the disabled and executing previews. Neither should accept touch or alternate activation.
- Activate the ellipsis with VoiceOver or Full Keyboard Access. Cancel once, then confirm once. Verify the action name and the absence of a hold requirement.
- Check large text in a narrow split view. On a disposable listener verify start, stop and restart, including revocation. Use disposable data for file deletion and backup replacement.

### Direct OnePlus Chrome trust after relaunch · December 14

The normal signed app reopened the saved Keychain identity after the setup build was replaced. After manual start on the iPad, a TLS 1.3 probe routed through Android cellular validated the exact IP and CA and received 401 without credentials. Direct Android Chrome initially reported ERR_CERT_AUTHORITY_INVALID with an empty user CA list. Completing the approved public CA selection in Downloads populated User trusted certificates. Reopening the private services page in Chrome then presented the username and password challenge without a certificate warning or bypass. No passwords, camera grants or frames were collected. Authenticated camera viewing in Android remains a separate check.

### Private services in Android Chrome · December 15

On a OnePlus over cellular with Wi-Fi off, the temporary restricted HTTPS test session returned 200 for the camera requests. Chrome reported a decoded 640-pixel-wide image. The previous layout placed it 913 CSS pixels from the top in a 347 × 659 viewport and the cards touched. No camera image or grant was copied. A live layout preview in that tab placed the camera card first and measured 16-pixel gaps with no horizontal overflow. The viewer was in Ready state during that measurement. The permanent signed build replaced the temporary session after user approval.

Local Chrome used a generated blank 640 × 480 JPEG at 320, 347, 390, 768 and 1024 CSS pixels wide. The preview fit a 659-pixel-tall viewport, cards retained their gaps and no horizontal overflow was detected. A new physical camera session on the permanent build remains untested.

### December 15 base review

Physical Debug review of 0279de9 on iPad13,4, iPadOS 27.2.1. Two HTTP loopback trials, storage and Security views, process metrics, sealed fixture writes, scalar prediction and listener restart. See [measurements](BENCHMARKS.md) and [captures](DEMO.md). The normal combined signed app was reinstalled. The second immediate launch was denied, then succeeded on retry. No user-side IPA install, touch test or new camera session.

### Isolated QA · December 15

Unsigned 8747670 iPadOS 16 arm64 base and HomePad Test pair built on Xcode 27.2. Release source omits the interpreter. The 19-case macOS run includes the WebKit dashboard navigation test and Chrome browser fixture with three 16,777,225-byte matches. No actual Safari or new signed device evidence. Earlier device and interpreter results are historical only.
