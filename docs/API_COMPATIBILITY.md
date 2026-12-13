# Port 8800 API subset

All routes require Basic with username admin. Use the exact IP and port shown. No cross-origin permissions, cookies or mutation endpoints. Missing or wrong credentials challenge with 401. Invalid peers or Host receive 403. Unknown resources return 404. Query parameters and request bodies are unsupported.

|GET|Result|
|---|---|
|/|Bundled dashboard HTML|
|/api/status|model, system, battery percent and charging when known, thermal, optional storageFreeMb (MiB), ips, running, uptime in seconds since listener start, metrics.cores|
|/api/services|Array of id, name and state for the running dashboard|
|/api/overview|Homedroid status and services envelope plus logs|
|/api/logs|Newest first, at most 80 timestamped event strings|

Homedroid's login, bearer tokens, settings writes, modules, deploys, per-process restarts, diagnostics downloads, files, pairing and Android-specific telemetry are absent. Theme selection is browser-local. No compatibility claim for the desktop protocol.
