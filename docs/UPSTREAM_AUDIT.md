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
