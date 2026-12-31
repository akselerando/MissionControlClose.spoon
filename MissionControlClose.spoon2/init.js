/**
 * MissionControlClose
 *
 * Close the window under the mouse pointer while Mission Control is open.
 *
 * Open Mission Control, point at a window thumbnail and press W (or Cmd+W). The window
 * closes and Mission Control stays open. Outside Mission Control the key is passed through
 * untouched.
 *
 * Settings (set them directly, or with the `config` option of `hs.spoons.use()`):
 *
 * - `key` (string or number, default "w"): the key that closes the window. Either a key name
 *   from `hs.keycodes.map` (case does not matter) or a numeric key code.
 * - `allowCmd` (boolean, default true): whether Cmd+key closes the window as well as the
 *   plain key.
 * - `showAlert` (boolean, default true): whether to briefly show the title of the window
 *   being closed.
 */

const WINDOW_MANAGER = "com.apple.WindowManager"
const MC_GROUP = "mc.display"

// Key codes of the letter keys on a US keyboard. Used when the current keyboard layout has
// no key that types the configured letter (for example Russian or Greek layouts), so that
// the key in the same physical position still works.
const ANSI_KEY_CODES = {
    a: 0, s: 1, d: 2, f: 3, h: 4, g: 5, z: 6, x: 7, c: 8, v: 9, b: 11, q: 12, w: 13, e: 14,
    r: 15, y: 16, t: 17, o: 31, u: 32, i: 34, p: 35, l: 37, j: 38, k: 40, n: 45, m: 46
}

let tap = null
let keyIsDown = false       // true between a key press and its release: further presses are repeats
let swallowWhileDown = false

const mcc = module.exports = {
    key: "w",
    allowCmd: true,
    showAlert: true,

    closeUnderPointer, start, stop, shutdown,

    // Exposed for testing
    _missionControlGroup, _thumbnails
}

function attr(element, name) {
    try {
        return element.attributeValue(name)
    } catch (e) {
        return null
    }
}

function contains(frame, point) {
    return !!frame && point.x >= frame.x && point.x <= frame.x + frame.w &&
        point.y >= frame.y && point.y <= frame.y + frame.h
}

// The key code for the configured key, or null if it cannot be resolved.
function configuredKeyCode() {
    const key = mcc.key
    if (typeof key === "number") return key
    if (typeof key !== "string") return null
    const name = key.toLowerCase()
    const code = hs.keycodes.map[name]
    if (typeof code === "number") return code
    return name in ANSI_KEY_CODES ? ANSI_KEY_CODES[name] : null
}

// The accessibility element of the WindowManager process, which draws Mission Control on
// macOS 27. Cached, and looked up again if the process has been restarted.
let wmApp = null
let wmElement = null
function windowManager() {
    if (!wmApp || !wmApp.isRunning) {
        wmApp = hs.application.matchingBundleID(WINDOW_MANAGER)
        wmElement = wmApp ? wmApp.axElement() : null
    }
    return wmElement
}

// While Mission Control is showing, WindowManager has one "mc.display" group per display.
// Returns the group at the given point, or null when Mission Control is not showing.
// This only talks to WindowManager, never to the app that happens to be under the pointer.
function _missionControlGroup(point) {
    const wm = windowManager()
    if (!wm) return null
    let first = null
    for (const child of wm.children()) {
        if (attr(child, "AXIdentifier") === MC_GROUP) {
            if (contains(child.frame, point)) return child
            first = first || child
        }
    }
    return first
}

// The group holds one button per window on EVERY desktop, and their frames overlap across
// desktops. Each button has the identifier "<bundle id>.space.<space id>", the window title
// as its title and the window's id in a custom "wid" attribute.
// Returns the thumbnails on the given desktop, optionally only those containing a point.
function _thumbnails(group, spaceID, point) {
    const thumbnails = []
    for (const element of group.children()) {
        const match = /^(.*?)\.space\.(\d+)$/.exec(attr(element, "AXIdentifier") || "")
        if (!match || Number(match[2]) !== spaceID) continue
        const frame = element.frame
        if (point && !contains(frame, point)) continue
        if (element.role !== "AXButton") continue
        const wid = Number(attr(element, "wid"))
        thumbnails.push({
            bundleID: match[1],
            title: element.title || "",
            windowID: Number.isFinite(wid) && wid > 0 ? wid : null,
            frame
        })
    }
    return thumbnails
}

