# Reuse decisions

Engineering-day estimates for integration vs equivalent new work, not measurements. Audit evidence is in UPSTREAM_AUDIT.md. Candidate review used GitHub metadata, manifests and project guides on 2026-12-13. The dependencies in DEPENDENCIES.md supply code.

|Feature|Candidates and licenses|Integration / new|Decision|
|---|---|---|---|
|Browser|Homedroid dashboard GPLv3|2 / 8|Extract responsive shell and styles, adapt stats and Node checks. Full mock requires unsupported Android APIs.|
|HTTP|Homedroid Http.kt GPLv3, swhitty/FlyingFox MIT, apple/swift-nio and swift-nio-transport-services Apache-2.0, swisspol/GCDWebServer BSD per README|1 / 20+|FlyingFox Swift tools 6.2, iOS 13+, includes tested async sockets with no external Apple-platform packages. NIO tools 6.1 adds channel plumbing and dependencies. Transport Services supplies Apple transports. GCDWebServer Objective-C and zlib includes WebDAV but archived since 2022, GitHub license detection inconclusive. Avoid maintaining a fork.|
|Auth and config|AuthSecurity GPLv3, Apple Security, CryptoKit, Foundation, evgenyneu/keychain-swift wrapper|1 / 3|Native Keychain query and device-only secret avoid a wrapper dependency for one record. HTTP challenge via FlyingFox. UserDefaults suffices for port. No SQL schema yet.|
|Lifecycle|SupervisorCore GPLv3, swift-server/swift-service-lifecycle Apache-2.0|2 / 1|Use supervisor’s desired spec comparison with Swift tasks. Extra signal and shutdown infrastructure unnecessary for a single foreground listener.|
|Device health and UI|Metrics and Android activities GPLv3, UIKit, SwiftUI, Network|3 / 1|Android APIs unavailable. Thin Apple adapters expose actual samples and system Wi-Fi path. No polling daemon.|

## Future candidates

GitHub showed November or December 2026 pushes for the projects below. Estimates are for feasibility spikes vs full new engines (months or longer). Recheck transitive terms and actual device tests before adopting any.

* Remote (2–10 days). tailscale/tailscale BSD-3-Clause Go core is distinct from the iPad app. Test that companion first. Binding currently excludes VPN addresses. apple/swift-nio-ssh Apache-2.0 Swift 6.1 iOS 13+ provides protocol machinery, still needs server policy, keys and SFTP subsystem. holzschu/network_ios BSD-3-Clause provides iOS client commands via XCFramework, not a server.
* Compatibility (10–30 days). ish-app/ish Xcode emulator requires filesystem and CPU integration, unclear aggregate SPDX. utmapp/UTM Apache-2.0 frontend iOS 15+ includes separately licensed QEMU components. Only interpretation fits this scope. Memory and energy make both poor defaults.
* Inference (3–10 days). ggml-org/llama.cpp MIT C/C++ with Apple builds vs ml-explore/mlx-swift MIT Swift 6.3 iOS 17+ Metal. Gate on model terms, device memory and sustained thermal tests. No model downloads in MVP.

## Personal NAS, December 2026

|Feature|Integration / new days|Decision|
|---|---|---|
|Files UI|1–2 / 4|Adapt GPLv3 Homedroid dashboard.html (files section, drawFiles, nextUpload), retain sorting, markup, icons and progress events. Drop Android jobs and overwrite.|
|Storage|2–4 / 6|K/FileBrowser.kt relies on JVM FileRoot/Path. Reuse the root and entry model. Use Darwin descriptor-relative operations and Foundation instead of adding apple/swift-system (Apache 2) or porting JVM filesystem code. Apple's directory picker provides temporary security scope. External access limited to read-only local files.|
|Streaming and authorization|2 / 10+|Pinned MIT FlyingFox body sequences with FileHandle adapter for already-open files, no path reopen. Extend existing Basic with short-lived iPad permission and single-use download links. Avoid ambient write cookies.|
|WebDAV|5+ / 20+|Defer. swisspol/GCDWebServer (BSD per README) archived, its DAV listener would need independent access controls and filesystem adaptation. Isvvc/WebDAV-Swift is client-side. No protocol reimplementation.|

## Static websites

