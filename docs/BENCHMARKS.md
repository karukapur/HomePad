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
