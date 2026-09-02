# AI Status Light for VS Code Copilot

Turn a Wemos/LOLIN D1 Mini (ESP8266) and a three-color traffic-light module into
a Wi-Fi status display for the VS Code Copilot coding agent.

The light changes automatically when Copilot starts or finishes a turn. A local
web dashboard provides manual controls, a live traffic-light graphic, matching
page colors, configurable text, and a favicon that follows the current state.
The device works on the local network and does not require Home Assistant or a
cloud service.

![AI Status Light demo](./assets/AI-Status-Light-Mobile.gif)

## How it works

```mermaid
flowchart LR
    A["VS Code Copilot agent"] --> B["User-level lifecycle hook"]
    B --> C["Local status client"]
    C -->|"HTTP over local Wi-Fi"| D["D1 Mini running ESPHome"]
    D --> E["Dashboard and status lights"]
```

The hook runs only on the developer's computer. It sends a small HTTP request
directly to the D1 Mini on the local network. There is no cloud relay, user
account, Home Assistant installation, or permanent USB connection.

## What the states mean

| State | Meaning | Physical output | Built-in D1 Mini LED |
| --- | --- | --- | --- |
| Red | The agent needs attention, input, or confirmation | Red lamp on | Two short flashes every two seconds |
| Yellow | The agent is working | Yellow lamp blinks | Half-second blink |
| Green | The agent finished | Green lamp stays on | Solid |
| Off | Status cleared | All lamps off | Off |

VS Code currently provides reliable `UserPromptSubmit` and `Stop` lifecycle
events, so the included hook sets yellow when a prompt is submitted and green
when the agent stops. There is not yet a reliable VS Code hook specifically for
every permission or input prompt. Red is therefore available from the dashboard
and command-line client but is not automatically assigned to an inaccurate
event.

> [!IMPORTANT]
> VS Code agent hooks are still evolving. Event availability and timing can
> differ between VS Code and GitHub Copilot versions, operating systems, agent
> modes, and organization policies. This project currently relies on
> `UserPromptSubmit` and `Stop`; test both events after upgrading VS Code or the
> Copilot extension.

## Compatibility

### Operating systems

| Operating system | Firmware setup | Hook installer | Status |
| --- | --- | --- | --- |
| macOS | ESPHome Device Builder and USB/Web Serial | `scripts/mac/install.sh` | Supported and tested |
| Windows | ESPHome Device Builder and USB/Web Serial | `scripts/windows/install.ps1` | Supported and tested; admin rights are not required for the hook client |
| Linux | ESPHome Device Builder and USB/Web Serial | `scripts/linux/install.sh` | Supported by the included installer; serial access may require membership in `dialout` |

### Editors and agents

| Environment | Automatic status | Notes |
| --- | --- | --- |
| VS Code with GitHub Copilot agent mode | Yellow on prompt, green on stop | Primary supported integration |
| VS Code without enabled agent hooks | No | Dashboard and command-line controls still work |
| Copilot permission/input prompts | Not reliably automatic | Use red from the dashboard or command-line client |
| Other editors and coding agents | Not included yet | Can integrate by calling the same local HTTP endpoints |

### Boards

| Board | Status | Notes |
| --- | --- | --- |
| Wemos/LOLIN D1 Mini (ESP8266) | Supported and tested | Primary target |
| Compatible ESP8266 D1 Mini clones | Usually compatible | A CH340 or CP210x USB driver may be required |
| ESP32 family | Not currently supported | Requires a different ESPHome board configuration and pin mapping |

## Requirements

### Hardware

