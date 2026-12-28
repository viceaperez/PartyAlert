-- LibFrameBroker-1.0: one shared place where addons position their own windows.
--
-- An addon registers a frame with a default spot and a place to keep the player's spot. The library positions it, keeps it
-- on the screen, and saves it after a drag or a resize. It never touches a frame nobody registered.
--
-- A spot is { corner, x, y } plus optional w, h and scale: how far the frame's corner is from the same corner of the screen,
-- in UIParent units. The corner is the part that stays put when the frame changes size or scale.
--
-- This file is the core: registering, spots, placing and the wait for the end of combat. Drag.lua adds drag handles, the
-- lock and resizing; Anchor.lua the anchors other frames can hang from; Notify.lua callbacks and previews; Window.lua
-- showing, Escape and CreateWindow.

local MAJOR, MINOR = "LibFrameBroker-1.0", 2 -- version 0.2: X.Y, Y = this revision (raise it with every change)
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then
  -- An older or equal copy: its other files must not load either (they check _loading).
  local live = LibStub(MAJOR, true)
  if live then live._loading = nil end
  return
end
lib._loading = true -- this copy's other files load after this one (lib.xml) and replace the functions

local type, pairs, ipairs, pcall, error, tostring = type, pairs, ipairs, pcall, error, tostring
local setmetatable, sort, floor, huge = setmetatable, table.sort, math.floor, math.huge

-- State lives on the library table, so a newer copy keeps it when LibStub upgrades. Handles find their methods through
-- _methods, so handles made by an older copy get the newer functions too.
lib._records = lib._records or {}   -- id -> handle
lib._queue = lib._queue or {}       -- { key, fn } in order, waiting for the end of combat
lib._methods = lib._methods or {}
lib._meta = lib._meta or { __index = lib._methods }
lib._events = lib._events or CreateFrame("Frame")
lib.revision = MINOR
local Handle = lib._methods

----------------------------------------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------------------------------------

-- Addon functions run protected: one addon's error must not stop the others.
local function call(fn, ...)
  local ok, a = pcall(fn, ...)
  if ok then return a end
  local report = geterrorhandler and geterrorhandler()
  if report then report(a) end
end
lib._Call = call

local function isNumber(v)
  if issecretvalue and issecretvalue(v) then return false end
  return type(v) == "number" and v == v and v ~= huge and v ~= -huge
end
lib._IsNumber = isNumber

-- The values, or nothing if any of them is missing or secret: neither may reach arithmetic or saved settings.
local function readable(...)
  for i = 1, select("#", ...) do
    if not isNumber((select(i, ...))) then return nil end
  end
  return ...
end

-- Where a point sits on a frame: 0 to 1 from the left, and from the bottom
local PARTS = {
  TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 },
  LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 },
  BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 },
}
lib._PARTS = PARTS

local function round(v) return floor(v * 100 + 0.5) / 100 end

-- Blizzard blocks moving, showing or sizing a protected frame in combat. Asked every time: a frame can become protected
-- through what is attached to it.
local function blocked(frame)
  return InCombatLockdown() and frame:IsProtected() and true or false
end
lib._Blocked = blocked

----------------------------------------------------------------------------------------------------
-- Waiting for the end of combat
----------------------------------------------------------------------------------------------------

