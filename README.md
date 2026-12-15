<p align="center">
  <img src="docs/media/wordmark.svg" width="360" alt="HomePad">
</p>

<h1 align="center">Your old iPad. Your new home server.</h1>

<p align="center">
  <a href="https://github.com/karukapur/HomePad/releases/tag/v0.1.0-alpha.1"><img src="docs/media/release.svg" alt="Release v0.1.0-alpha.1"></a>
  <a href="LICENSE"><img src="docs/media/license.svg" alt="License GPL-3.0"></a>
  <a href="docs/COMPATIBILITY_MATRIX.md"><img src="docs/media/ipados.svg" alt="iPadOS 16+"></a>
  <a href="docs/INSTALL.md"><img src="docs/media/jailbreak.svg" alt="No jailbreak required"></a>
</p>

<p align="center">
  <strong><a href="#demo">Demo</a> · <a href="#features">Features</a> · <a href="#installation">Installation</a> · <a href="#documentation">Documentation</a> · <a href="#contributing">Contributing</a></strong>
</p>

Turn a spare iPad into a place to share files, stream music or host a small website on your private network. Choose what to share on the iPad and open the dashboard in a browser on another device. The Mac can disconnect after installation.

![HomePad running on iPad in dark mode with five minutes of process CPU and memory readings](docs/media/overview.png)

> **[Source-only alpha](docs/INSTALL.md)** · Build with Xcode on a Mac. Free signing expires after **seven days**. Keep HomePad open in the **foreground**. Remote access is experimental. Use disposable data on a trusted private network and never expose HomePad to the internet.

## Demo

The iPad is your control panel. Start or stop services there, see how much storage is free and watch CPU and memory change as requests arrive. The web dashboard shows which tools are available and where to open them.

| On the iPad · Services | In the browser · App catalogue |
| --- | --- |
| [![Service status and controls](docs/media/services.png)](docs/media/services.png) | [![HomePad web dashboard showing file, media, website and command tools](docs/media/catalogue.png)](docs/media/catalogue.png) |
| **System Monitor** | **Storage and Files** |
| [![Five-minute CPU, memory and request history](docs/media/monitor.png)](docs/media/monitor.png) | [![Storage chart with used and available space](docs/media/storage.png)](docs/media/storage.png) |

Select a screenshot to enlarge it. The iPad views show a local test on an M1 iPad Pro. The browser view comes from Chrome on macOS using a local test server. [Walkthrough and FAQ](docs/DEMO.md)

## Features

| Status | What you can try |
| --- | --- |
| **Supported in the alpha** | Check uptime, review recent events and monitor resource use in the native app. Check server health in the browser. |
| **In development** | [Share files](docs/GUIDE.md#personal-nas), [stream media](docs/GUIDE.md#play-music-and-video), [host static sites](docs/GUIDE.md#host-your-first-website) and [schedule built-in commands](docs/GUIDE.md#scripts). |
| **Experimental** | Approve one HTTPS client, try Tailscale, use restricted SSH/SFTP, store encrypted SQLite records, share the rear camera or run Core ML predictions. [Service tests](docs/GUIDE.md#test-each-service) |
| **Optional builds** | Try llama.cpp text generation, MLX dense inference on iPadOS 17+ or a single-use LinuxRunner diagnostic. No pretrained weights included. [Build options](docs/BUILD.md) |

For a first project, try the [sample website](examples/hello-ipad). Upload the folder, start the site and open it from the approved computer. **Anyone at the approved IP can read a published site without signing in.** Stopping file sharing leaves the site running. Stop the site separately when you finish.

Switching away from HomePad stops the server. It has no general shell, guest package support, WebDAV or iPhone version. [Platform limits](docs/PLATFORM_LIMITATIONS.md)

## Installation

**[Follow the complete Xcode installation and troubleshooting guide →](docs/INSTALL.md)**

You’ll need an iPad running iPadOS 16 or later, a Mac with Xcode and an Apple Account. Testing so far includes an 11-inch iPad Pro (3rd generation, M1). Older devices and the minimum OS still need testing. There’s no App Store build, public IPA or verified AltStore install.

1. **Build on your Mac.** [Clone the release](docs/INSTALL.md#xcode-on-macos), open `HomePad.xcodeproj`, select your team and a unique bundle ID, then run on the iPad.
2. **Approve one computer.** In Remote Access, [set up HTTPS](docs/GUIDE.md#set-up-https) with a trusted certificate and the computer’s exact IPv4 address.
3. **Connect.** Hold **Start server** for five seconds. Open the displayed URL in a private browser window. Stop at any certificate warning. Sign in as `admin` with the password shown in **Security**.
4. **Check the connection.** Watch uptime advance, stop the server on the iPad and confirm the browser disconnects. Close the private window.

Using a free Personal Team? Run from Xcode again with the same team and bundle ID before day seven to refresh signing in place.

## Documentation

- [Operating guide](docs/GUIDE.md) · [Security](SECURITY.md) · [Device compatibility](docs/COMPATIBILITY_MATRIX.md)
- [Architecture](docs/ARCHITECTURE.md) · [API](docs/API_COMPATIBILITY.md) · [Build and test](docs/BUILD.md) · [Benchmarks](docs/BENCHMARKS.md)
- [Roadmap](ROADMAP.md) · [Release gates](docs/RELEASE.md) · [Changelog](CHANGELOG.md)

## Contributing

[Browse contribution issues](docs/ISSUES.md) or join [Discussions](https://github.com/karukapur/HomePad/discussions). Have an older iPad? A [compatibility report](https://github.com/karukapur/HomePad/issues/4) with the model, OS version and results of your first connection would help. Leave out addresses, credentials and device identifiers. Read the [contributing guide](CONTRIBUTING.md) before opening a pull request.

## Credits and license

HomePad adapts dashboard assets, catalogue entries and tests from [HomeDroid](https://github.com/sudiptacmd/homedroid). The optional interpreter builds from [LinuxRunner](https://github.com/mxhm11cr/LinuxRunner). Distributed under the [GNU GPL version 3](LICENSE). See [third-party credits and licenses](THIRD_PARTY.md).
