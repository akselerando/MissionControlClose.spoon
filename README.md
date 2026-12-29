# MissionControlClose.spoon

Close windows straight from Mission Control on macOS.

Open Mission Control, point at a window and press **W**. The window closes and
Mission Control stays open, so you can keep going. Outside Mission Control the key
behaves as normal.

This is a [Hammerspoon](https://www.hammerspoon.org) Spoon.

## Requirements

- macOS 27 or later. Tested on macOS 27.2.1.
- [Hammerspoon](https://www.hammerspoon.org) with the Accessibility permission
  (System Settings → Privacy & Security → Accessibility).

Earlier macOS versions draw Mission Control differently and are not supported.

## Install

```sh
git clone https://github.com/akselerando/MissionControlClose.spoon \
  ~/.hammerspoon/Spoons/MissionControlClose.spoon
```

Then add this to `~/.hammerspoon/init.lua` and reload Hammerspoon:

```lua
hs.loadSpoon("MissionControlClose"):start()
```

## Use

1. Open Mission Control (F3, or swipe up with three or four fingers).
2. Move the pointer over a window.
3. Press **W** or **Cmd+W**.

Apps with unsaved changes still show their usual save prompt.

## Options

Set these before calling `start()`:

```lua
local mcc = hs.loadSpoon("MissionControlClose")
mcc.key = "x"          -- key that closes the window (default "w")
mcc.allowCmd = false   -- also accept Cmd+key (default true)
mcc.showAlert = false  -- show the closed window's title (default true)
mcc:start()
```

## How it works

On macOS 27, Mission Control is drawn by the WindowManager process, which exposes
each window thumbnail through the Accessibility API together with the id of the
window it represents. When the key is pressed, the Spoon checks whether Mission
Control is under the pointer, finds the thumbnail there, and closes the matching
window through its normal close button.

Because it relies on how macOS describes Mission Control internally, a future
macOS update may break it.

## Limitations

- Only windows on the desktop currently in view can be closed.
- While Mission Control is open, the close key does nothing else, even when the
  pointer is not over a window.

## Licence

MIT
