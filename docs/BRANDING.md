# PadDock naming and compatibility

PadDock is the current project, app, Xcode scheme and package prefix. The icon uses the tablet and play symbol from the [wordmark](media/wordmark.svg). The public repository was renamed in place on December 16, 2026. The [source alpha](https://github.com/karukapur/PadDock/releases/tag/v0.1.0-alpha.1) predates the rename.

## Existing installations

Keep the same signing team and effective bundle ID when updating. See [upgrade precautions](INSTALL.md#upgrade-without-losing-data). No storage migration is needed. The following strings remain intentional.

|Area|Compatibility requirement|
|---|---|
|Signing|Keep `org.homepad.localserver` and the isolated `org.homepad.isolatedtest.a17c9b` defaults. Local signing overrides stay private.|
|Keychain and TLS|Keep the `HomePad.` services for `https`, `dashboard`, `database`, `ssh`, `server.identity.v1` and test `fixture.` accounts. Isolated builds use `HomePad.Test.`. This preserves credential lookup, host keys and the saved certificate identity.|
|Storage|PadDock Files maps to `HomePad Files`. Preserve the same prefix on Websites, SFTP and Databases, the `.homepad-` upload cleanup prefix and the authenticated database context `HomePad.SQLite.1.`.|
|Clients|Keep SSH/SFTP login `homepad`, Basic realm `HomePad`, and `X-HomePad-` headers Key, Confirm, Script-Key and Code. Browser preferences still use the upstream key.|
|Testing and diagnostics|Preserve `HOMEPAD_*` environment variables, `HomePadTestRevision`, `org.homepad.profile`, fixture filenames and the fixed Linux guest hostname. Rebuild the optional Linux framework as PadDockLinux with the current script.|
|Historical records|The original private checkout, audit paths, checksums, QA archive names, tester steps and tagged sources retain their original names. See [source reproduction](SOURCE_BUILD.md) and [private test guide](TESTER.md).|

## Preliminary name check

SMK-Link marketed the [PadDock 10 iPad stand](https://www.officedepot.com/a/products/819454/PadDock-10-Stand-for-iPad/). Its spelling and iPad audience overlap. A [US PADDOCK registration index](https://furm.com/trademarks/paddock-97010837) lists educational services. This preliminary screen does not establish trademark clearance. Review relevant markets and classes before promotion.
