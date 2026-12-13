# Operating limits

Development HTTP exposes Basic credentials and responses to anyone able to observe or alter traffic. Use only isolated trusted Wi-Fi. No TLS, public routing, proxies, VPN support or port forwarding. Use a private browser window and close all private windows after use. Basic credentials can remain cached. Stop and generate a new password to invalidate them on next start. No server-side session or remote logout. State-changing APIs will need TLS, expiring sessions, CSRF protection and origin checks.

The listener requires a private IPv4 Wi-Fi address and private socket peer. Loopback is allowed for tests. Address filtering cannot establish network trust. Requests use a five-second handler timeout, disabled body replay, no uploads and fixed routes. There is no global connection cap or production flood protection. Log events exclude headers, secrets, request paths and peers.

The app must remain foregrounded. Screen lock, reboot, suspension, memory pressure or termination may interrupt service. Server mode inhibits automatic sleep only. Stop and background restore normal screen behavior. Wi-Fi address changes stop the listener and require manual restart. Monitor heat, battery and display wear. Avoid leaving sensitive information visible. No automatic startup, jailbreak, background entitlement or JIT.
