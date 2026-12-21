--[[-----------------------------------------------------------------------------
	Plain tooltip for TonalUI's own controls.
	Colors and corner: _md-comp-plain-tooltip.scss.
	unconfirmed: 8 dp padding, 24 dp height, 200 dp width.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, dp = T.Controls, T.dp
local ceil, max, min = math.ceil, math.max, math.min

local tip, waiting

local function build()
	tip = CreateFrame("Frame", nil, T.Size.Root)
	tip:SetFrameStrata("TOOLTIP")
	tip:SetClampedToScreen(true)
	Controls.Shape(tip, "inverseSurface", 4)
	tip.label = Controls.Label(tip, "bodySmall", "inverseOnSurface")
	tip.label:SetPoint("CENTER")
end

local function show(owner)
	if not tip then
		build()
	end
	local label = tip.label
	label:SetWidth(0)
	label:SetText(owner.tip)
	local width = min(dp(200), ceil(label:GetStringWidth()) + 1)
	label:SetWidth(width)
	tip:SetSize(width + 2 * dp(8), max(dp(24), ceil(label:GetStringHeight()) + 2 * dp(4)))
	tip:ClearAllPoints()
	tip:SetPoint("TOP", owner, "BOTTOM", 0, -dp(4))
	tip:Show()
end

local function leave()
	if waiting then
		waiting:Cancel()
		waiting = nil
	end
	if tip then
		tip:Hide()
	end
end

local function enter(self)
	leave()
	waiting = C_Timer.NewTimer(0.5, function()
		waiting = nil
		show(self)
	end)
end

-- Call this after the control has its own OnEnter, OnLeave, OnMouseDown and OnHide.
function Controls.Tip(owner, words)
	owner.tip = words
	owner:HookScript("OnEnter", enter)
	owner:HookScript("OnLeave", leave)
	owner:HookScript("OnMouseDown", leave)
	owner:HookScript("OnHide", leave)
end
