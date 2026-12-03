# Build AI Status Light installers

## Automatic builds and publishing

[Build installers](../.github/workflows/build-installers.yml) runs automatically when a pull request is opened or updated with changes to the workflow, packaging, firmware, or setup scripts. It uses the version in [VERSION](VERSION). To build on demand, open **Actions → Build installers → Run workflow** and enter a version such as **0.4.0**.

Each successful run uploads one downloadable artifact per platform. Publishing those files as a GitHub Release or updating the checked-in [installer downloads](../installers/README.md) is a separate step.

## Build locally

Build locally from the repository root using the command for your platform.

| Package | Build command | Requirements |
| --- | --- | --- |
| Windows EXE | `sh packaging/build.sh windows 0.4.0` | NSIS available as `makensis` on Linux or in a Unix-compatible shell |
| macOS DMG | `sh packaging/build.sh macos 0.4.0` | macOS and Xcode command-line tools |
| Debian package | `sh packaging/build.sh linux 0.4.0` | Linux with `dpkg-deb` |

Packages appear in `dist/`. Pass an output directory as the third argument to use a different location.

## Installation behavior

- **Windows.** The wizard runs the existing PowerShell installer for the current account. Setup uses Windows PowerShell and runs without requesting administrator privileges.
- **macOS.** Drag the universal setup app onto the **Applications** shortcut in the DMG, then open the copied app to run the existing installer in Terminal. It supports macOS 11 and later, with Python 3 available on the Mac. If Python is missing, choose **Python.org installer (default)** to open the [official macOS installer page](https://www.python.org/downloads/macos/), or choose **Homebrew (advanced)** to install Python with `brew install python`. Homebrew is a command-line package manager for installing and updating Mac software. Setup asks before running the command and links to the [Homebrew installation guide](https://brew.sh/) if Homebrew is unavailable. After using the Python.org installer, reopen setup. The mounted disk image can be ejected after setup finishes.
- **Linux.** Installing the Debian package makes the setup launcher available system-wide. On Debian or Ubuntu, installing with `sudo apt install ./ai-status-light_<version>_all.deb` lets APT resolve Python and curl dependencies. Opening it from the applications menu or running `ai-status-light-setup` configures the current user's home directory. On other distributions, use `Setup Linux.sh` with Python 3 and curl available.

Each package uses the same setup script as the source download. These installers set up the host client, VS Code hooks and ESPHome files. Use ESPHome Device Builder to flash new devices or update firmware. Existing profiles and Wi-Fi secrets are kept. Setup may refresh the selected light's verified fallback IP.

## Release signing

The Windows build is unsigned. Windows SmartScreen or managed PC policies may restrict it. Sign the EXE with Authenticode before distributing a signed release.

### macOS release builds

The default build creates a `-preview.dmg` with an ad hoc signature for local testing and CI. Gatekeeper can block the downloaded app. Users can run the [source setup](../docs/README.md#advanced-macos-setup) while a notarized installer is unavailable.

On a Mac with a Developer ID Application certificate and its private key in Keychain, create a notarytool Keychain profile by running `xcrun notarytool store-credentials AIStatusLight` and following the prompts. Then build the installer from the repository root:

```sh
MACOS_SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
  MACOS_NOTARY_PROFILE="AIStatusLight" \
  sh packaging/build.sh macos 0.4.0
```

This signs the app with the hardened runtime, signs the DMG, submits it to Apple, and staples and validates the accepted ticket. The build writes the DMG to the output directory after those checks pass. Keep signing credentials in Keychain.

- [Windows SmartScreen reputation](https://learn.microsoft.com/windows/apps/package-and-deploy/smartscreen-reputation)
- [Apple packaging and notarization](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution)
