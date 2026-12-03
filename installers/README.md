# AI Status Light installers

| Platform | Download | Setup |
| --- | --- | --- |
| Windows | [AI-Status-Light-0.4.0-Windows.exe](AI-Status-Light-0.4.0-Windows.exe) | Open the setup wizard under your own account. |
| Debian / Ubuntu | [ai-status-light_0.4.0_all.deb](ai-status-light_0.4.0_all.deb) | Install with your package manager, then open **AI Status Light Setup** from the applications menu. |
| macOS | [AI-Status-Light-0.4.0-macOS-preview.dmg](AI-Status-Light-0.4.0-macOS-preview.dmg) | Open the DMG, drag **AI Status Light Setup** onto **Applications**, then open the copied app. If Gatekeeper blocks the preview, use [macOS setup from source](../docs/README.md#advanced-macos-setup). |

See the build logs for [Windows and Linux](https://github.com/blattmann/ai-status-light/actions/runs/47173484368) and the [macOS preview](https://github.com/blattmann/ai-status-light/actions/runs/47180021552). The Windows installer is unsigned. The macOS disk image uses an ad hoc app signature for test builds. See the [installer build guide](../packaging/README.md) for signing and local build commands.

The installers configure the host client and prepare ESPHome files. First-time device flashing still uses ESPHome Device Builder. After setup, run **ai-status-light doctor** to check the installed configuration.
