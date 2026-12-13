# Foreground architecture

HomePad.xcodeproj builds the iPad SwiftUI app and links the local HomePadCore package. Keeping the dashboard in the package resource bundle allows the same listener and exact HTML to run under macOS XCTest. HomePad/App contains platform-specific code. No runtime host, external assets or build script.

The ControlPanel owns one DashboardService. Start uses a device-only Keychain secret by default and a validated Wi-Fi endpoint. The local development toggle substitutes the username for the password without overwriting Keychain. The launch argument `--use-username-as-password` enables that persistent preference. Port persists in AppStorage. The main actor serializes lifecycle transitions. An identical desired configuration is a no-op. A changed endpoint cancels the old task and waits for exit before binding. A generation number rejects stale startup callbacks. Active is set after FlyingFox signals readiness and cleared on termination. The service owns its task and in-memory logs. A future second service should have independent reconciliation and cancellation.

FlyingFox handles HTTP and socket I/O. A fixed route switch accepts authenticated, bodyless dashboard GET requests and delegates the optional files API to a separate actor. There is no arbitrary file mapping. Read-only handlers sample UIDevice, volume capacity and ProcessInfo. Missing readings are omitted. Browser polling uses the combined overview every three seconds and clears service state after a failure. No telemetry.

The optional FileShare actor owns a FileStore and a digest of a 72-bit random code. One active share is allowed. Server shutdown, backgrounding, expiry or manual revocation invalidates it. Basic and the code are required before issuing a 30-second download ticket. Tickets are single-use and never contain the filename. Streaming checks for revocation on each block.

FileStore anchors access at an open directory. Each path component is opened relative to the previous descriptor with symlink following disabled. Only regular, single-link files are downloadable. FlyingFox streams from that open descriptor via an AsyncBufferedSequence adapter. PUT writes into a private staging file and publishes with an exclusive rename. The next private share cleans abandoned staging files. The picker holds a security-scoped URL for the share lifetime and allows reads only.

## Website lifecycle

Websites persists a JSON manifest and immutable UUID-named asset copies in Library/Application Support/HomePad Websites. The writable FileShare actor copies from a non-root NAS path using the same no-follow descriptor checks. This serializes the snapshot with file changes. The manifest is replaced atomically after a successful copy. Removing a deployment leaves its NAS source intact. A hard kill during deployment may leave an unreferenced copy.

Each running site owns one FlyingFox listener and worker. A site is reported running only after waitUntilListening. Ports provide separate browser origins. Site listeners have no dashboard or NAS routes. FileHTTPHandler streams assets from the immutable root. Only allowlisted public extensions are copied. The dashboard owns the upper bound on listener lifetime. Site management permissions expire with the file share, while listeners continue until explicitly stopped, network loss, app backgrounding or dashboard shutdown. Saved configurations restart stopped.

## Foreground execution

DashboardService owns Scripts. Only the iPad can issue a temporary independent grant. Script requests recheck that grant after awaiting the body. A single immutable scheduled job runs immediately and samples the device again on each tick. Stop cancels the timer and active interpreter. The dashboard, NAS and site listeners remain independent. Revocation also forgets history and the grant.

PythonRun creates a nonpersistent WKWebView for each run. A local module worker loads bundled WebAssembly through a blob URL. Source and device JSON travel as data. There is no native message handler or NAS mount. The worker deadline is five seconds and a Swift watchdog covers WebKit startup and failure after eight seconds. The view is discarded at completion. Console output stays in the temporary script session and never enters server logs.

The dashboard optionally restricts authenticated routes by literal peer IPv4. Website listeners retain their separate publication policy. No proxy headers participate in access checks. The browser catalogue combines a fixed list of local routes with overview state. Unsupported packages supply labels only.

Playback follows Homedroid FileBrowser.kt’s distinction between supported inline media and attachments. It holds one validated file descriptor per granted client IP and reads at independent offsets in chunks up to 64 KiB. This avoids reopening a replaced file on seek. Playback tokens live in the current FileShare actor. Each chunk checks for revocation. New playback from the same peer replaces the old ticket. Share termination invalidates grants independently of pending HTTP responses.

## Restricted HTTPS

A secure Listener requires an exact peer. SecureGateway binds the selected IPv4 and port with Network.framework, terminates TLS and passes bytes with backpressure to a private random Unix socket under the app temporary directory. Only that listener assigns the approved peer to HTTP requests. FlyingFox still parses every request. The normal HTTP server never binds in this mode. The Keychain account for HTTPS is separate. A shared address is allowed only with HTTPS and another exact shared peer. The UI selects a utun candidate and never falls back to Wi-Fi. Site listeners still require private LAN addresses. Background, path change or stop closes the relay. Optional recovery tries three times with increasing delay while foreground and opted in, only after loading an identity. Temporary grants are never restored.

Database serializes operations in an actor. Each call opens system SQLite in memory and binds values to fixed statements. The single committed image is authenticated with AES-GCM and database name context, atomically replaced with complete file protection. A separate random 256-bit device-only Keychain entry survives dashboard password rotation. No plaintext database, journal or backup is written. Revocation rejects new operations and discards pending replies. Already admitted writes may commit. Costs scale with the full image, hence the small cap.
