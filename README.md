[![license](https://img.shields.io/github/license/thabet1thabet1/PeekDock)](LICENSE)
[![release](https://img.shields.io/github/v/tag/thabet1thabet1/PeekDock?label=release)](https://github.com/thabet1thabet1/PeekDock/tags)

<p align="center"><img src="icon.png" width="160" alt="PeekDock icon"></p>

# PeekDock

PeekDock shows you an app's windows right from the Dock.

Hover over a Dock icon, press **Space**, and pick the window you want.

![PeekDock showing three Notes windows above the Dock](assets/preview.png)

## Features

- Animated window previews that grow out of the Dock
- Choose windows with the arrow keys or 1–9, then press Return
- Close a window from its preview with the × button
- Change the shortcut, or reset it to Space
- Start at login
- Menu bar icon with four styles, which you can also hide

## Installation

Requires macOS 14 or newer and Apple's Command Line Tools (`xcode-select --install`).

### Homebrew

```bash
brew install thabet1thabet1/tap/peekdock
mkdir -p ~/Applications && cp -R "$(brew --prefix peekdock)/PeekDock.app" ~/Applications/
open ~/Applications/PeekDock.app
```

To update, run `brew upgrade peekdock`, then run the `cp` line again.

### Build from source

```bash
git clone https://github.com/thabet1thabet1/PeekDock.git
bash PeekDock/build.sh
```

## Permissions

Turn PeekDock on in **System Settings → Privacy & Security**, then quit and reopen it:

- **Accessibility**, to read the Dock and focus windows
- **Screen Recording**, to draw the previews

The app is not notarized. After an update or rebuild you may need to grant both permissions again.

## Known limits

Windows on other desktops or in full-screen spaces may not appear. PeekDock uses a few private macOS functions, so a future macOS update could break it.

## Contact

peekdock@gmail.com

## License

See [LICENSE](LICENSE).
