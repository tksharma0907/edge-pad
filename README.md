# EdgePad

A small menu bar app for the Mac. Hold either ⌘ key and your trackpad becomes a control pad.

## Controls

| Hold ⌘ and... | Result |
|---|---|
| Slide on the left edge | Brightness |
| Slide on the right edge | Volume |
| Tap or press the top of the trackpad | Run that button (default: Previous, Play/Pause, Next) |

The button row spans the full width. Start edge slides below it.

## Requirements

- macOS 26 or later (uses Liquid Glass). Built and run on macOS 27.2, MacBook Air M1.
- Xcode, to build.

## Build and run

```sh
sh build.sh
pkill -x EdgePad; /usr/bin/open EdgePad.app
```

Then turn on **EdgePad** in System Settings → Privacy & Security → Accessibility.

The app is ad-hoc signed, so macOS treats each rebuild as a new app. After rebuilding, reset the old permission and turn it on again:

```sh
tccutil reset Accessibility local.edgepad
```

## Settings

Open them from the menu bar icon → **Settings…**. The sidebar has these pages:

- **Controls:** a picture of the trackpad. Click a button to set its action and width. Also the button row's height and number of buttons (1 to 8). Actions: Previous, Play/Pause, Next, Mute, Volume down, Volume up, Screenshot (select an area; saved to the Desktop and copied), Keyboard shortcut (record the keys) and Apple Shortcut (pick one of yours).
- **Sliders:** side bar width and sensitivity.
- **Haptics:** ticks on or off, and Light, Medium or Strong.
- **General:** enable EdgePad and start at login.
- **Permissions:** Accessibility, and Screen Recording for screenshots.
- **Troubleshooting:** the Command key state, finger count, zone and recent events. They are also saved to `~/Library/Logs/EdgePad.log`, which starts fresh at each launch.

The activation key is set in code (`main.swift`).

## Files

| File | Purpose |
|---|---|
| `main.swift` | Trackpad touches, key and mouse events, media keys, menu |
| `buttons.swift` | Top button row and tap detection |
| `ui.swift` | Settings window |
| `monitor.swift` | Live view and log |
| `toast.swift` | Popup shown after a button tap |
| `haptics.swift` | Trackpad ticks |
| `login.swift` | Start at login |
| `screenshot.swift` | Screenshot button action |
| `nowplaying.swift` | Playing or paused state |
| `shortcuts.swift` | Keyboard shortcut and Apple Shortcut actions |
| `icon.swift` | Draws the app icon |
| `menuicon.swift` | Draws the menu bar icon |
| `build.sh` | Builds `EdgePad.app` |

## Limitations

- Uses Apple's private MultitouchSupport framework to read touches, so a macOS update could break it.
- Because ⌘ is used in many shortcuts, a finger moving on an edge during one can change volume or brightness.
