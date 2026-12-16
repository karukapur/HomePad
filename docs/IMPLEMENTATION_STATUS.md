# Advanced services checkpoint

Baseline and Linux spike in UPSTREAM_AUDIT. Reuse choices and revisions in REUSE_DECISIONS. Preserve user project.pbxproj changes. No simulator. Physical tests are listed in COMPATIBILITY_MATRIX.

* Foreground dashboard, partial. Existing scripts, sites, NAS, themes, Auto-Lock and device monitoring remain. Added memory warning cancellation and optional bounded HTTPS restoration. Exercise path changes, restoration and failure on hardware.
* HTTPS and Tailscale companion, experimental. NWListener, FlyingFox and exact peer filtering. macOS curl verified authenticated and unauthorized HTTPS. Unsigned iOS builds. Physical cellular Android to iPad VPN binding and exact IP certificate validation passed. See COMPATIBILITY_MATRIX. Next test roaming, VPN interruption and independent browser trust.
* SSH restricted exec implemented with Apple NIOSSH. Host ssh and ssh-keygen verified Ed25519 fingerprint, approved and wrong keys, denial and shutdown. A temporary physical SSH listener passed standard-client tests, including the scoped SFTP round trip. Verify production Keychain and UI. No shell.
* Optional LinuxRunner diagnostic integrated with server controls. Host self-test and physical iPad signed run passed Linux uname and PID 1, returned to PadDock and rejected second boot. See UPSTREAM_AUDIT. Next isolate reusable kernel state, safe cancellation and storage before general guest processes. No package handling, guest services or Linux databases.
* Cluster experimental. Certificate-pinned manual pool of up to four same-model workers, serialized round-robin requests, membership grant rotation and last outcome. Physical Mac coordinator to iPad worker passed. Host coordinator and two workers passed alternating requests, rotation, disconnect, next-node success and revocation. Next verify several physical workers and design authenticated discovery, durable identities and scoped management. No mTLS, distributed tensor execution, automatic failover or arbitrary service orchestration.
* Database implemented for small SQLite records. Host tests exercised parameter binding, encrypted restart, backup restore, corruption and grant enforcement. File protection checked on iPad, verify production Keychain persistence across restarts. Arbitrary schemas, larger databases and wire protocols remain open.
* Camera experimental. AVFoundation front or back, VGA or 720p, orientation at start, 1/3/5 JPEG output fps, optional Vision face count, HTTPS polling. Host synthetic and physical rear VGA checks passed. Verify permission denial, front camera, orientation changes, interruptions, frame latency, heat, energy and local stop on hardware. Output throttling does not change sensor rate. No recording, motion events, notifications or object classifier yet.
* Core ML implemented for trusted local .mlmodel files up to 16 MiB, Double features only. Host demo regression returned 15 within 0.1 for x=7, invalid input and cancellation tested. CPU preference or all compute units, no accelerator evidence. Physical prediction passed. Next add image and array schemas, model provenance enforcement, persistent catalogue and import/delete. MLX LM, chat templates and embeddings remain open. Scalar scheduling is available. Need transitive terms, iOS version isolation, memory measurements and an approved licensed model.
* Optional llama.cpp implemented with CPU and Metal backends. Trusted digest-checked GGUF import, cancellation, context selection, sampling, grant expiry, model list, JSON and streaming text completions and measured token metrics. Read the [generation instructions](BUILD.md#optional-local-text-generation) for a reproducible build. Host and device fixture runs passed. See BENCHMARKS for SmolLM2 physical timing and Metal execution evidence. Next test larger prompts and cancellation under sustained load.
* SFTP implemented with selected Citadel message codecs and FileStore. Standard macOS sftp upload, listing, rename, download, delete, directory changes, scp download and read-only checks passed. Traversal and symlink escapes rejected. Physical transfer passed. Verify memory, disconnect and concurrency. No overwrite, large-file upload, resume, links, chmod or shell.

## Verification checkpoint, 2026-12-13

The integrated host run with `HOMEPAD_BROWSER_TEST=1`, the Playwright Core module path and `sh scripts/test-https.sh` with HP_GGUF and the optional engine passed 17 XCTest cases including Chrome, streamed HTTPS text and two HTTPS instances. A clean package copy without LocalEngines passed 15 with the HTTPS script. Both Node tests passed. OSV returned no matching advisory for the checked pins. Signed and unsigned generic iOS builds passed. For the debug-only on-device native checks add DEBUG to the app's Swift active compilation conditions in a debug build and launch with --check-native-services. No camera access or network listeners are started by those checks. The signed normal build omits this launch hook with current project settings.

Next physical checks are authenticated HTTPS in a real browser with a user-provided trusted PKCS#12, camera denial and interruptions, VPN reconnection and two separate worker identities. Preserve all existing service data. Continue the remaining work above plus per-service health telemetry, multi-hour pressure and interruption tests, durable secret rotation, encrypted recovery across devices, broader permissions, reproducible dependency review and distribution QA. The current version is experimental.

Pretrained follow-up. Completed six physical SmolLM2 trials. See BENCHMARKS for exact measurements. Debug-only profile hook uses the pinned digest. Host regression passed 16 XCTest and two Node tests.

Packaging. Local unsigned Release IPA built from committed sources and passed app identity, iOS 16, arm64 and ZIP checks. Manual Actions workflow prepared, never triggered. AltStore signing and device install remain untested. See [packaging](BUILD.md#unsigned-ipad-ipa).

MLX follow-up supersedes the earlier engine screening. Optional isolated iOS 17+ variant built, signed and run on iPad13,4. MLX Swift executed a two-layer ReLU model at x=-7 and returned -13 under each CPU and GPU preference. No MLX GPU placement claim. Local data-only imports, HTTPS prediction and worker grants reuse the scalar service. Base with llama passed 17 XCTest and both Node dashboard tests. MLX LM text inference remains separate work. Next test larger imported dense networks and profile MLX specifically.

Security and device update. Physical camera/Vision, HTTPS trust rejection and explicit certificate trust, worker routing and grant revocation results in COMPATIBILITY_MATRIX and SECURITY_ARCHITECTURE. Same endpoint password changes now replace the listener and revoke grants. Connection deadlines are cancelled on close. Regression includes real short-duration expiry, default untrusted TLS rejection, password rotation, 17 host tests passed. Remaining physical checks include denial, front camera, interruptions, extended stability, Tailscale over separate connections and two iPads.

Opt-in HTTPS soak added. Short host trial passed 28 pressure/restart cycles and 560 predictions. BENCHMARKS includes commands and limitations. Physical Wi-Fi roaming, power, sleep, multi-hour heap stability and thermal throttling still need dedicated tests.

Physical Keychain and SQLite checks passed in the signed DEBUG harness. See SECURITY_ARCHITECTURE. No user's stored secrets were inspected. Verify lock/unlock behavior and restore across process restarts separately.

Combined development variant with MLX, llama.cpp and LinuxRunner signed and launched. Keychain, scalar MLX, SQLite, Linux, Core ML and synthetic Vision tests passed together. The pretrained timing and live camera measurements are from separate runs. The Tailscale app is installed on the iPad. Local protocol tests of scripts/check-tailnet.py are separate from physical tailnet verification. A second connected client on cellular and certificate trust are required. See [tailnet verification](GUIDE.md#verify-the-tailnet-from-a-separate-connection). No public distribution.

2026-12-14 earlier checkpoint, superseded by the cellular test below. The cellular client address was supplied privately. The Mac did not have a connected iPad or Android debugging session at the check. No separate-network result yet. The Python client passed three local tests including a real TLS handshake over a socket pair with a temporary certificate. Mismatched IP failed before any application data, and the matching IP reached the synthetic HTTP responder. Base IPA f0dfd59 passed SHA-256 verification. Base host suite passed 16 cases. Signed combined build relaunched without the temporary lab harness.

### Native management · 2026-12-14

Baseline unsigned generic iOS build, 17 host tests with synthetic GGUF and two Node tests passed. No installed simulator runtime. Control inventory and migration from ControlPanel to a two-column split view (iPadOS 16):

* Overview and Remote Access use Listener, WiFi and DashboardService for start/stop, awake mode, port, client, PKCS#12, VPN candidate/refresh and restore. Remote Access keeps SSHControls and its command, key, SFTP and write grants. Security keeps Keychain reveal/rotate and login shortcut.
* Storage keeps folder picker, read/write or scoped read-only grant, code reveal, NAS revoke and website shutdown. Scripts keeps MicroPython grant, reveal, last run and schedule cancellation.
* HTTPS gates SQLite name/mode/grant, fixed Linux probe, ModelControls (demo, import, digest, compute, context, cancellation and unload), WorkerControls (worker grant, pairing, endpoint removal and rotation) and CameraControls (orientation, front, HD, fps, Vision and revoke). Global camera stop remains available. Existing service owns all grants.
* General contains Services and System Monitor. Administration contains Security, Logs and Diagnostics and Settings. Next verify navigation on hardware and finish instrumentation.

Telemetry core. Reused DeviceProfile's TASK_VM_INFO physical footprint method and added getrusage process deltas divided by monotonic elapsed time and logical processor count. Gateway counts plaintext bytes read in each direction and open relay pairs including handshakes. Dashboard requests count after peer checks before authentication. Local completions count successful scalar and generation jobs. Added session counters to authenticated status metrics only. No headers, payloads or addresses collected. History compacts in batches, capped at 1,920 observations. Generic unsigned build passed and host suite passed 19 tests plus two Node tests. Next integrate native sampling and visual review.

Native monitor compiled unsigned for iOS 16. Single foreground task, configurable 2–30 s sampling, off-main volume read every 60 s. Swift Charts ranges cover 5/15/60 minutes and retained session. Estimated used equals volume total minus ordinary available capacity, excluding estimates of recoverable purgeable space. Thermal change list preserves category names. Next verify adaptive sizing, traffic and pressure on device.

Overview, Services, Logs and dedicated mode compile unsigned. Service rows derive from the manager's grants, listeners, interpreter and guest. Start through Manage for feature-specific consent, dashboard restart revokes grants. Log filters classify the existing fixed messages, never arbitrary request bodies. Camera preview reads fresh frames only on the active camera page. Server mode removes management and charts, samples every 30 seconds and restores Auto-Lock on exit or loss of active phase. Next check on the reconnected iPad and finish local storage tools.

Native storage. Managed sizes are logical file lengths in four app-owned roots, on screen entry or manual refresh with a 10,000-entry cap. Existing FileShare handles folder traversal, no-overwrite upload, read-only and grant checks. Native transfer limit 8 MiB. Deletion and restore require confirmation. Database tools use the current HTTPS grant, name-bound sealed backup and existing Database actor. Schema check tests readability only. Preview is confined to Camera, leaving the global revoke action lightweight. Host suite passed 20 tests including grant replacement, traversal, read-only denial, upload/export/delete, database backup/restore, stale grant rejection and HTTPS byte counters. Both Node tests and unsigned iOS 16 build passed.

Physical layout review. The first landscape capture exposed an overly tall dashboard header and clipped chart timestamps. Grouped actions into a height-adaptive header, moved history higher and labeled sampled time endpoints. Added script grant and website count events, requested camera settings and sampled job indicators. Rebuilt unsigned iOS 16 and signed optional iOS 17 variant. Host rerun passed 20 XCTest cases and two dashboard checks. The host telemetry loop took 2.68 µs per observation on this run. No new UI dependencies.

Review completed on the connected 11-inch iPad Pro. Captured app windows in landscape and a constrained 834 × 1194 point SwiftUI layout on the same device. The rotation request did not change the physical window orientation. The loopback listener stopped. Rebuilt without the disposable capture code, verified absence of the review argument in the signed app, installed and relaunched the normal combined development variant. Screenshots remain local under ignored .build/HomePad-review. No camera capture or public listener. Next test actual rotation, Split View, manual controls, permission denial, sustained device overhead and the outstanding network and runtime checks above.

December 14 follow-up on 9adb48b. Kept the split-view Cluster pane and added per-worker removal. Removing one endpoint rotates the browser grant, the former grant returns 403 and a remaining worker still predicts. Removing the final endpoint returns the route to 423. Host run with Chrome and synthetic GGUF passed all 20 XCTest cases, two Node checks and three local Python tailnet-client tests. Unsigned generic iOS build passed. See BENCHMARKS for the separate 10-minute pre-redesign host recovery run. Next verify membership edits with multiple physical workers.

### Cellular service checks on the revised interface, December 14

The Android cellular path to the physical Wi-Fi iPad passed authenticated dashboard, encrypted database backup and restore, revocation, file listing, restricted command, SSH, SFTP and scalar prediction checks. See COMPATIBILITY_MATRIX for the temporary setup and client trust boundary. No new camera session.

A fresh-connection retry exposed a partial HTTP 200 response. One dashboard transfer delivered 155,648 of 172,304 advertised bytes. macOS curl also reproduced truncation on loopback. The local Unix socket failure event could cancel the TLS leg before its pending writes finished. The gateway now lets the read and write completions drain the final bytes and sends a TLS write-close with a bounded wait for the peer. Client errors still close immediately. The remote checker rejects short Content-Length bodies and empty successes. SecureTests alternates complete dashboard and JSON responses on eight fresh connections.

After the fix the full host suite passed 20 XCTest cases including Chrome and synthetic GGUF, two Node dashboard tests and four Python client tests. Six additional HTTPS suite runs passed, including 48 fresh connections. All four cellular retries passed with the original Android relay, 20 fresh TLS requests total. The temporary listener reported shutdown. Rebuilt and launched the normal signed app from the current UI sources after checking for lab markers, PKCS#12 and GGUF files. Next test VPN interruption and restoration, independent browser trust and several physical workers.

### Native hold confirmation · December 14

CircularHoldButton uses SwiftUI continuous long press, monotonic progress, a five-second default, busy gating and a separate focusable confirmation dialog. Integrated manual dashboard start, stop, restart, Security stop and revoke, model unload, cluster disconnection and worker removal, permanent hosted file deletion and replacement from encrypted backup. Existing service methods retain authorization and lifecycle ownership. There is no separate native database deletion or global clear command. Immediate camera shutdown, automatic restoration and safety stops remain independent.

Unsigned generic iOS build passed. Signed combined variant installed and launched on the connected iPad. The host regression run passed 20 XCTest cases, two dashboard tests and four Python checks. These host suites do not exercise SwiftUI touch input. No available simulator. Pending touch timing, cancellation, keyboard, VoiceOver, haptics and Dynamic Type checks are in COMPATIBILITY_MATRIX.

### Server tile layout · December 14

The shared server tile keeps status, navigation and warnings together, with the start or stop circle at the trailing edge. ViewThatFits stacks the control below the details when space is limited. The caption reserves room for the holding instruction to prevent a layout change during confirmation. Other hold controls retain their original order.

Physical landscape Overview screenshots at 2388 × 1668 with the dashboard stopped measured 453 pixels before and 301 after, matching the 301-pixel tile before the hold control was introduced. Local comparison images remain under ignored .build/tile-review. No server was started for the layout check. Unsigned iOS build, 20 host XCTest cases and two Node tests passed. Narrow widths, larger Dynamic Type and the running state still need hands-on review.

### HTTPS identity reuse · December 14

Imported a unique PKCS#12 through an isolated USB setup build on the physical iPad. The setup removed temporary input files and confirmed that the Keychain identity had the expected leaf certificate. The normal signed app was reinstalled without provisioning code. Import remains session-only by default. Remember identity uses the local Keychain with unlocked, device-only accessibility. Forget saved identity is available while stopped. The browser needs its own trust setup. No credentials, private files or device addresses are part of the app or repository.

Unsigned generic build and normal signed launch passed. The host suite passed 20 XCTest cases including Chrome and GGUF, two dashboard tests and four Python tests. Physical forgetting and replacement remain untested on the configured device.

Physical follow-up confirmed server identity reuse on manual start after reinstalling the normal build. Direct Chrome on Android cellular reached the HTTPS login prompt after installation of the public CA. See COMPATIBILITY_MATRIX. No live camera capture during setup.

### Phone dashboard · December 15

Private services puts the live camera first, separates cards, labels the connection state and replaces the entry form with the preview during viewing. The sun and moon button switches light and dark mode. All palette choices remain available in navigation. See COMPATIBILITY_MATRIX for physical measurements and synthetic preview coverage.

Signed normal update installed and launched after confirmation, ending the temporary camera test. Checked the embedded HTML against source and screened out temporary login and provisioning markers. The unsigned generic iOS build passed. All 20 XCTest cases including the new Chrome layout checks, two Node checks and four Python tests passed.

### Preview tooling · December 15

At 0279de9, 20 host XCTest with GGUF, two Node tests and four Python cases passed. Clean base clone with Chrome passed 19 XCTest on retry. An instrumented capture run timed out waiting for the download event. Keep this open for stress testing. Added local review export, package inventory and llhttp notice. First iPad review returned the expected prediction and restored the signed app. Next validate packaging and publication gates. Prior phase checklist remains active.

Clean clone of 08e6756 built unsigned with Xcode 27.2. Local object paths survived inside the executable. Withhold that output. Stripping debug and local symbols removed all 791 home-path occurrences in a copy. Rebuild with the new package guard. Added read-only CI and dependency update configuration. Second physical run captured storage and prediction, restored normal signed app and verified launch on retry after an initial iPadOS refusal.

### Alpha assessment · December 15

9534f5e passed a clean unsigned Release build, ZIP and checksum verification, HomePad.cdx.json generation, path guard, Gitleaks Payload review, 19 base host XCTest, two Node and four Python tests. Tutorial patch and isolated OpenSSH rehearsal passed separately. No simulator or hosted Actions run. See [release gates](RELEASE.md), [security review](SECURITY_REVIEW.md), [physical results](BENCHMARKS.md) and [screen tour](DEMO.md). Keep publication blocked pending identity, license, security, install and reliability decisions. Prior optional work remains independent.

### Release hardening · December 15

Remote web listeners require TLS and exact peer. Removed weak login and added ingress, trust and memory checks. See SECURITY_REVIEW for limits and open tests. Host 21 XCTest with optional synthetic GGUF and Chrome, two Node, four Python, unsigned generic iOS passed. No simulator or new device run. Preserve the installed app. Next check clean base packaging, migration, independent denial testing and tester gates.

### Final alpha review

480776d and sanitized equivalent de09e05 passed clean base host tests (20) and unsigned generic Release packaging. See RELEASE for exact hashes, commands and four gates. scripts/stage-source.py verified private source staging including eight locked SwiftPM checkouts. scripts/publication-copy.py rehearsed an isolated metadata rewrite and Gitleaks rescan. See LICENSING, TESTER, BRANDING and RELIABILITY. Chrome wrong-target race reproduced and regression passed. Safari automation disabled. Pending owner-controlled spare-device signing, actual elapsed renewal and expiry, higher build upgrade, 24/72 h trials and independent security and rights verification. No changes to installed app. Keep all prior independent phases deferred during stabilization.

### Isolated source subset · December 15

Removed untraceable npm payloads and prior dashboard symbols and captures throughout the publication copy only. Replaced all 74 symbols, retained command jobs and scheduling, rejected Python. The original app and repository remain untouched. Test packaging applies a separate ID, test Keychain labels and process measurements only in disposable export. See LICENSING. Next verify two unsigned test archives, clean source replay, read-only soak client and independent review.

### Filtered preview verification · December 15

8747670 packaged HomePad Test 101 and 102 plus an unsigned private base check. Both test inputs verified separate application identity and Keychain strings. Local-only Swift package replay with disabled repository cache passed. Resource files and plist values matched, executable hashes differed. 19 host XCTest with Chrome and offline WebKit, two Node and eight Python tests passed. SafariDriver rejected automation. No new installation or physical result. See RELEASE for the source-only decision, TESTER for manual verification, RELIABILITY for the observer, and INDEPENDENT_REVIEW for external review. Keep optional work deferred.

### Source prerelease · December 15

The filtered ebaed40 tree includes the application changes through the release hardening pass. A clean checkout passed 19 host XCTest cases, two Node dashboard tests and an unsigned generic iOS build. Contribution issues 1–9 are tracked on GitHub. Confirm removal of superseded Git objects before public visibility. No new simulator or device testing. Binary and marketing gates remain closed.

### Source preview documentation · December 15

[Dark mode captures](DEMO.md#dark-mode-gallery) use the filtered 8a081dc source. A separate signed review build ran on the physical iPad for over five minutes with loopback status requests. The browser catalogue came from the macOS FileTests fixture in Chrome. No new remote, camera or simulator evidence. See the [operating guide](GUIDE.md) and [build instructions](BUILD.md). Existing release gates and pending device work remain unchanged.

### GitHub Actions packaging · December 15

[Preview checks on main](https://github.com/karukapur/PadDock/actions/runs/49613133929) built the app, then Xcode 26.6 treated the executable path after `-verify_arch arm64` as an architecture. Pass the executable first in both checks, before and after stripping. Xcode 27.2 on macOS accepted both orders locally. The corrected command accepted the arm64 app and rejected a request for x86_64. Two Node and four tailnet client tests passed. Confirm the unsigned archive and checksums on the hosted runner before merging. No simulator or device changes.

### PadDock rename · December 16, 2026

Based on public main 50c1e5f. The app, core package, project, dashboard and future artifacts use PadDock. [Compatibility inventory](BRANDING.md) records retained identifiers. No storage migration or server behavior change. The alpha tag and historical QA pair retain their original names.

macOS passed 19 XCTest cases with Chrome and loopback TLS, two Node tests, eight Python tests and the dependency check. Unsigned generic iOS Release built with the original bundle identifier, PadDock display name and icon. The catalogue capture comes from a separate passing Chrome file test. No installation, simulator or device run. On a future disposable signed upgrade, verify the icon, credentials, host fingerprint and existing data as described in [Install and recover](INSTALL.md#upgrade-without-losing-data). Existing release gates remain open.
