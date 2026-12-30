--- === MissionControlClose ===
---
--- Close the window under the mouse pointer while Mission Control is open.
---
--- Open Mission Control, point at a window thumbnail and press W (or Cmd+W).
--- The window closes and Mission Control stays open. Outside Mission Control the
--- key is passed through untouched.
---
--- Requires macOS 27 or later (see README) and the Accessibility permission for Hammerspoon.
---
--- Download: [https://github.com/akselerando/MissionControlClose.spoon](https://github.com/akselerando/MissionControlClose.spoon)

local obj = {}
obj.__index = obj

-- Metadata
obj.name = "MissionControlClose"
obj.version = "1.1.0"
obj.author = "akselerando"
obj.homepage = "https://github.com/akselerando/MissionControlClose.spoon"
obj.license = "MIT - https://opensource.org/licenses/MIT"

--- MissionControlClose.key
--- Variable
--- The key that closes the window under the pointer. Either a key name as used by
--- `hs.keycodes.map` (for example "w", "x" or "delete"; case does not matter) or a
--- numeric key code. Default: "w".
obj.key = "w"

--- MissionControlClose.allowCmd
--- Variable
--- If true (default), Cmd+key closes the window as well as the plain key.
--- If false, only the plain key does.
obj.allowCmd = true

--- MissionControlClose.showAlert
--- Variable
--- If true (default), briefly show the title of the window being closed.
obj.showAlert = true

--- MissionControlClose.logger
--- Variable
--- An `hs.logger` instance. Set its level with `MissionControlClose.logger.setLogLevel("info")`
--- to see what the Spoon does on each key press.
obj.logger = hs.logger.new("MCClose", "warning")

local ax = require("hs.axuielement")

local WINDOW_MANAGER = "com.apple.WindowManager"
local MC_GROUP = "mc.display"

-- Key codes of the letter keys on a US keyboard. Used when the current keyboard layout
-- has no key that types the configured letter (for example Russian or Greek layouts),
-- so that the key in the same physical position still works.
local ANSI_KEY_CODES = {
  a = 0, s = 1, d = 2, f = 3, h = 4, g = 5, z = 6, x = 7, c = 8, v = 9, b = 11, q = 12,
  w = 13, e = 14, r = 15, y = 16, t = 17, o = 31, u = 32, i = 34, p = 35, l = 37, j = 38,
  k = 40, n = 45, m = 46,
}

local function attr(el, name)
  local ok, value = pcall(function() return el:attributeValue(name) end)
  if ok then return value end
end

local function contains(frame, point)
  return frame and point.x >= frame.x and point.x <= frame.x + frame.w
    and point.y >= frame.y and point.y <= frame.y + frame.h
end

-- The key code for the configured key, or nil if it cannot be resolved.
local function configuredKeyCode(key)
  if type(key) == "number" then return key end
  if type(key) ~= "string" then return nil end
  key = key:lower()
  return rawget(hs.keycodes.map, key) or ANSI_KEY_CODES[key]
end

-- The accessibility element of the WindowManager process, which draws Mission Control
-- on macOS 27. Cached, and looked up again if the process has been restarted.
local wmApp, wmElement
local function windowManager()
  if not (wmApp and wmApp:isRunning()) then
    wmApp = hs.application.applicationsForBundleID(WINDOW_MANAGER)[1]
    wmElement = wmApp and ax.applicationElement(wmApp) or nil
  end
  return wmElement
end

-- While Mission Control is showing, WindowManager has one "mc.display" group per display.
-- Returns the group at the given point, or nil when Mission Control is not showing.
-- This only talks to WindowManager, never to the app that happens to be under the pointer.
function obj._missionControlGroup(point)
  local wm = windowManager()
  if not wm then return nil end
  local first
  for _, child in ipairs(attr(wm, "AXChildren") or {}) do
    if attr(child, "AXIdentifier") == MC_GROUP then
      if contains(attr(child, "AXFrame"), point) then return child end
      first = first or child
    end
  end
  return first
end

-- The group holds one button per window on EVERY desktop, and their frames overlap across
-- desktops. Each button has the identifier "<bundle id>.space.<space id>", the window
-- title as AXTitle and the window's id in a custom "wid" attribute.
-- Returns the thumbnails on the given desktop, optionally only those containing a point.
function obj._thumbnails(group, spaceID, point)
  local thumbnails = {}
  for _, el in ipairs(attr(group, "AXChildren") or {}) do
    local bundleID, space = (attr(el, "AXIdentifier") or ""):match("^(.-)%.space%.(%d+)$")
    if space and tonumber(space) == spaceID then
      local frame = attr(el, "AXFrame")
      if (not point or contains(frame, point)) and attr(el, "AXRole") == "AXButton" then
        thumbnails[#thumbnails + 1] = {
          bundleID = bundleID,
          title = attr(el, "AXTitle") or "",
          windowID = tonumber(attr(el, "wid")),
          frame = frame,
        }
      end
    end
  end
  return thumbnails
end

-- Pick the thumbnail the pointer is on. Thumbnails can overlap when Mission Control piles
-- an app's windows together, so prefer the one WindowManager itself reports at that point;
-- otherwise take the smallest.
local function thumbnailAt(group, spaceID, point)
  local candidates = obj._thumbnails(group, spaceID, point)
  if #candidates <= 1 then return candidates[1] end
  local ok, hit = pcall(function() return windowManager():elementAtPosition(point.x, point.y) end)
  local hitID = ok and hit and tonumber(attr(hit, "wid")) or nil
  local smallest
  for _, thumbnail in ipairs(candidates) do
    if hitID and thumbnail.windowID == hitID then return thumbnail end
    local f = thumbnail.frame
    if not smallest or f.w * f.h < smallest.frame.w * smallest.frame.h then smallest = thumbnail end
  end
  return smallest
end

-- Find the real window for a thumbnail. Matches on the window id, looking only at the app
-- the thumbnail belongs to. Falls back to the title only when exactly one window has it.
local function windowFor(thumbnail)
  if thumbnail.bundleID == "" then
    return thumbnail.windowID and hs.window.get(thumbnail.windowID) or nil
  end
  local sameTitle = {}
  for _, app in ipairs(hs.application.applicationsForBundleID(thumbnail.bundleID)) do
    for _, window in ipairs(app:allWindows()) do
      if thumbnail.windowID and window:id() == thumbnail.windowID then return window end
      if window:title() == thumbnail.title then sameTitle[#sameTitle + 1] = window end
    end
  end
  if thumbnail.title ~= "" and #sameTitle == 1 then return sameTitle[1] end
end

--- MissionControlClose:closeUnderPointer()
--- Method
--- Close the window whose Mission Control thumbnail is under the mouse pointer.
---
--- Parameters:
---  * None
---
--- Returns:
---  * true if Mission Control is showing, false otherwise
---  * A short description of what happened
function obj:closeUnderPointer()
  local point = hs.mouse.absolutePosition()
  local group = obj._missionControlGroup(point)
  if not group then return false, "Mission Control is not open" end

  -- Each display has its own current desktop: use the one on the display under the pointer.
  local screen = hs.mouse.getCurrentScreen()
  local spaceID = (screen and hs.spaces.activeSpaceOnScreen(screen)) or hs.spaces.focusedSpace()

  local target = thumbnailAt(group, spaceID, point)
  if not target then return true, "No window under the pointer" end

  local name = target.title ~= "" and ("\"" .. target.title .. "\"") or "window"
  local window = windowFor(target)
  if not window then return true, "Could not find " .. name end
  if not window:close() then return true, "Could not close " .. name end
  return true, "Closing " .. name
end

--- MissionControlClose:start()
--- Method
--- Start listening for the close key.
---
--- Parameters:
---  * None
---
--- Returns:
---  * The MissionControlClose object
function obj:start()
  if self._tap then self._tap:stop() end
  self._swallowRepeat = false
  self._tap = hs.eventtap.new({ hs.eventtap.event.types.keyDown }, function(event)
    if event:getKeyCode() ~= configuredKeyCode(self.key) then return false end
    local flags = event:getFlags()
    if flags.alt or flags.ctrl or flags.shift then return false end
    if flags.cmd and not self.allowCmd then return false end

    -- A held key repeats: never close more than one window per press, and treat the
    -- repeats the same way as the press that started them.
    if event:getProperty(hs.eventtap.event.properties.keyboardEventAutorepeat) ~= 0 then
      return self._swallowRepeat
    end

    local active, message = self:closeUnderPointer()
    self._swallowRepeat = active
    if not active then return false end     -- not in Mission Control: let the key through
    self.logger.i(message)
    if self.showAlert then hs.alert.show(message, 1) end
    return true                             -- swallow the key while Mission Control is open
  end)
  self._tap:start()
  return self
end

--- MissionControlClose:stop()
--- Method
--- Stop listening for the close key.
---
--- Parameters:
---  * None
---
--- Returns:
---  * The MissionControlClose object
function obj:stop()
  if self._tap then
    self._tap:stop()
    self._tap = nil
  end
  return self
end

return obj