-- Runs fn now, or when combat ends. A later call with the same key replaces the one that waits.
function lib:AfterCombat(key, fn)
  if type(key) ~= "string" or type(fn) ~= "function" then error("AfterCombat(key, fn): a string and a function", 2) end
  if not InCombatLockdown() then
    self:_Unqueue(key)
    call(fn)
    return true
  end
  for _, entry in ipairs(self._queue) do
    if entry.key == key then entry.fn = fn return false end
  end
  self._queue[#self._queue + 1] = { key = key, fn = fn }
  return false
end

function lib:_Unqueue(key)
  for i = #self._queue, 1, -1 do
    if self._queue[i].key == key then table.remove(self._queue, i) end
  end
end

function lib:_RunQueue()
  local queue = self._queue
  self._queue = {}
  for _, entry in ipairs(queue) do call(entry.fn) end
end

----------------------------------------------------------------------------------------------------
-- Spots
----------------------------------------------------------------------------------------------------

-- Reads a spot in any of the shapes addons already save. Returns corner, relative corner, x, y and whether the offsets are
-- in UIParent units (ours) rather than the frame's own (what GetPoint and GetLeft return), or nothing.
--   { corner = , x = , y = }                      ours
--   { point, x, y }  { point, relativePoint, x, y }  { point, relativeTo, relativePoint, x, y }
--   { point = , relativePoint = , x = , y = }     (relPoint and relative too)
--   { left = , top = }
local function parse(spot)
  if type(spot) ~= "table" then return nil end
  if PARTS[spot.corner] and isNumber(spot.x) and isNumber(spot.y) then
    return spot.corner, spot.corner, spot.x, spot.y, true
  end
  if isNumber(spot.left) and isNumber(spot.top) then return "TOPLEFT", "BOTTOMLEFT", spot.left, spot.top, false end
  local point, to, x, y = spot.point, spot.relativePoint or spot.relPoint or spot.relative, spot.x, spot.y
  if not point then
    point = spot[1]
    if isNumber(spot[2]) then to, x, y = point, spot[2], spot[3]
    elseif isNumber(spot[3]) then to, x, y = spot[2], spot[3], spot[4]
    else to, x, y = spot[3], spot[4], spot[5] end
  end
  if type(point) ~= "string" or not PARTS[point] then return nil end
  if to == nil then to = point end
  if type(to) ~= "string" or not PARTS[to] then return nil end
  x, y = x == nil and 0 or x, y == nil and 0 or y
  if not (isNumber(x) and isNumber(y)) then return nil end
  return point, to, x, y, false
end
lib._Parse = parse

-- The frame's scale against UIParent's
local function ratio(frame)
  local own, screen = readable(frame:GetEffectiveScale(), UIParent:GetEffectiveScale())
  if not own or own <= 0 or screen <= 0 then return nil end
  return own / screen
end

-- What the addon or this session has saved for the frame, or nil
function Handle:_Saved()
  local storage = self._storage
  if type(storage) == "function" then storage = call(storage)
  elseif storage then storage = call(storage.get) end
  if parse(storage) then return storage end
  return self._session
end

function Handle:_Save(spot)
  local arbiter = lib._arbiter
  if arbiter and arbiter.Moved and call(arbiter.Moved, arbiter, self, spot) then return end -- (the hub keeps it)
  self._session = spot
  local storage = self._storage
  if type(storage) == "function" then
    storage = call(storage)
    if type(storage) ~= "table" then return end
    for k in pairs(storage) do storage[k] = nil end
    if spot then for k, v in pairs(spot) do storage[k] = v end end
  elseif storage and storage.set then
    local copy
    if spot then
      copy = {}
      for k, v in pairs(spot) do copy[k] = v end
    end
    call(storage.set, copy)
  end
end

-- Where the frame is on the screen, in UIParent units: left, bottom, width, height. Nothing if it can't be read.
function Handle:GetRect()
  local frame = self._frame
  local k = frame and ratio(frame)
  if not k then return nil end
  local left, bottom, w, h = readable(frame:GetLeft(), frame:GetBottom(), frame:GetWidth(), frame:GetHeight())
  if left then return left * k, bottom * k, w * k, h * k end
end

-- The spot the frame has on the screen now, or nil if it can't be read
function Handle:GetSpot()
  local left, bottom, w, h = self:GetRect()
  local screenW, screenH = readable(UIParent:GetWidth(), UIParent:GetHeight())
  if not (left and screenW) then return nil end
  local part = PARTS[self._corner]
  local spot = {
    corner = self._corner,
    x = round(left + (w - screenW) * part[1]),
    y = round(bottom + (h - screenH) * part[2]),
  }
  if self._resizable then spot.w, spot.h = round(self._frame:GetWidth()), round(self._frame:GetHeight()) end
  if self._scale then spot.scale = self._scale end
  return spot
end

----------------------------------------------------------------------------------------------------
-- Placing
----------------------------------------------------------------------------------------------------

-- The scale that makes the frame fit on the screen: 1 unless it asked for that and is too big
local FIT_MARGIN = 20
function Handle:_Fit(scale)
  if not self._fit then return 1 end
  local w, h, screenW, screenH = readable(self._frame:GetWidth(), self._frame:GetHeight(), UIParent:GetWidth(), UIParent:GetHeight())
  if not w or w <= 0 or h <= 0 then return 1 end
  return math.min(1, (screenW - FIT_MARGIN) / (w * scale), (screenH - FIT_MARGIN) / (h * scale))
end

-- The spot that applies: the hub's, else the saved one, else the default (then the second value is true).
function Handle:_Spot()
  local spot = self:_Saved()
  local arbiter = lib._arbiter
  if arbiter and arbiter.Place then
    local own = call(arbiter.Place, arbiter, self, spot or self._default)
    if parse(own) then spot = own end
  end
  if spot == nil or spot == self._default then return self._default, true end
  return spot, false
end

-- Puts the frame where it belongs. In combat a protected frame waits.
local CENTRE = { "CENTER", 0, 0 }
function Handle:_Place()
  local frame = self._frame
  if self._dead or self._moving then return false end
  if not frame then
    self:_Follow()
    return false
  end
  if frame:IsForbidden() then return false end
  if blocked(frame) then
    lib:AfterCombat("place:" .. self.id, function() self:_Place() end)
    return false
  end

  local spot, isDefault = self:_Spot()
  if self._resizable then self:_ApplySize(spot) end
  local scale = isNumber(spot.scale) and spot.scale > 0 and spot.scale or nil
  -- The scale is the addon's own until a spot carries one, or the frame must fit
  if not self._scaled then self._baseScale = readable(frame:GetScale()) or 1 end
  self._scale = scale
  if scale or self._fit or self._scaled then
    local wanted = scale or self._baseScale
    local fit = self:_Fit(wanted)
    frame:SetScale(wanted * fit)
    self._scaled = scale ~= nil or fit < 1
  end

  local k = ratio(frame)
  if not k then return false end
  local beside = isDefault and lib._Beside(spot)
  if beside then
    local anchor = self:_AnchorBeside(beside)
    if anchor then
      local at, to, x, y = parse(spot)
      frame:ClearAllPoints()
      frame:SetPoint(at, anchor, to, x / k, y / k)
      self:_Follow()
      return true
    end
    spot = CENTRE
  end
  local point, to, x, y, ours = parse(spot)
  if isDefault then ours = true end -- (a default is written in UIParent units, so the scale doesn't move it)
  if not ours then x, y = x * k, y * k end -- UIParent units from here on
  local corner = self._corner
  local w, h, screenW, screenH = readable(frame:GetWidth(), frame:GetHeight(), UIParent:GetWidth(), UIParent:GetHeight())
  if w and (point ~= corner or to ~= corner) then
    -- The same place, told from the corner that must stay put
    local from, on, keep = PARTS[point], PARTS[to], PARTS[corner]
    x = x + screenW * (on[1] - keep[1]) + w * k * (keep[1] - from[1])
    y = y + screenH * (on[2] - keep[2]) + h * k * (keep[2] - from[2])
    point, to = corner, corner
  end
  frame:ClearAllPoints()
  frame:SetPoint(point, UIParent, to, x / k, y / k)
  self:_Follow()
  return true
end

----------------------------------------------------------------------------------------------------
-- Registering
----------------------------------------------------------------------------------------------------

local function checkSpot(default, level)
  if default ~= nil and not parse(default) then
    error("default: a spot such as { \"CENTER\", 0, 0 }", level + 1)
  end
  return default or { "CENTER", 0, 0 }
end

-- def.id        unique and stable, e.g. "MyAddon.settings"
-- def.frame     the frame, or def.resolve = function() return frame end when it is built later, or neither (SetFrame)
-- def.title     what the player should read in a list (default: the id)
-- def.kind      "window" (default), "hud" or "panel"
-- def.default   a spot, offsets in UIParent units; default { "CENTER", 0, 0 }. { "TOPRIGHT", "Other.id", "TOPLEFT", -10, 0 }
--               sits beside another registered frame and follows it; in the centre until that one registers
-- def.storage   function() return a table the library may fill and empty end, or { get = function, set = function }
-- def.corner    the corner that stays put when the size changes; default "TOPLEFT"
-- def.fit       true: shrink the frame when it is bigger than the screen
-- def.clamp     false: let it leave the screen
-- def.escape    true: Escape closes it
-- def.preview   function(on) show or remove sample content, so an empty frame can be arranged (see SetPreview)
-- Unknown keys are ignored, so a newer addon works with an older copy.
function lib:Register(def)
  if type(def) ~= "table" or type(def.id) ~= "string" or def.id == "" then error("Register: def.id must be a name", 2) end
  if self._records[def.id] then error("Register: \"" .. def.id .. "\" is already registered", 2) end
  if def.corner ~= nil and not PARTS[def.corner] then error("Register: unknown corner " .. tostring(def.corner), 2) end
  local storage = def.storage
  if storage ~= nil and type(storage) ~= "function" and not (type(storage) == "table" and type(storage.get) == "function") then
    error("Register: storage must be a function, or a table with get and set", 2)
  end
  local handle = setmetatable({
    id = def.id,
    title = def.title or def.id,
    kind = def.kind or "window",
    _default = checkSpot(def.default, 2),
    _storage = storage,
    _corner = def.corner or "TOPLEFT",
    _fit = def.fit and true or false,
    _clamp = def.clamp ~= false,
    _escape = def.escape and true or false,
    _resolve = def.resolve,
    _preview = type(def.preview) == "function" and def.preview or nil,
    _regions = {}, -- drag handles
  }, self._meta)
  self._records[def.id] = handle
  if def.frame then handle:SetFrame(def.frame) else handle:Refresh() end
  return handle
end

function lib:Get(id) return self._records[id] end

-- Every handle, sorted by id (for a hub)
function lib:Handles()
  local list = {}
  for _, handle in pairs(self._records) do list[#list + 1] = handle end
  sort(list, function(a, b) return a.id < b.id end)
  return list
end

-- One hub can decide for the player: arbiter:Place(handle, spot) returns another spot or nil, and arbiter:Moved(handle, spot)
-- returns true when it keeps the new spot itself (spot is nil after a reset). arbiter:Locked(handle) returns true or false to
-- decide the lock, nil to leave it to the addon. SetArbiter(nil) gives every addon its own back.
function lib:SetArbiter(arbiter)
  self._arbiter = arbiter
  if not arbiter then self:_EndPreviews() end
  self:RefreshAll()
end

function lib:RefreshAll()
  for _, handle in pairs(self._records) do call(handle.Refresh, handle) end
end

function Handle:SetFrame(frame)
  if self._dead then return end
  if self._frame ~= frame then
    if self._frame then self:_StopMoving() end
    self._frame = frame
    self._scaled = nil
  end
  self:_Watch(frame)
  self:_Setup()
  self:_Place()
end

-- What the frame needs before it can be placed and dragged. A protected frame gets it after combat.
function Handle:_Setup()
  local frame = self._frame
  if self._dead or not frame then return end
  if blocked(frame) then
    lib:AfterCombat("setup:" .. self.id, function() self:_Setup() end)
    return
  end
  frame:SetMovable(true)
  -- The game must not remember a spot of its own. It puts an old one back between loading and login, so login runs this again.
  frame:SetUserPlaced(false)
  if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end
  frame:SetClampedToScreen(self._clamp)
  if self._escape then self:_CloseOnEscape() end
end

function Handle:GetFrame() return self._frame end

-- Places the frame again: after a profile change, or once saved settings have loaded
function Handle:Refresh()
  if self._dead then return end
  if not self._frame and self._resolve then
    local frame = call(self._resolve)
    if frame then self:SetFrame(frame) end
  end
  self:_ApplyLock()
  self:_Place()
end

-- A new default while running. A frame the player has moved stays where it is.
function Handle:SetDefault(default)
  self._default = checkSpot(default, 2)
  self:_Place()
end

-- Tells the library that the addon's own code moved or resized the frame for the player: saves the new spot.
function Handle:Moved() return self:_Keep("Moved") end

function Handle:_Keep(event)
  if self._dead or not self._frame then return false end
  local spot = self:GetSpot()
  if spot then self:_Save(spot) end
  self:_Place() -- (an unreadable spot isn't saved: back to the last one)
  if spot then self:_Notify(event) end
  return spot ~= nil
end

-- Back to the default spot, size and scale. With a hub: back to the addon's own spot first.
function Handle:Reset()
  if self._dead then return end
  self:_StopMoving()
  self:_Save(nil)
  self:_Place()
  self:_Notify("Reset")
end

-- The kept corner stays where it is.
function Handle:SetScale(scale)
  if not isNumber(scale) or scale <= 0 then error("SetScale: a number above 0", 2) end
  if self._dead or not self._frame then return end
  local spot = self:GetSpot()
  if not spot then return end
  spot.scale = scale
  self:_Save(spot)
  self:_Place()
  self:_Notify("Scaled", scale)
end

function Handle:GetScale() return self._scale or self._baseScale or 1 end

-- Lets go of the frame. It stays where it is; the saved spot stays with the addon.
function Handle:Unregister()
  if self._dead then return end
  self:_StopMoving()
  self:SetPreview(false)
  self._dead = true
  lib._records[self.id] = nil
  for _, key in ipairs({ "place:", "setup:", "show:", "mouse:", "anchor:" }) do lib:_Unqueue(key .. self.id) end
end

----------------------------------------------------------------------------------------------------
-- Events
----------------------------------------------------------------------------------------------------

function lib:_OnEvent(event)
  if event == "PLAYER_REGEN_ENABLED" then
    self:_RunQueue()
  elseif event == "PLAYER_REGEN_DISABLED" then
    self:_EndPreviews()
    -- Fires just before Blizzard locks protected frames: the last moment to let go of one.
    for _, handle in pairs(self._records) do
      if handle._moving and handle._frame:IsProtected() then handle:_StopMoving() end
    end
  else -- login (saved settings are there now), or the screen changed
    if event == "PLAYER_LOGIN" then
      for _, handle in pairs(self._records) do call(handle._Setup, handle) end
    end
    self:RefreshAll()
  end
end

for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
  lib._events:RegisterEvent(event)
end
lib._events:SetScript("OnEvent", function(_, event) lib:_OnEvent(event) end)
