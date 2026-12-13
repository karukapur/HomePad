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
