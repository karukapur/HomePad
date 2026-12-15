# Notices

HomePad is GPL-3.0. The dashboard and portions of its tests derive from [Homedroid by sudiptacmd and contributors](https://github.com/sudiptacmd/homedroid/tree/122e8da16694f19eadca675f9478f63242351218), GPL-3.0, see LICENSE. Modified 2026-12-13 for HomePad. See docs/DEPENDENCIES.md for changes. Preserve notices and provide corresponding source including build files and changes when distributing binaries under GPLv3.

[FlyingFox and FlyingSocks](https://github.com/swhitty/FlyingFox/tree/d7eeb6778b281b9c5705f9855db51d287faae89e), copyright 2022 Simon Whitty, unmodified MIT dependency. Keep the [full permission and warranty notice](HomePad/Core/Dashboard/FlyingFox.txt) bundled. MIT is GPLv3 compatible.

The optional browser test uses unmodified [Playwright Core 1.56.1](https://github.com/microsoft/playwright/tree/v1.56.1), Apache-2.0, for Chrome automation. It is installed separately for tests only. See docs/DEPENDENCIES.md.

## Embedded runtime

HomePad bundles the unmodified [MicroPython WebAssembly PyScript package 1.27.0](https://www.npmjs.com/package/@micropython/micropython-webassembly-pyscript/v/1.27.0) from [MicroPython](https://github.com/micropython/micropython/tree/v1.27.0/ports/webassembly). Copyright 2013–2025 Damien P. George and contributors. See the [MIT license](HomePad/Core/Runtime/MicroPython-LICENSE) and [Emscripten notices](HomePad/Core/Runtime/Emscripten-LICENSE) distributed alongside the runtime. HomePad supplies its own worker bootstrap and Swift adapter. The Scripts view uses the existing Homedroid terminal icon and theme tokens under GPL-3.0.

The HomePad app catalogue adapts the pinned GPL-3.0 Homedroid apps.json identifiers and labels and dashboard.html module grid. HomePad replaces Android installers with local service links, capability filters and compatibility descriptions.

Media range responses adapt the pinned FlyingFox FileHTTPHandler.swift (MIT, Simon Whitty). HomePad uses bounded positional reads from the original authorized descriptor and validates single byte ranges including suffixes. The existing FlyingFox notice applies.

SSH uses unmodified Apple SwiftNIO SSH, SwiftNIO and transitive packages at the revisions in docs/DEPENDENCIES.md. Copyright Apple Inc. and participating project contributors. Apache-2.0 including applicable Swift exceptions. Retain [bundled license and notice texts](HomePad/Core/Dashboard/SSH-Licenses.txt). The restricted session adapter follows the NIOSSHServer channel setup pattern and replaces the example authentication, process execution and forwarding policy.

The SFTP adapter includes selected [Citadel sources](https://github.com/orlandos-nl/Citadel/tree/ae8562f895de06ccb86fdb1cbb65fd99c8976e12/Sources/Citadel), copyright 2022 Orlandos, MIT. Keep the [full notice](HomePad/Core/Dashboard/Citadel-LICENSE.txt). Adapted 2026-12-13 for NIOCore, bounded v3 messages and HomePad's filesystem. See docs/DEPENDENCIES.md.

### Optional llama.cpp

[ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp/tree/4a32c88fe947583bd873da67a441138944e690a8) including ggml and nlohmann JSON. MIT terms compatible with GPLv3. See [notices](HomePad/Core/Dashboard/Llama-LICENSE.txt). HomePad builds unmodified sources into an optional static Apple library and supplies a module map and Swift adapter. The upstream Python GGUF writer is only used for fixture generation. No pretrained model included.

### Optional MLX

[MLX Swift](https://github.com/ml-explore/mlx-swift/tree/5062160f61fc7e5d9e0612ad507f3b412085200b), MLX and mlx-c MIT. Includes upstream vendored fmt and nlohmann JSON MIT, PocketFFT BSD-3-Clause and metal-cpp Apache-2.0. Swift Numerics Apache-2.0 with runtime library exception. These permissive terms are compatible with GPLv3. See [notices](HomePad/Core/Dashboard/MLX-LICENSE.txt). Unmodified dependencies, HomePad adapter and original two-layer demo. No MLX LM dependencies.

### Optional LinuxRunner diagnostic

[LinuxRunner f97a5264a55344002222c26d5fa8732aac3c6f6c](https://github.com/mxhm11cr/LinuxRunner/tree/f97a5264a55344002222c26d5fa8732aac3c6f6c) derives from iSH through ios-linuxkit. GPLv3 with the upstream iOS distribution clarification. Compatible with HomePad GPLv3. See [upstream terms and credits](HomePad/Core/Dashboard/LinuxRunner-LICENSE.txt) and the project GPL text. The local build includes only the iSH, fakefs and interpreter Meson libraries, with signal initialization removed and guest syscall dispatch restricted. The bridge and fixed test ELF source are HomePad additions. No root image or upstream app, graphics, terminal or package bundle is distributed. Preserve complete corresponding source, local patches and relevant notices before any distribution of a linked binary.

The bundled SSH notices also preserve the MIT notice for llhttp (Fedor Indutny) from the pinned SwiftNIO tree. Linear.hpmlx is the project's synthetic dense demo. No pretrained weights are licensed by this repository. See [release review](docs/RELEASE.md) for source delivery gates.
