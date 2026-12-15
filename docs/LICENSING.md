# Source preview scope · 2026-12-15

Release the reviewed source tree only. The original working repository, old sanitized copy, earlier IPAs, training weights, alternate engines and screenshot archives are outside this assessment. Historical evidence below does not license those builds. See [GPLv3 sections 1, 4–6 and 10](../LICENSE), [notices](../THIRD_PARTY.md), [dependency pins](DEPENDENCIES.md) and [Apache compatibility](https://www.apache.org/licenses/GPL-compatibility.html).

## Excluded runtime

The archived npm package @micropython/micropython-webassembly-pyscript 1.27.0 declares MIT. Cached tarball SHA-512 matches the npm record and both incorporated files were byte-identical. HomePad added a WebKit worker bootstrap, CSP, deadline, size limits and a Swift adapter outside those files. Local Node inspection of sys.implementation and help('modules') confirmed the pyscript WebAssembly port, version 1.27.0, JS with Emscripten and MPY 774. Embedded diagnostics include Clang 22 and the December 10 build date. The [release commit](https://github.com/micropython/micropython/commit/78ff170de9e32c79db6e64d3e33d2bd60002bdcd) is the upstream v1.27.0 reference. The registry record published December 9 has no gitHead. The exact npm producer commit, library pin and toolchain cannot be proved from those labels. Do not equate the tag with a verified binary build.

|Historical input|SHA-256|
|---|---|
|micropython.mjs|c2be87e7ba24e3b47d133022b009a66bff07f4720aa23d816d216ef8cc47014c|
|micropython.wasm|06338c955b03c5700aa0069015d3e392d76836ef8e2ce25bedbe59b88ccd373c|

The [port Makefile](https://github.com/micropython/micropython/blob/v1.27.0/ports/webassembly/Makefile) combines core, extmod, shared C, JS and frozen inputs. Built-ins observed include re, deflate, hashlib, framebuf, js, jsffi, json and vfs. Frozen paths include abc, asyncio, base64, binascii, collections/defaultdict, copy, datetime, fnmatch, functools, gzip, hmac, html, inspect, io, itertools, locale, logging, operator, os/path, pathlib, stat, string, tarfile/write, types, unittest, uu and zlib.

- [Core notice](https://github.com/micropython/micropython/blob/v1.27.0/LICENSE) is MIT with exceptions. Keep copyright, permission and disclaimer. re1.5 is BSD-3-Clause and uzlib is Zlib in the inventory. Preserve BSD attribution, terms and disclaimer, avoid endorsement and mark altered Zlib source. Validate selected implementations against link inputs. Presence of a module alone cannot identify the linked provider.
- [micropython-lib](https://github.com/micropython/micropython-lib/blob/master/LICENSE) uses per-module terms including PSF and MIT. Require individual module metadata and copyright notices at the exact submodule revision, including modification summaries where required. [Emscripten](https://github.com/emscripten-core/emscripten/blob/main/LICENSE) offers MIT or NCSA for its own code. Verify emitted libc and compiler support separately. The package license alone cannot resolve these obligations.
- **Excluded** from this source history and builds. No generated JS, WASM, adapter, runtime acquisition step or functional Python control. Do not restore it until source, frozen manifest, nested notices and link inputs are independently verified. A new audited build is preferable to reverse engineering a supplier archive. Device utilities and schedules remain.

## Included material

- Homedroid 122e8da GPLv3 adapted HTML, themes, CSS, tests and catalogue data. Preserve attribution, change dates and full license. All 74 symbol paths are newly authored within dashboard.html, using the existing IDs. The old sprite and screenshots including historical copies were filtered out. The original wordmark and sample are editable sources. No app-icon pack, external fonts or upstream module logos. No marketing clearance implied.
- FlyingFox, FlyingSocks and selected Citadel sources use MIT. The seven pinned Apple packages use Apache-2.0 with applicable Swift exceptions. Top-level licenses matched the local notices. Preserve bundled notices including llhttp. Darwin uses platform crypto. System SDKs are installed separately. No Apple SDK distribution. Check final binary link changes and any extra distribution conditions independently.
- Original synthetic Linear.mlmodel has its training source in scripts/train-demo.swift. Linear.hpmlx is editable numeric data. No downloaded weights. Optional LinuxRunner, MLX and llama.cpp build recipes are not prebuilt components. Do not distribute those variants on this audit.
- The source tree supplies the preferred form for changes, package pins, patches, tests, build and installation scripts, notices and GPL text. Do not publish historic working branches. Binary distribution additionally requires matching source for non-system linked code, modifications, notices and applicable installation information with equivalent access. See SOURCE_BUILD.md. Do not attach test IPAs, dependency caches, provisioning data or SDKs. Channel terms, including App Store restrictions, require separate review.

### Xcode runtime boundary

The unsigned IPA additionally embeds Frameworks/libswiftCompatibilitySpan.dylib. SHA-256 d8a3dfa8ee9099c3cf302ae555fdb0c630be719f190758280eb8345efce2d624 matched Xcode 27.2's swift-6.2/iphoneos toolchain file. It is absent from the source-only preview and supplied locally by Xcode on rebuild. The dependency SBOM covers SwiftPM products and fixtures. Verify the applicable Xcode redistributable terms, Swift runtime exceptions and distribution channel separately before public binary conveyance. This kit supplies the GPL application, modifications and pinned linked package sources. No distribution of Apple tooling is authorized here.

Review the [Swift license](https://www.swift.org/LICENSE.txt) and the relevant [Apple distribution agreements](https://developer.apple.com/support/terms/) for the actual signer and delivery route before any binary release.
