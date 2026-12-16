# Threat model

|Threat|Boundary and residual risk|
|---|---|
|LAN observers, spoofing, stolen Basic credentials|Use HTTPS, IP SAN trust, exact peer, Host, Origin and separate grants. Only the approved IP may read static sites without login. Basic can be replayed until rotated. IP assignment can change.|
|Malicious clients and denial of service|12 TLS connections, bounded forwarding chunks, authentication throttling, one private request per feature, capped database and transfer sizes. Slow clients can occupy slots. No protection from network saturation.|
|Compromised worker or coordinator|Manually pin the worker certificate. No redirects, general proxy or admin credential sharing. Only approved predictions and device readings. A malicious worker can return incorrect results or retain inputs. Revoke both ends. No persistent trust or hardware attestation.|
|Malicious guest or package|No executable package install, Linux or RPC route. The interpreter experiment shares host process resources and cannot prove isolation. Never expose credentials or arbitrary host mounts to a guest.|
|Untrusted model|Only locally selected trusted files and original demo. Size and schema bounds, SHA-256 display, one load. Compilation precedes schema inspection. Crafted files can still consume memory or trigger framework defects. Verify provenance independently.|
|Camera viewer|Explicit local consent, foreground indicator, one authorized IP, fresh frames and revocation. A viewer can retain screenshots. No microphone, recording or notification system. Verify interruptions and screen lock on hardware.|
|Stolen SSH key or malicious file path|Key grants expire. Check host fingerprint. Use read-only unless changes are needed. FileStore opens directories relative to descriptors without following links. Stop SSH immediately to revoke all sessions. No per-file ACLs.|
|SQL injection, rollback or device theft|Bound values, fixed statements, encrypted name-bound snapshots, device-only keys. An older valid archive can replace newer data with write permission. No anti-rollback counter or external recovery key. Local access to an unlocked device remains powerful.|
|Supply chain|Pinned revisions, bundled notices, OSV check and isolated probes. Scanning can miss unpublished issues, forks and system SDK defects. Keep SDK and OS patched.|

GGUF is native parser input. A matching digest only identifies bytes. Require an independent trusted source, review license and avoid third-party uploads. The file limit is the smallest of 768 MiB, one eighth of physical RAM and free space less 256 MiB. It cannot bound native allocations. Context, output and concurrency limits reduce resource pressure. Cancellation and the 90-second loop deadline are cooperative. A blocked kernel or a malicious file can still hang or crash PadDock. Prompt and output are omitted from application logs. Already transmitted bytes cannot be revoked.
