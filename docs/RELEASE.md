# HomePad source developer preview · release gates · December 15, 2026

|Gate|Decision|Scope and evidence|
|---|---|---|
|Private testing|PASS|Only the two separate HomePad Test archives described in TESTER.md. User-side signing and effective device identity still need verification.|
|Public source publication|PASS|Only the reviewed filtered source preview, with attribution, notices, GPL text, editable artwork, source, tests, build recipes and pinned dependency references. No runtime payloads, capture archives, optional engine binaries or IPA. Approval to publish has not been granted.|
|Public binary distribution|BLOCKED|Independent review, effective signer and entitlement checks, clean final build installation, elapsed refresh and upgrade, memory and thermal trials, actual Safari and channel-specific runtime redistribution review outstanding.|
|Public marketing launch|BLOCKED|Working name conflicts and no cleared launch identity. Device and new-user claims remain unverified.|

The source gate is an engineering assessment under GPLv3, not a legal opinion or permission to publish. Sections 4 and 5 cover source conveyance. A source preview can be shared under those terms without first proving sideloading, optional runtimes or continuous operation. Do not imply a public binary is ready. Keep the provisional name descriptive, avoid affiliation claims and use a neutral repository slug. See [licensing](LICENSING.md), [build instructions](SOURCE_BUILD.md), [review brief](INDEPENDENT_REVIEW.md), [manual tests](TESTER.md) and [reliability](RELIABILITY.md).

## Candidate evidence

The isolated release history preserves original credit and commit messages, substitutes only the approved email in personal metadata, and omits unverified WebAssembly, generated JS, older symbols and historical screenshots. Earlier commit references in audit documents predate this filtering. The private original, original IPA, pre-filter clones and bundles must not be published. No tags transferred. Never push from the original checkout or an earlier sanitized copy.

Unsigned QA revision 874767019dc23b242099bb545d4bb71ef724a2c4 passed the base and test generic iOS builds. The separately supplied matching source kit includes that application tree and all eight pinned Swift dependency trees. Rebuild with Xcode 27.2 and repository cache disabled resolved all dependencies locally. Repacked Test resources and parsed plists match, while executable bytes differ. No deterministic binary claim. Host suite including Chrome and offline WKWebView passed 19 XCTest cases, two dashboard tests and eight Python cases. No independent review, simulator, live camera, AltStore installation, physical soak or Safari browser result. No external repository or release created.

The private Test pair differs in CFBundleVersion only. Same executable and other files in both archives. It verifies packaging inputs and supports a same-code upgrade rehearsal. It does not establish isolation or persistence on a re-signed device. Do not install the base archive on the working iPad.
## Identity screen

An existing [homelab dashboard](https://github.com/finish06/homepad) also uses the name and gethomepad.dev. A [property management app](https://apps.apple.com/fr/app/homepad-app/id6443623665) and [homepad.com](https://www.homepad.com/en/company/about) are in use. A [Swiss mark index entry 631938](https://www.markenmeldungen.ch/marke.cfm?id=631938&marke=homepad) merits official status and class review. Apple's [HomePod trademark](https://www.apple.com/legal/intellectual-property/trademark/appletmlist.html) is close in sound and spelling. Do not imply affiliation. Domain availability, priority and legal clearance remain unresolved. Check official registries in target markets and decide on a name before promotion. No rename or domain registration performed.

## Source publication commands · only after separate explicit approval

Use only the final isolated release repository or a new clone of its checked bundle. Compare the reviewed SHA from the private handoff and verify the source archive against its independently retained checksum. Install GitHub CLI and Gitleaks first. No signing credentials in the repository. These commands require an authorized owner, repository name and approval for external creation and push. Set REVIEWED_TIP to the supplied full commit and SLUG to the approved neutral name.

```sh
set -eu
: "${REVIEWED_TIP:?set reviewed commit}" "${SLUG:?set approved slug}"
test "$(git rev-parse HEAD)" = "$REVIEWED_TIP"
test "$(git branch --show-current)" = main
test -z "$(git remote)"
test -z "$(git status --porcelain)"
test "$(git config user.email)" = '88827502+karukapur@users.noreply.github.com'
git fsck --full
gitleaks git --redact --log-opts="--all --full-history"
OWNER=$(gh api user --jq .login)
REPO="$OWNER/$SLUG"
TAG=v0.1.0-alpha.1
gh repo create "$REPO" --private --source=. --remote=origin
git push origin refs/heads/main:refs/heads/main
```

Review the resulting file tree privately. Enable private vulnerability reporting, secret scanning, push protection, dependency alerts and protected main. Keep manual binary CI disabled. Verify the repository and release notes omit unsupported claims. After separate authorization for public visibility and source tagging, continue in the same shell.

```sh
test "$(git rev-parse HEAD)" = "$REVIEWED_TIP"
test "$(git ls-remote origin refs/heads/main | cut -f1)" = "$REVIEWED_TIP"
git tag -a "$TAG" "$REVIEWED_TIP" -m "HomePad source developer preview"
git push origin "refs/tags/$TAG"
gh repo edit "$REPO" --visibility public --accept-visibility-change-consequences
gh release create "$TAG" --verify-tag --draft --prerelease --title "HomePad source developer preview" --notes-file docs/RELEASE_NOTES.md
```

Only after reviewing and explicitly approving the source-only draft run `gh release edit "$TAG" --draft=false --prerelease`. No IPA or private QA attachment is authorized.
