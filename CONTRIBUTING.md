# Contributing to HomePad

Choose a task from the [issue guide](docs/ISSUES.md) or [open issues](https://github.com/karukapur/HomePad/issues). Comment on the issue before starting. Use [Discussions](https://github.com/karukapur/HomePad/discussions) for setup questions and design proposals. Open a pull request against `main` and link the issue.

Read the [architecture](docs/ARCHITECTURE.md) and [service tutorial](docs/SERVICE_DEVELOPMENT.md). Read the [code of conduct](CODE_OF_CONDUCT.md). Report security problems [privately](SECURITY.md).

Use a Mac, Xcode with iOS support, Swift 6.2+, OpenSSL 3, Python 3.10+, Node 20+ and OpenSSH. Start without optional engines. If necessary put Homebrew OpenSSL first on PATH. Branch from a fresh clone of `main`. If you have an earlier private checkout, reapply individual reviewed changes in the new clone. Never merge the earlier history. Use a GitHub noreply address and check both author and committer before pushing. Preserve the iPadOS 16 base and keep signing settings local.

```sh
sh scripts/test-https.sh
node --test scripts/dashboard.test.cjs
python3 scripts/test-tailnet-client.py
python3 scripts/check-dependencies.py
xcodebuild -project HomePad.xcodeproj -scheme HomePad -destination generic/platform=iOS -derivedDataPath .build/ipad CODE_SIGNING_ALLOWED=NO build
git diff --check
```

For Chrome coverage install playwright-core@1.56.1 in a disposable directory, set NODE_PATH to its node_modules and rerun the first command with HOMEPAD_BROWSER_TEST=1. Use synthetic files only. See [benchmarks](docs/BENCHMARKS.md) for device testing. Never post raw diagnostics.

Before a feature, follow [AGENTS.md](AGENTS.md). Inspect pinned Homedroid, then LinuxRunner for advanced work, installed packages, Apple SDKs and independent alternatives. Document revisions, paths, license compatibility, estimated integration versus new work, tests and lifetime cost in [reuse decisions](docs/REUSE_DECISIONS.md). Preserve attribution and source, update both lockfiles, notices, dependency inventory and optional variant pins. Obtain separate model rights. Do not import unknown assets.

Submit a small reviewable change with its failure case, tests, user impact, rollback and evidence split by platform. Update the compatibility matrix and implementation status. Reviewers check lifecycle isolation, denial and stale grants, memory bounds, log redaction, accessibility, notices and CI before merge. Use explicit staging. Never commit signing, camera frames, addresses, local engines or model weights. Contributions must be yours to submit under GPLv3 or documented compatible terms.
