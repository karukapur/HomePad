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

* Homedroid DeployCore.kt, DeployOps.kt, Deploys.kt and dashboard.html renderDeploys / depUploadPane (GPLv3) use id, runtime, port, build jobs, archives, Alpine and Caddy. Adapt deployment cards and id/port convention, reuse PadDock Files for folder upload and select only static assets. Estimated 2 days versus 5 for a separate deployment pipeline.
* Use the pinned MIT FlyingFox FileHTTPHandler for conditional file responses and streaming behind a route adapter. DirectoryHTTPHandler lacks our index fallback policy. Vapor FileMiddleware (MIT) adds a second HTTP stack. Estimated 1 day integration versus 4+ for new file response handling. Use independent private IPv4 ports for browser origin isolation.
* Foundation JSON and private snapshot directories, existing FileStore descriptor validation and file share authorization avoid another database or archive dependency. Estimated 1–2 days versus 4 for a separate storage layer.

## Foreground scripts

* Homedroid Terminal.kt and terminal.go depend on Android PTY and SSH infrastructure. Reuse the dashboard terminal icon and colors. Bringing up a shell would add unsupported process assumptions and file access.
* ios_system and a-Shell (BSD-3-Clause at top level, estimated 5–10 days) provide mature iOS terminal integrations. Their binaries and utilities would require independent audits, process-wide state management and cancellation work. a-Shell-commands has no clear aggregate license. For five status and text operations, direct Swift equivalents using existing device readings cost under one day and avoid a shell parser. Output intentionally differs from Unix.
* PocketPy (MIT, estimated 3–5 days) offers native execution but requires C integration and interruption and memory management inside the app. The official MicroPython WebAssembly release (MIT, 2–4 days vs months for a new interpreter) ships roughly 530 KiB of runtime files. Pin upstream without patches. A new worker costs startup time but discards globals and can be terminated independently. WebKit supplies JavaScript and WebAssembly support. A separate JavaScript editor or arbitrary Wasm loader would expand the interface without a current automation requirement. Exercise execution, output, timeout and cancellation on updates.

## Milestone 5 · Connectivity

Reviewed pinned Homedroid Firewall.kt, Tailscale.kt, SshAdmin.kt, desktop README and docs/desktop-protocol.md (GPL-3.0). Estimates are engineering days for adaptation versus new implementation.

