# Inalterm Optimiza

**A Windows terminal that leaves more room for the command line.**

[Upstream v0.2.2](https://github.com/gelenmedya/inalterm/tree/v0.2.2) · [Changes](https://github.com/JacobOptimiza/inalterm-optimiza/compare/a729555a78372af78dd1ea59b0937273b37c9668...optimiza) · [MIT](LICENSE) · [Companion file manager](https://github.com/JacobOptimiza/rustyfiles-optimiza)

[Optional Dark Optimized theme and JetBrains Mono settings](optional/)

[Update directly from Nushell](local/LEEME.md) with a verified release and offline rollback.

![Two terminal panes sharing a single row of tabs and window controls](docs/optimiza/tabs.png)

I use split panes to keep a shell, a build and an interactive coding session in view. On a laptop, every permanent toolbar competes with the last lines of output. This fork puts window controls on the tab row and moves occasional actions into the menu beside **+**.

## What changed

<img align="right" width="270" src="docs/optimiza/commands.png" alt="Profile menu with split commands, file tree, command palette, settings and shortcut hints">

**One row for tabs and window controls.** The top-right pane hosts minimize, maximize and close. A free area stays available for dragging. Zoom a pane or close a split and the controls follow the visible layout.

**A menu for occasional tasks.** Pick a shell, split the pane, toggle the tree or open settings from the same dropdown. Select the current folder to move the tree root to a parent. The scrollable menu replaces the separate breadcrumb and status bars. The footer shows the shell, grid size, theme, backdrop, version and any pending restart. Activity indicators stay on the tabs.

**More reliable paste negotiation on Windows.** The terminal answers a query for Win32 input mode 9001 using its actual input state. A client asking about both bracketed paste and Win32 input can now distinguish enabled from disabled. This change concerns protocol replies, with no clipboard watcher.

<br clear="right">

## How the layout works

The [caption code](crates/inal-panes/src/compact.rs) walks the split tree, skipping closing panes. It reserves 152 logical pixels in the owning pane. Below 280 logical pixels it puts the window controls above the tabs so **+** and the menu remain reachable. That extra row is intentional on narrow layouts.

The [menu](crates/inalterm/src/app/compact.rs) reuses the existing commands and shortcut hints. The [terminal engine](crates/inal-term/src/engine.rs) handles mode queries independently of the layout. The design goal is less visual clutter and fewer pointer movements. No shell or AI startup speedup is claimed.

## Try it on Windows

Install [Rustup](https://rustup.rs/), Git and Visual Studio Build Tools with **Desktop development with C++** and a Windows SDK. Run in PowerShell.

```powershell
git clone -b optimiza https://github.com/JacobOptimiza/inalterm-optimiza.git
cd inalterm-optimiza
rustup toolchain install 1.100.1 --profile minimal
cargo +1.100.1 build --locked --release -p inalterm
$env:INALTERM_CONFIG_DIR = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
.\target\release\inalterm.exe
```

Keep the generated ConPTY files beside the executable. The temporary configuration directory isolates this session from existing settings. Any available shell can be used. No personal shell profile is required.

### Check the changes

```powershell
cargo +1.100.1 test --locked -p inal-panes -p inal-term --lib
```

1. Split right, then down. Zoom and restore a pane, close the top-right pane and check that only one set of window controls remains.
2. Narrow the right pane until the controls move above its tabs. Open the dropdown and choose a parent directory.
3. Paste two harmless lines into an editor that supports bracketed paste. Check that the line break survives.

## Credits and scope

Independent Windows fork by [JacobOptimiza](https://github.com/JacobOptimiza) of [inalterm](https://github.com/gelenmedya/inalterm) by Özer Güzel (gelenmedya). Screenshots show the compact layout from a local Windows build. The upstream project maintains the terminal, renderer and platform support. Other operating systems have not been verified for these changes.

This is a source distribution. Official updates may replace a custom build. See the [original documentation](https://github.com/gelenmedya/inalterm/blob/v0.2.2/README.md), [MIT license](LICENSE) and [third-party notices](THIRD-PARTY-NOTICES.md).