* Homedroid DeployCore.kt, DeployOps.kt, Deploys.kt and dashboard.html renderDeploys / depUploadPane (GPLv3) use id, runtime, port, build jobs, archives, Alpine and Caddy. Adapt deployment cards and id/port convention, reuse HomePad Files for folder upload and select only static assets. Estimated 2 days versus 5 for a separate deployment pipeline.
* Use the pinned MIT FlyingFox FileHTTPHandler for conditional file responses and streaming behind a route adapter. DirectoryHTTPHandler lacks our index fallback policy. Vapor FileMiddleware (MIT) adds a second HTTP stack. Estimated 1 day integration versus 4+ for new file response handling. Use independent private IPv4 ports for browser origin isolation.
* Foundation JSON and private snapshot directories, existing FileStore descriptor validation and file share authorization avoid another database or archive dependency. Estimated 1–2 days versus 4 for a separate storage layer.

## Foreground scripts

* Homedroid Terminal.kt and terminal.go depend on Android PTY and SSH infrastructure. Reuse the dashboard terminal icon and colors. Bringing up a shell would add unsupported process assumptions and file access.
* ios_system and a-Shell (BSD-3-Clause at top level, estimated 5–10 days) provide mature iOS terminal integrations. Their binaries and utilities would require independent audits, process-wide state management and cancellation work. a-Shell-commands has no clear aggregate license. For five status and text operations, direct Swift equivalents using existing device readings cost under one day and avoid a shell parser. Output intentionally differs from Unix.
* PocketPy (MIT, estimated 3–5 days) offers native execution but requires C integration and interruption and memory management inside the app. The official MicroPython WebAssembly release (MIT, 2–4 days vs months for a new interpreter) ships roughly 530 KiB of runtime files. Pin upstream without patches. A new worker costs startup time but discards globals and can be terminated independently. WebKit supplies JavaScript and WebAssembly support. A separate JavaScript editor or arbitrary Wasm loader would expand the interface without a current automation requirement. Exercise execution, output, timeout and cancellation on updates.

## Milestone 5 · Connectivity

Reviewed pinned Homedroid Firewall.kt, Tailscale.kt, SshAdmin.kt, desktop README and docs/desktop-protocol.md (GPL-3.0). Estimates are engineering days for adaptation versus new implementation.

