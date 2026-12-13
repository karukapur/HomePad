# Foreground architecture

HomePad.xcodeproj builds the iPad SwiftUI app and links the local HomePadCore package. Keeping the dashboard in the package resource bundle allows the same listener and exact HTML to run under macOS XCTest. HomePad/App contains platform-specific code. No runtime host, external assets or build script.

The ControlPanel owns one DashboardService. Start reads a device-only Keychain secret and a validated Wi-Fi endpoint. Port persists in AppStorage. The main actor serializes lifecycle transitions. An identical desired configuration is a no-op. A changed endpoint cancels the old task and waits for exit before binding. A generation number rejects stale startup callbacks. Active is set after FlyingFox signals readiness and cleared on termination. The service owns its task and in-memory logs. A future second service should have independent reconciliation and cancellation.

FlyingFox handles HTTP and socket I/O. A fixed route switch accepts authenticated, bodyless GET requests. There is no arbitrary file mapping. Read-only handlers sample UIDevice, volume capacity and ProcessInfo. Missing readings are omitted. Browser polling uses the combined overview every three seconds and clears service state after a failure. No telemetry.
