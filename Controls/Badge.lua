--[[-----------------------------------------------------------------------------
	Large badge: a number on something. BadgeTokens.kt and Badge.kt of Compose Material3 1.3.2:
	16 high, 4 beside the number, labelSmall, error and onError.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, dp, dpEven = T.Controls, T.dp, T.dpEven
local ceil, max = math.ceil, math.max

local HIGH, SIDE, MOST = 16, 4, 99

local function fit(self)
	self:SetSize(max(dpEven(HIGH), ceil(self.count:GetStringWidth()) + 2 * dp(SIDE)), dpEven(HIGH))
end

-- Hides itself at 0. More than 99 is "99+".
local function setCount(self, count)
	self:SetShown(count > 0)
	local words = count > MOST and MOST .. "+" or count
	if words ~= self.words then
		self.words = words
		self.count:SetText(words)
		fit(self)
	end
end

-- night: on ground that is dark in both themes.
function Controls.Badge(parent, night)
	local badge = CreateFrame("Frame", nil, parent)
	Controls.Shape(badge, night and "nightError" or "error", HIGH / 2)
	badge.count = Controls.Label(badge, "labelSmall", night and "onNightError" or "onError")
	badge.count:SetPoint("CENTER")
	badge.SetCount = setCount
	badge:Hide()
	T.Size.Bind(badge, fit)
	return badge
end
