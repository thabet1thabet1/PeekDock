<p align="center"><img src="icon.png" width="128" alt="PeekDock icon"></p>

# PeekDock

See an app's windows right from the Dock. Hover over a Dock icon, press **Space**, and click the window you want.

## Features
- Animated window previews that grow out of the Dock
- Changeable shortcut
- Choose windows with the arrow keys or 1–9, then press Return
- Close a window from its preview with the × button
- Start at login, and an optional menu bar icon

## Requirements
macOS 14 or newer, and Apple's Command Line Tools (`xcode-select --install`).

## Install with Homebrew
```bash
brew tap thabet1thabet1/tap
brew install thabet1thabet1/tap/peekdock
mkdir -p ~/Applications && cp -R "$(brew --prefix peekdock)/PeekDock.app" ~/Applications/
open ~/Applications/PeekDock.app
```
To update, run `brew upgrade peekdock`, then run the `cp` line again.

## Build from source
```bash
git clone https://github.com/thabet1thabet1/PeekDock.git
bash PeekDock/build.sh
```

## Permissions
Turn PeekDock on in **System Settings → Privacy & Security** under **Accessibility** (to read the Dock and focus windows) and **Screen Recording** (to draw the previews). Then quit and reopen it.

The app is not notarized. After an update or rebuild you may need to grant both permissions again.

## Known limits
Windows on other desktops or in full-screen spaces may not appear. PeekDock uses a few private macOS functions, so a future macOS update could break it.

## Contact
peekdock@gmail.com
