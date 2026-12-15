# Transfer and device verification

## Chrome reproduction on macOS · December 15

FileTests launches a temporary loopback store. The former Playwright selector searched the entire document for the uploaded filename. While waiting for the post-upload listing, the progress paragraph contains that name. Clicking the paragraph has no download handler. The six-second event wait then has no ticket to observe. Delaying the upload itself via request interception initially failed to produce a visible progress label. Holding the following directory GET instead reproduced the wrong click twice. The regression asserts the old match is fStatus, then releases the response and clicks only the download action. No increase to the timeout.

Run with pinned playwright-core 1.56.1 on NODE_PATH, installed Chrome, HOMEPAD_BROWSER_TEST=1 and HP_DOWNLOAD_ONLY=1 using `sh scripts/test-https.sh --filter FileTests`. Remove HP_DOWNLOAD_ONLY for the full UI pass. Captured results from the targeted and full runs follow.

```text
Old download selector clicked upload progress before ticket creation
16777225 bytes matched in 251, 216, 150 ms
16777225 bytes matched in 120, 72, 67 ms
```

Each check included the Unicode filename and byte equality. This establishes a test race. The old recording lacks a request trace, so a separate transport fault cannot be excluded. FileShare returns an attachment with UTF-8 filename, known count and 64 KiB suggested buffer. The TLS gateway waits for send completion before the next read and performs a write-close on local EOF. SecureTests verified eight fresh TLS response bodies. Browser transfers here used HTTP loopback, not the iPad relay. No large-file peak memory measurement yet. SafariDriver refused session creation because remote automation was disabled. Manual Safari and HTTPS Chrome trials remain required.

## Physical protocol · both 24 and 72 hours pending

Use a disposable device and the [tester setup](TESTER.md). Start independent 24 h and 72 h trials with a fresh launch, same build, reliable charger and ventilated location. Record model family, OS, browser, power source, ambient temperature and elapsed time. Use Server mode with the app visible. Stop on critical heat, sustained serious thermal state, abnormal charging or storage pressure. Do not bypass OS protections.

1. Sample System Monitor every 30 seconds. Transcribe footprint, headroom, thermal state, battery percentage, charging state, connections, byte counters and uptime at start, after 15 minutes, every hour, before and after events, and at end. History rolls over after 1920 samples. Keep separate manual checkpoints. From the approved Mac poll authenticated status every minute using a trusted certificate, a ten-second deadline and a protected credential prompt. Record elapsed times and status only. Keep logs private.
2. At hours 1, 6, 12, 23 and every 12 hours thereafter enable a new 30-minute share and fresh database grant. Exercise simultaneous read-only queries, restricted SSH, SFTP under 4 MiB and downloads. Use separate Chrome and Safari runs on that same approved client. Create test files with `mkfile 16m small.bin` and `mkfile 1g large.bin` if space permits. Compare sizes and SHA-256 after upload and download. Record Content-Length, disposition, time to first byte and completion without copying headers containing secrets. Throttle one client, cancel halfway and confirm cleanup, memory recovery and a fresh transfer. Respect the 4 GiB and 30-minute limits.
3. During a separate fault run turn off Wi-Fi for 60 seconds mid-upload, reconnect, verify IP and trust, time recovery and manually restart if necessary. Confirm no partial file or revived grant. Try a conflicting site port, stop SSH during transfer, then restart only that service. Verify unrelated uptime and data. Lock and reopen separately. Verify grants are gone. Never count downtime as continuous uptime.
4. Pass only with the full elapsed interval, no crash, unexplained restart, unexpected data change, unsolicited access, failed hash or unaccounted request failure. Compare warmed idle footprint to the final hour under the same load. Investigate sustained growth or more than 64 MiB increase with Instruments before approval. Record thermal throttling, charge loss, interruptions, recovery time and all missing samples. Reset the continuous clock after an unintended stop. Do not extrapolate the historical short host soak.
