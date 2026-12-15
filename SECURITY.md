# Security policy

Only the current development branch is under review. There is no supported production release or guaranteed response time. Keep HomePad off public networks. Stop the server, revoke grants and disconnect affected clients if compromise is suspected. Rotate affected credentials through their issuer and replace compromised keys. Preserve private evidence securely.

## Report privately

On the official repository use Security → Advisories → Report a vulnerability. If unavailable, ask a maintainer for a private channel without revealing the issue. Never open a public exploit report. Before publication maintainers must enable private reporting, name a backup contact and test delivery.

Include the affected revision, platform, feature, expected boundary, observed impact and minimal synthetic reproduction. Remove passwords, grants, keys, addresses, traces, camera data and device IDs. Test only your own isolated system. Maintainers should acknowledge privately, reproduce, assess severity, coordinate remediation and regression tests with the reporter, then publish a sanitized advisory and credit with permission. Keep details private until coordinated disclosure.

## Safe operation

Use a unique trusted HTTPS identity and exact peer. Never click through trust errors. Stop services and rotate Basic credentials after exposure. Close private windows. Site ports use HTTPS and the approved IP without a separate login. Publish only public content. Do not run untrusted models or scripts.

[Security audit](docs/SECURITY_REVIEW.md) · [Threat model](docs/THREAT_MODEL.md) · [Security architecture](docs/SECURITY_ARCHITECTURE.md)
