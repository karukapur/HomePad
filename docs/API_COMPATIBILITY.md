# Port 8800 API subset

All routes require Basic with username admin. Use the exact IP and port shown. No cross-origin permissions or cookies. Missing or wrong credentials challenge with 401. Invalid peers or Host receive 403. Unknown resources return 404. The status routes below reject query parameters and request bodies.

|GET|Result|
|---|---|
|/|Bundled dashboard HTML|
|/api/status|model, system, battery percent and charging when known, thermal, optional storageFreeMb (MiB), ips, running, uptime in seconds since listener start, metrics.cores|
|/api/services|Array of id, name and state for the running dashboard|
|/api/overview|Homedroid status and services envelope plus logs|
|/api/logs|Newest first, at most 80 timestamped event strings|

Homedroid's login, bearer tokens, settings writes, modules, deploys, per-process restarts, diagnostics downloads, Android file routes, pairing and Android-specific telemetry are absent. Theme selection is browser-local. No compatibility claim for the desktop protocol.

## Personal NAS extension

Basic authentication remains mandatory. Under /api/files/ send X-HomePad-Key with the case-sensitive code from the iPad on every request except download. POST and PUT also require Origin matching the exact dashboard URL without a trailing slash. No CORS. Encode each query value with encodeURIComponent. Paths are relative, using / between components.

|Route|Meaning|
|---|---|
|GET list?path=|Root or folder listing with readOnly, free bytes and entries containing name, dir, size and modified (epoch milliseconds)|
|POST mkdir?path=photos|Create a single directory|
|PUT upload?path=photos%2Fa.jpg|Raw bytes with Content-Length, no multipart or chunked encoding|
|POST ticket?path=photos%2Fa.jpg|Obtain a single-use ticket valid for 30 seconds|
|GET download?ticket=…|Download attachment using ticket and Basic|
|POST rename?path=photos&name=images|Rename inside parent without replacement|
|POST delete?path=images|Requires X-HomePad-Confirm set to delete. Empty directories or individual files only|

Changes return 204. Disabled sharing returns 423. Invalid permissions return 403. Conflicts return 409. Excessive size or item count returns 413. Storage reserve failures return 507. Android multi-root, zip, recursive delete, archive extraction and remote fetch are absent.
