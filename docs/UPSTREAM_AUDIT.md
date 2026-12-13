# Homedroid audit at 122e8da16694f19eadca675f9478f63242351218

Full Git checkout inspected December 13, 2026. Paths below use K = app/src/main/java/dev/homedroid and A = app/src/main/assets. Estimates are initial engineering days, excluding physical QA. GPLv3 for imported project sources, preserve notices, changes and corresponding source per THIRD_PARTY.md. Upstream THIRD_PARTY.md separately inventories binaries, module artwork and user-installed applications with distinct terms. Their inclusion is not authorized by the dashboard license.

|Component and evidence|Decision and cost|Boundary|
|---|---|---|
|README.md, AGENTS.md|ADAPT 0.5|Keep port 8800, no frontend build, pure test seams and independent restarts. Replace APK, adb, JVM and Gradle workflows.|
|A/dashboard.html style, SVG sprite and formatters|REUSE 0.5|Inline browser resources work offline. Preserve skin IDs and local preferences.|
|Same file renderOverview, navigation and widgets|ADAPT 1–2|Android metrics, module jobs, cluster and session assumptions require a reduced view and polling adapter.|
|K/Dashboard.kt, Http.kt|ADAPT contracts 1, REPLACE listener 1|Kotlin request dispatch joins status, modules, deploys and services. JVM streams and Android context are unsuitable. Use native SwiftPM HTTP and closed route list.|
|K/AuthSecurity.kt, Dashboard.kt login|REPLACE 1|Peer throttling, synchronized session map, cookie and bearer flow. Use random Keychain secret and Basic per request for read only development. Revisit throttling and session expiry before writes.|
|K/ServerService.kt, Supervisor.kt, SupervisorCore.kt|ADAPT algorithm 1|Foreground service owns child daemons. Spec equality and ordered stop/start diff preserve unaffected jobs. Match immutable listener settings and reconcile only changed tasks, no process groups.|
|K/Config.kt, A/apps.json, K/Apps.kt|REPLACE preferences 0.5, DEFER catalogue 5+|SharedPreferences stores per-app flags and storage. JSON id/name/port useful, install shell, apk, images and update drivers need capability filtering.|
|K/FileBrowser.kt and dashboard files view|DEFER 4–8|FileRoot, transfer jobs and streaming JVM file access need sandbox URLs, scoped grants, symlink checks and bounded streams before exposing UI.|
|K/NetworkCore.kt, NetworkDiscovery.kt, DashboardAddressCore.kt|REPLACE 1|Use Wi-Fi path monitor and private interface address. No subnet scanning or automatic tunnels.|
|K/Metrics.kt, DiagnosticsCore.kt|REPLACE 1|CPU and traffic deltas, thermal and diagnostic snapshots rely on Android or Linux. Use public battery, capacity and thermal state and fixed log messages.|
|K/Updater.kt, AppUpdates.kt, AppUpdatesCore.kt, CaddyConfigCore.kt|DEFER 5+|APK installation, driver-based updates and proxy deployment depend on Android installers and native daemons. Rebuild signed app in Xcode. Review route schema for static sites later.|
|desktop/README.md, desktop/src, docs/desktop-protocol.md|DEFER 5+|Rust client initiates HTTP to camera and MacroPads endpoints. Port parity alone does not implement pairing or media.|
|tests/dashboard-prefs.test.cjs, dashboard-mock/, mobile-dashboard.test.cjs, app/src/test|ADAPT 1|Reuse Node VM theme checks. Mock and JUnit suites depend on Android paths, full page inventory and JVM types. Exercise real listener via XCTest.|

## Advanced baseline, 2026-12-13

At 3a6591a with pre-existing project.pbxproj edits, 7 host XCTest cases and 2 Node checks passed and generic unsigned iOS built. No simulator devices listed. The current SwiftPM actor and MainActor services can dispatch new routes after peer, Host and Basic checks. Files already uses an extra grant, Scripts rechecks after body reads, and the catalogue consumes observed overview data. Remaining weaknesses include cleartext HTTP, unthrottled Basic, no explicit secure session and no pressure response. Keep the existing dashboard and tests. Rechecked pinned AuthSecurity, SupervisorCore, Metrics, Apps, Dashboard, FileBrowser, Alpine, SshAdmin, Tailscale, CameraService, Cluster and LlamaRuntime. Android process and service APIs prevent linking these implementations.

