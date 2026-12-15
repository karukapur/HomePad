# Build and test HomePad

For a first install, follow the [Xcode guide](INSTALL.md). Run commands from the repository root. The optional builds below are separate experiments. Use the [HTTPS setup](GUIDE.md#set-up-https) for remote access.

## Build

Use a Mac with full Xcode, Swift 6.2 or later and iOS platform support. Tested with Xcode 27.2 and Swift 6.4.2. Minimum iPadOS 16 for SwiftUI NavigationSplitView and Swift Charts. SwiftPM fetches the pinned dependencies on first build. No bootstrap needed.

From the checkout root run

```sh
sh scripts/test-https.sh
node --test scripts/dashboard.test.cjs
xcodebuild -project HomePad.xcodeproj -scheme HomePad -destination 'generic/platform=iOS' -derivedDataPath .build/ipad CODE_SIGNING_ALLOWED=NO build
open HomePad.xcodeproj
```

The host tests use OpenSSL 3. See [contributor setup](../CONTRIBUTING.md). Node 20+ is only needed for the dashboard checks. The generic build is unsigned and cannot be installed directly.

## Verification scope

The unsigned iPadOS build and macOS loopback XCTest suite passed. Host checks cover listener policy, authentication, dashboard delivery, rejected paths and writes, 16 concurrent requests, status JSON, shutdown and restart. Node checks cover theme tokens and dashboard rendering against a minimal DOM fixture. No simulator runtime was installed. The developer confirmed a signed launch on an iPad. Chrome and the authenticated status API reached the physical iPad over Wi-Fi. File transfers have been checked on macOS loopback with a 16 MiB plus three byte round trip and a separate Chrome workflow. The user confirmed a 4.5 MB iPad upload. Physical downloads, picker behavior, memory under multi-GB transfers and reconnect still require device testing. Static sites were verified on loopback with two concurrent listeners and a Chrome folder deployment. On a physical iPad, the sample site rendered over Wi-Fi and both index.html and style.css matched the Mac originals byte for byte.

Optional real-browser test with Google Chrome installed

```sh
qa=$(mktemp -d)
npm install --prefix "$qa" --ignore-scripts playwright-core@1.56.1
NODE_PATH="$qa/node_modules" HOMEPAD_BROWSER_TEST=1 swift test
```

See [architecture](ARCHITECTURE.md), [API](API_COMPATIBILITY.md), [limits](PLATFORM_LIMITATIONS.md), [audit](UPSTREAM_AUDIT.md), [reuse decisions](REUSE_DECISIONS.md), [dependencies](DEPENDENCIES.md) and [roadmap](ROADMAP.md).

## Unsigned iPad IPA

On an Apple silicon Mac with the full Xcode toolchain selected, run `bash scripts/package-ipa.sh` from a Git checkout. The script archives the committed sources at HEAD, uses the committed SwiftPM lockfile and builds the base Release variant for iPadOS 16+. It excludes local engines and workstation signing changes. Check `cd .build/distribution && shasum -a 256 -c HomePad.ipa.sha256`. [User-side signing](INSTALL.md) remains unverified. The manual workflow runs the same build and retains an artifact in Actions only when explicitly dispatched. No releases or automatic uploads on push. Reproducibility here means traceable sources and build steps. Toolchain differences and ZIP timestamps can change the hash.

## Optional local text generation

On an Apple silicon development Mac with Xcode, Git and CMake, run `bash scripts/build-llama.sh` from the project root before opening Xcode. It fetches pinned source and builds a local static XCFramework. Reopen the project and resolve packages after adding or moving the framework. A clean checkout builds without it. No trained weights ship with HomePad.

For a reproducible smoke test, use a Python environment with the pinned source tree’s gguf-py requirements installed. Run these commands from the checkout.

```sh
PYTHONPATH="$PWD/.build/llama/source/gguf-py" python3 scripts/make-gguf-fixture.py /tmp/homepad-test.gguf
HP_GGUF=/tmp/homepad-test.gguf sh scripts/test-https.sh
shasum -a 256 /tmp/homepad-test.gguf
```

Transfer the fixture to Files. Follow the [HTTPS guide](GUIDE.md#set-up-https). In **Local AI**, paste the 64-character digest, select context 512 and choose that GGUF. In **Private services**, enter the temporary code, use prompt `hello`, temperature 0 and 8 tokens. Generate, then unload. Repeat with CPU only turned off to request Metal. Expect meaningless output from these random weights. For real use verify the license and obtain the digest independently from the publisher. Only open trusted single-file text decoders. Native parsers run inside HomePad and malformed or oversized models can terminate it.

## Optional MLX scalar inference

With Xcode and its Metal toolchain installed, run `bash scripts/prepare-mlx.sh`. Open the printed disposable project, select your development team and sign for iPadOS 17 or later. This variant is separate from the iOS 16 base and the local GGUF build. Start HTTPS, select Load MLX dense demo and predict with `{"x":-7}` in Private services. Expect y = -13. The CPU toggle controls the MLX device preference. The worker API accepts the same inputs.

To import a trusted dense network, use the JSON layout in HomePad/Core/Models/Linear.hpmlx. The file contains ordered input and output names and 1–8 layers. Each layer stores flat float32 weights in input-major order and one bias per output. Hidden layers use ReLU and the final layer is linear. Maximum 1 MiB, 64 named inputs and outputs, 256 units per layer. This adapter covers dense inference only. Language model generation uses the separate llama.cpp variant.

## Optional LinuxRunner diagnostic

On Apple silicon install Meson and Ninja, then run these from the project root with an unused checkout path.

```sh
git clone https://github.com/mxhm11cr/LinuxRunner.git .build/LinuxRunner
git -C .build/LinuxRunner checkout --detach f97a5264a55344002222c26d5fa8732aac3c6f6c
bash scripts/build-linux.sh .build/LinuxRunner
```

Reopen Xcode and build for a physical iPad. Start HTTPS and choose **Run fixed Linux guest once**. A passing result requires the embedded ARM64 ELF to check its guest PID and Linux uname and return status 42. The dashboard displays the result. Relaunch for a new boot. This build cannot accept guest binaries, run a shell or host guest services. Move LocalEngines/HomePadLinux.xcframework outside LocalEngines and re-resolve packages for a simulator build.
