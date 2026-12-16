# Port 8800 API subset

Remote dashboard routes require exact-peer HTTPS and admin Basic except for the separately authenticated worker endpoint. Use the exact IP and port shown. No cross-origin permissions or cookies. Missing or wrong credentials challenge with 401. The gateway drops other peers. Invalid Host receives 403. A temporarily exhausted login budget returns 429. Unknown resources return 404. The status routes below reject query parameters and request bodies.

|GET|Result|
|---|---|
|/|Bundled dashboard HTML|
|/api/status|model, system, battery percent and charging when known, thermal, optional storageFreeMb (MiB), ips, running, uptime in seconds since listener start, metrics.cores|
|/api/services|Array of id, name and state for the dashboard and configured sites|
|/api/overview|Homedroid status and services envelope plus logs|
|/api/logs|Newest first, at most 80 timestamped event strings|

Homedroid's login, bearer tokens, settings writes, modules, Android build jobs, per-process restarts, diagnostics downloads, Android file routes, pairing and Android-specific telemetry are absent. Theme selection is browser-local. No compatibility claim for the desktop protocol.

## Personal NAS extension

The [rename](BRANDING.md) preserves all existing header names and the authentication realm. Basic authentication remains mandatory. Under /api/files/ send X-HomePad-Key with the case-sensitive code from the iPad on every request except download. POST and PUT also require Origin matching the exact dashboard URL without a trailing slash. No CORS. Encode each query value with encodeURIComponent. Paths are relative, using / between components.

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

## Static deployments

Dashboard GET /api/deploys returns the id, port, spa flag, state, asset count, bytes and latest 40 in-memory events for each site. This reuses the Homedroid listing path with a reduced schema. All mutations require Basic, a writable PadDock Files code in X-HomePad-Key and an exact dashboard Origin. Send POST without a body. Encode each parameter with encodeURIComponent.

|Endpoint|Effect|
|---|---|
|/api/deploys/publish?id=hello&port=8080&path=hello-ipad&spa=0|Create or replace a stopped deployment from a non-root NAS folder. Set spa=1 for extensionless fallback.|
|/api/deploys/start?id=hello|Bind a private Wi-Fi port. Site visitors require no login.|
|/api/deploys/stop?id=hello|Stop the specified site only.|
|/api/deploys/remove?id=hello|Delete a stopped deployment with X-HomePad-Confirm set to remove. Preserve NAS source.|

On success mutations return 204. Invalid settings return 400. Access denied returns 403. Missing index or source returns 404. Busy listeners, duplicate ports, concurrent changes and site count limits return 409. Snapshot size limits return 413. Insufficient free space returns 507.

Separate site listeners support GET and HEAD only. Directory URLs use index.html. Optional single-page fallback applies to extensionless missing paths. No directory listings, executable server code, HTTP range support, arbitrary proxy routes or dashboard handlers on site ports.

## Scripts

GET /api/scripts returns running, optional scheduled job, remaining seconds and up to ten history entries, newest first. Basic authentication and X-HomePad-Script-Key are required. POST additionally requires the dashboard Origin and a JSON body such as `{"language":"command","source":"uptime","minutes":0}`. Use command for a single utility or `{"language":"stop","source":"","minutes":0}` to cancel. Supported intervals are 0 (once), 1, 5 and 15 minutes. Success returns current state. Poll GET for completion. Invalid input returns 400, wrong key or origin 403, occupied runner 409 and disabled access 423. Scripts are limited to 8192 UTF-8 bytes and request bodies to 32768 bytes.

## Catalogue and playback

The overview includes catalogue fields files, scripts, sites (running count) and interval (minutes). The browser combines these with bundled capability metadata. No package installation endpoint exists.

Use authenticated POST /api/files/play?path=… with the file key and matching Origin. A supported nonempty file returns a playback ticket and media type. GET /api/files/stream?ticket=… accepts Basic login, the same socket peer and an active playback ticket. It returns 200 for full playback, 206 for a single byte range and 416 for invalid or unsatisfiable ranges. POST /api/files/unplay?ticket=… with the original file key and Origin releases the ticket. Playback tickets cannot download other files. Existing download tickets remain single-use.