* Dashboard client restriction (0.5 / 1). Keep the upstream distinction between dashboard and website scopes. Reuse HomePad's canonical IPv4 parser and FlyingFox socket peer checks. One exact address avoids porting Android persistence, CIDR and Caddy rules. Test invalid input, denial and normal authenticated HTTP. IPs can change owners and provide no encryption.
* [Tailscale companion](https://tailscale.com/docs/install/ios) (2–4 / months). External vendor app, no imported code. The Android integration controls a daemon over a Unix socket. A separate iPad app must handle VPN sign-in and configuration. A VPN does not automatically bind HomePad's Wi-Fi-only socket to a tunnel. No paired clients were available. Defer remote reachability until the transport, tailnet policy, iPad listener and revocation can be validated end to end. No open ports or automatic fallback.
* Secure dashboard (5–10 / months). Consider Apple Network.framework TLS with user-provisioned identity, client trust, rotation and expiring login sessions. System SDK, no redistribution. FlyingFox currently handles plaintext here. Do not offer an HTTPS URL or trust a forwarded address before testing certificate failures and session revocation.
* SSH (10–15 / months) and SFTP (another 7–14 / months). [SwiftNIO SSH](https://github.com/apple/swift-nio-ssh) is Apache-2.0 with upstream tests and a Swift transport stack. Compatible with GPLv3 but adds NIO, key management and channel lifecycle. Android sshd and Alpine processes cannot be launched here. Require host key storage, authenticated restricted subsystems and no shell. SFTP also needs a maintained protocol adapter and tests for every filesystem operation against the scoped store. Keep authenticated Files instead of claiming SFTP.
* Desktop (5–10 / 20+). The [companion](https://github.com/sudiptacmd/homedroid/tree/main/desktop) expects pairing, camera frames and macro actions. Its Rust desktop binary cannot run in HomePad. The dashboard lacks those endpoints and no desktop control was enabled. Require independent pairing, revocation and explicit user consent before implementing that protocol.

Additional remote candidates reviewed were [network_ios](https://github.com/holzschu/network_ios) (BSD-3-Clause, client tools), [Citadel](https://github.com/orlandos-nl/Citadel) (MIT, higher-level SSH and SFTP APIs) and [Tailscale core](https://github.com/tailscale/tailscale) (BSD-3-Clause). Neither client utilities nor SSH channel plumbing supply a complete restricted iPad filesystem server. Embedding the VPN stack adds a Go build and platform lifecycle obligations with no verified incoming path here. Recheck candidate maintenance, host-key tests and iOS device support before adoption.

## Milestone 6 · Catalogue

Homedroid Apps.kt, apps.json and dashboard modApps grid (GPL-3.0) provide metadata and a responsive layout. Extract id/name only, omit install strings and remote icons. The fixed service list uses existing browser filtering and authenticated overview state. Estimate one day versus 3–5 for a fresh catalogue. [Swift Collections](https://github.com/apple/swift-collections) (Apache-2.0) is maintained with tests but adds a build dependency and no browser controls. A native-only search UI would duplicate the Mac dashboard. Filtering under 50 local rows needs no index. Verify supported routes, inaccessible packages, case-insensitive search and disconnection in Node and Chrome.

## Milestone 7 · Independent feasibility decisions

Estimates compare integration and new work in days. All upstream Android references use the pinned GPLv3 checkout. Candidate licenses below are repository-level indicators for evaluation only. No new frameworks are imported. Prefer maintained, tested adapters to running third-party servers in the app.

|Area and upstream evidence|Alternatives and effort|Decision and validation|
|---|---|---|
|AI · LlamaRuntime.kt launches Android binaries with Android GPU backends|[llama.cpp](https://github.com/ggml-org/llama.cpp) or [MLX Swift](https://github.com/ml-explore/mlx-swift), MIT, 8–15 / months|Defer. Both have active native development but add large builds, device-specific memory and model licensing costs. Require offline model provenance, peak memory and thermal tests under concurrent load.|
|Playback · Jellyfin and Audiobookshelf recipes depend on Linux services|Existing [FlyingFox](https://github.com/swhitty/FlyingFox) MIT and HTML media controls, 1–2 / 10+|Implement direct playback without transcoding. FileHTTPHandler opens paths again and its range helper is internal. Keep the NAS descriptor and adapt the single-range response for suffix requests, overflow rejection and independent positional reads. Test actual browser playback, seeking, invalid ranges and share revocation.|
|Database · Immich depends on PostgreSQL containers|System SQLite (public domain) or [GRDB](https://github.com/groue/GRDB.swift) MIT, 2–4 / months|SQLite is viable for local data. GRDB offers tested migrations but adds dependency maintenance. Defer arbitrary SQL and network database access until a defined schema, per-user grants, query limits and restore tests exist.|
|Automation · n8n and Home Assistant require external runtimes|Existing Scripts and Swift Tasks vs [Async Algorithms](https://github.com/apple/swift-async-algorithms) Apache-2.0, 0.5 / 4|Expose the existing single foreground timer in the catalogue. No extra package for one timer. Verify real repeat, stop and expiry.|
|Linux · Alpine.kt uses proot and executable mappings|[iSH](https://github.com/ish-app/ish) mixed license tree and [UTM](https://github.com/utmapp/UTM) Apache-2.0 front end with separately licensed QEMU, 30+ / years|Defer. Separate apps are not plug-in runtimes. Interpreter-only execution adds significant CPU cost and guest image, syscall isolation and licensing tests. No executable mappings.|
|Multi-device · Cluster.kt uses mutual TLS and a proxy|[Swift Distributed Actors](https://github.com/apple/swift-distributed-actors) Apache-2.0 or Apple Network.framework, 10–20 / 30+|Defer. Neither gives the existing peer trust protocol directly. Avoid forwarding credentials. Need two-device certificate pairing, revocation and partition recovery tests.|
|Webcam · CameraService.kt uses Android Camera2|AVFoundation system SDK or [HaishinKit](https://github.com/HaishinKit/HaishinKit.swift) BSD-3-Clause, 5–12 / 20+|Defer. The streaming library targets different transports from desktop MJPEG. Require encrypted delivery, explicit device consent, visible capture control, interruption handling and frame-rate tests. No camera permission requested.|
|Interoperability · desktop-protocol.md and Cluster.kt|Adapt GPLv3 desktop fixtures or use separate dashboards, 5–10 / 20+|Keep independent dashboards. Matching HTTP ports and CSS do not confer API compatibility. Require authenticated version negotiation, cross-platform pairing tests and explicit grants before any translation.|
