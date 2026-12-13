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
