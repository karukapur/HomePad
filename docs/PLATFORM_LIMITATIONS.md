# Operating limits

Development HTTP exposes Basic credentials and responses to anyone able to observe or alter traffic. Use only isolated trusted Wi-Fi. No TLS, public routing, proxies, VPN support or port forwarding. Use a private browser window and close all private windows after use. Basic credentials can remain cached. Disable username login while stopped and generate a new password to invalidate them on next start. The Basic login has no remote logout. File sharing adds a separate 30-minute access code and checks request origins. Without TLS, anyone able to inspect traffic could obtain both credentials, read files or change writable data. Never use sensitive data.

The listener requires a private IPv4 Wi-Fi address and private socket peer. Loopback is allowed for tests. Address filtering cannot establish network trust. Requests use a 30-minute handler timeout to accommodate uploads, disabled body replay and fixed routes. There is no global connection cap or production flood protection. Log events exclude headers, secrets, request paths and peers.

The app must remain foregrounded. Screen lock, reboot, suspension, memory pressure or termination may interrupt service. Server mode inhibits automatic sleep only. Stop and background restore normal screen behavior. Wi-Fi address changes stop the listener and require manual restart. Monitor heat, battery and display wear. Avoid leaving sensitive information visible. No automatic startup, jailbreak, background entitlement or JIT.

## LAN websites

A started website is readable without a password from reachable private IPv4 peers. Use only trusted static content. Only publish a dedicated build output folder. JSON, JavaScript, text, PDFs and other supported assets may contain secrets. Do not put credentials in file names or paths. Request logs include paths, omit query strings and are visible with the dashboard login. Stop all websites on the iPad to revoke publication independently of file sharing. The dashboard and websites use separate ports but browsers may share cookies across ports on a host. Do not rely on cookies for sensitive content.
