# HomePad source developer preview · release gates · December 15, 2026

|Gate|Decision|Scope and evidence|
|---|---|---|
|Private testing|PASS|Only the two separate HomePad Test archives described in TESTER.md. User-side signing and effective device identity still need verification.|
|Public source publication|PASS|Only the reviewed filtered source preview, with attribution, notices, GPL text, editable artwork, source, tests, build recipes and pinned dependency references. No runtime payloads, capture archives, optional engine binaries or IPA.|
|Public binary distribution|BLOCKED|Independent review, effective signer and entitlement checks, clean final build installation, elapsed refresh and upgrade, memory and thermal trials, actual Safari and channel-specific runtime redistribution review outstanding.|
|Public marketing launch|BLOCKED|Working name conflicts and no cleared launch identity. Device and new-user claims remain unverified.|

The source gate is an engineering assessment under GPLv3, not a legal opinion or permission to publish. Sections 4 and 5 cover source conveyance. A source preview can be shared under those terms without first proving sideloading, optional runtimes or continuous operation. Do not imply a public binary is ready. Keep the provisional name descriptive, avoid affiliation claims. See [licensing](LICENSING.md), [build instructions](SOURCE_BUILD.md), [review brief](INDEPENDENT_REVIEW.md), [manual tests](TESTER.md) and [reliability](RELIABILITY.md).

## Candidate evidence

The isolated release history preserves original credit and commit messages, substitutes only the approved email in personal metadata, and omits unverified WebAssembly, generated JS, older symbols and historical screenshots. Earlier commit references in audit documents predate this filtering. The private original, original IPA, pre-filter clones and bundles must not be published. No tags transferred. Never push from the original checkout or an earlier sanitized copy.

Unsigned QA revision 874767019dc23b242099bb545d4bb71ef724a2c4 passed the base and test generic iOS builds. The separately supplied matching source kit includes that application tree and all eight pinned Swift dependency trees. Rebuild with Xcode 27.2 and repository cache disabled resolved all dependencies locally. Repacked Test resources and parsed plists match, while executable bytes differ. No deterministic binary claim. Host suite including Chrome and offline WKWebView passed 19 XCTest cases, two dashboard tests and eight Python cases. No independent review, simulator, live camera, AltStore installation, physical soak or Safari browser result.

The private Test pair differs in CFBundleVersion only. Same executable and other files in both archives. It verifies packaging inputs and supports a same-code upgrade rehearsal. It does not establish isolation or persistence on a re-signed device. Do not install the base archive on the working iPad.
## Identity screen

An existing [homelab dashboard](https://github.com/finish06/homepad) also uses the name and gethomepad.dev. A [property management app](https://apps.apple.com/fr/app/homepad-app/id6443623665) and [homepad.com](https://www.homepad.com/en/company/about) are in use. A [Swiss mark index entry 631938](https://www.markenmeldungen.ch/marke.cfm?id=631938&marke=homepad) merits official status and class review. Apple's [HomePod trademark](https://www.apple.com/legal/intellectual-property/trademark/appletmlist.html) is close in sound and spelling. Do not imply affiliation. Domain availability, priority and legal clearance remain unresolved. Check official registries in target markets and decide on a name before promotion. No rename or domain registration performed.

## Source prerelease

Use the [HomePad tag](https://github.com/karukapur/HomePad/releases/tag/v0.1.0-alpha.1) and [Xcode instructions](INSTALL.md). GitHub generates the source archives from the tag. Private QA archives, signing material and compiled apps are excluded. Retain the filtered history when contributing.
