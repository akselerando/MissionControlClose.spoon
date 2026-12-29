--- === MissionControlClose ===
---
--- Close the window under the mouse pointer while Mission Control is open.
---
--- Open Mission Control, point at a window thumbnail and press W (or Cmd+W).
--- The window closes and Mission Control stays open. Outside Mission Control the
--- key is passed through untouched.
---
--- Requires macOS 27 or later (see README) and the Accessibility permission for Hammerspoon.

local obj = {}
obj.__index = obj

-- Metadata
obj.name = "MissionControlClose"
obj.version = "1.0.0"
obj.author = "akselerando"
obj.homepage = "https://github.com/akselerando/MissionControlClose.spoon"
obj.license = "MIT - https://opensource.org/licenses/MIT"

--- MissionControlClose.key
--- Variable
--- The key that closes the window under the pointer. Default: "w".
obj.key = "w"

--- MissionControlClose.allowCmd
--- Variable
--- If true (default), Cmd+key works as well as the plain key.
obj.allowCmd = true

--- MissionControlClose.showAlert
--- Variable
--- If true (default), briefly show the title of the window that was closed.
obj.showAlert = true

obj.logger = hs.logger.new("MCClose", "warning")

local ax = require("hs.axuielement")

local WINDOW_MANAGER = "com.apple.WindowManager"
local MC_GROUP = "mc.display"

local function attr(el, name)
  local ok, value = pcall(function() return el:attributeValue(name) end)
  if ok then return value end
end

-- On macOS 27, Mission Control is drawn by the WindowManager process. While it is showing,
-- whatever is under the pointer belongs to a group with the identifier "mc.display".
-- Returns that group, or nil when Mission Control is not showing at the given point.
function obj._missionControlGroup(point)
  local ok, el = pcall(function() return ax.systemWideElement():elementAtPosition(point.x, point.y) end)
  if not ok or not el then return nil end
  local app = hs.application.applicationForPID(el:pid())
  if not app or app:bundleID() ~= WINDOW_MANAGER then return nil end
  local depth = 0
  while el and depth < 6 do
    if attr(el, "AXIdentifier") == MC_GROUP then return el end
    el = attr(el, "AXParent")
    depth = depth + 1
  end
end

-- The group holds one button per window on EVERY desktop, and their frames overlap across
-- desktops. Each button has the identifier "<bundle id>.space.<space id>", the window
-- title as AXTitle and the window's id in a custom "wid" attribute.
-- Returns the thumbnails that belong to the given desktop.
function obj._thumbnails(group, spaceID)
  local thumbnails = {}
  for _, el in ipairs(attr(group, "AXChildren") or {}) do
    local bundleID, space = (attr(el, "AXIdentifier") or ""):match("^(.+)%.space%.(%d+)$")
    if bundleID and attr(el, "AXRole") == "AXButton" and tonumber(space) == spaceID then
      thumbnails[#thumbnails + 1] = {
        bundleID = bundleID,
        title = attr(el, "AXTitle") or "",
        windowID = tonumber(attr(el, "wid")),
        frame = attr(el, "AXFrame"),
      }
    end
  end
  return thumbnails
end

local function contains(frame, point)
  return frame and point.x >= frame.x and point.x <= frame.x + frame.w
    and point.y >= frame.y and point.y <= frame.y + frame.h
end

-- Find the real window for a thumbnail: by window id when Mission Control provides one,
-- otherwise by app and title.
local function windowFor(thumbnail)
  if thumbnail.windowID then
    local window = hs.window.get(thumbnail.windowID)
    if window then return window end
  end
  for _, app in ipairs(hs.application.applicationsForBundleID(thumbnail.bundleID)) do
    for _, window in ipairs(app:allWindows()) do
      if window:title() == thumbnail.title then return window end
    end
  end
end

--- MissionControlClose:closeUnderPointer()
--- Method
--- Close the window whose Mission Control thumbnail is under the mouse pointer.
---
--- Returns:
---  * active - true if Mission Control is showing, false otherwise
---  * message - a short description of what happened
function obj:closeUnderPointer()
  local point = hs.mouse.absolutePosition()
  local group = obj._missionControlGroup(point)
  if not group then return false, "Mission Control is not open" end

  local target
  for _, thumbnail in ipairs(obj._thumbnails(group, hs.spaces.focusedSpace())) do
    local f = thumbnail.frame
    if contains(f, point) and (not target or f.w * f.h < target.frame.w * target.frame.h) then
      target = thumbnail
    end
  end
  if not target then return true, "No window under the pointer" end

  local window = windowFor(target)
  if not window then return true, "Could not find \"" .. target.title .. "\"" end
  window:close()
  return true, "Closed " .. (target.title ~= "" and target.title or "window")
end

--- MissionControlClose:start()
--- Method
--- Start listening for the close key.
function obj:start()
  if self._tap then self._tap:stop() end
  self._tap = hs.eventtap.new({ hs.eventtap.event.types.keyDown }, function(event)
    if hs.keycodes.map[event:getKeyCode()] ~= self.key then return false end
    local flags = event:getFlags()
    if flags.alt or flags.ctrl or flags.shift or flags.fn then return false end
    if flags.cmd and not self.allowCmd then return false end
    local active, message = self:closeUnderPointer()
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
function obj:stop()
  if self._tap then
    self._tap:stop()
    self._tap = nil
  end
  return self
end

return obj
