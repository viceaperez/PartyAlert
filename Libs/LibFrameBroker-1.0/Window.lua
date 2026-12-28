-- Window.lua: showing and hiding, Escape, and CreateWindow.

local lib = LibStub("LibFrameBroker-1.0", true)
if not lib or not lib._loading then return end
local Handle = lib._methods

-- Plain Show and Hide, never ShowUIPanel: Blizzard's panel functions refuse addons in combat, and move the window.
-- Only a protected frame waits for the end of combat. Placing never holds back showing.
function Handle:SetShown(shown)
  shown = shown and true or false
  local frame = self._frame
  if not frame and shown then
    self:Refresh() -- (built on demand)
    frame = self._frame
  end
  if self._dead or not frame then return end
  if lib._Blocked(frame) then
    lib:AfterCombat("show:" .. self.id, function() self:SetShown(shown) end)
    return
  end
  lib:_Unqueue("show:" .. self.id)
  frame:SetShown(shown)
  if shown then frame:Raise() end
end

function Handle:Show() self:SetShown(true) end
function Handle:Hide() self:SetShown(false) end
function Handle:IsShown() return self._frame and self._frame:IsShown() and true or false end
function Handle:Toggle() self:SetShown(not self:IsShown()) end

-- The game closes the frames named in UISpecialFrames on Escape. A frame without a name gets a global of the library's.
function Handle:_CloseOnEscape()
  local frame = self._frame
  local name = frame:GetName()
  if not name or _G[name] ~= frame then
    name = "LibFrameBroker_" .. self.id:gsub("[^%w_]", "_")
    _G[name] = frame
  end
  for _, known in ipairs(UISpecialFrames) do
    if known == name then return end
  end
  UISpecialFrames[#UISpecialFrames + 1] = name
end

-- A standard window: title bar, close button, dragged anywhere, closed with Escape, its spot remembered. Starts hidden.
-- Takes Register's keys, plus:
-- def.width, def.height   (400 x 300)
-- def.name                a global name for the frame, if the addon wants one
-- def.strata              default "DIALOG"
-- def.template            default "BasicFrameTemplateWithInset"
-- def.resizable           true, or MakeResizable's options
-- Returns the frame and its handle.
function lib:CreateWindow(def)
  if type(def) ~= "table" or type(def.id) ~= "string" then error("CreateWindow: def.id must be a name", 2) end
  if self._records[def.id] then error("CreateWindow: \"" .. def.id .. "\" is already registered", 2) end
  local win = CreateFrame("Frame", def.name, UIParent, def.template or "BasicFrameTemplateWithInset")
  win:SetSize(def.width or 400, def.height or 300)
  win:SetFrameStrata(def.strata or "DIALOG")
  win:SetToplevel(true)
  win:Hide()

  local own = {}
  for k, v in pairs(def) do own[k] = v end
  own.frame, own.resolve = win, nil
  if own.escape == nil then own.escape = true end
  local handle = self:Register(own)
  handle:AddDragHandle(win)
  if def.resizable then handle:MakeResizable(type(def.resizable) == "table" and def.resizable or nil) end

  -- The template's X closes through HideUIPanel, which does nothing for addons in combat.
  if win.CloseButton then win.CloseButton:SetScript("OnClick", function() handle:Hide() end) end
  handle._titleText = win.TitleText or (win.TitleContainer and win.TitleContainer.TitleText)
  if not handle._titleText then
    handle._titleText = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    handle._titleText:SetPoint("TOP", 0, -5)
  end
  handle:SetTitle(handle.title)
  return win, handle
end

function Handle:SetTitle(title)
  self.title = title
  if self._titleText then self._titleText:SetText(title) end
end

-- Handles an older copy made: what revision 2 added
for _, handle in pairs(lib._records) do
  if handle._wantsThrough == nil then
    handle._wantsThrough, handle._wasLocked = handle._clickThrough or false, handle._locked or false
  end
  if handle._frame then handle:_Watch(handle._frame) end
end

lib._loading = nil -- (this copy is complete)
