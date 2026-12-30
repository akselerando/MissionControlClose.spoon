# MissionControlClose.spoon

Close windows straight from Mission Control on macOS.

Open Mission Control, point at a window and press **W**. The window closes and
Mission Control stays open, so you can keep going. Outside Mission Control the key
behaves as normal.

This is a [Hammerspoon](https://www.hammerspoon.org) Spoon.

## Requirements

- macOS 27 or later. Tested on macOS 27.2.1.
- [Hammerspoon](https://www.hammerspoon.org) with the Accessibility permission
  (System Settings → Privacy & Security → Accessibility). Tested with Hammerspoon 1.1.1.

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

To update, run `git pull` in `~/.hammerspoon/Spoons/MissionControlClose.spoon` and
reload Hammerspoon. To uninstall, delete that folder and remove the line from
`init.lua`.

## Use

1. Open Mission Control (F3, or swipe up with three or four fingers).
2. Move the pointer over a window.
3. Press **W** or **Cmd+W**.

Each press closes one window; holding the key down does not close more. Apps with
unsaved changes still show their usual save prompt.

## Options

```lua
local mcc = hs.loadSpoon("MissionControlClose")
mcc.key = "x"          -- the key that closes the window (default "w")
mcc.allowCmd = false   -- false: only the plain key works; true (default): Cmd+key works too
mcc.showAlert = false  -- false: no on-screen message; true (default): show the window's title
mcc:start()
```

`key` is a key name as used by Hammerspoon's
[`hs.keycodes.map`](https://www.hammerspoon.org/docs/hs.keycodes.html#map), such as
`"x"` or `"delete"`, or a numeric key code. Options can also be changed after
`start()`; they take effect on the next key press.

On keyboard layouts that have no key for the chosen letter (Russian or Greek, for
example), the key in the same position as on a US keyboard is used.

## How it works

On macOS 27, Mission Control is drawn by the WindowManager process, which exposes
each window thumbnail through the Accessibility API together with the id of the
window it represents. When the key is pressed, the Spoon asks WindowManager whether
Mission Control is open, finds the thumbnail under the pointer, and closes the
matching window through its normal close button.

Because it relies on how macOS describes Mission Control internally, a future
macOS update may break it.

## Limitations

- Tested on a single display only. Multiple displays, full-screen apps and Split
  View are handled in the code but have not been tried.
- Only windows that Mission Control shows on the desktop in view can be closed.
  Minimised and hidden windows are not shown there.
- While Mission Control is open, the close key does nothing else, even when the
  pointer is not over a window.

## Licence

MIT
