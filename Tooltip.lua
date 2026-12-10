-- Tooltip: hover hints for our own buttons, shown in our own tooltip frame.
-- Never GameTooltip: calling SetOwner on it from addon code taints it, and the next
-- unit tooltip can come up blank in instances.

local _, ns = ...

local Tooltip = {}
ns.Tooltip = Tooltip

local tip = CreateFrame("GameTooltip", "PartyAlertTooltip", UIParent, "GameTooltipTemplate")
Tooltip.frame = tip

-- content: a string (wrapped text) or a function(tip) that adds the lines.
function Tooltip.Attach(frame, content, anchor)
	frame:SetScript("OnEnter", function(self)
		tip:SetOwner(self, anchor or "ANCHOR_RIGHT")
		if type(content) == "function" then
			content(tip)
		else
			tip:SetText(content, nil, nil, nil, nil, true)
		end
		tip:Show()
	end)
	frame:SetScript("OnLeave", function() tip:Hide() end)
end

function Tooltip.Hide()
	tip:Hide()
end
