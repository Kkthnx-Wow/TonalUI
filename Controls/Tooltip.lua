--[[-----------------------------------------------------------------------------
	Plain tooltip for TonalUI's own controls.
	Sizes: PlainTooltipTokens.kt and Tooltip.kt of Compose Material3 1.3.2.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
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
	tip.fade = T.Tween.New("appear", 0, function(value)
		tip:SetAlpha(value)
		if value == 0 and tip.leaving then
			tip:Hide()
		end
	end)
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
	tip:SetSize(max(dp(40), width + 2 * dp(8)), max(dp(24), ceil(label:GetStringHeight()) + 2 * dp(4)))
	tip:ClearAllPoints()
	-- Above what it explains, or below where there is no room.
	local top = (owner:GetTop() or 0) * owner:GetEffectiveScale() / tip:GetEffectiveScale()
	if top + dp(4) + tip:GetHeight() <= T.Size.Root:GetHeight() then
		tip:SetPoint("BOTTOM", owner, "TOP", 0, dp(4))
	else
		tip:SetPoint("TOP", owner, "BOTTOM", 0, -dp(4))
	end
	tip.leaving = false
	tip:Show()
	tip.fade:Snap(0)
	tip.fade:To(1)
end

local function leave()
	if waiting then
		waiting:Cancel()
		waiting = nil
	end
	if tip and tip:IsShown() then
		tip.leaving = true
		tip.fade:To(0)
	end
end

local function enter(self)
	leave()
	if not self.tip then
		return
	end
	waiting = C_Timer.NewTimer(0.5, function()
		waiting = nil
		show(self)
	end)
end

-- Call this after the control has its own OnEnter, OnLeave, OnMouseDown and OnHide. Without words nothing shows
-- until owner.tip has some.
function Controls.Tip(owner, words)
	owner.tip = words
	owner:HookScript("OnEnter", enter)
	owner:HookScript("OnLeave", leave)
	owner:HookScript("OnMouseDown", leave)
	owner:HookScript("OnHide", leave)
end
