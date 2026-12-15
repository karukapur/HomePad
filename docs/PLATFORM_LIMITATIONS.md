# Operating limits

HTTPS and exact peer required. Do not use public routing, proxies or port forwarding. Use private windows and rotate Basic credentials while stopped to revoke cached logins.

The app binds a private Wi-Fi or selected VPN IPv4. HTTP fixtures bind only loopback. The gateway limits dashboard connections to 12, sites to four each and all TLS connections to 24, reserving dashboard capacity. Log events exclude headers, secrets, request paths and peers.

The app must remain foregrounded. Screen lock, reboot, suspension, memory pressure or termination may interrupt service. Server mode inhibits automatic sleep only. Stop and background restore normal screen behavior. Address changes stop the listener. Only the opt-in HTTPS restore policy can retry. Monitor heat, battery and display wear. Avoid leaving sensitive information visible. No automatic startup, jailbreak, background entitlement or JIT.

## LAN websites

A started website is readable without a password from the approved HTTPS peer. Use only trusted static content. Only publish a dedicated build output folder. JSON, JavaScript, text, PDFs and other supported assets may contain secrets. Do not put credentials in file names or paths. Website request events include method and status only. Stop all websites on the iPad to revoke publication independently of file sharing. The dashboard and websites use separate ports but browsers may share cookies across ports on a host. Do not rely on cookies for sensitive content.

MicroPython implements a subset of Python. No pip, shell processes, native extensions or persistent filesystem. WebKit runs bundled WebAssembly under its own engine policy. MicroPython can access worker JavaScript. The page restricts network loads via CSP but this is not a hardened sandbox for hostile code. A script may exhaust WebKit memory before its deadline. Use only your own trusted code and isolated development Wi-Fi. Scripts are off by default. Schedules are temporary, with no background execution or catch-up.

Playback holds a descriptor until close, replacement or grant expiry. Renaming or deleting a file does not by itself revoke that descriptor. Stop the share before withdrawing content. A file edited in place can change during playback. No transcoding, codec downloads, playlist proxy or public media endpoint is provided.

## Private service limits

HTTPS is mandatory remotely, one peer per listener, up to 12 TLS connections and 30 minutes per connection. Security and API details are in SECURITY_ARCHITECTURE.md and API_COMPATIBILITY.md. The server can observe a tunnel address without verifying that it belongs to Tailscale or receives inbound traffic. There is no automatic LAN fallback. Native SSH and SFTP use separate encrypted transport tied to the HTTPS lifetime and peer. Four connections, 60 seconds each, 4096 SFTP requests, two handles, 32 MiB aggregate transfer per session, 4 MiB per sequential upload. A successful close publishes the upload. Only same-directory rename, new files and empty-directory deletion are supported.

Memory warnings stop private services and active script work. Serious heat rejects new predictions and reduces JPEG production to 1 fps without Vision. Critical heat ends capture. The camera orientation is fixed at start. Background and stop end access. There is no independently isolated guest or unrestricted shell. Only optional builds add MLX, llama.cpp or the Linux diagnostic. The session-only manual worker pool accepts up to four same-model scalar workers.

The optional LinuxRunner diagnostic is fixed and single-use per app process. No reusable VM, live shell, sockets, packages, arbitrary ELF, native guest execution or guest database. Additional guest workloads require safe cancellation, repeated teardown, syscall and filesystem isolation, memory limits and a separate dependency audit. The unsigned IPA workflow omits both optional native engines and MLX.
