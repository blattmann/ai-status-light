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
2. Add the project files to `~/esphome`.
3. Flash the D1 Mini over USB.
4. Connect it to your 2.4 GHz Wi‑Fi.
5. Run the OS setup launcher and select the profile.
6. Test the light manually and then with Copilot.

## Root setup launcher names

- `Setup macOS.command`
- `Setup Windows.bat`
- `Setup Linux.sh`

## Manual test commands

```sh
ai-status-light red
aio-status-light yellow
ai-status-light green
ai-status-light off
```

## More details

- [Full project guide](docs/README.md)

## Home Assistant availability

AI Status Light works with ESPHome's native Home Assistant discovery and also continues to work standalone without Home Assistant.

## License and contribution links

- [MIT License](LICENSE)
- [Contributing guide](docs/README.md#contributing)
- [Project guide](docs/README.md)

<p align="right"><a href="#readme-top">↑ Back to top</a></p>
