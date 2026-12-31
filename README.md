# Spoons

Spoons for [Hammerspoon 2](https://github.com/Hammerspoon/Hammerspoon2).

| Spoon | What it does |
|---|---|
| [MissionControlClose](MissionControlClose.spoon2/README.md) | Close the window under the pointer in Mission Control by pressing W |

## Install

Name the Spoon you want and give this repository as its source in
`~/.config/Hammerspoon2/init.js`, then reload Hammerspoon 2:

```js
hs.spoons.use("MissionControlClose", {
    source: "akselerando/spoons",
    start: true
})
```

Each Spoon's own README covers its options and requirements.

## Licence

MIT
