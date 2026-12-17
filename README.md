# Ratio Windows

A small macOS menu bar app that sizes any window to an aspect ratio (16:9, 9:16, 4:3, 3:4, 1:1, 16:10, or the shape of a 14" MacBook Pro screen), makes it as big as the screen allows, and keeps that ratio when you resize it.

It was built for recording on an ultrawide monitor: put the app you are presenting in a 16:9 window on one side, keep your notes on the other, and pick that window in your screen recorder. No cropping, no measuring.

## What it does

- **Fit to a ratio.** Resizes the front window to the largest size with that ratio on its screen. On a 3440×1440 display, 16:9 comes out at about 2515×1415 (the full usable height). The window stays on the side it was already on (left, center or right).
- **Keep the ratio.** A fitted window is locked. Drag any edge or corner and, when you let go, it snaps back to the ratio. The edge you dragged wins.
- **Move it around.** Left, center, right, and next display. A locked window refills the height of the new spot with its ratio. An unlocked window keeps its size.

## Shortcuts

All of them use **Control + Option + Shift**, so they don't clash with Rectangle's defaults.

| Shortcut | Action |
| --- | --- |
| ⌃⌥⇧ 1 | Fit to 16:9 |
| ⌃⌥⇧ 2 | Fit to 9:16 |
| ⌃⌥⇧ 3 | Fit to 4:3 |
| ⌃⌥⇧ 4 | Fit to 3:4 |
| ⌃⌥⇧ 5 | Fit to 1:1 |
| ⌃⌥⇧ 6 | Fit to 16:10 |
| ⌃⌥⇧ 7 | Fit to Macbook Pro Screen (1512:982, about 1.54:1) |
| ⌃⌥⇧ 0 | Unlock the front window |
| ⌃⌥⇧ ← | Move to the left |
| ⌃⌥⇧ C | Move to the center |
| ⌃⌥⇧ → | Move to the right |
| ⌃⌥⇧ N | Move to the next display |

Everything is also in the menu bar icon's menu.

## Install

No Xcode needed. Paste this in Terminal (installs or updates to the latest release):

```bash
curl -fsSL https://raw.githubusercontent.com/Frank16UX/ratio-windows/main/scripts/install.sh | bash
```

Or download **RatioWindows.dmg** from [Releases](https://github.com/Frank16UX/ratio-windows/releases/latest) and drag the app to Applications. The app isn't notarized by Apple, so the first launch from the DMG is blocked: open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** (or run `xattr -dr com.apple.quarantine "/Applications/Ratio Windows.app"`). The Terminal installer doesn't need this step.

Needs an Apple Silicon Mac with macOS 13 or later.

## First run

1. The aspect ratio icon appears in the menu bar.
2. macOS asks you to allow Ratio Windows under **System Settings → Privacy & Security → Accessibility**. Switch it on. Without it, the app can't move other windows.
3. Click any window, press **⌃⌥⇧ 1**, and it becomes 16:9 at full height.

## Build from source

You need the Xcode Command Line Tools (`xcode-select --install`).

```bash
make cert   # once per machine: creates a stable local signing identity
make run    # builds "build.noindex/Ratio Windows.app" and launches it
make test   # checks the sizing math
make install  # builds and installs into /Applications, without publishing a release
```

`make help` lists the rest (`dmg`, `release`, `ci-secrets`).

## Releases

Every push to `main` that changes code publishes a new release through GitHub Actions, once the signing identity has been handed to the workflow with `make ci-secrets` (run it once, on the Mac that has it). Until then, publish from that Mac with `make release`. Patch versions go up on their own; for a bigger jump, raise `CFBundleShortVersionString` in `Resources/Info.plist`.

Every release must be signed with the same "Ratio Windows Development" identity. macOS ties the Accessibility permission to that signature, so a release signed differently would make everyone turn the permission on again.

## Limits worth knowing

- **The ratio is restored after you let go, not during the drag.** macOS has no public way for one app to constrain another app's window while it is being resized. The app watches for resize events through the Accessibility API and corrects the window once the mouse button comes up. Correcting mid-drag would make the window shake.
- **The ratio covers the whole window, title bar included.** That matches what a recorder captures when you pick a window.
- **Some apps won't take an exact size.** Terminals snap to whole character cells and some apps have a minimum width. You get the closest size the app accepts.
- **An ad-hoc build loses the permission.** Without `make cert`, each build is signed ad hoc and looks like a new app to macOS. If the app stops moving windows after a rebuild, remove it from the Accessibility list and add it again, or run `tccutil reset Accessibility com.franklinperez.RatioWindows`.
- **Locks don't survive a restart** of Ratio Windows or of the locked app.

## Project layout

- `Sources/RatioCore`: the sizing math, with no AppKit in it.
- `Sources/RatioWindows`: the menu bar app (Accessibility, shortcuts, menu).
- `Sources/ratio-selftest`: a quick check of the math.
- `Resources/AppIcon.svg`: the app icon's source, designed by Frank. `Resources/AppIcon.icns` is exported from it (rendered at 824 px on the 1024 px macOS icon grid).
- `scripts/`: building the `.app` and DMG, signing, releasing, and the one-line installer.
