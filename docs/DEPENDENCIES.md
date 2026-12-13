# Source manifest

See [notices](../THIRD_PARTY.md) for pinned repository URLs and terms. The full Homedroid history can be recovered with git clone https://github.com/sudiptacmd/homedroid followed by git checkout 122e8da16694f19eadca675f9478f63242351218. Keep the independent Android history outside the iPad build. Selectively extract app/src/main/assets/dashboard.html into HomePad/Core/Dashboard, retaining CSS, icons, theme initialization, shell and formatters. Replace Android views, login and polling with read-only iPad views. Adapt tests/dashboard-prefs.test.cjs for the reduced theme surface. No external module artwork, APK payloads or runtime images. SwiftPM resolves FlyingFox including FlyingSocks at the exact revision in Package.swift for HTTP and socket handling. No patches. The Files view additionally adapts Homedroid’s toolbar, table, breadcrumb links, file kinds, sorting, and XHR progress handling from the same pinned dashboard. Changes include a temporary file code, one-use download tickets, single root and empty-folder deletion.

Optional test-only [playwright-core 1.56.1](https://github.com/microsoft/playwright/tree/v1.56.1), Apache-2.0, drives a locally installed Chrome. Unmodified, installed outside the checkout and never shipped in the app. Apple SDK frameworks are system dependencies.

The Websites tab adapts Homedroid's dashboard.html deployments navigation and depList grid at the pinned revision. It replaces archive/build controls with a static folder uploader and static routing controls. FlyingFox FileHTTPHandler is reused unchanged. The host restricts methods, paths, media types and cache policy.

## MicroPython

In a temporary directory run `npm pack --ignore-scripts @micropython/micropython-webassembly-pyscript@1.27.0`. The archive integrity is `sha512-DnXx4EqxgkeaFESrS3uKrL7mLMk4mRTd0mMzaOd3HUSiZUOAE7t11uLnjf3ftF87N2xm4knHnWEKcVK4IYIUDA==`. Copy package/micropython.mjs and package/micropython.wasm unchanged into HomePad/Core/Runtime. Include [upstream license](https://github.com/micropython/micropython/blob/v1.27.0/LICENSE) and [Emscripten notice](https://github.com/emscripten-core/emscripten/blob/main/LICENSE). SwiftPM copies this directory only into the app resources. No npm runtime, network fetch, custom JIT entitlement or interpreter on the client. Recheck WebKit compatibility and licenses before updating.

The catalogue copies only the 21 id and name pairs from app/src/main/assets/apps.json at the Homedroid revision above. The dashboard adapts the modApps grid and modules icon. No recipes, images or package managers are included.

Media uses the pinned FlyingFox HTTP types and adapts the FileHTTPHandler single-range behavior locally for the NAS store. Upstream remains unmodified. Playback uses the browser's built-in media decoder.
