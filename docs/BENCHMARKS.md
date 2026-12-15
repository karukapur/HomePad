# Measurement log

M2 host, debug Swift 6.4.2, 2026-12-13. One run of `swift test --filter BenchmarkTests` during the integration suite. Wall times include adapter work and exclude transport. These measurements describe small fixtures on this host only.

|Operation|Elapsed|
|---|---:|
|Compile and load synthetic linear Core ML model, CPU-only preference|4.91 ms|
|100 sequential scalar predictions with JSON|3.76 ms|
|100 sequential SQLite puts, same small key, sealed image and atomic replacement|100.59 ms|

The external LinuxRunner CLI executed a static write/exit program. That workload is too different from a prediction or encrypted transaction for a speed comparison. No claim of native acceleration or Linux throughput. Pending Instruments runs on supported iPads should record peak memory, time to first usable frame, CPU, thermal transitions and energy with simultaneous playback, predictions and transfers. Repeat the same workloads inside a safely integrated runtime before comparing backends.

Physical iPad13,4 correctness trial with temporary test keys and private directory. A 512 KiB random file matched after Wi-Fi SFTP upload, rename, download and scp download. Neither throughput nor energy was measured. Core ML on this device returned 15.0250576 on the bundled fixture. CPU-only was requested. This is not a measurement of compute-unit utilization.

Optional llama.cpp, one-layer random fixture, context 512, prompt hello, greedy eight tokens, single trials in seconds measured from tokenization through final decode, excluding model load. Mac M2 CPU requested 0.00185 and Metal requested 0.00887. iPad13,4 CPU requested 0.00311 and Metal requested 0.16219. Compilation, caching and setup dominate tiny inputs. No model quality, sustained throughput or GPU placement conclusions. The signed normal app was reinstalled without Test.gguf.

### Physical pretrained model trial

iPad13,4 development build, optimized static llama library, SmolLM2-135M-Instruct Q4_K_M, 512 context, two CPU threads, greedy, six 64-token decodes. Values in run order. Prompt in DeviceProfile.swift. Columns show requested setting, load seconds, time to first token ms, total decode seconds including context setup and tokenization, tokens/s and highest observed process physical footprint in bytes sampled every 20 ms.

|Setting|Load|First|Elapsed|Rate|Peak sampled|
|---|---|---|---|---|---|
|CPU|0.188|54.47 / 52.59 / 51.95|0.364 / 0.354 / 0.353|175.67 / 180.69 / 181.10|207522816|
|Metal|0.136|346.04 / 30.55 / 48.82|0.720 / 0.389 / 0.393|88.83 / 164.43 / 162.87|210062464|

Nominal thermal state at every trial boundary. CPU ran first. Process footprint before loading was 30853440 and 90540672 bytes respectively. Sampling misses short peaks, mapped pages and some driver memory. No sustained thermal or speedup conclusion. Instruments attachment was attempted during this run. Use a separate trace for placement evidence.

To reproduce, build with DEBUG as in IMPLEMENTATION_STATUS. Copy the verified file using devicectl device copy to with appDataContainer, the installed bundle ID and destination tmp/HomePad-2e8040ce-profile.gguf. Launch with --check-native-services --profile-smol --wait-for-trace and attach Metal System Trace to the new PID within 15 seconds. Keep console output and traces private.

A separate xctrace Metal System Trace recording attached to HomePad PID 1152 before decoding. The metal-gpu-intervals export contained 768 Compute Command intervals for this process on the Compute channel, excluding 193 Blit Command intervals. The metal-object-label export recorded ggml_metal in the same window. This is physical GPU activity during the inference workload. It does not establish that all operations ran on Metal. The first trace started too late and was excluded. Raw system traces stay local.

### Recovery soak

Run `HP_SOAK_SECONDS=3600 sh scripts/test-https.sh --filter SecureTests.testHTTPS` on macOS 15+ with OpenSSL 3. Accepts 10–86400 seconds. Each cycle reloads the scalar demo, serves 20 predictions over pinned HTTPS, injects service pressure, checks revocation, stops and reconnects a new listener. Deliberate failed authentication runs every fifth cycle to stay under the login budget. The initial every-cycle trial hit the intended rate limit after 45 s. Production limits unchanged.

Host sample 124.33 s, 28 cycles, 560 predictions, peak reported thermal nominal. Resident bytes after four cycles 37044224, maximum 40026112, end 38469632. The 64 MiB growth guard is a regression tripwire. It cannot rule out leaks. No simulated path switch or physical memory warning. Run hours-long Instruments Allocations and Leaks on hardware and interrupt Wi-Fi independently.

