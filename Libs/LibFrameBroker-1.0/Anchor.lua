-- Anchor.lua: GetAnchor, and defaults that sit beside another registered frame.
--
-- An anchor is an invisible frame with the spot and size of a registered frame, for other frames to hang from. Blizzard
-- locks whatever a secure frame hangs from in combat, so the two are never attached to each other: a secure frame on the
-- anchor locks only the anchor, and the window keeps working. A locked anchor catches up when combat ends.

local lib = LibStub("LibFrameBroker-1.0", true)
if not lib or not lib._loading then return end
local Handle, PARTS, call = lib._methods, lib._PARTS, lib._Call

lib._anchors = lib._anchors or {} -- id -> frame, kept for good: other addons hold on to them

-- The anchor of a registered frame, or nil for an id nobody registered. It stays the same frame while the window is hidden,
-- not built yet, replaced or unregistered.
function lib:GetAnchor(id)
  local anchor, handle = self._anchors[id], self._records[id]
  if anchor or not handle then return anchor end
  anchor = CreateFrame("Frame", nil, UIParent)
  anchor:SetSize(1, 1)
  anchor:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  self._anchors[id] = anchor
  handle:_PlaceAnchor()
  return anchor
end

-- Puts the anchor where the frame is. Unreadable positions leave it as it was.
function Handle:_PlaceAnchor()
  local anchor = lib._anchors[self.id]
  if not anchor or self._dead then return end
  if lib._Blocked(anchor) then
    lib:AfterCombat("anchor:" .. self.id, function() self:_Follow() end)
    return
  end
  local point, to, x, y, w, h
  if self._frame then
    x, y, w, h = self:GetRect()
    if not x then return end
    point, to = "BOTTOMLEFT", "BOTTOMLEFT"
  else -- not built yet: a dot on its spot
    local spot, isDefault = self:_Spot()
    if isDefault and lib._Beside(spot) then return end
    point, to, x, y = lib._Parse(spot)
    w, h = 1, 1
  end
  anchor:ClearAllPoints()
  anchor:SetSize(w, h)
  anchor:SetPoint(point, UIParent, to, x, y)
end

-- After the frame moved or changed size: its anchor, then the frames that sit beside it by default.
function Handle:_Follow()
  if self._following then return end -- (a ring)
  self._following = true
  self:_PlaceAnchor()
  for _, other in ipairs(lib:Handles()) do
    if other ~= self and lib._Beside(other._default) == self.id then call(other._Place, other) end
  end
  self._following = nil
end

-- The id a default sits beside: { "TOPRIGHT", "OtherAddon.window", "TOPLEFT", -10, 0 }
function lib._Beside(spot)
  local id = spot[2]
  if type(id) == "string" and id ~= "UIParent" and PARTS[spot[3]] then return id end
end

-- The id this frame sits beside now, or nil when a saved spot or the hub decides
function Handle:_BesideNow()
  local spot, isDefault = self:_Spot()
  return isDefault and lib._Beside(spot) or nil
end

-- The anchor to hang from, or nil: that id isn't registered yet, or its own default leads back here.
function Handle:_AnchorBeside(id)
  local seen, at = {}, id
  while at and not seen[at] do
    if at == self.id then
      if not self._ringTold then
        self._ringTold = true
        call(error, "LibFrameBroker: \"" .. self.id .. "\" sits beside \"" .. id .. "\", which leads back to it. It gets the centre instead.")
      end
      return nil
    end
    seen[at] = true
    local record = lib._records[at]
    at = record and record:_BesideNow()
  end
  return lib:GetAnchor(id)
end