## HTTPS private services

Use POST /api/v1/database with the HTTPS admin credentials, exact Origin including port, X-HomePad-Code from the iPad and a JSON body with Content-Length. No query or chunked bodies. One request at a time. 423 means locked, 403 denied, 409 busy, 400 invalid or unreadable, 413 over quota. Never transmit these codes to HTTP.

The local grant selects exactly one name and read-only or read/write access for 30 minutes. Choose lowercase ASCII letters, digits and hyphens, 1–32 bytes. At most 16 databases of 512 KiB SQLite images. No arbitrary SQL, PostgreSQL protocol or administrative tables.

* Send `{"action":"create"}` once and `{"action":"schema"}` to inspect the records table.
* `{"action":"put","records":{"city":"Pune","room":"office"}}` atomically replaces up to 64 string values. Keys require 1–128 UTF-8 bytes and values allow up to 4096. No NUL characters.
* `{"action":"list"}` returns bytes on disk and up to 50 [key,value] rows. Supply key to continue after it. Use action get or delete with key for one row.
* `{"action":"backup"}` returns archive as Base64. POST that object with an additional action of restore to replace the same named database under the same device key. Keep a separate recovery plan for loss of that key. Backups are encrypted and device-bound.

POST /api/v1/camera with the same HTTPS policy, camera code and `{}` returns jpeg (Base64), captured (monotonic uptime seconds) and optionally faces. The browser polls sequentially, at most five requests per second. No microphone, recordings, notifications or WebRTC. Disconnect stops viewing. Stop camera on iPad ends capture for all clients.

POST /api/v1/predict over HTTPS with the model code. Send `{}` for metadata, compute preference and SHA-256, or `{"inputs":{"x":7}}` for the demo prediction. Outputs include predictionMs. Only Double scalar features, one loaded model and one concurrent request, 16 KiB request limit. Unloading prevents delivery of pending results. A synchronous prediction or compilation may finish internally before memory is freed.

POST /api/v1/node using the coordinator grant and same payloads as predict. Returns the selected worker’s device snapshot and result. Non-success upstream is 502. The coordinator calls only /api/v1/worker via ephemeral URLSession using username worker and its separate temporary password. This route accepts only worker Basic credentials, exact Origin and HTTPS on the approved IP. No dashboard password or coordinator grant is forwarded. See [worker pairing](GUIDE.md#test-each-service).

To end a grant from the approved dashboard, append /stop to database, camera, predict or node, supply the corresponding code and POST exactly `{}`. This cannot start a service. Unloading a model also revokes any worker access. Stop SSH from the iPad.

### Optional text completion subset

With a loaded GGUF, use HTTPS with admin Basic authentication, the exact Origin including port and X-HomePad-Code for the generation grant. GET /v1/models lists local-gguf with its local load time. POST /v1/completions accepts JSON such as `{"model":"local-gguf","prompt":"hello","max_tokens":8,"temperature":0,"stream":true}`. Use Content-Length, at most 16 KiB, prompt 1–8192 UTF-8 bytes, output 1–256 tokens (default 32), temperature 0–2 (default greedy). The total must fit the chosen context. The default response is JSON. Streaming returns SSE text deltas, final usage and [DONE] on success. An interrupted stream can end with an error. POST {} to /api/v1/generate to cancel or /api/v1/generate/stop to unload. One generation at a time. No Bearer authentication, chat templates, embeddings or full OpenAI SDK compatibility.

The coordinator supports up to four approved endpoints sharing one scalar model SHA-256. Each admitted node request advances the round-robin cursor, including metadata reads. The server accepts one job at a time. A failed request returns 502 without replay on another device. The next request goes to the next endpoint. Adding a node rotates the browser grant, removing the pool cancels work and drops all worker credentials. Each remote credential keeps its original worker-side expiry. The last result describes one attempt and is not a health check.

The coordinator’s native Cluster pane can remove an individual endpoint, including an offline worker. Removal cancels the coordinator request, drops its response and rotates the pool code for surviving workers. A remote inference already in progress may finish. Removing the last worker locks the node endpoint. Revoking the worker-side credential still requires local action on that worker or grant expiry.