2026-12-14 · TelemetryTests.testSampler. Debug macOS host, 10,000 sequential process reads, UUID/date, delta computation and bounded history appends averaged 3.05 µs per sample on one run. Synthetic zero traffic. Excludes iOS headroom, UI, scheduling, transport, storage and rendering. Measure on-device energy and frame time separately.

### Extended host recovery run, December 14

The earlier pre-redesign host process completed 601.87 seconds, 135 listener cycles and 2,700 authenticated predictions with zero XCTest failures. Peak sampled thermal state was nominal. RSS after warmup, maximum and end were 40,992,768, 41,500,672 and 39,632,896 bytes. These are macOS process measurements. They do not measure iPad UI memory or exclude slow leaks. The separate updated UI checkout at 9adb48b with the per-worker change passed the 10,000-observation telemetry test at 2.62 µs per sample.

## Physical base review · December 15, 2026

App source 0279de9, temporary Debug instrumentation in scripts/prepare-review.py, Xcode 27.2. iPad13,4, [11-inch iPad Pro 3rd generation, Apple M1](https://support.apple.com/en-us/111897), 8 GB class, ProcessInfo reported 7,904,395,264 bytes, iPadOS 27.2.1 (24B156). Foreground, no optional engines. Two separate launches in order. Second run additionally visited storage and prediction. Timings use systemUptime. No smoothing or background load controls.

|Workload|Run 1|Run 2|
|---|---:|---:|
|Start through first authenticated response, ms|147.80|120.28|
|Physical footprint after five idle seconds, bytes|35,504,968|37,012,320|
|100 HTTP status requests, serial, seconds|0.14856|0.13215|
|Serial requests/s|673|757|
|100 HTTP requests, 25 batches of four, seconds|0.03252|0.03258|
|Batched requests/s|3,075|3,069|
|10,000 raw process reads, ms|12.35|12.30|
|100 sealed SQLite puts, ms|218.28|224.84|
|Core ML load, ms|14.00|6.34|
|100 JSON scalar predictions, ms|3.43|3.10|
|Stop through authenticated restart, ms|92.77|118.71|
|Elapsed incl. screenshot waits, seconds|13.75|17.98|

Each request required 200 and nonempty data. URLSession and server both ran on the same iPad over HTTP loopback. Rates include client work and exclude real network and TLS costs. The database recreated its actor for each same-key update in temporary storage. CPU preference, final x=7 returned y=15.025057635582066 both times. Nominal thermal state at start and finish only. Reads exclude charts, observation history and rendering. Neither run measures sustained load. Older SmolLM2 trials above lack an exact app revision and OS record. Do not infer them from these runs.

### Repeat

1. From the Git root run `python3 scripts/prepare-review.py`. It exports HEAD to an ignored directory and injects the test only there. Use Xcode to open the printed directory's project. Sign an isolated Debug build under your own test ID on a disposable iPad. The harness runs automatically, never distribute it.
2. Keep foreground for 30 seconds with port 18767 free. Use Xcode Devices and Simulators to download only the test app container locally. Read tmp/hp-preview-check/results.txt and verify it ends with the final thermal reading and has no FAILED marker. Do not publish the container. Inspect images for personal data. Restore the normal build.
3. Record Git revision, toolchain, device model, OS build, physicalMemory, power source, ambient conditions and thermal state. Repeat cold and warm separately. Compare time on identical configs. Use Instruments Allocations and Time Profiler for wall-clock overhead at 2, 5 and 30 second sampling. Compare with monitoring disabled in a disposable harness.

### Pending physical measurements

- For SFTP use the [verified client flow](../README.md#test-each-service), an isolated writable grant and verified host key. Generate a fresh 1 MiB file with `dd if=/dev/urandom of=input bs=1048576 count=1`. Time separate OpenSSH sftp batches with `/usr/bin/time -p` for put and get. Use distinct remote names. Verify with `cmp input output`, remove test files and revoke. Report five trials in MiB/s including handshake, RTT, client, network and failures. Existing physical transfers measured correctness only.
- For an hour-long foreground run sample thermal state, process footprint, request errors and recovery timestamps every 30 seconds. Stop on critical heat. Separately interrupt Wi-Fi and verify stale grants fail after recovery. The host soak above is the only extended evidence.
- No equivalent native and guest workload yet. Never equate the fixed Linux syscall diagnostic with native prediction. No wattage data. Use a calibrated external meter with battery state and screen brightness controlled for electrical measurements.
