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

## HomePad Test observer

Only builds 101 and 102 carry the revision, process-run nonce and process footprint readings in their authenticated status. Keep the approved Mac awake on AC power on the same LAN, with Python 3.10+ and the verified public certificate. The Mac observes only, and the server runs entirely on iPad. Finish TESTER.md first. Keep automatic time on both devices. The harness reads no Keychain data, performs no writes to the app, accepts no credentials on the command line and never sends Basic login to the separate site.

1. Start Test on 8800. In the dashboard with a fresh writable share publish an unmodified copy of examples/hello-ipad on 8801 as soak, then start it. Verify the HTTPS site works. End the file grant. The site stays available. Keep the app foregrounded in Server mode. Never deploy personal content.
2. From the extracted harness root, substitute your test IP and certificate. Choose the installed build. Use a new log filename per run. Keep logs private. The password prompt expects the generated Test dashboard password only.

```sh
IP=192.168.1.25
CA="$HOME/test-only/server.crt"
REV=874767019dc23b242099bb545d4bb71ef724a2c4
caffeinate -i python3 scripts/soak.py "$IP" --ca "$CA" --revision "$REV" --build 102 --hours 24 --out "$HOME/hp-test-24.jsonl"
```

3. Review the result, then start a fresh independent trial with `--hours 72 --out "$HOME/hp-test-72.jsonl"`. Keep provisioning and certificate valid beyond the trial. Do not sign, refresh or upgrade during a run. During a separate interruption trial use a new output file, disconnect Wi-Fi on the iPad for one minute and restore it. If needed reopen the listener and start the site again. Record recovery elapsed time. Stop the interruption trial with Control-C and keep its incomplete marker. Follow the additional large transfer and service checks above.
4. Every 30 seconds the observer concurrently fetches status and the deployed file over verified TLS. UTC JSONL records elapsed time, revision, build, HTTP results, uptime, process change, listener reset, physical footprint, peak and growth since 15 minutes, thermal, charge state, battery percentage, file digest match and recovery time. The app reports charging or full as true. No IP, process nonce, credentials or content in the log. Validate with `tail -3 "$HOME/hp-test-24.jsonl"`. Each line is flushed to disk. Missing finish, start-only logs, gaps, thermal abort, failures or unexpected resets require investigation. Exit 0 means completed with no flagged samples, 1 flags anomalies, 2 means incomplete. An outage alone cannot distinguish a crash from a network failure. A changed process after recovery indicates relaunch, not cause. Review trends and charging manually. Serious or critical heat stops the observer. Stop the iPad workload locally as well.

Physical results remain pending. On December 15 the macOS WKWebView fixture passed offline navigation of six sections, command selection and 74 symbol path checks. Chrome passed the three 16 MiB+9 transfers and dashboard workflow. SafariDriver refused a session because automation is disabled. In Safari use a new Private window with the trusted Test identity, verify overview polling, theme changes, commands, file upload and three repeated downloads of a Unicode filename, compare SHA-256, test seek/stop with a disposable WAV, and confirm access fails after revocation. Record Safari and OS versions, browser errors and hashes. A WKWebView result does not establish Safari downloads or authentication.
