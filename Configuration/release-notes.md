A personal fork of [Boring Notch](https://github.com/TheBoredTeam/boring.notch). (GPL-3.0)

**Download `travisNotch.zip`** below (not "Source code").

## What's new in 1.1.0
- **System tab**: pick up to 9 cards in Settings → System and drag them to reorder. New cards: Disk I/O, Bluetooth, Ports (stop a listening process), World clock, Markets, Screen time. The Temp card now leads with CPU temperature.
- **World clock**: shows the date next to each time, and cities are searched and picked (a US state, a city, a country, or Korean names) instead of typed.
- **Alerts**: a notice by the notch each time the battery crosses 10% while charging or on battery (on by default), and when the CPU reaches 50°C and every further 10°C (off by default). Both are in Settings → Alerts.
- **Notes**: up to 9 cards, each a memo or a to-do list.
- **Tabs**: switch tabs on or off and drag them left or right to reorder, in Settings → General.
- **Settings** are reorganized into General, Appearance, Home, System, Alerts, Shelf and About.

### Defaults changed
Settings you changed yourself are kept. Anything you never touched follows the new defaults: the volume/brightness HUD replacement is on (macOS asks for Accessibility access once; if you decline, it switches itself off), the closed-notch HUD shows a percentage, the HUD has a glow, battery step alerts are on, and tabs and System cards start in a new order. Change any of them in Settings.

## Install
1. Unzip `travisNotch.zip` and move `travisNotch.app` to `/Applications`.
2. The app is not notarized, so macOS blocks it. **Before opening it**, run this once in Terminal:
   ```
   xattr -dr com.apple.quarantine /Applications/travisNotch.app
   ```
3. Open travisNotch.

If you already saw "travisNotch Not Opened", click **Done** (not "Move to Trash"), then do step 2.

## Updates
From v1.0.1 on, the app checks this repository for updates automatically (it never installs official Boring Notch updates).
If you have v1.0.0, install v1.0.1 manually once.

## Notes
- Fan control and lid-closed awake ask for your admin password on first use, and again after each update, to install a root helper at `/usr/local/libexec/boringnotch-helper`.
- The Claude usage card only works if Claude Code is signed in on that Mac.
