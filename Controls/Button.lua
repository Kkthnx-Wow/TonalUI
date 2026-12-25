--[[-----------------------------------------------------------------------------
	Buttons with a label, and round icon buttons.
	Sizes: FilledButtonTokens.kt, IconButtonTokens.kt and Button.kt of Compose Material3 1.3.2.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, Size, dp = T.Controls, T.Size, T.dp
local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- SIDE: from the end to the words, WITH_ICON: from the end to an icon, TEXT: both in a text button.
-- Material lifts filled buttons by 1 dp under the pointer. That shadow is left out: it would lie on
-- the level of the card behind the button, and scrolling areas would cut it off.
local HIGH, LEAST, SIDE, WITH_ICON, TEXT, ICON, GAP = 40, 58, 24, 16, 12, 18, 8

-- container, content, outline
local KINDS = {
	filled = { "primary", "onPrimary" },
	tonal = { "secondaryContainer", "onSecondaryContainer" },
	outlined = { nil, "primary", "outline" },
	text = { nil, "primary" },
	danger = { "error", "onError" },
}

local function fit(self)
	local side = dp(self.side)
	local edge = self.glyph and dp(min(self.side, WITH_ICON)) or side
	local icon = self.glyph and dp(ICON) + dp(GAP) or 0
	local width = edge + icon + ceil(self.label:GetStringWidth()) + side
	-- What is missing to the least width stands on both sides.
	local spare = max(0, T.dpEven(LEAST) - width)
	edge = edge + floor(spare / 2)
	if self.glyph then
		self.glyph:ClearAllPoints()
		self.glyph:SetPoint("LEFT", edge, 0)
	end
	self.label:ClearAllPoints()
	self.label:SetPoint("LEFT", edge + icon, 0)
	self:SetSize(width + spare, T.dpEven(HIGH))
end

local function restyle(self)
	local kind, usable = self.look, self.state.usable
	local content = usable and 1 or Controls.DisabledContent
	Controls.Paint(self.label, usable and kind[2] or "onSurface", content)
	if self.glyph then
		Controls.Paint(self.glyph, usable and kind[2] or "onSurface", content)
	end
	if self.shape then
		Controls.Paint(self.shape, usable and kind[1] or "onSurface", usable and 1 or Controls.DisabledContainer)
	end
	if self.outline then
		Controls.Paint(self.outline, usable and kind[3] or "onSurface", usable and 1 or Controls.DisabledContainer)
	end
end

local function setLabel(self, words)
	self.label:SetText(words)
	fit(self)
end

-- kind: filled, tonal, outlined, text or danger.
function Controls.Button(parent, kind, words, onClick, icon)
	local look = KINDS[kind]
	local button = CreateFrame("Button", nil, parent)
	button.look, button.side = look, kind == "text" and TEXT or SIDE
	button.ringOut = look[1] ~= nil
	if look[1] then
		button.shape = Controls.Shape(button, look[1], HIGH / 2)
	end
	if look[3] then
		button.outline = Controls.Outline(button, look[3], HIGH / 2, 1)
	end
	button.label = Controls.Label(button, "labelLarge", look[2], words)
	if icon then
		button.glyph = Controls.Glyph(button, icon, ICON, look[2])
	end
	Controls.Interactive(button, HIGH / 2, look[2])
	button.Restyle, button.SetLabel = restyle, setLabel
	Size.Bind(button, fit)
	button:SetScript("OnClick", onClick)
	return button
end

local function fitIcon(self)
	self:SetSize(T.dpEven(HIGH), T.dpEven(HIGH))
end

local function restyleIcon(self)
	self.glyph:SetAlpha(self.state.usable and 1 or Controls.DisabledContent)
end

function Controls.IconButton(parent, icon, onClick, tip)
	local button = CreateFrame("Button", nil, parent)
	button.glyph = Controls.Glyph(button, icon, 24, "onSurfaceVariant")
	button.glyph:SetPoint("CENTER")
	Controls.Interactive(button, HIGH / 2, "onSurfaceVariant")
	button.Restyle = restyleIcon
	Size.Bind(button, fitIcon)
	button:SetScript("OnClick", onClick)
	if tip then
		Controls.Tip(button, tip)
	end
	return button
end
