# Release decisions · December 15, 2026

HomePad 0.1.0-alpha.1 remains a private developer preview. No hosted changes authorized.

|Gate|Decision|Evidence and conditions|
|---|---|---|
|Private developer testing|PASS|Owner-controlled host checks and disposable Xcode lab only. Clean base 20 XCTest, local optional GGUF and Chrome 21, two Node, four Python, unsigned generic iOS and clean Release. Prior physical Xcode evidence only. Leave the working installation untouched.|
|Public source publication|BLOCKED|Personal email remediated in the isolated copy. Embedded WASM distribution inputs, sprite rights, name review, security settings and explicit publication approval still outstanding.|
|Public IPA distribution|BLOCKED|Requires source clearance, corresponding source rebuild, independent security verification, actual signing, expiry, refresh, upgrade, data retention, Safari and physical soak results.|
|Public marketing launch|BLOCKED|Working name conflicts, no final identity, no validated fresh-user journey and no cleared public artifact. No release claims or promotional launch.|

## Hardened candidate

Unsigned generic Xcode 27.2 Release built from sanitized de09e051d50d87e3125f82962c8713941d506147. Later release documentation and review tools do not change this artifact. ZIP, arm64, iOS 16, neutral bundle ID, no profile, signature or home path, dashboard byte comparison and SHA256SUMS passed. Gitleaks found no matches in unpacked Payload. Base host 20 XCTest passed on that same clean source. No new simulator or device test. No fresh-user, provisioning or reliability sign-off. Keep the previous IPA isolated.

|Local file|SHA-256|
|---|---|
|HomePad.ipa|7fa6abd61362c7dc9565bf52eb437940fe97c99e4c4cb761a22b71016489e37d|
|HomePad-source-de09e05.zip|1e8ac3b07cc58a9b41d6f0865327bbbb369285d51bd102260c84ad43c9ba6fae|
|HomePad.cdx.json|7c5034546eeaa2157df61e560c8de5f0dbbb7df6a9a7ec64142d04d2beb9a6b5|

See [security changes](SECURITY_REVIEW.md), [licensing](LICENSING.md), [owner test guide](TESTER.md), [Chrome reproduction and soak plan](RELIABILITY.md) and [rename inventory](BRANDING.md). The browser harness reproduced a wrong-target click. Physical transfers still need independent confirmation.

## Historical alpha inventory before hardening

|Area|Status|
|---|---|
|Base|iPad-only arm64, minimum iPadOS 16. Foreground SwiftUI control panel, browser/API, metrics and log history, file sharing, browser media, static sites, foreground commands and MicroPython. [Architecture](ARCHITECTURE.md) and [limits](PLATFORM_LIMITATIONS.md).|
|Hardware verified|iPad13,4 only. Signed launch, loopback HTTP, exact-peer HTTPS and Android cellular tailnet, standard SSH/SFTP, sealed SQLite, isolated Keychain, rear camera, scalar and single remote worker. Some tests used disposable setup. [Matrix](COMPATIBILITY_MATRIX.md).|
|Optional|Locally built llama.cpp, MLX 17+ and one-shot LinuxRunner diagnostic have separate device evidence. No signed distribution of these variants.|
|Unverified or absent|No iPadOS 16 hardware or simulator result, multi-iPad orchestration, general Linux hosting, shell, background server, package manager or verified user-signed IPA install.|
|Reliability|Earlier TLS response truncation fixed and retested. One instrumented Chrome download timed out, unchanged clean retry passed. Immediate launch after the second restore was denied once and succeeded on retry. Root causes unresolved. See [benchmark limits](BENCHMARKS.md).|

- 0279de9 host with synthetic GGUF passed 20 XCTest, two Node and four Python tests. Clean clone with Chrome passed 19 base XCTest on retry. Separate disposable clock patch and standard-client SSH/SFTP tests passed.
- 9534f5e clean clone, Xcode 27.2 (27B52), unsigned generic Release. 19 XCTest with HTTPS, two Node and four Python tests passed. No simulator or hosted CI run. Two physical review runs used the earlier app code and a local signing configuration. They do not validate installation of the packaged IPA.
- Unsigned 9534f5e archive SHA-256 `a55a488b4a696f05a89ee05dce1450edb3977cebba89b7b5a612a712d77d11f4`. Verified arm64, minimum OS, bundle ID, no signing profile or executable signature, no local home paths, ZIP integrity and SHA256SUMS. Reject earlier unstripped output from 08e6756. Rebuild from the approved publication revision. Hashes may vary with Xcode and timestamps.

## Original repository privacy assessment

