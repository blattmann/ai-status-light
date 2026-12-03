<a id="readme-top"></a>

# AI Status Light for VS Code Copilot

[← Back to project overview](../README.md)

Turn a Wemos/LOLIN D1 Mini (ESP8266) and a three-color traffic-light module into a Wi‑Fi status display for the VS Code Copilot coding agent.

The light changes automatically when Copilot starts or finishes a turn. A local web dashboard gives you manual controls, a live status graphic, matching page colors, configurable text, and a favicon that follows the current state. The device works on the local network and does not require Home Assistant or a cloud service.

![AI Status Light demo](../assets/AI-Status-Light-Mobile.gif)

## Jump to a topic

- [Quick start](#quick-start)
- [What you need](#what-you-need)
- [First-time D1 Mini setup](#first-time-d1-mini-setup)
- [Install on macOS](#install-on-macos)
- [Install on Windows](#install-on-windows)
- [Install on Linux](#install-on-linux)
- [Configure your status light](#configure-your-status-light)
- [Use multiple status lights](#use-multiple-status-lights)
- [Home Assistant (optional)](#home-assistant-optional)
- [Test the lights manually](#test-the-lights-manually)
- [VS Code Copilot Hook Format](#vs-code-copilot-hook-format)
- [Connect VS Code Copilot](#connect-vs-code-copilot)
- [Understand the status colors](#understand-the-status-colors)
- [Use the dashboard](#use-the-dashboard)
- [Run AI Status Light Doctor](#run-ai-status-light-doctor)
- [Upgrade an existing installation](#upgrade-an-existing-installation)
- [Troubleshooting](#troubleshooting)
- [Architecture](#architecture)
- [Project contents](#project-contents)
- [Contributing](#contributing)
- [License](#license)

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Quick start

This is the shortest path from a blank project to a working light:

1. Download or clone this repository and keep the project folder intact.
2. Flash the D1 Mini once over USB with ESPHome Device Builder.
3. Connect the D1 Mini to your 2.4 GHz Wi‑Fi network through its temporary setup network.
4. Create or edit your JSON configuration in `~/esphome`.
5. Run the setup file for your operating system:
   - macOS: `Setup macOS.command`
   - Windows: `Setup Windows.bat`
   - Linux: `Setup Linux.sh`
6. Select the profile that the VS Code hook should control automatically. Setup looks up that profile’s hostname, checks TCP port 80 and HTTP, and saves the responding IPv4 address as the fallback.
7. Test the light with a manual command and then with Copilot.
8. Restart VS Code and submit a prompt to confirm the hook is firing.

The detailed steps are below in the sections that match each step.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## What you need

### Hardware

- [Wemos/LOLIN D1 Mini with an ESP8266](https://amzn.to/4cqwiPN)
- USB data cable (charge-only cables cannot flash the board)
  - [USB-A to Micro-USB](https://amzn.to/4i8R1vh)
  - [USB-C to Micro-USB](https://amzn.to/4yaCy6C)
- Computer running macOS, Windows, or Linux
- 2.4 GHz Wi‑Fi network
- Optional [three-color traffic-light module](https://amzn.to/4yeJT50)

> **Affiliate disclosure:** As an Amazon Associate, I earn from qualifying purchases. This does not increase your price.

You can complete the software setup before connecting the external traffic-light module. The D1 Mini's built-in blue LED acts as a convenient test output while you are setting it up.

### Software

- [ESPHome Device Builder](https://esphome.io/install/)
- [Visual Studio Code](https://code.visualstudio.com/)
- [GitHub Copilot](https://github.com/features/copilot) with agent mode
- Chrome or Edge is recommended for the first USB installation because it supports Web Serial

### Compatibility notes

| Operating system | Firmware setup | Hook installer | Status |
| --- | --- | --- | --- |
| macOS | ESPHome Device Builder and USB/Web Serial | `scripts/mac/install.sh` | Supported and tested |
| Windows | ESPHome Device Builder and USB/Web Serial | `scripts/windows/install.ps1` | Supported and tested; admin rights are not required for the hook client |
| Linux | ESPHome Device Builder and USB/Web Serial | `scripts/linux/install.sh` | Supported by the included installer; serial access may require membership in `dialout` |

| Environment | Automatic status | Notes |
| --- | --- | --- |
| VS Code with GitHub Copilot agent mode | Yellow on prompt, green on stop | Primary supported integration |
| VS Code without enabled agent hooks | No | Dashboard and command-line controls still work |
| Copilot permission/input prompts | Not reliably automatic | Use red from the dashboard or command-line client |
| Other editors and coding agents | Not included yet | Can integrate by calling the same local HTTP endpoints |

| Board | Status | Notes |
| --- | --- | --- |
| Wemos/LOLIN D1 Mini (ESP8266) | Supported and tested | Primary target |
| Compatible ESP8266 D1 Mini clones | Usually compatible | A CH340 or CP210x USB driver may be required |
| ESP32 family | Not currently supported | Requires a different ESPHome board configuration and pin mapping |

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## First-time D1 Mini setup

The complete first-time setup has five main steps:

1. Install ESPHome Device Builder.
2. Copy the project files into `~/esphome`.
3. Install the firmware once over USB.
4. Connect the D1 Mini to Wi‑Fi.
5. Run the setup file for your operating system and enable the VS Code hook.

### 1. Install ESPHome Device Builder

Download the desktop app from the official [ESPHome installation page](https://esphome.io/install/).

#### macOS

- Open the downloaded `.dmg`
- Drag **ESPHome Device Builder** into Applications
- Run it and approve the macOS security prompt if it appears
- Open <http://localhost:6052/>

#### Windows

- Download the Windows installer
- Run it and follow the prompts
- Open **ESPHome Device Builder** from the Start menu
- Open <http://localhost:6052/>

#### Linux

Choose the correct package for your distro:

- Debian/Ubuntu: `sudo apt install ./ESPHome.Device.Builder_*.deb`
- Fedora/openSUSE: `sudo dnf install ./ESPHome.Device.Builder-*.rpm`
- Arch: install `esphome-desktop-bin`
- Other distros: run the AppImage after `chmod +x`

If the serial port is missing on Linux, add your user to `dialout` and log out/in:

```sh
sudo usermod -a -G dialout "$USER"
```

### 2. Put the project into the ESPHome configuration folder

ESPHome looks in `~/esphome` by default. The setup launchers handle this step for you: they sync the current dashboard CSS and JavaScript into the user ESPHome folder and generate complete profile-specific YAML files from the current firmware template. Returning users should rerun the OS setup launcher instead of copying dashboard assets manually.

The current dashboard files, profile YAML files, and config JSON files are kept in the user `~/esphome` folder, while the installer preserves any existing `*.config.json` and `secrets.yaml` files without overwriting them. If you already have a profile or custom secrets file, the launcher leaves it alone and only updates the generated YAML wrappers and dashboard assets that are safe to sync.

After the launcher completes, rebuild and reinstall the ESPHome firmware so the device picks up the updated YAML and dashboard files.

### 3. Connect an external traffic-light module

This module is optional and not required. Users can install, configure, and test the project using only the D1 Mini's built-in LED.

If you want the external red, yellow, and green lamps, disconnect the D1 Mini from USB before connecting the wires, then connect only the traffic-light module to the D1 Mini. Never connect the module's GND pin to 5V or 3V3. After checking the wiring, reconnect USB power and test with the normal `red`, `yellow`, `green`, and `off` commands.

| Traffic-light board | D1 Mini | ESP8266 GPIO |
| --- | --- | --- |
| GND | G/GND | GND |
| R | D5 | GPIO14 |
| Y | D6 | GPIO12 |
| G | D7 | GPIO13 |

### 4. Perform the first USB installation

1. Connect the D1 Mini with a USB data cable.
2. Open <http://localhost:6052/>.
3. Load the AI Status Light configuration.
4. Click **Install**.
5. Choose the USB serial installation method.
6. Select the correct serial port.
7. Wait for compilation and flashing to finish.

The first compile downloads the ESP8266 toolchain and can take a few minutes.

### 5. Connect the D1 Mini to Wi‑Fi

When the device is blank, it broadcasts a temporary setup network.

1. Open the computer's Wi‑Fi menu.
2. Connect to the network named in `fallback_ap_name`.
3. Enter the password from `fallback_ap_password`.
4. Open <http://192.168.4.1/>.
5. Select your normal 2.4 GHz Wi‑Fi network and enter the password.
6. Reconnect to your normal Wi‑Fi and open the device address such as `http://ai-light-mac.local/`.

The ESP8266 supports 2.4 GHz Wi‑Fi only. Guest-network isolation can block the device from being reached by the client on your local network.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Install on macOS

Use the starter launcher as the beginner-friendly method:

- Double-click **Setup macOS.command** in the project root.
- If macOS blocks it, right-click or Control-click the file and choose **Open**.

The macOS installer has been personally verified. It:

- creates the user-level AI Status Light client directory
- installs the command in `~/.local/bin`
- writes the selected active hook to `~/.copilot/hooks/ai-status-light.json`
- syncs the current dashboard CSS and JavaScript to the user ESPHome folder
- generates complete profile-specific YAML files from the current firmware template using the matching profile config
- backs up existing YAML before replacing it
- never overwrites `*.config.json` or `secrets.yaml`
- requires a fresh ESPHome firmware rebuild and reinstall after the setup completes

The graphical launcher is the recommended path for beginners. If you want the direct script instead, use:

```sh
chmod +x scripts/mac/install.sh
./scripts/mac/install.sh
```

Open a new Terminal window after installation so the new commands appear in your `PATH`.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Install on Windows

Use the starter launcher as the beginner-friendly method:

- Double-click **Setup Windows.bat** in the project root.
- No “Run as administrator” step is required.

The Windows installer is implemented in this repository and documented here, but it has not yet been personally verified by the maintainer. It modifies only the current user environment and does not require elevated privileges, and it:

- syncs the current dashboard CSS and JavaScript into the user ESPHome folder
- generates complete profile-specific YAML files from the current firmware template using the matching profile config
- backs up existing YAML before replacing it
- never overwrites `*.config.json` or `secrets.yaml`
- requires a fresh ESPHome firmware rebuild and reinstall after the setup completes

If you prefer the direct PowerShell script:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\windows\install.ps1
```

Open a new PowerShell window after the install so the commands are available.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Install on Linux

The graphical method is the easiest where desktop execution is supported:

- Run **Setup Linux.sh** from the project root.
- If your desktop does not allow that, open a terminal in the project root and run:

```sh
chmod +x "Setup Linux.sh"
./"Setup Linux.sh"
```

The Linux installer is implemented in this repository and documented here, but it has not yet been personally verified by the maintainer. It:

- syncs the current dashboard CSS and JavaScript into the user ESPHome folder
- generates complete profile-specific YAML files from the current firmware template using the matching profile config
- backs up existing YAML before replacing it
- never overwrites `*.config.json` or `secrets.yaml`
- requires a fresh ESPHome firmware rebuild and reinstall after the setup completes

The direct script version is also supported:

```sh
chmod +x scripts/linux/install.sh
./scripts/linux/install.sh
```

If the D1 Mini serial port is not visible, the Linux notes above may be required.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Configure your status light

Edit the JSON configuration file in `~/esphome` before or after the first flash. The generic file is:

```text
~/esphome/ai-status-light.config.json
```

Example values:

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

Important fields:

- `device_name`: the ESPHome device identifier and default `.local` name
- `friendly_name`: readable name shown in logs and the dashboard
- `fallback_ap_name`: temporary setup network name for first-time connection
- `fallback_ap_password`: temporary setup password
- `hostname`: first address the client tries
- `fallback_ip`: IPv4 fallback for when the hostname is unreachable. Setup refreshes it for the selected profile when the light responds.
- `page_title` and `dashboard_name`: visible text compiled into the firmware

If you change `hostname` or `fallback_ip`, the client can use the new values without re-flashing the firmware. If you change `device_name`, the setup access point, or dashboard text, you usually need another firmware install.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Use multiple status lights

Use one D1 Mini per computer. Each light gets its own JSON configuration and its own YAML file. The installer detects matching profile files and creates matching commands automatically.

Plain-language example:

- `ai-status-light-mac.config.json` creates `ai-status-light-mac`
- `ai-status-light-work.config.json` creates `ai-status-light-work`
- the installer lets you choose exactly one profile for the automatic VS Code hook
- the generic `ai-status-light` command follows the selected automatic profile
- named commands always target their matching light

Example profile commands:

```sh
ai-status-light red
ai-status-light yellow
ai-status-light green
ai-status-light off
ai-status-light doctor

ai-status-light-mac doctor
ai-status-light-work doctor
```

The actual command names are the ones created by the installer, based on the files in `~/esphome`.

### Shared hook rule

Only one shared active hook file should remain:

```text
~/.copilot/hooks/ai-status-light.json
```

Multiple active legacy hooks can trigger multiple different lights. The installer moves older hook files into `~/.ai-status-light/legacy-hooks`, and the doctor warns if multiple active AI Status Light hooks remain.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Home Assistant (optional)

Home Assistant support is optional. You do not need Home Assistant, HACS, or any custom integration for AI Status Light to work.

AI Status Light uses ESPHome's native Home Assistant integration. After you install the updated firmware once, Home Assistant should discover the device automatically on the local network.

- No HACS installation is required.
- No custom Home Assistant integration is required.
- The local dashboard and VS Code hook continue working without Home Assistant.
- The ESPHome native API is intended for a trusted local network and is left unencrypted by default so it stays beginner-friendly.
- If you later want to add API encryption, use a placeholder or `!secret` example and configure the same key when adding the device in Home Assistant.

Example advanced configuration:

```yaml
api:
  reboot_timeout: 0s
  encryption:
    key: !secret ai_status_light_api_key
```

For most users, the default unencrypted ESPHome API is enough and does not require any Home Assistant-specific secrets in this repository.

### What Home Assistant should discover

After the updated firmware is installed, Home Assistant should find these entities automatically:

- `Needs You - Red`
- `Working - Yellow`
- `Done - Green`
- `Off`
- `Current Status`
- `Device availability`

The project uses the existing ESPHome buttons and current-status text sensor as the source of truth, so there are no duplicate control commands or separate status logic. When you press a button in Home Assistant, it changes the same underlying status and updates the physical light, built-in LED, text status, and dashboard exactly as the existing controls do.

### Checking the integration

Open Home Assistant and look for the device in:

- Settings → Devices & services → Integrations

If it is not discovered automatically, add the ESPHome integration manually and search for the device by hostname or the configured fallback IP.

If you use a named profile, each D1 Mini still has its own hostname and config. Multiple lights in one Home Assistant installation are supported as separate ESPHome devices, each with its own entity set.

### Home Assistant dashboard card

The dashboard also includes a compact embedded mode intended for a Home Assistant dashboard card. Use the URL below with the device's local IP, hostname, or configured fallback IP:

```yaml
type: iframe
url: http://YOUR_IP_ADDRESS/?embed=1
aspect_ratio: 50%
title: Copilot Status
```

Replace the example IP with your device hostname or configured fallback IP.

The embedded dashboard is designed to fit inside a single Home Assistant card without scrollbars. It hides the larger standalone header and keeps the traffic light, current status, descriptions, control buttons, and connection indicator visible in a compact layout.

The local dashboard and VS Code integration do not depend on Home Assistant. Adding this feature requires installing the updated firmware once; client-only setup is not enough.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Test the lights manually
You can use the buttons in the dashboard to test the status lights and/or turn lights off.

Terminal/Powershell commands (work across macOS, Windows, and Linux):

```sh
ai-status-light red
ai-status-light yellow
ai-status-light green
ai-status-light off
```

If the light is reachable but the installer or hook is not, you can also test the device directly with the dashboard or the status client script in the project.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## VS Code Copilot Hook Format

The installers automatically generate a hook file at `~/.copilot/hooks/ai-status-light.json` using version 1 of the hook format. This file contains five lifecycle hooks that connect Copilot's agent lifecycle to light state changes.

**Hook file location:** `~/.copilot/hooks/ai-status-light.json`

**Hook format example (macOS/Linux):**

```json
{
  "version": 1,
  "hooks": {
    "userPromptSubmitted": [
      {
        "type": "command",
        "command": "AI_LIGHT_CONFIG=\"$HOME/esphome/ai-status-light.config.json\" \"$HOME/.local/bin/ai-status-light\" yellow >/dev/null 2>&1 || true",
        "timeoutSec": 12
      }
    ],
    "notification": [
      {
        "type": "command",
        "matcher": "permission_prompt",
        "command": "AI_LIGHT_CONFIG=\"$HOME/esphome/ai-status-light.config.json\" \"$HOME/.local/bin/ai-status-light\" red >/dev/null 2>&1 || true",
        "timeoutSec": 12
      }
    ],
    "postToolUse": [
      {
        "type": "command",
        "command": "AI_LIGHT_CONFIG=\"$HOME/esphome/ai-status-light.config.json\" \"$HOME/.local/bin/ai-status-light\" yellow >/dev/null 2>&1 || true",
        "timeoutSec": 12
      }
    ],
    "postToolUseFailure": [
      {
        "type": "command",
        "command": "AI_LIGHT_CONFIG=\"$HOME/esphome/ai-status-light.config.json\" \"$HOME/.local/bin/ai-status-light\" yellow >/dev/null 2>&1 || true",
        "timeoutSec": 12
      }
    ],
    "agentStop": [
      {
        "type": "command",
        "command": "AI_LIGHT_CONFIG=\"$HOME/esphome/ai-status-light.config.json\" \"$HOME/.local/bin/ai-status-light\" green >/dev/null 2>&1 || true",
        "timeoutSec": 12
      }
    ]
  }
}
```

**Hook format features:**

- **version**: Hook format version (currently 1)
- **timeoutSec**: Command timeout in seconds (12 seconds for reliability)
- **matcher**: Optional filter for specific notifications (e.g., `permission_prompt`)
- **Environment variable**: `AI_LIGHT_CONFIG` points to the selected profile config file
- **Command timeout**: Each hook has 12 seconds to complete before VS Code continues

You can inspect the generated hook file to understand how your profile is configured, or manually edit it if you need to customize the light behavior. The installer regenerates this file every time you run setup, so keep customizations in a separate hook file if needed.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Connect VS Code Copilot

The installers write the active hook to your user-level hook directory, then VS Code must be told to load hooks from there.

1. Open the Command Palette.
2. Run **Preferences: Open User Settings (JSON)**.
3. Add or merge:

```json
{
  "chat.useHooks": true,
  "chat.hookFilesLocations": {
    "~/.copilot/hooks": true
  }
}
```

4. Run **Developer: Reload Window** in VS Code.
5. Open Copilot Chat in agent mode.
6. Submit a prompt. The light should turn yellow.
7. When the agent finishes, the light should turn green.

The hook runs only on the developer's computer and sends a small HTTP request to the D1 Mini over the local network. There is no cloud relay and no permanent USB connection needed after setup.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Understand the status colors

| State | Meaning | When it is used |
| --- | --- | --- |
| Red | Needs you | On permission prompts (notification hook) |
| Yellow | Working | On prompt submit, tool use, and tool failure |
| Green | Done | On agent stop/completion |
| Off | No active status | Manual selection or when the device is restarted |

**Automatic status changes (verified on macOS):**

The VS Code Copilot hook triggers these automatic light changes:

| Hook | Event | Light | Notes |
| --- | --- | --- | --- |
| `userPromptSubmitted` | User submits a prompt | Yellow | Fires when a prompt is submitted |
| `notification` (with `permission_prompt` matcher) | Permission dialog appears | Red | Fires when Copilot needs approval or input |
| `postToolUse` | Tool execution completes | Yellow | Returns to yellow after tool succeeds |
| `postToolUseFailure` | Tool execution fails | Yellow | Returns to yellow after tool fails |
| `agentStop` | Agent finishes the turn | Green | Fires when the agent completes |

The hook format uses `"version": 1` with `timeoutSec` timing and runs on the developer's computer, sending local HTTP requests to the D1 Mini over your network.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Use the dashboard

The local dashboard shows the light state and lets you control it manually. It is useful for:

- testing the device without VS Code
- confirming whether the D1 Mini is reachable
- setting Red, Yellow, Green, or Off manually
- checking the current status text and page color

Open the device dashboard in a browser at the configured device address, such as:

```text
http://ai-light-mac.local/
```

The dashboard responds independently from the VS Code hook. If the dashboard works but the hook does not, the device is reachable and the remaining issue is usually the hook or configuration path.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Run AI Status Light Doctor

This should be the first diagnostic command when something stops working:

**macOS and Linux:**
```sh
ai-status-light doctor
```

**Windows:**
```cmd
ai-status-light.cmd doctor
```

The doctor checks:

- whether the configuration file exists and is valid JSON
- which IPv4 address the hostname resolves to and whether it differs from the saved fallback
- whether TCP port 80 is reachable and whether the dashboard responds over HTTP for each configured target
- whether the local status client is installed
- whether the VS Code hook file exists and contains valid JSON
- whether the hook file uses version 1 format
- whether all five lifecycle hooks are present:
  - `userPromptSubmitted`: triggers when a prompt is submitted
  - `notification` (with `permission_prompt` matcher): triggers for permission dialogs
  - `postToolUse`: triggers after tool execution succeeds
  - `postToolUseFailure`: triggers after tool execution fails
  - `agentStop`: triggers when the agent completes the turn

Results are labeled:

- `PASS`: expected behavior is present
- `INFO`: helpful detail that is not a failure
- `WARN`: non-critical or optional condition (e.g., version mismatch)
- `FAIL`: a real problem that needs attention

If TCP connects but HTTP fails, open the numeric dashboard URL printed by doctor in a browser on the same computer. If the dashboard only opens from a phone on the same Wi-Fi, check the computer's LAN and VPN access.

Copy the full output when asking for help and remove private details before sharing it.

### Troubleshooting on Windows

If `ai-status-light.cmd doctor` fails:

1. **Command not found**: Make sure a new PowerShell or Command Prompt window is open (the installer adds the command to PATH, but existing windows won't see it).

2. **Hook file issues**: The VS Code hook file should be at `%USERPROFILE%\.copilot\hooks\ai-status-light.json`. If the doctor reports it missing or invalid:
   - Re-run the Windows installer to regenerate the hook file
   - Make sure VS Code is not editing the hook file when the doctor runs

3. **Configuration file issues**: The configuration should be at `%USERPROFILE%\esphome\ai-status-light.config.json` (or a custom profile config). If the doctor reports it missing:
   - Run the installer again to create it
   - Use `ai-status-light.cmd` to test the light manually: `ai-status-light.cmd yellow`

4. **Light not responding**: If the doctor says "hostname resolves" but the D1 Mini doesn't respond:
   - Check that your D1 Mini is powered on and connected to the network
   - Verify the hostname and fallback_ip in your config file match your network setup
   - Try pinging the hostname from PowerShell: `ping <hostname>`

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Upgrade an existing installation

To upgrade safely:

1. Download the latest project files or pull the latest repo changes.
2. Keep your existing `~/esphome/*.config.json` files unless you are intentionally replacing them.
3. Re-run the OS-specific setup file.
4. Allow the installer to migrate older hook files if prompted.
5. Run the diagnostic command:
   - macOS/Linux: `ai-status-light doctor`
   - Windows: `ai-status-light.cmd doctor`
6. Restart VS Code and reload the window if needed.

If an older hook file still remains active, VS Code can trigger multiple different devices. The correct active hook is the shared one in `~/.copilot/hooks/ai-status-light.json`.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Troubleshooting

### The command is not found

Open a new Terminal or PowerShell window after installation. Then confirm the command exists in your user `PATH` and try:

```sh
which ai-status-light
ai-status-light doctor
```

On macOS or Linux, the launcher adds `~/.local/bin` to the shell path. On Windows, the user environment path is updated for future shells.

### The device is offline

- confirm the D1 Mini is powered and connected to Wi‑Fi
- join the temporary setup network and open <http://192.168.4.1/>
- check `hostname` and `fallback_ip` in the config file
- verify the light is on the same 2.4 GHz network as the computer

### The `.local` hostname does not work

The client automatically retries the numeric fallback IP. If setup ran while the board was offline or the router changed its IP, run the following once the hostname is reachable again:

```sh
ai-status-light refresh-ip
```

For a named profile, use its command, for example `ai-status-light-work refresh-ip`. The command only saves a new address after the dashboard responds. If the hostname still fails to resolve, check the router's DHCP list and enter the light's current IPv4 address in `fallback_ip`. A DHCP reservation keeps that fallback stable.

### The fallback IP does not work

Double-check that:

- the D1 Mini is still on the LAN
- the router did not assign a different IP
- the value in the JSON file matches the current IP
- the computer and board share the same network

### The wrong light activates

This usually means there are multiple active hook files or the selected profile is incorrect. Keep only the shared hook at `~/.copilot/hooks/ai-status-light.json` and make sure the selected profile matches the device you want.

### ESPHome still shows an old YAML or an old dashboard

This usually means the device was not rebuilt and reinstalled after the installer updated the files in `~/esphome`.

1. Re-run the setup launcher for your OS. It syncs the current dashboard CSS and JavaScript and regenerates the profile-specific YAML from the current firmware template.
2. Check the generated file in `~/esphome` and confirm it begins with `substitutions: !include <profile>.config.json` and then contains the copied device firmware content below it.
3. If an older YAML already existed, the installer keeps a backup before replacing it, so you can compare the old file if needed.
4. Verify that the config JSON and `secrets.yaml` match your device. Setup may have refreshed `fallback_ip` in the selected profile.
5. Rebuild and reinstall the ESPHome firmware after the launcher finishes.
6. Refresh the browser or reload the ESPHome dashboard after the device reconnects.

If the device still serves stale content after a clean rebuild, confirm that the generated dashboard files under `~/esphome/dashboard` are the current files and that the board is not still running an older firmware image.

### Multiple lights activate together

This is caused by stale or legacy hook files that remain active in the user hook directory. The installer migrates them to `~/.ai-status-light/legacy-hooks`, and the doctor fails when more than one AI Status Light hook is still active.

### VS Code hooks do not run

1. Run `ai-status-light doctor`.
2. Confirm the hook file exists and valid JSON.
3. Confirm `chat.useHooks` and `chat.hookFilesLocations` are in your VS Code settings.
4. Run **Developer: Reload Window**.
5. Open **View > Output** and check the GitHub Copilot Chat Hooks output channel.

### The configuration is invalid

- open the JSON file in a text editor
- confirm that the file is valid JSON
- check `hostname`, `fallback_ip`, and `device_name`
- ensure the config file name matches the actual command profile when using a named profile

### Home Assistant does not discover the light

- confirm that the updated firmware with the native API is installed on the D1 Mini
- verify that the device is reachable by browser on its normal local address
- check that the device is on the same local network as Home Assistant
- wait a few minutes and reload the Home Assistant integrations page
- if discovery still does not happen, add the ESPHome integration manually using the configured hostname or the numeric fallback IP

### The device is reachable through the browser but not Home Assistant

This usually means the ESPHome agent is not running, the device is on a different network segment, or the device has been updated without a fresh reboot. Confirm the device is online, restart it if needed, and verify the Home Assistant server can reach the D1 Mini over LAN.

### The API entity names do not appear

Check the ESPHome device after the firmware update to make sure the existing button and text-sensor names are present:

- `Needs You - Red`
- `Working - Yellow`
- `Done - Green`
- `Off`
- `Current Status`

If names are missing, re-check the firmware and ensure you did not duplicate or rename the existing template entities.

### Home Assistant reports an encryption-key mismatch

This is expected if the device was configured with an encryption key and Home Assistant was not configured with the same value. Remove the `encryption:` block for a basic trusted-local-network setup, or configure the same `key` on both sides.

### The device repeatedly restarts when Home Assistant is unavailable

This is prevented by `reboot_timeout: 0s`. If the board is rebooting repeatedly, verify that the firmware still includes that exact setting and that no older build is installed.

### Multiple AI Status Lights in one Home Assistant installation

Each D1 Mini should have its own ESPHome device and its own hostname or IP. Keep a separate config and compatible entity names per light, and avoid reusing the same device name across multiple units.

### The dashboard works but Doctor cannot read the current status

The current-status endpoint is optional in some ESPHome firmware builds. A working dashboard plus missing status endpoint is usually informational rather than critical. The doctor reports this as `INFO` or `WARN` depending on the firmware behavior.

### macOS blocks the installer

Right-click or Control-click the launcher and choose **Open**. The project does not require administrator privileges.

### Windows asks about PowerShell execution

Open the install script from a PowerShell window or use the already-supplied batch launcher. The project does not require administrator rights. The Windows hook must use the PowerShell command syntax that matches the generated hook file.

### A new D1 Mini never comes online

- confirm the board is receiving power
- verify the USB data cable is not charge-only
- check the serial port in ESPHome Device Builder
- connect to the temporary setup network and complete the Wi‑Fi provisioning flow
- confirm the device is on 2.4 GHz Wi‑Fi

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Architecture

```mermaid
flowchart LR
    A["VS Code Copilot agent"] --> B["User-level lifecycle hook"]
    B --> C["Local status client"]
    C -->|"HTTP over local Wi‑Fi"| D["D1 Mini running ESPHome"]
    D --> E["Dashboard and status lights"]
```

The hook runs only on the developer's computer. It sends a small HTTP request directly to the D1 Mini on the local network. There is no cloud relay, user account, Home Assistant installation, or permanent USB connection.

The ESPHome firmware exposes local HTTP endpoints for the status transitions, while the local client chooses the correct config file and retries the fallback IP when needed. The same setup works for a single light or for multiple named profiles.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Project contents

```text
ai-status-light/
├── Setup macOS.command
├── Setup Windows.bat
├── Setup Linux.sh
├── firmware/
│   ├── ai-status-light.yaml
│   ├── ai-status-light.config.json
│   └── dashboard/
│       ├── ai-status-light-dashboard.css
│       └── ai-status-light-dashboard.js
├── hooks/
│   ├── linux/
│   │   └── ai-status-light.json
│   ├── mac/
│   │   └── ai-status-light.json
│   └── windows/
│       └── ai-status-light.json
├── scripts/
│   ├── linux/
│   │   ├── ai-status-light
│   │   ├── install.sh
│   │   └── set-light.sh
│   ├── mac/
│   │   ├── ai-status-light
│   │   ├── install.sh
│   │   └── set-light.sh
│   └── windows/
│       ├── ai-status-light.cmd
│       ├── ai-status-light.ps1
│       ├── install.ps1
│       └── set-light.ps1
├── tests/
│   ├── legacy-hook-migration-regression.sh
│   ├── runtime-handoff-regression.sh
│   └── set-light-fallback-regression.sh
├── LICENSE
├── README.md
├── ai-status-light.code-workspace
├── __work/
└── assets/
```

The firmware configuration is compatible with the supported operating systems. The installer is platform-specific because local user setup differs across macOS, Windows, and Linux.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## Contributing

Contributions are welcome. If you improve the installer, documentation, or profile handling, keep the README and behavior aligned with the real repository structure and validate the relevant command paths before submitting changes.

The project intentionally keeps the local hook, workstation config, and firmware-managed features separate. That makes it easier to troubleshoot a single light or a multi-light workstation without changing the firmware itself.

<p align="right"><a href="#readme-top">↑ Back to top</a></p>

## License

This project is available under the [MIT License](../LICENSE).

<p align="right"><a href="#readme-top">↑ Back to top</a></p>
