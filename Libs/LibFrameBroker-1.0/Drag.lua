-- Drag.lua: drag handles, the lock and resizing.

local lib = LibStub("LibFrameBroker-1.0", true)
if not lib or not lib._loading then return end
local Handle, PARTS, isNumber = lib._methods, lib._PARTS, lib._IsNumber

-- A child of the frame tells when it hides or changes size. The frame's own scripts aren't used: an addon's later SetScript
-- would remove a hook.
function Handle:_Watch(frame)
  local watcher = self._watcher
  if not watcher or watcher:GetParent() ~= frame then
    if watcher then watcher:SetScript("OnHide", nil) watcher:SetScript("OnSizeChanged", nil) end
    watcher = CreateFrame("Frame", nil, frame)
    self._watcher = watcher
  end
  watcher:SetAllPoints(frame)
  watcher:SetScript("OnHide", function() self:_StopMoving() end) -- a mouse-up never arrives at a hidden frame
  watcher:SetScript("OnSizeChanged", function() if not self._moving then self:_Follow() end end)
end

local MODIFIERS = { SHIFT = "IsShiftKeyDown", CTRL = "IsControlKeyDown", ALT = "IsAltKeyDown" }

function Handle:_StartMoving(entry)
  local frame = self._frame
  if self._dead or not frame or self:IsLocked() or self._moving then return end
  if lib._Blocked(frame) then return end
  if entry.modifier and not _G[MODIFIERS[entry.modifier]]() then return end
  self._moving = "move"
  frame:SetMovable(true)
  frame:StartMoving()
end

-- Ends a drag or a resize, however it ends, and keeps the result.
function Handle:_StopMoving()
  local moving = self._moving
  if not moving then return end
  self._moving = nil
  local frame = self._frame
  frame:StopMovingOrSizing()
  frame:SetUserPlaced(false) -- StartMoving marks the frame for the game's own memory
  -- Also anchors it by our corner again: the game picks any point it likes after a drag.
  self:_Keep(moving == "size" and "Resized" or "Moved")
end

