# Add a read-only clock service

This optional example adds GET /api/clock to the existing dashboard lifetime. It has no independent switch or stored state. The [patch](../examples/clock.patch) contains the implementation and an XCTest. Use a disposable clean checkout.

```sh
git apply --check examples/clock.patch
git apply examples/clock.patch
swift test --filter ServerTests.testLiveDashboard
```

In HomePad/Core/Server.swift the route runs inside DashboardService.respond after the normal peer, Host, login, generation, method, body and query checks. The switch assigns data for the existing JSON serializer and no-store headers.

```swift
case "/api/clock":
    guard active.secure || active.ip == "127.0.0.1" else {
        return HTTPResponse(statusCode: .forbidden)
    }
    data = ["utc": ISO8601DateFormatter().string(from: Date())]
```

Only the local test fixture needs loopback HTTP. Start HTTPS as in the [guide](../README.md#set-up-https), set URL to the displayed HTTPS origin, then run `curl --fail --user admin "$URL/api/clock"`. Expect a parseable UTC timestamp. Omit credentials for 401. Reject queries and writes. Stop and confirm it disappears. Use `git apply -R examples/clock.patch` to undo the example.

## For an independent feature

- Keep platform permission UI under HomePad/App. Use a bounded actor for native work. DashboardService owns observed state, start, expiry and stop. Validate a desired configuration, leave identical requests alone, stop only changed resources and reject stale async completions. Never show ready until the backend confirms.
- Follow enableDatabase, grant, advanced and disable in Server.swift. Add a Feature and narrow HTTPS route under /api/v1 for sensitive work. Require exact peer, login, Origin and temporary local grant. Bound body, task count, runtime and output. Recheck after suspension. Revoke on expiry, stop, background or pressure. Never log input. See [API conventions](API_COMPATIBILITY.md).
- Add truthful /api/services and overview fields. Integrate the native Page and Services rows. In Dashboard/dashboard.html use the existing polling path, textContent for remote values, accessible labels and disconnect cleanup. Never place credentials in URLs. Test unsupported builds, wrong codes, expiry and disconnect with XCTest and Node.
- LinuxGuest and scripts/build-linux.sh are an optional isolated diagnostic. Keep the pinned interpreter outside the base target. No guest package, shell or socket service is available. Reusable lifecycle, authenticated networking, bounded storage, cancellation, license review and device evidence must precede any broader integration.
