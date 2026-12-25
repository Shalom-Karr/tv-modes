# TV modes

Use a TV as a monitor for your Windows laptop. Connect it with HDMI and this gives you:

- **Snap zones made for a TV.** Drag a window and it snaps into place. Ten layouts for a big screen, with a wide left side and a column on the right.
- **60 Hz.** Windows often runs a TV at 30 Hz, which makes the mouse feel slow. This sets it back every time the TV is plugged in.
- **Screens that fix themselves.** Unplug the TV and plug it in again: zones and dashboard come back as they were.
- **One icon by the clock** for everything, and three hotkeys.
- **Optional: a dashboard on a third screen**, with weather, calendar and your own numbers. It can change to a clean background by itself when a meeting starts, so that screen is safe to share.

![A laptop with a TV as its big monitor, windows snapped into three zones](docs/zones.svg)

## What you need
- Windows 11, and a TV on HDMI that is set to **Extend** (Win+P)
- [PowerShell 7](https://aka.ms/powershell) and [Node.js](https://nodejs.org) 22 or newer
- Microsoft Edge for the dashboard window (part of Windows)
- [PowerToys](https://github.com/microsoft/PowerToys); the setup installs it if it is missing

## Install
Connect the TV first, then:

```
git clone https://github.com/Shalom-Karr/tv-modes
cd tv-modes
pwsh -ExecutionPolicy Bypass -File setup.ps1
```

With one extra screen, the setup takes that one as your TV. With more, it prints a list and asks you to put the right id in `config.json`, then to run it again.

What the setup changes on your computer:
- installs PowerToys for your user only, if it is missing. A new installation gets only FancyZones turned on
- turns on FancyZones and changes five of its settings: snapping without the Shift key, windows move along when the layout changes, no flashing, no layout names, square corners
- adds ten layouts and keeps the ones you have
- adds a `TV modes` folder to the Start menu, and two entries to Startup (`Win+R`, `shell:startup`)

You can run it again at any time.

## Use
| Key | What it does |
|---|---|
| Ctrl+Alt+1 | Zones on the TV on or off. Hold Shift while dragging to skip snapping |
| Ctrl+Alt+2 | Dashboard. With a side screen it switches between dashboard and meeting view |
| Ctrl+Alt+0 | Everything off: screens as Windows has them |

The green icon by the clock has the same and more: all layouts, "Show dashboard" on the screen where your mouse is (also with a double click), and the background for meetings.

While zones are on, the TV gets a plain background, so the gaps look like thin lines between the windows. Your own background comes back afterwards.

**Meeting view** (needs a side screen): closes the dashboard, minimizes the windows on that screen, hides its taskbar and shows a plain background. A small button in the corner leads back; people you share the screen with don't see it.

![The dashboard with made-up numbers](docs/board.png)

## Make the TV look like a monitor
This program can't change the settings of the TV itself. These help most:
- **Game mode or PC mode** on the TV. It removes most of the delay between mouse and picture.
- **Name the HDMI input "PC"**, if the TV lets you. Many TVs then show small text sharply (4:4:4 color).
- **Turn off overscan.** The setting is often called "Just scan", "Screen fit" or "Original size". It is needed if the edges are cut off.
- **Turn off sharpness, noise reduction and motion smoothing.**
- **For 4K at 60 Hz** the port, the cable and the TV all need HDMI 2.0 or newer. Some TVs also need "Enhanced" or "Deep color" turned on for that input.
- **Scale** in Windows: 100 to 150 percent if you sit close, more from the sofa.

## Settings
Everything is in `config.json`. The setup makes it from `config.example.json`.

| Name | Meaning |
|---|---|
| `tvId` | Id of the TV. `pwsh -File tv-mode.ps1 screens` lists all screens |
| `tvHz` | Refresh rate for the TV, usually 60 |
| `sideId` | Id of the side screen for the dashboard. Leave it empty if you have none; the dashboard then opens as a normal window |
| `port` | Port of the dashboard on your own computer |
| `weather` | Name and position of your town, `fahrenheit` or `celsius` |
| `sites` | Websites to check, with name and address |
| `services` | Programs on this computer to check, with name and port |
| `board` | File with your own numbers |

**Your own numbers:** copy `examples/board.json` to `board.json`, change it, and put `"board": "board.json"` in `config.json`. It can have `stats` (up to about six), `days`, `bars` and a `table`; leave out what you don't need. The page reads the file again every minute, so any script can write it.

**Calendar:** entries live in a file on your computer.

```
node events.js add --title "Team call" --date 2027-01-05 --time 14:30 --meeting
node events.js add --title "Lunch" --date 2027-01-04 --time 12:00 --repeat weekdays
node events.js list
node events.js remove <id>
```
With `--meeting`, the side screen changes to the meeting view two minutes before, and back afterwards. This happens only while the dashboard is open there.

## Limits
- Windows 11 only. Tested on one laptop with one TV and one side screen.
- The full setup has not been tested on a clean Windows yet.
- The layouts are made for a 16:9 TV.
- Two screens of the same model have the same id, so it can't tell them apart.
- It finds PowerToys only if it is installed for your user, not for the whole computer.
- The calendar isn't connected to Google or Outlook.
- The page has no password. It answers only on your own computer (`127.0.0.1`), but every program there can read it.
- The weather comes from [open-meteo.com](https://open-meteo.com), which gets the position in `config.json`. Sites in the list are visited every two minutes while the page is open. Nothing else leaves your computer.

## Files
| File | What it does |
|---|---|
| `tv-mode.ps1` | Switches between the modes. Writes `switch.log` in `%LOCALAPPDATA%\tv-modes` |
| `tv-tray.ps1` | The icon by the clock |
| `tv-hz.ps1` | Refresh rate. By hand: `pwsh -File tv-hz.ps1 -Id <id> -Hz 60`; add `-Save` to keep it after a restart |
| `front.ps1` | Brings a window to the front |
| `layouts.json` | The ten layouts |
| `server.js`, `public/`, `events.js` | The dashboard. No packages to install |

Tests: `node test.js`

## Remove
1. Press Ctrl+Alt+0, then click the icon by the clock > Settings > Close this menu icon.
2. Delete the `TV modes` folder in the Start menu, and `TV modes` and `TV modes menu` in Startup.
3. Delete this folder and `%LOCALAPPDATA%\tv-modes`. If you don't use PowerToys for anything else: `winget uninstall Microsoft.PowerToys`.

## License
[MIT](LICENSE)
