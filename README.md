<a id="readme-top"></a>

# AI Status Light for VS Code Copilot

[← Full guide](docs/README.md)

AI Status Light turns a D1 Mini ESP8266 with a three-color traffic-light module into a local Wi‑Fi status display for GitHub Copilot. The light indicates whether the agent is waiting for input, working, finished, or idle, and it can be controlled from the built-in dashboard or from the local command-line clients.

![AI Status Light demo](./assets/AI-Status-Light-Mobile.gif)

## Status meanings

- Red: needs you / input required
- Yellow: working
- Green: done / finished
- Off: idle / no active status

## Main features

- Local ESPHome-based traffic-light device
- Browser dashboard with live status updates
- Manual control for red, yellow, green, and off
- Optional Home Assistant discovery via ESPHome native API
- macOS, Windows, and Linux command-line clients
- VS Code Copilot hook integration for automatic status changes

## Supported hardware and operating systems

- Hardware: Wemos/LOLIN D1 Mini (ESP8266), optional traffic-light module
- Operating systems: macOS, Windows, Linux

## First-time setup overview

1. Install ESPHome Device Builder.
2. Run the [standard installer](installers/README.md) for your platform to prepare the ESPHome files.
3. Flash the D1 Mini over USB with the updated firmware.
4. Connect it to your 2.4 GHz Wi‑Fi.
5. Run `ai-status-light refresh-ip` and `ai-status-light doctor` in a new terminal.
6. Test the light manually and then with Copilot.

Setup syncs the dashboard files, generates profile YAML, backs up older YAML, and refreshes the selected profile’s fallback IP when the light responds. It preserves the rest of the profile and your Wi-Fi credentials. Rebuild and install the ESPHome firmware to apply YAML or dashboard updates.

## Standard installation

| Platform | Installer | How to start setup |
| --- | --- | --- |
| Windows | `AI-Status-Light-<version>-Windows.exe` | Open the executable and follow the setup wizard. |
| macOS 11+ on Intel or Apple silicon | `AI-Status-Light-<version>-macOS.dmg` | Drag **AI Status Light Setup** into **Applications**, then open it from there. |
| Debian and Ubuntu | `ai-status-light_<version>_all.deb` | Install the package, then open **AI Status Light Setup** from the applications menu. |

[Download the installers](installers/README.md), read the [platform setup instructions](docs/README.md#install-on-macos), or see the [installer build guide](packaging/README.md) for package builds and signing. The source launchers also work for other Linux distributions and for setup directly from a checkout.

### Advanced setup from source

- `Setup macOS.command`
- `Setup Windows.bat`
- `Setup Linux.sh`

## Connect an external traffic-light module

This external traffic-light board is optional and not required. You can install, configure, and test the project using only the D1 Mini's built-in LED.

| Traffic-light board | D1 Mini | ESP8266 GPIO |
| --- | --- | --- |
| GND | G/GND | GND |
| R | D5 | GPIO14 |
| Y | D6 | GPIO12 |
| G | D7 | GPIO13 |

## Test the lights manually
You can use the buttons in the dashboard to test the status lights and/or turn lights off.

Terminal/Powershell commands (work across macOS, Windows, and Linux):

```sh
ai-status-light red
ai-status-light yellow
ai-status-light green
ai-status-light off
```

## Installer behavior

Each setup launcher:

- syncs the current dashboard CSS and JavaScript into the user ESPHome folder
- generates complete profile-specific YAML files from the current firmware template
- uses the matching profile config in each generated YAML file
- backs up an existing YAML before replacing it
- preserves profile settings and `secrets.yaml` while refreshing the selected profile’s verified fallback IP
- prepares ESPHome files for first-time flashing or firmware updates

If ESPHome still shows an old YAML or an old dashboard, rerun the setup launcher, then rebuild and reinstall the firmware before testing again.

## More details

- [Full project guide](docs/README.md)

## Home Assistant availability

AI Status Light works with ESPHome's native Home Assistant discovery and also continues to work standalone without Home Assistant.

## License and contribution links

- [MIT License](LICENSE)
- [Contributing guide](docs/README.md#contributing)
- [Project guide](docs/README.md)

<p align="right"><a href="#readme-top">↑ Back to top</a></p>