### LinuxRunner f97a5264a55344002222c26d5fa8732aac3c6f6c

Shallow checkout of mxhm11cr/LinuxRunner outside HomePad. SOURCE_ORIGIN.txt traces ios-linuxkit and iSH. LICENSE.md, LICENSE.IOS and THIRD_PARTY_NOTICES.md cover GPLv3, additional terms and component notices. SOURCE_DISTRIBUTION.txt explicitly warns that automatic archives omit dependencies. No import.

Meson setup with -Djit=false -Djit_emit=false and compile on arm64 Darwin linked ish, libish, libish_emu and libfakefs in 110 steps. iPhoneOS clang syntax check of main.c, kernel/task.c and kernel/arch/arm64/calls.c required -DGUEST_ARM64=1 -D_XOPEN_SOURCE=700 -D_DARWIN_C_SOURCE and passed with those flags. This excludes linking and execution on iOS. meson.build selects Asbestos guest-arm64 decoding, host gadgets, MMU/TLB, vDSO, Darwin platform, threads, SQLite and fakefs. docs/SYSCALL_MATRIX.md reports 287 explicit entries in 453 slots, not 287 verified calls. kernel/task.c uses pthreads and signals. fs/sock.c and poll/epoll translate guest traffic. Require a separate bind policy before running any networked guest.

app/LinuxRunner/RuntimeBridge.m startRuntime calls UIApplication's AppDelegate. beginBoot guards a one-shot initialization, sets a device code cache cap of 32 MB and records boot state. AppDelegate.m mounts fakefs data and creates the first process. The headless CLI main.c installs process-wide signal handlers and mounts proc/devpts. xX_main_Xx.h can default to the host root and exits the host on guest init exit. Never embed that main. Start with the three archives, private fakefs only, no native offload, no host binds, a returnable init exit hook and teardown tests. Exclude graphics, pairing/JIT and background location. Guest distro and package sources need distinct review. Upstream OpenSSH mode uses a Linux account password on 2222, incompatible with our key-only policy. File Browser, Syncthing and Jellyfin recipes and service relaunch depend on a configured guest. First demonstrate clean stop, failed boot recovery and scoped sockets before importing recipes.

Host execution succeeded. Run `sh scripts/linux-probe.sh /tmp/hpbuild/ish` with that external build. A tiny locally assembled static AArch64 ELF issued Linux write and exit, printed HomePad and returned zero in a temporary root. No image, guest package or runtime code shipped.

### iOS link experiment

With the same external revision, run `sh scripts/linux-ios-probe.sh /path/to/LinuxRunner`. The arm64 iOS 16 cross-build with both JIT flags off produced all three static archives. Linking with -all_load failed with four duplicate gadgets in bits.S and math.S. Normal archive selection with explicit references to mount_root, fakefs, become_first_process, do_execve and task_run_current linked an unsigned dummy main. This tests symbol availability only. No guest ran in HomePad. Next isolate boot and teardown in a host harness, remove exit and global signal side effects, constrain filesystem and sockets, and verify the license and provenance of each shipped source and guest file before app integration. Never enable native offload or background machinery.

### Ecosystem follow-up

At the revisions in REUSE_DECISIONS, mlx-swift and mlx-swift-lm Package.swift declare iOS 17, as does LocalLLMClient. The examples manifest and swift-transformers support iOS 16 but do not grant a lower minimum to the MLX engine. llama.cpp build-xcframework.sh declares 16.4. Its examples/llama.swiftui app is reference material. Investigate optional build products or separately tested lower targets before shipping either engine in the 16.0 build. tools/rpc/README.md warns about security. rmcluster/ios-app README requires a Mac coordinator, and mycellm describes a federated credit network. Neither meets the local execution and trust model. HaishinKit.swift describes capture, publishing and playback. No complete encrypted browser server was established from it.

Follow-up at 4a32c88fe947583bd873da67a441138944e690a8. Built the upstream llama CMake target directly for arm64 iOS 16, iOS simulator 16 and macOS 14. Linked and ran CPU and Metal-requested generation on the Mac and physical iPad. The upstream packaging script’s deployment setting was avoidable. No simulator execution or iOS 16 hardware test.
