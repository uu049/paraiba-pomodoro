# Paraiba

A quiet, floating Pomodoro timer for macOS. There are no alarms and no system notifications: when a phase ends, the whole widget flashes **Paraíba turquoise** three times, then the next phase starts on its own.

![Floating countdown](docs/screenshots/panel-dark.png)

[中文说明](README.zh-CN.md) · [Download latest release](https://github.com/uu049/paraiba-pomodoro/releases/latest)

## Download

**Prebuilt installer:** [Paraiba v1.1](https://github.com/uu049/paraiba-pomodoro/releases/latest) (Apple Silicon, macOS 14+). Unzip it and drag `Paraiba.app` into Applications.

The app is ad-hoc signed, not notarized. If macOS blocks the first launch, right-click `Paraiba.app` → Open. The SHA-256 checksum is included in the release notes.

## Features

- An always-on-top countdown widget that shows on every Space.
- Fully automatic cycle: study → flash ×3 → break → flash ×3 → … until the configured number of study periods is done.
- A segmented "energy bar": one segment per study period. It fills while you study, and full segments turn into a deeper, solid accent color.
- Silent reminders: three Paraíba-turquoise flashes (about 0.26 s on, 0.18 s off) instead of sounds or system notifications.
- Presets **and** custom values for study time, break time, and the number of periods.
- Light, dark, and follow-system appearances.
- Draggable widget that remembers its position. Resize it from 75% to 150% with the bottom-right grip (double-click to reset to 100%) or the preset sizes in the Window menu.
- Fully offline: no network access, no account, and no permission prompts.

## Requirements and build

- macOS 14 or later, Apple Silicon. Tested on macOS 26.4.
- Xcode Command Line Tools (for `swiftc`).

Build from source:

```bash
git clone https://github.com/uu049/paraiba-pomodoro.git
cd paraiba-pomodoro
./build_app.sh
open dist/Paraiba.app
```

`build_app.sh` creates `dist/Paraiba.app` and `dist/Paraiba-v1.1.zip`. To install, drag `Paraiba.app` into your Applications folder. The build output directories `.build/` and `dist/` are not tracked by git. The script also generates the app icon (run `REBUILD_ICON=1 ./build_app.sh` to force that) and applies a local ad-hoc signature.

## Using the floating widget

| Action | Where / result |
| --- | --- |
| Start / pause / resume | The round button on the left |
| Collapse / expand | The chevron on the right. Expanded view shows the current phase, period number, a settings link, and the full energy bar |
| Move the widget | Drag the small bar at the top; its position is remembered |
| Resize the widget | Drag the diagonal-arrows grip in the bottom-right corner, **75%–150%**; double-click to return to 100% |
| Open time settings | The gear at right when expanded, the menu-bar timer icon →「时段设置…」or `⌘,` |
| Quit | Menu-bar timer icon →「退出 Paraiba」or `⌘Q` |

The menu-bar timer icon also has a「悬浮窗大小」submenu with 75% / 100% / 125% / 150% presets. The same presets are in the main Window menu (「窗口 › 悬浮窗大小」).

Window size, position, appearance, and the most recent settings are remembered. **The running countdown itself is not saved** — quitting the app ends the current group.

### The energy bar

The bar at the bottom of the widget is split into as many segments as the configured number of periods. Each segment represents one **study period**. The active segment fills as you study; once full, it gets a deeper solid accent color. Completed study segments stay full during breaks, and every segment is solid when the whole group is done.

## Custom durations

The leftmost **＋** button in each of the three rows opens a small input dialog:

- Study: presets 20 / 15 / 30 / 45 / 60 minutes; custom range 1–180.
- Break: presets 5 / 10 / 15 / 20 / 25 minutes; custom range 1–180.
- Total periods: presets 2 / 4 / 6 / 8 / 10; custom range 1–20.

Enter an integer and confirm; the new value is added to that row and selected automatically. Invalid input is rejected with an inline message.

## Timing and reminder rules

- "Total periods" is the **number of study periods**. For example, 4 study periods means 4 study blocks and 3 breaks:
  `study → flash → break → flash → study → flash → break → flash → study → flash → break → flash → study → flash → all done`
- There is no break after the final study block. When everything is finished the widget shows「完成」and「全部完成」.
- The study phase accent is blue; the break phase accent is warm orange. Both have light and dark palettes.
- A phase-end reminder is **silent**: the whole card switches to Paraíba turquoise and flashes three times, then the next phase starts and counts automatically. The pause button is disabled during this brief flash sequence.
- Pause only freezes the countdown; resume continues from the remaining time. After completion, the circular arrow button starts another round with the same settings.

## Appearance

Use the round icon at the top-left of the settings window to choose **Follow System / Light / Dark**. The choice applies to both the settings window and the floating widget; Follow System tracks the current macOS appearance.

<p>
  <img src="docs/screenshots/settings-light.png" width="420" alt="Light settings" />
  <img src="docs/screenshots/settings-dark.png" width="420" alt="Dark settings" />
</p>

## Project layout

```
.
├── Sources/
│   ├── Models.swift        # configuration, state machine, timer/pause/flash sequence
│   ├── Theme.swift         # light, dark, and Paraíba-turquoise palettes
│   ├── SettingsView.swift  # time settings and custom-value inputs
│   ├── FloatingPanelView.swift
│   ├── WindowSupport.swift # drag and resize handles, floating window classes
│   ├── AppCoordinator.swift
│   └── main.swift
├── Tests/ModelTests.swift  # state machine, flash count, pause tests
├── Scripts/make_icon.swift
├── Resources/
├── docs/screenshots/
├── build_app.sh
├── LICENSE
├── README.md
└── README.zh-CN.md
```

Run the state-machine tests:

```bash
swiftc -swift-version 5 -target arm64-apple-macos14.0 \
  -module-cache-path "$PWD/.build/module-cache" \
  Sources/Models.swift Tests/ModelTests.swift -o .build/model_tests
.build/model_tests
```

They cover the full automatic cycle for two study periods, three flashes at each boundary (nine rising edges), the first study segment staying full during a break, all segments full at completion, and pause/resume timing.

## License

[MIT](LICENSE)