// Pick the thumbnail the pointer is on. Thumbnails can overlap when Mission Control piles
// an app's windows together, so prefer the one the system itself reports at that point;
// otherwise take the smallest.
function thumbnailAt(group, spaceID, point) {
    const candidates = _thumbnails(group, spaceID, point)
    if (candidates.length <= 1) return candidates[0] || null
    let hitID = null
    try {
        // Mission Control covers the screen here, so this only reaches WindowManager.
        const hit = hs.ax.elementAtPoint(point)
        const wid = hit ? Number(attr(hit, "wid")) : NaN
        if (Number.isFinite(wid) && wid > 0) hitID = wid
    } catch (e) {
        hitID = null
    }
    let smallest = null
    for (const thumbnail of candidates) {
        if (hitID !== null && thumbnail.windowID === hitID) return thumbnail
        const area = thumbnail.frame.w * thumbnail.frame.h
        if (!smallest || area < smallest.frame.w * smallest.frame.h) smallest = thumbnail
    }
    return smallest
}

// Find the real window for a thumbnail. Matches on the window id, looking only at the app
// the thumbnail belongs to. Falls back to the title only when exactly one window has it.
function windowFor(thumbnail) {
    if (thumbnail.bundleID === "") {
        return thumbnail.windowID ? hs.window.forID(thumbnail.windowID) : null
    }
    const sameTitle = []
    for (const app of hs.application.runningApplications()) {
        if (app.bundleID !== thumbnail.bundleID) continue
        for (const window of app.allWindows) {
            if (thumbnail.windowID && window.id === thumbnail.windowID) return window
            if (window.title === thumbnail.title) sameTitle.push(window)
        }
    }
    return thumbnail.title !== "" && sameTitle.length === 1 ? sameTitle[0] : null
}

/**
 * Close the window whose Mission Control thumbnail is under the mouse pointer.
 *
 * @returns {{active: boolean, message: string}} `active` is true if Mission Control is
 *   showing; `message` is a short description of what happened.
 */
function closeUnderPointer() {
    const point = hs.mouse.absolutePosition()
    const group = _missionControlGroup(point)
    if (!group) return { active: false, message: "Mission Control is not open" }

    // Each display has its own current desktop: use the one on the display under the pointer.
    const screen = hs.mouse.getCurrentScreen()
    const space = (screen && screen.currentSpace) || hs.screen.focusedSpace()
    if (!space) return { active: true, message: "Could not tell which desktop is showing" }

    const target = thumbnailAt(group, space.id, point)
    if (!target) return { active: true, message: "No window under the pointer" }

    const name = target.title !== "" ? `"${target.title}"` : "window"
    const window = windowFor(target)
    if (!window) return { active: true, message: `Could not find ${name}` }
    if (!window.close()) return { active: true, message: `Could not close ${name}` }
    return { active: true, message: `Closing ${name}` }
}

function onKey(event) {
    const types = hs.eventtap.eventTypes
    if (event.keyCode !== configuredKeyCode()) return hs.eventtap.emit

    if (event.code === types.keyUp) {
        const swallow = keyIsDown && swallowWhileDown
        keyIsDown = false
        swallowWhileDown = false
        return swallow ? hs.eventtap.consume : hs.eventtap.emit
    }

    // A held key repeats: never close more than one window per press, and treat the
    // repeats the same way as the press that started them.
    if (keyIsDown) return swallowWhileDown ? hs.eventtap.consume : hs.eventtap.emit
    keyIsDown = true
    swallowWhileDown = false

    const flags = event.flags || []
    if (flags.includes("alt") || flags.includes("ctrl") || flags.includes("shift")) return hs.eventtap.emit
    if (flags.includes("cmd") && !mcc.allowCmd) return hs.eventtap.emit

    const result = closeUnderPointer()
    if (!result.active) return hs.eventtap.emit      // not in Mission Control: let the key through
    swallowWhileDown = true
    console.log(`[MissionControlClose] ${result.message}`)
    if (mcc.showAlert) hs.ui.alert(result.message).duration(1).show()
    return hs.eventtap.consume                        // swallow the key while Mission Control is open
}

/**
 * Start listening for the close key.
 */
function start() {
    if (tap) return mcc
    keyIsDown = false
    swallowWhileDown = false
    const types = hs.eventtap.eventTypes
    tap = hs.eventtap.addWatcher([types.keyDown, types.keyUp], onKey)
    if (tap) {
        tap.start()
    } else {
        console.error("[MissionControlClose] could not create the key watcher; check the Accessibility permission")
    }
    return mcc
}

/**
 * Stop listening for the close key.
 */
function stop() {
    if (tap) {
        tap.stop()
        hs.eventtap.removeWatcher(tap)
        tap = null
    }
    return mcc
}

// Called by Hammerspoon 2 when the config is reloaded or the app quits.
function shutdown() {
    stop()
}