- [Wemos/LOLIN D1 Mini with an ESP8266](https://amzn.to/4cqwiPN)
- USB **data cable** (Important: charge-only cables cannot be used for flashing)
  - [USB-A to Micro-USB](https://amzn.to/4i8R1vh)
  - [USB-C to Micro-USB](https://amzn.to/4yaCy6C)
- Computer running macOS, Windows, or Linux
- 2.4 GHz Wi-Fi network
- Optional [three-color traffic-light module](https://amzn.to/4yeJT50) for the external lights

> **Affiliate disclosure:** As an Amazon Associate, I earn from qualifying purchases. This does not increase your price.

You can complete the entire software setup before connecting the external
traffic light. The D1 Mini's built-in blue LED simulates every status.

Download the project's release ZIP and extract it before starting. If using
Git, clone the repository and keep the directory intact; the relative locations
of `firmware`, `dashboard`, `hooks`, and `scripts` are used by the installers.

### Software

- [ESPHome Device Builder](https://esphome.io/install/) to compile and install
  the firmware
- [Visual Studio Code](https://code.visualstudio.com/)
- [GitHub Copilot](https://github.com/features/copilot) with agent mode
- Chrome or Edge is recommended for the first USB installation because it
  supports Web Serial

ESPHome Device Builder is available as a desktop application for macOS,
Windows, and Linux. It includes the required Python environment and compiler;
Arduino IDE is not needed.

Useful official documentation:

- [Install ESPHome](https://esphome.io/install/)
- [ESPHome getting started guide](https://esphome.io/install/getting-started/)
- [ESPHome Web](https://web.esphome.io/), for installing an already compiled
  `.bin` file
- [VS Code agent hooks](https://code.visualstudio.com/docs/agent-customization/hooks)
- [VS Code hook reference](https://code.visualstudio.com/docs/agents/reference/hooks-reference)

## Project contents

```text
ai-status-light/
├── firmware/
│   ├── ai-status-light.yaml
│   ├── ai-status-light.config.json
│   └── dashboard/
│       ├── ai-status-light-dashboard.css
│       └── ai-status-light-dashboard.js
├── hooks/
│   ├── linux/traffic-light.json
│   ├── mac/traffic-light.json
│   └── windows/traffic-light.json
└── scripts/
    ├── linux/
    ├── mac/
    └── windows/
```

The firmware configuration works on macOS, Windows, and Linux. The operating
system only changes how the local Copilot hook client is installed.

## Configuration reference

Edit `ai-status-light.config.json` before compiling the firmware:

```json
{
  "device_name": "ai-status-light",
  "friendly_name": "AI Status Light",
  "fallback_ap_name": "AI Status Light Setup",
  "fallback_ap_password": "setup-light",
  "hostname": "ai-status-light.local",
  "fallback_ip": "",
  "page_title": "AI Status Light",
  "dashboard_name": "AI Status Light"
}
```

### `device_name`

The ESPHome network/device identifier. Use lowercase letters, numbers, and
hyphens only. Changing it changes the device's default `.local` address. For a
second light, use a unique value such as `ai-light-work`.

### `friendly_name`

The human-readable name shown in ESPHome Device Builder and device logs. Spaces
and capitalization are allowed.

### `fallback_ap_name`

The temporary Wi-Fi network broadcast by the D1 Mini when it does not yet have
working Wi-Fi credentials. Connect to this network during first-time setup or
when moving the light to another Wi-Fi network.

### `fallback_ap_password`

Password for the temporary setup network. It must contain at least eight
characters. Change the default before distributing or permanently deploying a
device.

### `hostname`

The first address used by the computer-side client. It normally matches
`device_name` plus `.local`, for example `ai-light-mac.local`. Do not include
`http://` or a trailing slash.

### `fallback_ip`

The numeric LAN address tried automatically if `.local` name resolution fails.
Do not include `http://`. Because router-assigned addresses can change, reserve
this address for the D1 Mini in your router's DHCP settings when possible.
Leave it as an empty string if you do not want an IP fallback.

### `page_title`

Text displayed in the browser tab for the device dashboard. This value is
compiled into the firmware, so changing it requires another firmware install.

### `dashboard_name`

Text displayed above the traffic-light graphic. This value is also compiled
into the firmware and requires another install after a change.

The dashboard favicon is generated automatically. It shows a miniature traffic
light and follows the live red, yellow, green, or off state.

## Installation

The complete installation has five steps:

1. Install ESPHome Device Builder.
2. Copy the firmware files into ESPHome's configuration folder.
3. Initialize and flash the new D1 Mini once over USB.
4. Join its temporary setup network and provision 2.4 GHz Wi-Fi.
5. Run the installer for your operating system and enable VS Code hooks.

All commands below are intended to be copied exactly from the extracted
project's root directory unless a step says otherwise.

### 1. Install ESPHome Device Builder

Download the desktop application from the official
[ESPHome installation page](https://esphome.io/install/).

#### macOS

1. Choose Apple Silicon or Intel on the ESPHome download page.
2. Open the downloaded `.dmg`.
3. Drag **ESPHome Device Builder** into Applications.
4. Open the application and approve the macOS security prompt if it appears.
5. Device Builder opens at <http://localhost:6052/> in the browser.

#### Windows

1. Download the Windows `.exe` installer.
2. Run it and follow the installer prompts.
3. Open **ESPHome Device Builder** from the Start menu.
4. Device Builder opens at <http://localhost:6052/>.

The desktop application does not require administrator rights after it has been
installed. On a managed computer where installation is blocked, compile and
flash the D1 Mini from another computer; the restricted computer only needs the
small local hook client and network access to the light.

#### Linux

Choose the package matching your distribution on the ESPHome installation
page:

- Debian/Ubuntu: download the `.deb`, then run
  `sudo apt install ./ESPHome.Device.Builder_*.deb`
- Fedora/openSUSE: download the `.rpm`, then run
  `sudo dnf install ./ESPHome.Device.Builder-*.rpm`
- Arch: install `esphome-desktop-bin` from the AUR
- Other distributions: download the AppImage, make it executable with
  `chmod +x ESPHome.Device.Builder_*.AppImage`, and run it

If the D1 Mini serial port is missing, add your user to the `dialout` group and
then log out and back in:

```sh
sudo usermod -a -G dialout "$USER"
```

### 2. Put the project into the ESPHome configuration folder

Extract this project first. ESPHome Device Builder uses `esphome` inside your
home directory as its default configuration folder.

#### macOS

1. Open Finder.
2. Press **Command + Shift + G**.
3. Enter `~/esphome` and press Enter.
4. Copy these items from the extracted project's `firmware` folder:

   - `dashboard/`
   - `ai-status-light.config.json`
   - `ai-status-light.yaml`

5. You may rename the YAML file to something clearer, such as
   `trafficlight-mac.yaml`.

#### Windows

1. Open File Explorer.
2. Enter `%USERPROFILE%\esphome` in the address bar.
3. Copy `dashboard`, `ai-status-light.config.json`, and
   `ai-status-light.yaml` from the extracted `firmware` folder.
4. Optionally rename the YAML file, for example `trafficlight-work.yaml`.

#### Linux

Copy the three firmware items into `~/esphome`:

```sh
mkdir -p ~/esphome
cp -R firmware/dashboard ~/esphome/
cp firmware/ai-status-light.config.json ~/esphome/
cp firmware/ai-status-light.yaml ~/esphome/trafficlight-linux.yaml
```

Edit `~/esphome/ai-status-light.config.json` and configure the device name,
hostname, fallback IP, and dashboard text before compiling.

Device Builder treats every `.yaml` file in this directory as a separate
device. Move backups elsewhere or give them a non-YAML extension such as
`.yaml.txt`.

### 3. Perform the first USB installation

1. Connect the D1 Mini directly to the computer with a USB data cable.
2. Open <http://localhost:6052/> in Chrome or Edge.
3. Find the new AI Status Light configuration and open it.
4. Click **Install**.
5. Choose the option to install through the computer/USB serial port.
6. Select the USB serial device. On macOS it commonly contains `usbserial`; on
   Windows it appears as a COM port; on Linux it is commonly `/dev/ttyUSB0`.
7. Wait for compilation, flashing, and reboot to finish.

The first compilation downloads the ESP8266 toolchain and can take several
minutes. Later builds are faster.

### 4. Connect the D1 Mini to Wi-Fi

If the device does not already have saved Wi-Fi credentials:

1. Open the computer's Wi-Fi menu.
2. Join the network configured by `fallback_ap_name`.
3. Enter `fallback_ap_password`.
4. The captive portal should open automatically. If it does not, browse to
   <http://192.168.4.1/>.
5. Select the normal 2.4 GHz Wi-Fi network and enter its password.
6. Reconnect the computer to its normal network.
7. Open the configured device address, such as
   <http://ai-light-mac.local/>.

The ESP8266 supports 2.4 GHz Wi-Fi only. The computer and D1 Mini must be able
to reach each other on the local network; guest-network isolation can prevent
this.

### 5. Install the VS Code Copilot hook

The installer places a small status client in `.ai-status-light` and the hook
configuration in `.copilot/hooks` inside your user folder. The client reads the
same `ai-status-light.config.json` used by the firmware source. It tries
`hostname` first and automatically retries `fallback_ip`.

#### macOS

Open Terminal in the extracted project directory and run:

```sh
chmod +x scripts/mac/install.sh
scripts/mac/install.sh
```

In Finder, you can open Terminal, type `cd ` with a trailing space, drag the
project folder into Terminal, press Enter, and then run the two commands above.

#### Windows

1. Open the extracted project folder in File Explorer.
2. Open `scripts`, then `windows`.
3. Right-click an empty area in that folder and choose **Open in Terminal**.
4. Paste this command and press Enter:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

This command does not install a service and does not require administrator
rights. `-ExecutionPolicy Bypass` applies only to that PowerShell process.

When it succeeds, the installer displays these two important locations:

- Configuration: `%USERPROFILE%\esphome\ai-status-light.config.json`
- VS Code hook: `%USERPROFILE%\.copilot\hooks\traffic-light.json`

Open the configuration file in Notepad and confirm that `hostname` matches the
D1 Mini assigned to this Windows computer. Add its numeric address to
`fallback_ip` if `.local` addresses are unreliable on the network.

The Windows computer talks to the D1 Mini with ordinary HTTP requests over
Wi-Fi. The board does not remain connected to the computer by USB, and the hook
does not need a COM port or administrator rights.

#### Linux

Python 3 and `curl` are required by the Linux client. They are already installed
on many distributions. Then run:

```sh
chmod +x scripts/linux/install.sh
scripts/linux/install.sh
```

#### Enable user-level hooks in VS Code

The installers place the hook file in the user-level `~/.copilot/hooks`
directory. VS Code must also be told to load hooks from that location:

1. Open the Command Palette:
   - macOS: **Command + Shift + P**
   - Windows/Linux: **Ctrl + Shift + P**
2. Run **Preferences: Open User Settings (JSON)**.
3. Add these properties inside the existing top-level JSON object:

```json
{
  "chat.useHooks": true,
  "chat.hookFilesLocations": {
    "~/.copilot/hooks": true
  }
}
```

If the settings file already contains other properties, merge these properties
into it instead of replacing the file. Add a comma after the preceding property
when necessary and keep the resulting file valid JSON.

#### Reload and test VS Code

1. In VS Code, run **Developer: Reload Window** from the Command Palette.
2. Open Copilot Chat in agent mode.
3. Submit a prompt. The light should switch to yellow.
4. When the agent finishes, the light should switch to green and remain there.

If the automatic test fails but the dashboard works, continue with the manual
commands below and then use the troubleshooting section. Agent hooks can also
be disabled by an organization's policy.

## Manual testing and controls

The web dashboard provides **Needs you**, **Working**, **Done**, and **Off**
buttons. You can also test from the extracted project.

macOS:

```sh
scripts/mac/set-light.sh red
scripts/mac/set-light.sh yellow
scripts/mac/set-light.sh green
scripts/mac/set-light.sh off
```

Linux:

```sh
scripts/linux/set-light.sh red
scripts/linux/set-light.sh yellow
scripts/linux/set-light.sh green
scripts/linux/set-light.sh off
```

Windows PowerShell, using the installed client:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.ai-status-light\set-light.ps1" red
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.ai-status-light\set-light.ps1" yellow
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.ai-status-light\set-light.ps1" green
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.ai-status-light\set-light.ps1" off
```

To temporarily override the configured host on macOS or Linux:

```sh
AI_LIGHT_HOST=192.168.0.105 scripts/mac/set-light.sh yellow
```

## Install future firmware updates wirelessly

After the first USB installation:

1. Replace the YAML, CSS, and JavaScript files in the ESPHome configuration
   folder with their updated versions. Preserve your existing JSON values;
   merge any newly documented JSON properties instead of blindly overwriting
   the file.
2. Refresh Device Builder so it reads externally changed files.
3. Open the correct device and click **Install**.
4. Choose **Wirelessly**.
5. When installation finishes, hard-refresh the device dashboard.

Do not click **Save** in an already-open Device Builder editor before refreshing
after replacing files; the stale editor could overwrite the new version.

Changing only `hostname` or `fallback_ip` affects the hook client immediately
and does not require reflashing. Firmware-related settings—including
`device_name`, the setup access point, `page_title`, and `dashboard_name`—require
another firmware installation.

## Connect the external traffic light

The firmware uses these D1 Mini pins:

| D1 Mini pin | Function | ESP8266 GPIO |
| --- | --- | --- |
| D5 | Red lamp | GPIO14 |
| D6 | Yellow lamp | GPIO12 |
| D7 | Green lamp | GPIO13 |
| GND | Ground/reference | — |

Do not connect an unknown traffic-light module directly to the GPIO pins. First
confirm its operating voltage, current, resistor arrangement, and whether it is
common-anode or common-cathode. D1 Mini GPIO outputs are 3.3 V and must not
directly power high-current or 5/12 V lamps. Use suitable resistors, transistors,
or a driver board when required.

## Troubleshooting

### A newly flashed board remains Offline

Flashing the firmware does not automatically connect a blank D1 Mini to the
normal Wi-Fi network. Join the temporary network named by `fallback_ap_name`,
open <http://192.168.4.1/>, and submit the normal 2.4 GHz Wi-Fi credentials. If
the temporary network does not appear, inspect the board's USB logs and restart
it.

### Device Builder shows the same device twice

Every `.yaml` file is treated as a device. Move backup YAML files outside the
ESPHome folder or rename them with a final `.txt` extension.

### The D1 Mini does not appear as a serial port

- Try another USB cable; many cables provide power only.
- Connect directly instead of through a USB hub.
- On Linux, add the user to the `dialout` group.
- Some D1 Mini clones require a CH340 or CP210x USB-serial driver.

### The dashboard works but VS Code does not change the light

1. Use the dashboard to verify that the D1 Mini itself responds.
2. Run the platform's installed `set-light` command manually. If this works,
   the computer can reach the light and the remaining problem is the hook.
3. Check `hostname` and `fallback_ip` in
   `~/esphome/ai-status-light.config.json`. On Windows, this is
   `%USERPROFILE%\esphome\ai-status-light.config.json`.
4. In VS Code, run **Chat: Configure Hooks** from the Command Palette. The list
   should show **User Prompt Submit (1)** and **Stop (1)**.
5. Run **Developer: Reload Window**.
6. Open **View > Output**, then select **GitHub Copilot Chat Hooks** from the
   output-channel menu.
7. Submit a short Copilot Agent prompt. The output should show the
   `UserPromptSubmit` hook executing, followed later by the `Stop` hook.

### Windows hook reports an `Out-File` or `NUL` error

The hook contains Command Prompt redirection that PowerShell interprets
differently. Open
`%USERPROFILE%\.copilot\hooks\traffic-light.json` and ensure its two Windows
commands use PowerShell environment-variable syntax and contain no
`> NUL 2>&1` suffix:

```json
{
  "hooks": {
    "UserPromptSubmit": [
      {
        "type": "command",
        "windows": "powershell.exe -NoProfile -ExecutionPolicy Bypass -File \"$env:USERPROFILE\\.ai-status-light\\set-light.ps1\" yellow",
        "timeout": 5
      }
    ],
    "Stop": [
      {
        "type": "command",
        "windows": "powershell.exe -NoProfile -ExecutionPolicy Bypass -File \"$env:USERPROFILE\\.ai-status-light\\set-light.ps1\" green",
        "timeout": 5
      }
    ]
  }
}
```

Save the file and run **Developer: Reload Window** in VS Code. Do not use
`%USERPROFILE%` or `> NUL 2>&1` in these PowerShell hook commands.

### `.local` times out

The client automatically retries `fallback_ip`. Verify the current D1 Mini
address in the router and update the JSON file. A DHCP reservation prevents the
fallback address from changing.

### A manual HTTP request returns 404

ESPHome's web API uses the displayed button names, not the internal YAML IDs.
For example:

```sh
curl -X POST 'http://ai-light-mac.local/button/Working%20-%20Yellow/press'
```

The included clients already use the correct endpoints.

### Still stuck?

Copy the relevant error from **GitHub Copilot Chat Hooks** and ask an AI coding
assistant to explain it together with your operating system, VS Code version,
and the contents of `traffic-light.json`. Remove passwords or other private
information before sharing configuration files.

### The status disappears

Red, yellow, and green remain active until another state is selected, **Off** is
pressed, or the D1 Mini restarts. A restart intentionally returns the device to
Off.

## Multiple computers and lights

Use one D1 Mini per computer. When compiling multiple lights from the same
ESPHome configuration folder, each light needs its own JSON file and YAML file.
Do not point two YAML files at the same substitutions file.

For a second light, copy both files:

```sh
cd ~/esphome
cp ai-status-light.config.json ai-status-light-[SOME_NAME].config.json
cp ai-status-light.yaml ai-status-light-[SOME_NAME].yaml
```

Change the first line of `ai-status-light-[SOME_NAME].yaml` to:

```yaml
substitutions: !include ai-status-light-[SOME_NAME].config.json
```

Then give the second JSON file unique values for `device_name`,
`friendly_name`, `fallback_ap_name`, `hostname`, and `fallback_ip`. E.g.:

```text
Mac:     device_name = ai-light-mac
2nd Mac: device_name = ai-light-work
Windows: device_name = ai-light-win
Linux:   device_name = ai-light-linux
```

Perform the first installation of each new board over USB. Do not use wireless
installation while two boards still share the same hostname because Device
Builder could target the wrong device. Each computer's installed client should
use the JSON file for its own light. No central server is required.

## License

This project is available under the [MIT License](LICENSE).
