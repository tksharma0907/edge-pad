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

Open them from the menu bar icon → **Settings…**. Click a zone in the trackpad picture to change it.

- Edge width and slide sensitivity
- Number of top buttons (1 to 8) and each button's action: Previous, Play/Pause, Next, Mute, Volume down, Volume up
- Turn the button row, or all of EdgePad, on and off

The activation key and the height of the button row are set in code (`main.swift`, `buttons.swift`).

## Troubleshooting

Menu bar icon → **Troubleshoot…** shows the ⌘ state, finger count, zone and recent events. The same events are saved to `~/Library/Logs/EdgePad.log`, which starts fresh at each launch.

If nothing responds, check Accessibility first.

## Files

| File | Purpose |
|---|---|
| `main.swift` | Trackpad touches, key and mouse events, media keys, menu |
| `buttons.swift` | Top button row and tap detection |
| `ui.swift` | Settings window |
| `monitor.swift` | Live view and log |
| `icon.swift` | Draws the app icon |
| `build.sh` | Builds `EdgePad.app` |

## Limitations

- Uses Apple's private MultitouchSupport framework to read touches, so a macOS update could break it.
- Because ⌘ is used in many shortcuts, a finger moving on an edge during one can change volume or brightness.
