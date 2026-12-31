# MissionControlClose

Close windows straight from Mission Control on macOS.

Open Mission Control, point at a window and press **W**. The window closes and
Mission Control stays open, so you can keep going. Outside Mission Control the key
behaves as normal.

This is a Spoon for [Hammerspoon 2](https://github.com/Hammerspoon/Hammerspoon2).

## Requirements

- macOS 27 or later. Tested on macOS 27.2.1.
- Hammerspoon 2 (tested with 2.0.1), with the Accessibility permission
  (System Settings → Privacy & Security → Accessibility).

## Install

Add this to `~/.config/Hammerspoon2/init.js` and reload. Hammerspoon 2 downloads the Spoon
the first time:

```js
hs.spoons.use("MissionControlClose", {
    source: "akselerando/spoons",
    start: true
})
```

To update, run `hs.spoons.update("MissionControlClose")` in the Hammerspoon 2 console. To
uninstall, run `hs.spoons.uninstall("MissionControlClose")` and remove the lines above.

## Use

1. Open Mission Control (F3, or swipe up with three or four fingers).
2. Move the pointer over a window.
3. Press **W** or **Cmd+W**.

Each press closes one window; holding the key down does not close more. Apps with
unsaved changes still show their usual save prompt.

## Options

| Option | Default | Meaning |
|---|---|---|
| `key` | `"w"` | The key that closes the window: a key name such as `"x"` or `"delete"`, or a numeric key code |
| `allowCmd` | `true` | Whether Cmd+key works as well as the plain key |
| `showAlert` | `true` | Whether to show the title of the window being closed |

```js
hs.spoons.use("MissionControlClose", {
    source: "akselerando/spoons",
    config: { key: "x", allowCmd: false, showAlert: false },
    start: true
})
```

Options can also be changed while the Spoon is running; they take effect on the next key
press. On keyboard layouts that have no key for the chosen letter (Russian or Greek, for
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
