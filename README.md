# EdgePad

A small menu bar app for the Mac. Hold either ⌘ key and your trackpad becomes a control pad.

## Contents

- [The trackpad at a glance](#the-trackpad-at-a-glance)
- [Top buttons](#top-buttons)
- [Side sliders](#side-sliders)
- [Bottom slider](#bottom-slider)
- [Gestures](#gestures)
- [Menu bar](#menu-bar)
- [Settings](#settings)
- [Requirements](#requirements)
- [Build and run](#build-and-run)
- [Permissions](#permissions)
- [Troubleshooting](#troubleshooting)
- [Files](#files)
- [Limitations](#limitations)

## The trackpad at a glance

```
+-----------------------------------------------+
|   Previous   |   Play/Pause   |     Next      |   top buttons
+-----+---------------------------------+-------+
|     |                                 |       |
|  B  |           gesture area          |   V   |   B = brightness
|     |                                 |       |   V = volume
|     +---------------------------------+       |
|     |          bottom slider          |       |
+-----+---------------------------------+-------+
```

Everything works only while **⌘ is held**. Without it the trackpad behaves as usual.

For the bottom slider and gestures, **press ⌘ first, then put your finger down**. A finger that was already resting on the trackpad keeps moving the pointer.

## Top buttons

Hold ⌘ and tap, or physically press, a button at the top of the trackpad. The row spans the full width.

- A tap must be short (under half a second) and the finger must stay nearly still.
- The default is three buttons: Previous, Play/Pause, Next.
- You can have 1 to 8 buttons, each with its own width. The row height is adjustable.

| Action | What it does |
|---|---|
| Previous, Next | Presses the media key |
| Play/Pause | Presses the media key, then shows Playing or Paused |
| Mute | Mutes the speakers |
| Volume down, Volume up | One volume step |
| Screenshot | Select an area (press Space to pick a window, Esc to cancel). Saved to the Desktop and copied |
| Keyboard shortcut | Sends keys you recorded to the app in front |
| Apple Shortcut | Runs one of your shortcuts from the Shortcuts app |

To change a button, open **Settings → Controls** and click it in the trackpad picture. **Try it** runs the action straight away.

When recording a keyboard shortcut, press **Record**, then the keys. **Esc** cancels.

## Side sliders

| Edge | Slide up or down to change |
|---|---|
| Left | Brightness of the built-in display |
| Right | Volume |

- These press the real media keys, so macOS shows its own popup and plays its own sound.
- The pointer holds still while you slide.
- Start below the button row.
- **Sensitivity** sets how far your finger travels for each of the Mac's 16 steps.
- **Side bar width** sets how much of each edge responds (12% by default).

## Bottom slider

Hold ⌘, put a finger on the bottom edge, then slide left or right. Choose what it does under **Settings → Sliders → Bottom edge**.

| Setting | Slide right | Slide left |
|---|---|---|
| **Scrub** (default) | Sends → | Sends ← |
| **Switch apps** | Next app | Previous app |
| **Off** | The bottom becomes part of the gesture area | |

- **Scrubbing** sends arrow keys, so it works in any player that seeks with them. The player must be in front.
- **Switch apps** opens the usual ⌘Tab switcher. Release ⌘ to go to the highlighted app.
- If your finger moves upward first, the slider stays out of the way and the pointer moves.
- **Bottom bar height** sets how tall the strip is (12% by default).

## Gestures

Hold ⌘, draw a shape with **one finger** in the gesture area, then **lift your finger while still holding ⌘**. A trail on screen shows what you are drawing.

| Shape | How to draw it | Default action |
|---|---|---|
| Tick ✓ | From the left: short stroke down, long stroke up | Copy text from screen |
| Circle ○ | Either direction, starting anywhere on it | Mic mute |
| Z | From the top left | Keep awake |
| Caret ∧ | Up then down, from either side | Open latest download |
| L | Down, then right | Work setup |

Matching is relaxed, so shapes can be rough. Shapes cannot be rotated: up must be up. If a stroke is about as close to two shapes, nothing happens.

To cancel, release ⌘, add a second finger, or click.

### What the actions do

- **Copy text from screen:** select an area and the text in it is copied. It is read on your Mac, and the temporary image is deleted.
- **Mic mute:** mutes or unmutes the current input device. Some microphones cannot be muted this way, and EdgePad tells you.
- **Keep awake:** stops the display and the Mac from sleeping while idle. It ends when you draw the shape again or quit EdgePad. Closing the lid still puts the Mac to sleep.
- **Open latest download:** opens the newest item in Downloads. Apps, installers and scripts are only shown in Finder, never run.
- **Work setup:** opens your chosen apps, folders and websites together. Add them at the bottom of **Settings → Gestures**.
- **Keyboard shortcut** and **Apple Shortcut:** the same as for buttons.

Each gesture can be given any of these actions or set to **Off**. You can also turn all gestures off.

### Command-clicking

While ⌘ is held, a new touch in the gesture area draws instead of moving the pointer. To ⌘-click something, move the pointer there first, then press ⌘ and click.

## Menu bar

The EdgePad icon has **Enabled**, **Settings…** and **Quit EdgePad**.

Two more icons appear only when needed. Click one to turn that state off.

| Icon | Meaning |
|---|---|
| Crossed-out microphone | The mic is muted |
| Cup | Keep awake is on |

## Settings

| Page | What is there |
|---|---|
| Controls | Trackpad picture, button actions and sizes, number of buttons |
| Gestures | Action for each shape, work setup list, gestures on or off |
| Sliders | Bottom edge action, bar sizes, sensitivity |
| Haptics | Trackpad ticks on or off; Light, Medium or Strong |
| General | Enable EdgePad, start at login |
| Permissions | What is allowed, with a button to allow it |
| Troubleshooting | What EdgePad is detecting right now |

The settings window opens when you launch the app, but not when it starts at login. The activation key is set in code (`main.swift`).

## Requirements

- macOS 26 or later (uses Liquid Glass). Built and run on macOS 27.2, MacBook Air M1.
- Xcode, to build.

## Build and run

```sh
sh build.sh
pkill -x EdgePad; /usr/bin/open EdgePad.app
```

## Permissions

Both are in System Settings → Privacy & Security.

| Permission | Needed for |
|---|---|
| Accessibility | Noticing ⌘, holding the pointer still and sending keys. Required |
| Screen & System Audio Recording | Screenshot and Copy text from screen. Only if you use them |

The app is ad-hoc signed, so macOS treats each rebuild as a new app. After rebuilding, reset the old permissions and allow them again:

```sh
tccutil reset Accessibility local.edgepad
tccutil reset ScreenCapture local.edgepad
```

A reset removes EdgePad from the list. To add it back, use **Allow…** on the Permissions page, or click **+** in System Settings and choose `EdgePad.app`.

## Troubleshooting

| Problem | Try |
|---|---|
| Stops working after sleep | EdgePad reconnects a couple of seconds after waking. If it does not, quit and open it again |
| Nothing happens | Check Accessibility is on, and **Enabled** is ticked in the menu |
| Permission is on but it still does nothing | Run the reset commands above and allow it again |
| Not listed under Screen Recording | Click **Allow…** on the Permissions page, or add it with **+** |
| A gesture does the wrong thing or nothing | Press ⌘ before touching, start in the middle, and draw larger |
| Scrubbing does nothing | Click the video player first, so it is in front |

**Settings → Troubleshooting** shows the Command key state, finger count, zone and recent events. The events are also saved to `~/Library/Logs/EdgePad.log`, which starts fresh at each launch.

## Files

| File | Purpose |
|---|---|
| `main.swift` | Trackpad touches, key and mouse events, side sliders, menu |
| `buttons.swift` | Top button row and tap detection |
| `bottom.swift` | Bottom edge slider |
| `recognizer.swift` | Shape matching |
| `gestures.swift` | Stroke tracking and drawing trail |
| `actions.swift` | Gesture actions |
| `shortcuts.swift` | Keyboard shortcut and Apple Shortcut actions |
| `screenshot.swift` | Screenshot button action |
| `nowplaying.swift` | Playing or paused state |
| `ui.swift` | Settings window |
| `gesturespage.swift` | Gestures settings page |
| `indicators.swift` | Mic and keep awake menu bar icons |
| `monitor.swift` | Live view and log |
| `toast.swift` | Popup shown after an action |
| `haptics.swift` | Trackpad ticks |
| `login.swift` | Start at login |
| `icon.swift` | Draws the app icon |
| `menuicon.swift` | Draws the menu bar icon |
| `build.sh` | Builds `EdgePad.app` |

## Limitations

- Uses Apple's private MultitouchSupport framework to read touches, so a macOS update could break it.
- Because ⌘ is used in many shortcuts, a finger moving on a side edge during one can change volume or brightness.
- Gestures are limited to the five shapes above.
