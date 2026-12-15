# First release assessment · December 15, 2026

**Hold publication.** Candidate 0.1.0-alpha.1 is a developer preview. Local build and test checks passed. Public source needs a privacy and name decision. Public binaries also need security, licensing, installation and reliability sign-off. No remote changes were made.

## Inventory and verification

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

## Repository privacy

Gitleaks 8.30.1 scanned all 51 initial reachable commits with no matches. Reviewed historical file names, largest blobs, signing settings, addresses, credential fixtures and author metadata separately. The sole local author identity includes a personal email. The working project contains a personal team and bundle ID. The committed project uses a neutral identifier and automatic signing. Keep local edits unstaged. Never push this history without an explicit identity decision. No rewrite was performed.

The broader directory scan flagged 15,851 matches under ignored build trees, predominantly repeated upstream cryptographic test vectors and workflow fixtures. It skipped files over 8 MB and is not a clearance of caches. Never distribute those trees. The reviewed source uses synthetic private and shared IP literals, throwaway passwords and ephemeral test keys. Upstream contributor contacts are attribution. No live credential was identified in tracked material. No rotation performed. If a real credential is discovered, stop and obtain owner approval for revocation and any history cleanup. Repeat scans on the exact Git export and unpacked Payload. Keep private captures, logs and developer directories out of archives.

## License review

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

## Commands after approval only

The following path creates a **new snapshot repository** from the approved tracked tree to avoid exposing existing personal metadata. It preserves the original local repository unchanged. Obtain approval for this history choice and retain upstream attribution. Install GitHub CLI, authenticate locally, and set NAME and EMAIL to the approved public author name and verified GitHub noreply email. Use a new empty destination. The initial whitespace check excludes only the unchanged Emscripten notice to preserve upstream formatting. See the GitHub CLI manuals for [creation](https://cli.github.com/manual/gh_repo_create), [visibility](https://cli.github.com/manual/gh_repo_edit) and [release drafts](https://cli.github.com/manual/gh_release_create). Run from the reviewed checkout.

```sh
set -eu
: "${NAME:?set public author name}" "${EMAIL:?set public noreply email}"
OWNER=$(gh api user --jq .login)
REPO="$OWNER/homepad"
DEST=$(mktemp -d)
git archive HEAD > "$DEST/source.tar"
mkdir "$DEST/public"
tar -xf "$DEST/source.tar" -C "$DEST/public"
cd "$DEST/public"
gitleaks dir --redact .
git init -b main
git config user.name "$NAME"
git config user.email "$EMAIL"
git add --all
git diff --cached --check -- . ':!HomePad/Core/Runtime/Emscripten-LICENSE'
git commit -m "HomePad developer preview with upstream notices"
gitleaks git --redact --log-opts="--all --full-history"
gh repo create "$REPO" --private --source=. --remote=origin --push --description "A native-first, open-source personal server for iPadOS"
gh repo edit "$REPO" --add-topic ipados --add-topic swiftui --add-topic self-hosted --add-topic sftp
```

Pause in the new checkout. Configure the safeguards above, review CI and confirm explicit public approval. Only then make the repository public and prepare a source-only prerelease.

```sh
gh repo edit "$REPO" --visibility public --accept-visibility-change-consequences
git tag -a v0.1.0-alpha.1 -m "HomePad developer preview"
git push origin refs/tags/v0.1.0-alpha.1
gh release create v0.1.0-alpha.1 --verify-tag --draft --prerelease --title "HomePad 0.1.0-alpha.1" --notes-file docs/RELEASE_NOTES.md
```

Review the draft, replace unreleased wording and verify public security settings again. Only after release approval run `gh release edit v0.1.0-alpha.1 --draft=false --prerelease`. These commands deliberately attach no binary. After separate binary clearance, build from that tag with `bash scripts/package-ipa.sh`, verify SHA256SUMS and place the reviewed source bundle in the distribution directory as CorrespondingSource.tar.gz. Before publishing the draft run the following from the new checkout.

```sh
cd .build/distribution
shasum -a 256 -c SHA256SUMS
shasum -a 256 CorrespondingSource.tar.gz > CorrespondingSource.sha256
gh release upload v0.1.0-alpha.1 HomePad.ipa HomePad.ipa.sha256 HomePad.cdx.json SHA256SUMS Package.resolved LICENSE THIRD_PARTY.md DEPENDENCIES.md revision.txt CorrespondingSource.tar.gz CorrespondingSource.sha256
```
