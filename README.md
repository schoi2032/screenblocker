# Screenblocker

A tiny macOS menu bar app that drops solid floating blocks over anything on your screen — handy for covering a flickering video tile, a distracting banner, or any area you don't want to see.

## Features

- **Global shortcut:** press `⌘ Return` to create a new block at your cursor (works from any app).
- **Move & resize:** drag a block to move it; drag edges or corners to resize it.
- **Customize:** right-click a block to pick a color, adjust opacity, or remove it.
- **Menu bar control:** create/remove blocks and quit from the menu bar icon.
- **Stays put:** blocks float above normal windows and appear across Spaces/full-screen apps.
- **Lightweight:** single-file Swift app, no dependencies, no permissions required.

## Install

1. Download [`docs/Screenblocker.dmg`](docs/Screenblocker.dmg) (or from the project site).
2. Open the DMG and drag **Screenblocker** into **Applications**.
3. Launch Screenblocker. Look for the overlapping-squares icon in the menu bar.

> This build is not notarized by Apple. On first launch, macOS may block it. If that happens, right-click the app in Applications and choose **Open**, then confirm.

## Usage

- `⌘ Return` — create a new block at the mouse pointer.
- **Drag** — move a block.
- **Drag edges/corners** — resize a block.
- **Right-click** — change color/opacity or remove the block.
- **Menu bar → Remove All Blocks** — clear everything.
- **Quit Screenblocker** — removes all blocks and releases the `⌘ Return` shortcut.

## Build from source

Requires Xcode command line tools (`xcode-select --install`).

```bash
./build.sh
```

This produces a universal (Apple silicon + Intel) `Screenblocker.app` and packages it as `docs/Screenblocker.dmg`.

To run locally without packaging:

```bash
swiftc -O -target "$(uname -m)-apple-macosx12.0" main.swift -o Screenblocker
./Screenblocker
```

## Notes

- macOS 12+.
- The app runs as a menu bar accessory (`LSUIElement`) with no Dock icon.
- Quitting the app unregisters its global shortcut so `⌘ Return` returns to normal.
