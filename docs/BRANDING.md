# Working name inventory

HomePad stays unchanged. The release checklist records possible collisions. Before any approved rename, generate a fresh manifest from the reviewed Git tree, including binary names and media which text search misses.

```sh
git grep -il homepad HEAD --
git ls-tree -r --name-only HEAD | grep -Ei 'homepad|media/|icon|logo|xcassets|workflow'
git grep -inE 'PRODUCT_NAME|CFBundleDisplayName|CFBundleName|APPICON|MARKETING_VERSION' HEAD --
```

- App display name inherits PRODUCT_NAME in HomePad.xcodeproj/project.pbxproj. Review generated Info.plist, HomePad/Info.plist purpose strings, SwiftUI labels, navigation, alerts, monitor and storage copy. No tracked AppIcon catalog. Check the built icon, launch screen, SpringBoard display and future icon artwork separately.
- Web surfaces include Core/Dashboard/dashboard.html title, navigation, brand text, downloads and messages, example HTML, example patch, Basic realm, help output and runtime runner labels. Keep upstream credits.
- README, root project policies, security, contribution files, all docs, historical screen captures and tour GIF, wordmark SVG and release notes. Preserve historical evidence with dated captions. Regenerate current screenshots with disposable data.
- Package.swift, target names, modules, imports, tests, CI, shell and Python tools, optional engine bridges, SBOM, archives, checksums, release tags and tester instructions. Prefer a display-only change first. No global search and replace.

Freeze the identifier and signing baseline before work. Preserve bundle ID, team, Keychain services/accounts/groups, entitlements, database binding, storage roots, preferences, SSH username/keys, HTTP headers and realm, browser storage keys, fixture variables, module names, paths and automation contracts unless separately approved with a migration. Review each match as display, historical, attribution or compatibility. Use a branch and an explicit allowlist. Compare built plists and entitlements privately. Exercise in-place upgrade and rollback on disposable data, checking remembered identity, SSH fingerprint, records, files, grants and scripts. Regenerate inventory, documentation, source, notices, binary and checksums together only after approval.
