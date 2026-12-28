-- Notify.lua: telling the addon what the player did, and previews.

local lib = LibStub("LibFrameBroker-1.0", true)
if not lib or not lib._loading then return end
local Handle, call = lib._methods, lib._Call

local EVENTS = { Moved = true, Resized = true, Scaled = true, Locked = true, Reset = true }

-- fn(handle, value) runs after the change. The value is the scale for Scaled, true or false for Locked.
function Handle:RegisterCallback(event, fn)
  if not EVENTS[event] then error("RegisterCallback: Moved, Resized, Scaled, Locked or Reset", 2) end
  if type(fn) ~= "function" then error("RegisterCallback: a function", 2) end
  self._callbacks = self._callbacks or {}
  local list = self._callbacks[event] or {}
  self._callbacks[event] = list
  list[#list + 1] = fn
end

function Handle:UnregisterCallback(event, fn)
  local list = self._callbacks and self._callbacks[event]
  for i = #(list or {}), 1, -1 do
    if list[i] == fn then table.remove(list, i) end
  end
end

function Handle:_Notify(event, value)
  local list = self._callbacks and self._callbacks[event]
  if not list or self._notifying then return end -- (a callback that changes the frame again isn't told about it)
  self._notifying = true
  for _, fn in ipairs({ unpack(list) }) do call(fn, self, value) end
  self._notifying = nil
end

-- Shows or removes sample content, for a frame that is empty right now (def.preview). Never on in combat.
-- Returns whether it is on.
function Handle:SetPreview(on)
  on = on and self._preview and not self._dead and not InCombatLockdown() and true or false
  if on ~= (self._previewing or false) then
    self._previewing = on
    call(self._preview, on)
  end
  return on
end

function lib:_EndPreviews()
  for _, handle in pairs(self._records) do handle:SetPreview(false) end
end
