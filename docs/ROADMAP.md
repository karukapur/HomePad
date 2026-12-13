# Earlier validation and milestones

See [current checkpoint](IMPLEMENTATION_STATUS.md) for all advanced work after these historical milestones.

1. Signed iPad launch and dashboard LAN access verified. Verify file transfers separately. Repeat stop/start 30 times in Instruments, record memory and energy over an hour with concurrent clients, check that event storage stays bounded. Verify screen lock, background, Wi-Fi changes and thermal behavior. Establish TLS trust and bounded sessions before sensitive services.
2. Verify picker grants, revocation, multi-GB interrupted transfers and peak memory on hardware. Assess WebDAV again after TLS and evaluate writable external provider coordination.
3. Verify multiple site ports, browser routing, redeployment and dashboard shutdown on iPad hardware.
4. On 2026-12-13 the user verified a manual MicroPython run on a physical iPad running iPadOS 26.5.2. The Mac dashboard showed device readings, the correct squares of 1 through 5 and a previous completed run. Scheduling, cancellation, timeout and expiry passed on macOS. A temporary physical iPad test on loopback also verified two scheduled MicroPython results one minute apart and a runaway loop timeout. Still check manual cancellation, expiry and background revocation on hardware. Profile memory over repeated runs.
5. Remote connectivity reviewed. Optional dashboard peer restriction implemented and host-tested. No live Tailscale pairing was available. HTTPS, VPN, SSH, SFTP and desktop compatibility remain unavailable. See [reuse decisions](REUSE_DECISIONS.md).
6. Catalogue integrated with six capability categories and live state. Chrome verified filtering and navigation. The iPad loopback check confirmed bundled HTML and overview capability data.
7. All eight advanced areas assessed. Foreground automation and direct media playback integrated. A temporary iPad loopback check verified partial media reads and denial after revocation. Verify sustained playback on physical Wi-Fi. AI, database serving, emulation, cluster management, webcam and desktop integration are deferred.