* Dashboard client restriction (0.5 / 1). Keep the upstream distinction between dashboard and website scopes. Reuse PadDock's canonical IPv4 parser and FlyingFox socket peer checks. One exact address avoids porting Android persistence, CIDR and Caddy rules. Test invalid input, denial and normal authenticated HTTP. IPs can change owners and provide no encryption.
* [Tailscale companion](https://tailscale.com/docs/install/ios) (2–4 / months). External vendor app, no imported code. The Android integration controls a daemon over a Unix socket. A separate iPad app must handle VPN sign-in and configuration. A VPN does not automatically bind PadDock's Wi-Fi-only socket to a tunnel. No paired clients were available. Defer remote reachability until the transport, tailnet policy, iPad listener and revocation can be validated end to end. No open ports or automatic fallback.
* Secure dashboard (5–10 / months). Consider Apple Network.framework TLS with user-provisioned identity, client trust, rotation and expiring login sessions. System SDK, no redistribution. FlyingFox currently handles plaintext here. Do not offer an HTTPS URL or trust a forwarded address before testing certificate failures and session revocation.
* SSH (10–15 / months) and SFTP (another 7–14 / months). [SwiftNIO SSH](https://github.com/apple/swift-nio-ssh) is Apache-2.0 with upstream tests and a Swift transport stack. Compatible with GPLv3 but adds NIO, key management and channel lifecycle. Android sshd and Alpine processes cannot be launched here. Require host key storage, authenticated restricted subsystems and no shell. SFTP also needs a maintained protocol adapter and tests for every filesystem operation against the scoped store. Keep authenticated Files instead of claiming SFTP.
* Desktop (5–10 / 20+). The [companion](https://github.com/sudiptacmd/homedroid/tree/main/desktop) expects pairing, camera frames and macro actions. Its Rust desktop binary cannot run in PadDock. The dashboard lacks those endpoints and no desktop control was enabled. Require independent pairing, revocation and explicit user consent before implementing that protocol.

Additional remote candidates reviewed were [network_ios](https://github.com/holzschu/network_ios) (BSD-3-Clause, client tools), [Citadel](https://github.com/orlandos-nl/Citadel) (MIT, higher-level SSH and SFTP APIs) and [Tailscale core](https://github.com/tailscale/tailscale) (BSD-3-Clause). Neither client utilities nor SSH channel plumbing supply a complete restricted iPad filesystem server. Embedding the VPN stack adds a Go build and platform lifecycle obligations with no verified incoming path here. Recheck candidate maintenance, host-key tests and iOS device support before adoption.

## Milestone 6 · Catalogue

Homedroid Apps.kt, apps.json and dashboard modApps grid (GPL-3.0) provide metadata and a responsive layout. Extract id/name only, omit install strings and remote icons. The fixed service list uses existing browser filtering and authenticated overview state. Estimate one day versus 3–5 for a fresh catalogue. [Swift Collections](https://github.com/apple/swift-collections) (Apache-2.0) is maintained with tests but adds a build dependency and no browser controls. A native-only search UI would duplicate the Mac dashboard. Filtering under 50 local rows needs no index. Verify supported routes, inaccessible packages, case-insensitive search and disconnection in Node and Chrome.

## Milestone 7 · Independent feasibility decisions

Estimates compare integration and new work in days. All upstream Android references use the pinned GPLv3 checkout. Candidate licenses below are repository-level indicators for evaluation only. No new frameworks are imported. Prefer maintained, tested adapters to running third-party servers in the app.

|Area and upstream evidence|Alternatives and effort|Decision and validation|
|---|---|---|
|AI · LlamaRuntime.kt launches Android binaries with Android GPU backends|[llama.cpp](https://github.com/ggml-org/llama.cpp) or [MLX Swift](https://github.com/ml-explore/mlx-swift/tree/5062160f61fc7e5d9e0612ad507f3b412085200b), MIT, 8–15 / months|Defer. Both have active native development but add large builds, device-specific memory and model licensing costs. Require offline model provenance, peak memory and thermal tests under concurrent load.|
|Playback · Jellyfin and Audiobookshelf recipes depend on Linux services|Existing [FlyingFox](https://github.com/swhitty/FlyingFox) MIT and HTML media controls, 1–2 / 10+|Implement direct playback without transcoding. FileHTTPHandler opens paths again and its range helper is internal. Keep the NAS descriptor and adapt the single-range response for suffix requests, overflow rejection and independent positional reads. Test actual browser playback, seeking, invalid ranges and share revocation.|
|Database · Immich depends on PostgreSQL containers|System SQLite (public domain) or [GRDB](https://github.com/groue/GRDB.swift) MIT, 2–4 / months|SQLite is viable for local data. GRDB offers tested migrations but adds dependency maintenance. Defer arbitrary SQL and network database access until a defined schema, per-user grants, query limits and restore tests exist.|
|Automation · n8n and Home Assistant require external runtimes|Existing Scripts and Swift Tasks vs [Async Algorithms](https://github.com/apple/swift-async-algorithms) Apache-2.0, 0.5 / 4|Expose the existing single foreground timer in the catalogue. No extra package for one timer. Verify real repeat, stop and expiry.|
|Linux · Alpine.kt uses proot and executable mappings|[iSH](https://github.com/ish-app/ish) mixed license tree and [UTM](https://github.com/utmapp/UTM) Apache-2.0 front end with separately licensed QEMU, 30+ / years|Defer. Separate apps are not plug-in runtimes. Interpreter-only execution adds significant CPU cost and guest image, syscall isolation and licensing tests. No executable mappings.|
|Multi-device · Cluster.kt uses mutual TLS and a proxy|[Swift Distributed Actors](https://github.com/apple/swift-distributed-actors) Apache-2.0 or Apple Network.framework, 10–20 / 30+|Defer. Neither gives the existing peer trust protocol directly. Avoid forwarding credentials. Need two-device certificate pairing, revocation and partition recovery tests.|
|Webcam · CameraService.kt uses Android Camera2|AVFoundation system SDK or [HaishinKit](https://github.com/HaishinKit/HaishinKit.swift) BSD-3-Clause, 5–12 / 20+|Defer. The streaming library targets different transports from desktop MJPEG. Require encrypted delivery, explicit device consent, visible capture control, interruption handling and frame-rate tests. No camera permission requested.|
|Interoperability · desktop-protocol.md and Cluster.kt|Adapt GPLv3 desktop fixtures or use separate dashboards, 5–10 / 20+|Keep independent dashboards. Matching HTTP ports and CSS do not confer API compatibility. Require authenticated version negotiation, cross-platform pairing tests and explicit grants before any translation.|

## Advanced work · 2026-12-13

Read with UPSTREAM_AUDIT and the earlier matrices. Days represent integration / greenfield estimates. Below are screening results, not license clearance. The inventory records candidate HEAD, repository license hint and last push. NOASSERTION and None require manual review. No candidate code imported. Prefer existing tested SDKs and a small Swift adapter, retaining iOS 16.

|Area and source|Decision, effort and gates|
|---|---|
|AuthSecurity.kt, SupervisorCore.kt, swift-service-lifecycle/Sources|Adapt failure budgets, foreground state and pressure handling in Swift 1–2 / 4. Signal-oriented package adds no UIKit lifecycle support. Test cooldown, teardown and retry caps.|
|Tailscale.kt and tailscale/cmd, swift-nio-ssl/Sources|External iOS app and Network.framework TLS with Security PKCS#12, 4–8 / months. No Go daemon, VPN entitlement or second HTTP parser. Verify exact peer and certificate externally. CGNAT alone proves nothing.|
|SshAdmin.kt, LinuxRunner OpenSSH, openssh-portable/sshd.c, GitLab libssh/libssh-mirror c22f6401d870a2b2dda5bcc0f5a9b61ff89b404b src/server.c (LGPL family), Citadel/Sources and swift-nio-ssh/Sources|Spike Citadel server subsystem over NIO before adding C transport or a guest. 15–30 / months. Check fork and crypto transitive terms, iOS builds and upstream channel tests. Require key revocation and FileStore confinement.|
|SQLite, GRDB/Core, SQLCipher/src, libsql, PostgreSQL/src, Redis and Valkey/src|System SQLite plus CryptoKit 3–6 / months for bounded records. No raw SQL or native daemon, no second SQLite build. SQLCipher merits a build for larger stores. Guest daemons require process lifecycle and separate licenses. Test bound values, restore and corrupt data.|
|LlamaRuntime.kt, MLX Swift LM/Libraries, examples, LocalLLMClient/Sources, swift-transformers/Sources, llama.cpp/ggml, coremltools|System Core ML and NaturalLanguage 3–6 / months for small local predictions. MLX LM and llama.cpp 10–20 each for generation. Reuse upstream tokenizer tests and kernels. Require model rights and memory measurements before heavy Metal builds. Accelerate alone lacks a model loader.|
|Alpine.kt, LinuxRunner, iSH/emu, UTM, a-Shell and ios_system|Headless LinuxRunner experiment 30–60 / years. See audit. iSH shares process assumptions, UTM adds full guest memory and QEMU, command libraries lack Linux ABI. Repeat upstream ARM64 tests after changes.|
|Cluster.kt, mycellm, rmcluster, llama.cpp/tools/rpc|Bonjour NWBrowser or manual registration plus mutual TLS 15–30 / months. MultipeerConnectivity adds session semantics and cannot reuse browser HTTPS directly. No unauthenticated tensor RPC. Require pairing and partition tests.|
|CameraService.kt, WebRTC SDK, HaishinKit|AVFoundation, Core Image JPEG and Vision 4–8 / months. Still frame polling avoids a media server and transcoding. WebRTC needs signaling, a publisher alone cannot serve browsers. Consider VideoToolbox for higher rates after thermal and interruption tests.|

Candidate inventory follows. Existing pinned dependencies and SDKs are listed separately in DEPENDENCIES.
    holzschu/a-shell 2a9da22831451884cb30c397b8348ed432e76c63 BSD-3-Clause 2026-12-13T12:59:18Z
    holzschu/ios_system 311c82db5f8b3b5b40595e76af71206fdc979cc9 BSD-3-Clause 2026-12-13T10:50:31Z
    utmapp/UTM 3d4b8d8cb1ce93a8b1a9610695c12487685f0c15 Apache-2.0 2026-11-18T09:02:56Z
    tailscale/tailscale d901013859d26af2d9c08e1e8622b35216499700 BSD-3-Clause 2026-12-13T12:28:02Z
    ish-app/ish 35bf43d137364ebbbc155be7d1d7aa980b49333d NOASSERTION 2026-12-07T08:09:25Z
    apple/swift-nio-ssh 787f7de9f6b952338cb4af7378fe12ad111c1804 Apache-2.0 2026-12-09T10:14:48Z
    apple/swift-nio-ssl 768034b4c74b83e6ec29e2f3532a8e662ca2bdea Apache-2.0 2026-12-11T17:34:02Z
    apple/swift-nio e2f141b57716e2d6204cbd2348754b39ae156a85 Apache-2.0 2026-12-11T15:43:22Z
    openssh/openssh-portable d1fbebca70af4d1dd990a7a72b11c5434e79d2ff NOASSERTION 2026-12-13T11:49:42Z
    orlandos-nl/Citadel ae8562f895de06ccb86fdb1cbb65fd99c8976e12 MIT 2026-06-12T15:11:41Z
    ml-explore/mlx-swift-examples ef1084dd5692611a8758b24b07efdad5404ac3ce MIT 2026-11-09T17:17:59Z
    ml-explore/mlx-swift-lm 191bdfa76336a5103bc5e8d8687f03ba57cc4532 MIT 2026-12-11T23:00:27Z
    ml-explore/mlx-swift 5062160f61fc7e5d9e0612ad507f3b412085200b MIT 2026-12-12T00:31:56Z
    tattn/LocalLLMClient b68f71244baf308469a190cce4f54edf2fde4887 MIT 2026-08-26T11:34:25Z
    ggml-org/llama.cpp 1e9833634c24256df310081363d95835989b54fe MIT 2026-12-13T16:04:07Z
    huggingface/swift-transformers bd29696aa427a913812c7ef5cb03874633b04bfa Apache-2.0 2026-11-06T11:11:20Z
    apple/coremltools a207b1a3452eafe02f2d870f486287834af2c82d BSD-3-Clause 2026-09-30T16:18:33Z
    groue/GRDB.swift ba709ef3c4976c5bde0eea7e997d6a7e31ac1c8d MIT 2026-12-11T11:53:19Z
    sqlcipher/sqlcipher 367f8d64f4252a7c1dd478a56ebe4b31c66b1867 BSD-3-Clause 2026-12-01T15:01:09Z
    postgres/postgres 53f0278cba36102a3a1d05d7fbfb310884780dca NOASSERTION 2026-12-12T23:29:36Z
    tursodatabase/libsql bb96e508ea6b84c95ae645a7a7ef0fd677631ad4 MIT 2026-12-07T10:59:20Z
    valkey-io/valkey b72ba78bf2a949655531e973d587b07e94a77969 BSD-3-Clause 2026-12-13T11:07:24Z
    mycellm/mycellm 2465f52c86e91b9237ce9fb3a27b8691e82ceab6 Apache-2.0 2026-08-25T06:43:22Z
    redis/redis 7c82d02d03316a10acdbf56de160219f87dc5682 NOASSERTION 2026-12-13T13:11:42Z
    rmcluster/ios-app c8e4bd8e49eecd642f04ec8defd3457cfffb89c1 None 2026-06-04T04:41:06Z
    webrtc-sdk/webrtc dd2c26b5a752e1d42f43c28fab507de68ffbd4c1 BSD-3-Clause 2026-12-13T09:55:21Z
    mcxiaoke/SwiftBonjour unresolved
    swift-server/swift-service-lifecycle 41bfb86163f6f159a1865ec14b34c66016713fdb Apache-2.0 2026-11-25T04:43:30Z
    shogo4405/HaishinKit.swift f09220b7b37491adffe8c9d570be711eaf90df70 BSD-3-Clause 2026-12-13T09:11:36Z

Citadel follow-up at ae8562f. Package.swift declares iOS 17 and the Wellz26 NIOSSH fork, BigInt, Crypto extras and CCitadelBcrypt. Sources/Citadel/SFTP/Server/SFTPServer.swift has real filesystem delegates. Sources/Citadel/Server.swift host installs child handlers internally and close closes the listener channel. Need explicit accepted-channel tracking for immediate revocation. Avoid raising the app target. Evaluate extracting only the SFTP subsystem over audited NIOSSH, or isolating an optional iOS 17 product. MIT top-level license alone is insufficient for import.

Core ML demo uses Apple's host Create ML and a bundled original linear model. Under one day vs multiple days obtaining and verifying external model rights. No external tokenizer or conversion dependency for numeric input. Predictor tests cover accuracy and cancellation. This does not establish generation performance.

Cluster increment. Use URLSession ephemeral HTTPS with standard Security trust evaluation, verified IP and explicit leaf pin plus an expiring worker-only Basic grant. See Apple Performing manual server trust authentication. 3–5 days vs 15–30 for discovery plus durable mTLS enrollment. Keep the grant in memory. Avoid redirects, proxy routes and credential forwarding. Two server instances on loopback can exercise certificate mismatch, user revocation and actual prediction before physical QA. Reuse Core ML and dashboard handlers, no inference RPC engine.

SSH decision after bounded host build. apple/swift-nio-ssh 787f7de9 declares iOS 13 and built NIOSSHServer on macOS. Use unchanged NIOSSH, NIOCore and NIOPosix, CryptoKit Ed25519 and the existing command subset. No example password auth, subprocess, port forwarding or interactive shell. Integration estimate 3–6 days restricted exec, 10–20 more scoped SFTP vs months for transport. Dependency cost is six transitive packages and one event loop. Verify with standard ssh, wrong key, logout and revocation. Review exact LICENSE.txt and NOTICE.txt for all pins. Apache-2.0 is compatible with GPLv3 per https://www.gnu.org/licenses/quick-guide-gplv3.html . Apple platforms use CryptoKit through Crypto. No non-Darwin BoringSSL or Linux io_uring code in target. No NIOHTTP1, WebSocket or llhttp linked by these three products.

SFTP follow-up. Reviewed orlandos-nl/Citadel ae8562f895de06ccb86fdb1cbb65fd99c8976e12 LICENSE (MIT, Orlandos 2022, GPLv3-compatible). Sources/Citadel/SFTP contains system and NIO-only codecs. Selective extraction 3–7 days vs 10+ for fork integration or months building transport and codecs. Reuse parser, serializer, types, channel wrappers and helpers. Replace the example server’s asynchronous filesystem dispatch with a bounded adapter to FileStore. No Swift Log, bcrypt, BigInt or forked NIOSSH needed. Guard frame size, outstanding handles and write quotas. Test with standard sftp against an independent private root.

## Optional GGUF build

Rechecked HomeDroid Ai.kt and AiCore.kt model catalogue, checksum and local llama HTTP routing. The Android binary launcher and LinuxRunner guest add process and network complexity. Use the CPU and Metal libraries directly. At ggml-org/llama.cpp 4a32c88fe947583bd873da67a441138944e690a8, LICENSE and licenses/LICENSE-jsonhpp are MIT. src/CMakeLists.txt builds llama against ggml and threads. Limit CMake targets to llama with Apple Accelerate, embedded upstream Metal and CPU, no optional downloaded backends, no RPC, no server, no tools. Compare official build-xcframework.sh (16.4 minimum, extra mtmd and platforms) with a static XCFramework build via CMake and xcodebuild at iOS 16.0. Estimate 4–8 days vs months. No model weights imported into the app. MLX and LocalLLMClient require a separate iOS 17 configuration. Validate both Apple platforms, model limits and cancellation. Treat untrusted GGUF as unsafe native parser input.

### 4a8192d follow-up

Revisited pinned HomeDroid AiCore, CameraService, Cluster, AuthSecurity, Tailscale, SupervisorCore and release.yml first. Reuse the existing PadDock port of dashboard and desired-state reconciliation. Android foreground services, CLI and Gradle packaging cannot operate on iPad. Rechecked LinuxRunner main.c, Fastfile and previous kernel audit. The CLI still exits the host and fastlane adds Ruby and signing dependencies.

|Work|Candidate, license and integration vs new effort in days|Decision|
|---|---|---|
|Inference evidence|Existing MIT llama.cpp and Apple Instruments, 1–2 vs weeks for custom profiling. Apache-2.0 HuggingFaceTB SmolLM2-135M-Instruct 12fd25f77366fa6b3b4b768ec3050bf629380bac and bartowski conversion 09816acd5d99df7be770d85ea30822623dab342c vs earlier random fixture|Use a pinned 105454432-byte Q4_K_M locally for testing only. No redistribution. Public Mach task footprint and thermal state, require trace evidence for GPU claims.|
|Recovery, trust and cluster|Existing Foundation URLSession, Network and XCTest 2–5 vs Apple Swift Distributed Actors Apache-2.0 multi-node runtime 10–20 vs custom transport months|Exercise real TLS listeners and scoped grants. Prefer bounded request scheduling over adding cluster transport and persistent consensus state.|
|Packaging|GitHub actions/checkout and upload-artifact MIT, Xcode, ditto 1–2 vs fastlane MIT 3–5 or custom signer weeks|Use upstream maintained actions pinned by Git hash, manual local build and standard Payload structure. No signing service, publishing or repository secret needed.|
|Linux|LinuxRunner interpreter and iSH GPL family review in UPSTREAM_AUDIT, 20–60 vs years. WebAssembly alternative needs a separate guest and sandbox audit|Exercise a bounded fixed binary first. Never import host exit, network or signal handlers.|
|MLX|Prior GitHub review of MLX Swift and MLX LM MIT, 5–15 vs months|Separate opt-in 17+ build only. Check toolchain, Metal resources and transitive dependencies before linking.|

After inspecting the pinned LinuxRunner kernel/exit.c, kernel/init.c, kernel/task.c and app/AppDelegate.m, the halt_hook path is sufficient for a fixed, terminating test guest in a dedicated pthread. Only the Meson iSH, fakefs and asbestos static targets are needed. No external filesystem, shell, binary importer or network adapter. License checks covered LICENSE.md, LICENSE.IOS, THIRD_PARTY_NOTICES.md and source distribution requirements. Use an opt-in local source build, no binary distribution. Integration estimate 2–4 days for diagnostic only vs months rebuilding a kernel. Keep general runtime review separate.

### Per-worker removal

Revisited HomeDroid 122e8da Cluster.kt remove and ClusterCore.kt membership. Its GPL-3 peer fan-out targets Android/JVM peer HTTP and would require trusting management requests from other nodes. LinuxRunner has no applicable coordinator. Reviewed Apple swift-distributed-actors Cluster+Member.swift and swift-service-discovery on GitHub. These maintained Apache-2.0 libraries have upstream tests, but distributed membership or provider subscriptions would require new peer lifecycles and ports, an iOS audit and 5–15 days of integration. A custom membership protocol would take weeks. Reuse PadDock's existing authenticated worker list and ephemeral grants with a small local removal method and the real HTTPS fixture, under one day. The list has at most four entries. No discovery traffic or extra dependencies. Rotate access on membership change and avoid rescheduling work already dispatched.

### Native administration and monitoring, 2026-12-14

Inspected /tmp/homepad-audit at 122e8da, app/src/main/java/dev/homedroid/{MainActivity,DashboardActivity,Metrics,DiagnosticsCore}.kt first. Keep the GPLv3 dashboard unchanged. Reuse its distinction between all-core process time and traffic deltas, but Android activities, TrafficStats and procfs cannot link here. A WebView wrapper (~2 days) loses native grants, identity import, camera consent and accessibility. /tmp/hplinux f97a526 app/LinuxRunner/RuntimeBridge.m measures a different guest environment and the GPL-family interpreter is optional. No host monitoring dependency there.

* Navigation, service list, display and logs. Adapt PadDock/App/PadDock.swift sections, Platform.swift, DashboardService, Scripts and the 80 fixed events (~2 days versus 6+ for new forms/state). Installed SwiftUI NavigationSplitView and List give two levels with compact collapse. OutlineGroup adds unnecessary nesting. LazyVGrid adapts card width unlike fixed Grid. Use system SF Symbols, Dynamic Type, text plus semantic colors, grouped backgrounds, 8/12/16 pt spacing and accessible summaries. No third-party renderer or persisted diagnostics.
* History. Reviewed github.com/ChartsOrg/Charts (DGCharts, Apache-2.0, iOS, established examples and tests). UIKit wrapping and accessibility adaptation ~2 days and another renderer to update. Installed Apple Charts and a trimmed SwiftUI circle on iOS 16 ~1 day versus 4+ for custom axes and interaction. No dependency or GPL conflict from vendored code. Apple framework lifecycle follows the OS.
* Sampling. github.com/apple/swift-metrics (Apache-2.0, maintained Swift package with tests) needs an exporter/storage implementation and provides no iOS readings (~2 days). Existing FlyingFox route and SecureGateway pump counters plus Darwin getrusage, task_info, URL volume keys, NWPathMonitor and UIDevice (~1–2 days) avoid a new queue per request, packet inspection and privileged device statistics. Bound history in process and sample outside request processing. Use existing FileStore and encrypted Database actor for local actions rather than duplicating validation, SQL or crypto. No imports of external sources.

### End-of-response handling over the VPN

Reviewed pinned HomeDroid Http.kt blocking socket ownership first, LinuxRunner termination hooks and FlyingFox HTTPServer.handleConnection. FlyingFox finishes its local socket after sending the response. PadDock owns the external TLS write side. Use Network.framework NWConnection.finalMessage and existing connection limits, about half a day including regression tests. Replacing the gateway with Apple SwiftNIO Transport Services (Apache-2.0, maintained event-loop and channel tests) would require revalidating identity handling, peer filtering, backpressure and HTTP integration over several days. No new dependency or proprietary protocol. A custom TLS engine would take months and is excluded.

### Circular confirmation · December 14

Pinned HomeDroid 122e8da DockScreen.kt uses Android MotionEvent long press for settings. Porting it would still require a complete SwiftUI gesture and accessibility implementation. The audited LinuxRunner app and existing PadDock UI have no matching control. Inspected the installed SwiftUI SDK and [Apple long press support](https://developer.apple.com/documentation/swiftui/longpressgesture/maximumdistance). The [mdb1 SwiftUI gist](https://gist.github.com/mdb1/483b907d84aec08cde7edd53f013be82) has similar states but no verified reuse license or maintained iPad test suite. Adaptation including accessibility and testing would take roughly a day. Choose the system recognizer, TimelineView and native confirmation dialog on iOS 16, about half a day plus device QA. A custom recognizer would add a day of cancellation and scrolling tests. No imported code, new dependency, timer-based authorization or change to server permissions.

### Remembering a server identity on one iPad

Inspected pinned HomeDroid SecretStore.kt (AndroidKeyStore), the audited LinuxRunner app, PadDock Credentials, Security.framework and [Apple's identity import guide](https://developer.apple.com/documentation/security/importing-an-identity). [KeychainAccess](https://github.com/kishikawakatsumi/KeychainAccess) (MIT, existing password tests) would add a package and still require native SecIdentity operations, roughly a day including signing and migration checks. Use a narrow Security.framework identity query instead, about half a day including device verification. Keep session-only import as the default and test a device-only save, reload and signed launch. No new crypto or dependencies.

### Phone layout and theme switch · December 15

Reviewed pinned HomeDroid 122e8da app/src/main/assets/dashboard.html and the existing GPLv3 adaptation. Reused its stack, card, theme tokens and sun, moon and service symbols, with scoped CSS and the existing preference record. Estimated half a day including Chrome tests. A separate mobile component library would duplicate existing themes, icons and navigation and require at least two days of integration and regression tests. No dependencies or external assets added.

### Developer preview tooling · December 15

Reviewed Homedroid 122e8da .github/workflows/release.yml (GPLv3, Android signing and automatic publication, 2–3 days to replace), then LinuxRunner f97a526 fastlane/Fastfile (GPLv3 project, signing sync and store lane, 1–2 days plus Ruby and credentials). Both pinned in THIRD_PARTY. Checked installed Xcode, SwiftPM lockfiles, DeviceChecks, Darwin ProcessReading, local URLSession tests, devicectl and existing package-ipa.sh. Compared [unsigned workflow](https://github.com/iss10a/ios) (license unverified, evaluation only, half day), [fastlane](https://github.com/fastlane/fastlane) (MIT, active with tests but extra runner maintenance) and [Gitleaks](https://github.com/gitleaks/gitleaks) (MIT, maintained, local redaction and history support). Preserve the tested Git export and Apple tooling, add lockfile-derived CycloneDX inventory and clean staging checks (~1 day vs 3+ greenfield). No signing service or third-party workflow import. Use installed Gitleaks 8.30.1 (~1 hour vs ongoing custom detection). Reuse DeviceChecks and the app window capture pattern in a disposable copy (half day vs several days for UI automation). SwiftUI and URLSession ship in iPadOS 16, no extra app dependencies, no profiler server, real loopback with a disposable password. Instruments remains necessary for energy and GPU placement. Manual selection cannot validate touches.

### Alpha hardening · 2026-12-15

Checked pinned Homedroid 122e8da AuthSecurity.kt (bounded global and peer failures, synchronized expiring sessions) then LinuxRunner f97a526 app runtime (guest lifecycle only). JVM JSON sessions and guest services cannot run directly on stock iOS. Adapt the existing Swift budget, Keychain and short grants. FlyingFox d7eeb67 HTTPDecoder.scanHead and FlyingSocks Storage.scan retain incomplete headers without a byte ceiling. Reject oversized input before forwarding. Apple Network, CFNetwork and Security in the installed iOS SDK support bounded receives, HTTP head inspection and IP policy verification. Reuse SecureGateway for sites as well. Estimate 1–2 days including tests vs 5+ days greenfield with worse parser, TLS and maintenance risk. No dependency or licensing delta. Independently reviewed [SwiftNIO HTTP1](https://github.com/apple/swift-nio/blob/main/Sources/NIOHTTP1/HTTPDecoder.swift) (active, tested Apache 2 with Swift exception, already pinned NIO 2.106). Fast bounded decoder, but replacing FlyingFox routing and streaming or hosting a second event loop adds integration and regression cost (~3–5 days). Keep the system adapter and test fragmented input, trust and rejection. No new protocol engine.

### Publication subset · 2026-12-15

Rechecked pinned Homedroid 122e8da dashboard.html, dashboard-prefs tests and battery checks, then LinuxRunner f97a526, local runtime, Security and ProcessReading. No portable signing or iPad soak runner upstream. Keep the same command dispatcher and schedule. The npm build lacks gitHead, and no local emcc is installed. A separate audited [PyScript port](https://github.com/micropython/micropython/tree/v1.27.0/ports/webassembly) rebuild would cost multiple days against half a day to exclude its runtime. Do not rebuild the interpreter. Leave that work independent of a source release.

Direct reuse of the 74 symbols has unconfirmed artwork origin. [Lucide](https://lucide.dev/license) is active, ISC and MIT, suitable for offline use with both notices. Package retrieval unavailable for verification. New small stroke paths for existing 24-unit symbol slots cost about half a day versus half a day to map and audit a pinned library. Keep zero dependencies, browser tests and unchanged navigation. Exclude old screenshot copies.

Reuse package-ipa.sh and Xcode settings, no signing implementation. Separate iOS app sandbox and namespaced Keychain records, around half a day vs multiple days and unnecessary risk for custom signing. [Classic](https://faq.altstore.io/altstore-classic/your-altstore) remains external. Use stock Python HTTPS, concurrent futures, hashlib and JSON lines for a read-only harness with no runtime dependencies on iPad. Adapt existing check-tailnet.py trust and deadline policy. General load tools such as [k6](https://github.com/grafana/k6) are active and tested but add a separate AGPL tool, correlation and storage setup for two requests per sample. About one day either way, less maintenance for the existing Python approach. Check interruption and recovery locally before physical use.