Gitleaks 8.30.1 scanned all 51 initial reachable commits with no matches. Reviewed historical file names, largest blobs, signing settings, addresses, credential fixtures and author metadata separately. The sole local author identity includes a personal email. The working project contains a personal team and bundle ID. The committed project uses a neutral identifier and automatic signing. Keep local edits unstaged. Never push this history without an explicit identity decision. No rewrite of the working repository was performed. See the isolated copy below.

The broader directory scan flagged 15,851 matches under ignored build trees, predominantly repeated upstream cryptographic test vectors and workflow fixtures. It skipped files over 8 MB and is not a clearance of caches. Never distribute those trees. The reviewed source uses synthetic private and shared IP literals, throwaway passwords and ephemeral test keys. Upstream contributor contacts are attribution. No live credential was identified in tracked material. No rotation performed. If a real credential is discovered, stop and obtain owner approval for revocation and any history cleanup. Repeat scans on the exact Git export and unpacked Payload. Keep private captures, logs and developer directories out of archives.

## Initial license review

The project [GPLv3 text](../LICENSE) matched pinned Homedroid byte for byte. The [notices](../THIRD_PARTY.md), [source manifest](DEPENDENCIES.md) and [upstream map](UPSTREAM_AUDIT.md) record changes and revisions. Preserve original credit, modification dates, warranty text, licenses and access to corresponding source. License compatibility assessment follows the [GPL text](https://www.gnu.org/licenses/gpl-3.0.html) and [Apache guidance](https://apache.org/licenses/GPL-compatibility.html). Obtain distribution review before relying on it.

|Source|Use and disposition|
|---|---|
|Homedroid 122e8da, GPLv3|Direct adapted HTML, CSS, inline SVG, themes, formatters, catalogue pairs, file/site views and tests. No Android modules, logos, APKs or fonts. Supervisor behavior is architectural reference. Confirm any independent sprite rights before release.|
|FlyingFox/FlyingSocks and Citadel, MIT|SwiftPM HTTP library plus adapted range logic. Extracted Citadel v3 message files and helpers only. Pinned checkout and original Orlandos notice checked. Preserve both MIT notices.|
|Apple Swift packages|Seven locked packages including NIO SSH and Crypto. Apache-2.0 with applicable Swift exceptions. License and NOTICE bundle includes supplemental llhttp MIT text. Recheck linked transitive files when changing variant.|
|MicroPython 1.27.0|Both JS and WASM matched the cached npm tarball against the recorded SHA-512. Preserve MIT and Emscripten notices. Verify matching source, toolchain build inputs and nested runtime terms before binary distribution.|
|Local models and optional engines|Synthetic Linear fixtures only. Separate model and conversion rights for external weights. LinuxRunner GPLv3 with iOS terms, derived from iSH via ios-linuxkit, is directly built and patched only for the optional diagnostic. MLX and llama components have separate permissive notices. No optional binary clearance.|
|Documentation and tools|App-window captures and local Chrome fixture, original wordmark. No camera frames. Preserve dashboard attribution. Playwright, Gitleaks, FFmpeg and build tools are local tooling. No SDK redistribution.|

For binaries stage the complete matching HomePad source, build and installation scripts, exact linked dependency sources including modifications and notices, and applicable installation information. Test a rebuild from the offered material. Provide equivalent access alongside binaries under GPLv3 section 6 and preserve it for recipients. A lockfile, SBOM or automatic GitHub source ZIP alone does not satisfy this review. Check signing restrictions, downstream rights and channel terms separately. No conclusion about App Store compatibility.

## Identity screen

An existing [homelab dashboard](https://github.com/finish06/homepad) also uses the name and gethomepad.dev. A [property management app](https://apps.apple.com/fr/app/homepad-app/id6443623665) and [homepad.com](https://www.homepad.com/en/company/about) are in use. A [Swiss mark index entry 631938](https://www.markenmeldungen.ch/marke.cfm?id=631938&marke=homepad) merits official status and class review. Apple's [HomePod trademark](https://www.apple.com/legal/intellectual-property/trademark/appletmlist.html) is close in sound and spelling. Do not imply affiliation. Domain availability, priority and legal clearance remain unresolved. Check official registries in target markets and decide on a name before promotion. No rename or domain registration performed.

## Publication checklist

- [ ] Approve identity, contributor contact, public repository name, branding and author metadata. Review source export, notices, fixtures and media. Resolve remaining rights questions.
- [ ] Configure private vulnerability reporting, secret scanning, push protection, dependency graph, Dependabot alerts and protected main with required reviews and checks. Test reporting and hosted CI. No signing secrets in Actions.
- [ ] Close high risks in [security review](SECURITY_REVIEW.md). Verify TLS failure, grants, shutdown, service interruption and repeat transfers on the candidate. Test camera denial without capturing anyone.
- [ ] Validate clean signed install on another environment, seven-day refresh and in-place upgrade with disposable data. Test any advertised sideload flow. Verify installation after symbol stripping.
- [ ] Rebuild the exact tag, verify notices, corresponding source, SBOM, hashes and release notes. Keep optional variants outside this release. Obtain explicit approval separately for publication and binary upload.

## Publication copy and archive controls

Never push from the original checkout. A private Git bundle of all branches and tags before hardening verified at f654b7d. The working Xcode edits are preserved separately and excluded from commits. Keep both outside all shared archives. There was one local branch and no tags. All 54 original author and committer pairs used the same personal address. Future commits use the repository-local approved noreply address. No upstream contents, names, credits, dates or messages should change.

From the private checkout use git-filter-repo 2.47.0 and Gitleaks 8.30.1. Choose a fresh private directory for every rehearsal. The branch-only clone excludes remote and tool refs. No push, tag or working repository rewrite is part of this procedure.

```sh
set -eu
umask 077
PRIVATE=$(mktemp -d "$PWD/.build/review.XXXXXXXX")
git bundle create "$PRIVATE/original.bundle" --branches --tags
git bundle verify "$PRIVATE/original.bundle"
python3 scripts/publication-copy.py "$PRIVATE/public"
cd "$PRIVATE/public"
git fsck --full
git log --all --format='%ae %ce' | sort | uniq -c
git archive --format=tar HEAD > "$PRIVATE/export.tar"
mkdir "$PRIVATE/export"
tar -xf "$PRIVATE/export.tar" -C "$PRIVATE/export"
gitleaks dir --redact "$PRIVATE/export"
```

The script checks every commit byte against the expected email substitution and parent map, then scans history. Keep .git/filter-repo/commit-map private. Original abbreviated IDs in historical documents and messages refer to the old history. The old 9534f5e alpha maps to aa0ce7a7022e82a7b10c4aa9264e4065d364e50b. The hardened 480776d maps to de09e051d50d87e3125f82962c8713941d506147. Regenerate binary manifests and signatures on any new release commit. If tags or other branches appear, stop for a separate mapping and re-signing plan. Do not publish backups, local clones, patches with personal settings, CI caches, device material or test artifacts.

## Exact commands after separate approval only

Run from the verified sanitized checkout only, after all applicable gates pass. Require an approved repository slug and the independently reviewed full sanitized tip. Inspect the owner and ensure the destination is new. This first block creates a private external repository and pushes only main. It requires explicit approval even when private.

```sh
set -eu
: "${SLUG:?approved repository name}" "${REVIEWED_TIP:?approved full commit}"
test "$(git rev-parse HEAD)" = "$REVIEWED_TIP"
test "$(git branch --show-current)" = main
test -z "$(git remote)"
test -z "$(git status --porcelain)"
test "$(git config user.email)" = '88827502+karukapur@users.noreply.github.com'
gitleaks git --redact --log-opts="--all --full-history"
OWNER=$(gh api user --jq .login)
REPO="$OWNER/$SLUG"
gh repo create "$REPO" --private --source=. --remote=origin
git push origin refs/heads/main:refs/heads/main
```

Enable the security and branch controls above, check hosted CI and review public author identity and release wording. Only after explicit public source and tag approval, in the same shell, run

```sh
test "$(git rev-parse HEAD)" = "$REVIEWED_TIP"
gh repo edit "$REPO" --visibility public --accept-visibility-change-consequences
TAG=v0.1.0-alpha.1
git tag -a "$TAG" "$REVIEWED_TIP" -m "HomePad developer preview"
git push origin "refs/tags/$TAG"
gh release create "$TAG" --verify-tag --draft --prerelease --title "HomePad 0.1.0-alpha.1" --notes-file docs/RELEASE_NOTES.md
```

For source only skip the next block. For a separately approved binary draft build from the tag and complete [distribution review](LICENSING.md). Require a fully reviewed CorrespondingSource.tar.gz in the distribution directory that matches this exact build. Never substitute the staging directory or the HomePad-only archive.

```sh
test "$(git rev-parse "$TAG^{commit}")" = "$(git rev-parse HEAD)"
bash scripts/package-ipa.sh
(
  cd .build/distribution
  test "$(head -1 revision.txt)" = "$REVIEWED_TIP"
  shasum -a 256 -c SHA256SUMS
  test -s CorrespondingSource.tar.gz
  shasum -a 256 CorrespondingSource.tar.gz > CorrespondingSource.sha256
  gh release upload "$TAG" HomePad.ipa HomePad.ipa.sha256 HomePad.cdx.json SHA256SUMS Package.resolved LICENSE THIRD_PARTY.md DEPENDENCIES.md revision.txt CorrespondingSource.tar.gz CorrespondingSource.sha256
)
```

After final approval to publish the reviewed draft, run `gh release edit "$TAG" --draft=false --prerelease`. Do not silently add binaries to a published source-only tag.