-- Dragging this region moves the frame. The region can be the frame itself.
-- opts.button: "LeftButton" (default); opts.modifier: "SHIFT", "CTRL" or "ALT"
function Handle:AddDragHandle(region, opts)
  opts = opts or {}
  if opts.modifier and not MODIFIERS[opts.modifier] then error("AddDragHandle: modifier is SHIFT, CTRL or ALT", 2) end
  local entry = { region = region, modifier = opts.modifier }
  self._regions[#self._regions + 1] = entry
  region:EnableMouse(true)
  region:RegisterForDrag(opts.button or "LeftButton")
  region:SetScript("OnDragStart", function() self:_StartMoving(entry) end)
  region:SetScript("OnDragStop", function() self:_StopMoving() end)
  if self:IsLocked() then self:_ApplyLock() end
  return region
end

-- Locked: no dragging or resizing. clickThrough also lets clicks pass through the drag handles, for a frame over the game world.
function Handle:SetLocked(locked, clickThrough)
  self._locked = locked and true or false
  self._wantsThrough = clickThrough and true or false
  self:_ApplyLock()
end

-- The hub's word, else the addon's
function Handle:IsLocked()
  local arbiter = lib._arbiter
  if arbiter and arbiter.Locked then
    local own = lib._Call(arbiter.Locked, arbiter, self)
    if own ~= nil then return own and true or false end
  end
  return self._locked or false
end

function Handle:_ApplyLock()
  local locked = self:IsLocked()
  if locked then self:_StopMoving() end
  local through = locked and self._wantsThrough or false
  if through ~= (self._clickThrough or false) or through then
    self._clickThrough = through
    self:_ApplyMouse()
  end
  if self._grip then self._grip:SetShown(not locked) end
  if locked ~= (self._wasLocked or false) then
    self._wasLocked = locked
    self:_Notify("Locked", locked)
  end
end

function Handle:_ApplyMouse()
  for _, entry in ipairs(self._regions) do
    if lib._Blocked(entry.region) then
      lib:AfterCombat("mouse:" .. self.id, function() self:_ApplyMouse() end)
      return
    end
    entry.region:EnableMouse(not self._clickThrough)
  end
end

----------------------------------------------------------------------------------------------------
-- Resizing
----------------------------------------------------------------------------------------------------

local OPPOSITE = { BOTTOMRIGHT = "TOPLEFT", BOTTOMLEFT = "TOPRIGHT", TOPRIGHT = "BOTTOMLEFT", TOPLEFT = "BOTTOMRIGHT" }
local GRABBER = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-"

local function within(v, low, high)
  if low and v < low then v = low end
  if high and v > high then v = high end
  return v
end

function Handle:_ApplySize(spot)
  local size = self._resizable
  local w, h = size.width, size.height
  if isNumber(spot.w) and isNumber(spot.h) then w, h = spot.w, spot.h end
  self._frame:SetSize(within(w, size.minWidth, size.maxWidth), within(h, size.minHeight, size.maxHeight))
end

function Handle:_StartSizing()
  local frame = self._frame
  if self._dead or not frame or self:IsLocked() or self._moving or lib._Blocked(frame) then return end
  -- Hold the opposite corner, so only the corner under the mouse moves.
  local corner = self._corner
  self._corner = OPPOSITE[self._resizable.corner]
  local spot = self:GetSpot()
  self._corner = corner
  if not spot then return end
  local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
  frame:ClearAllPoints()
  frame:SetPoint(spot.corner, UIParent, spot.corner, spot.x / k, spot.y / k)
  self._moving = "size"
  frame:StartSizing(self._resizable.corner)
end

-- opts.minWidth, minHeight, maxWidth, maxHeight; opts.corner: where the grip is (default "BOTTOMRIGHT");
-- opts.grip: the addon's own grip, else the library makes one. A double-click on it brings back the size the frame has now.
function Handle:MakeResizable(opts)
  opts = opts or {}
  local frame = self._frame
  if not frame then error("MakeResizable: the frame isn't there yet", 2) end
  local corner = opts.corner or "BOTTOMRIGHT"
  if not OPPOSITE[corner] then error("MakeResizable: corner must be one of the four corners", 2) end
  self._resizable = {
    width = frame:GetWidth(), height = frame:GetHeight(), corner = corner,
    minWidth = opts.minWidth, minHeight = opts.minHeight, maxWidth = opts.maxWidth, maxHeight = opts.maxHeight,
  }
  frame:SetResizable(true)
  frame:SetResizeBounds(opts.minWidth or 1, opts.minHeight or 1, opts.maxWidth, opts.maxHeight)

  local grip = opts.grip
  if not grip then
    grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint(corner, corner:find("LEFT") and 4 or -4, corner:find("TOP") and -4 or 4)
    grip:SetFrameLevel(frame:GetFrameLevel() + 20)
    for _, state in ipairs({ "Normal", "Pushed", "Highlight" }) do
      grip["Set" .. state .. "Texture"](grip, GRABBER .. (state == "Normal" and "Up" or state == "Pushed" and "Down" or state))
      if corner ~= "BOTTOMRIGHT" then
        local texture = grip["Get" .. state .. "Texture"](grip)
        local l, r = PARTS[corner][1] == 0 and 1 or 0, PARTS[corner][1] == 0 and 0 or 1
        local t, b = PARTS[corner][2] == 1 and 1 or 0, PARTS[corner][2] == 1 and 0 or 1
        if texture then texture:SetTexCoord(l, r, t, b) end
      end
    end
  end
  grip:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then self:_StartSizing() end end)
  grip:SetScript("OnMouseUp", function() self:_StopMoving() end)
  grip:SetScript("OnDoubleClick", function() self:ResetSize() end)
  self._grip = grip
  if self:IsLocked() then grip:Hide() end
  self:_Place()
  return grip
end

function Handle:ResetSize()
  local size, frame = self._resizable, self._frame
  if self._dead or not size or not frame or self:IsLocked() or lib._Blocked(frame) then return end
  self:_StopMoving()
  frame:SetSize(size.width, size.height)
  self:_Keep("Resized")
end
