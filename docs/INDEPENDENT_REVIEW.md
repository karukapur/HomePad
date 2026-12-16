# Reviewer brief · independent decision requested

This package contains implementation-team evidence only. No independent sign-off exists. Review the enclosed source offline on an isolated Mac and use synthetic data. The test variant is generated from the same app code by scripts/test-variant.py. Treat the instrumentation as a separate review surface. No testing of production accounts, existing installations, public endpoints or camera capture.

## Trust boundaries

Read ARCHITECTURE.md, THREAT_MODEL.md, SECURITY_ARCHITECTURE.md, SECURITY_REVIEW.md and API_COMPATIBILITY.md. Trace each permission from physical consent through request, disk or framework operation and revocation. The native foreground controller issues grants. Network.framework accepts one exact peer and terminates TLS. FlyingFox runs behind a private Unix socket. Basic is per request, with a separate credential for workers. Private grants and file tickets add authorization. SSH uses its own approved key. Static content on separate TLS ports has no login and is for public material only. The app cannot establish that a shared IP really belongs to a VPN.

## Reproduction

In the extracted root use macOS 15+, Xcode 27.2 (Swift 6.4.2), OpenSSL 3, Node 20+, Python 3.10+ and standard macOS ssh, sftp and curl. SwiftPM needs pinned package access on first run. Keep LocalEngines absent. Use a separate test account and temporary directory. Never submit generated identities, traces or raw logs.

```sh
sh scripts/test-https.sh
node --test scripts/dashboard.test.cjs
python3 scripts/test-tailnet-client.py
python3 scripts/test-soak.py
```

Run individual negative suites with `sh scripts/test-https.sh --filter SecureTests`, substituting the class name below. The wrapper creates a one-day loopback identity and removes its temporary directory. Inspect the expectations and repeat them independently before relying on them. Test counts describe this base configuration only.

|Suite and source under PadDock|Prior exposure and expected denials|
|---|---|
|ServerTests, Core/Server.swift and App/PadDock.swift|Former LAN HTTP and username shortcut. Remote cleartext construction and weak starts fail. Wrong credentials get 401, changed credentials revoke old login. Check legacy preferences and launch argument on disposable upgrade.|
|SecureTests, Core/SecureGateway.swift and Worker.swift|Previously unbounded request head and insufficient server identity checks. Wrong IP, untrusted certificate and wrong worker pin fail. Check counters, fragmented heads, bad framing, over-limit bodies, wrong origin, expired and revoked grants.|
|WebsiteTests and SecureTests, Core/Websites.swift|Former unrestricted LAN site ports. Deny wrong origin, missing writable grant, unsafe paths and unauthorized deployment. A stopped listener must remain stopped on restart. Confirm another peer cannot read public site content.|
|FileTests, Core/FileShare.swift, FileStore.swift and Playback.swift|Reject traversal, hidden files, links, overwrite, ticket reuse and writes on read-only grants. Check open transfers and playback after revocation.|
|ScriptTests, Core/Scripts.swift|Missing, wrong and expired grant, wrong origin, interpreter requests, concurrent schedules and oversized commands fail. No shell or Python engine in this subset.|
|SSHTests, Core/SSH.swift and SFTP.swift|Unknown keys, unsupported exec, traversal and read-only changes fail. Check peer, channel quotas and key rotation.|
|DatabaseTests, Core/Database.swift and App/Platform.swift|Tampered or wrong-context snapshots and prohibited writes fail. Check device-only secrets and locked-device behavior. Valid earlier backups can still roll back data.|
|InferenceTests, SecureTests and CameraTests, Core/Inference.swift and Camera.swift|Check low-headroom admission, input constraints and grant removal. Only synthetic images. Native model parsing can allocate before schema validation.|

## Reviewer-owned checks

Verify admission limits against actual simultaneous slow connections on a disposable listener, including release of slots after cancellation. Check CFNetwork and FlyingFox agree on framing during reuse. Verify password rotation, grant loss during active work, interruption, thermal and disk-full behavior, VPN rebind, SSH cleanup, peer address reassignment, expired certificates, test container separation and removal of old weak settings. Check app signing and actual effective permissions independently. Identify any sensitive data retained in browser history or diagnostics. No raw personal data in findings.

Report the exact source revision and variant, OS and tool versions, reviewer identity, each case with observed and expected result, severity, affected paths, remediation recommendation and retest. Mark unexecuted cases pending. Provide a separate recommendation for the source and binary gates. Report privately under SECURITY.md.
