--[[-----------------------------------------------------------------------------
	Buttons with a label, and round icon buttons.
	Sizes: _md-comp-button-small.scss, _md-comp-icon-button-small.scss.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, Size, dp = T.Controls, T.Size, T.dp
local ceil = math.ceil

-- container, content, outline
local KINDS = {
	filled = { "primary", "onPrimary" },
	tonal = { "secondaryContainer", "onSecondaryContainer" },
	outlined = { nil, "primary", "outlineVariant" },
	text = { nil, "primary" },
	danger = { "error", "onError" },
}

local function fit(self)
	local icon = 0
	if self.glyph then
		icon = dp(20) + dp(8)
		self.glyph:ClearAllPoints()
		self.glyph:SetPoint("LEFT", dp(16), 0)
	end
	self.label:ClearAllPoints()
	self.label:SetPoint("LEFT", dp(16) + icon, 0)
	self:SetSize(2 * dp(16) + icon + ceil(self.label:GetStringWidth()), T.dpEven(40))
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
		self.outline:SetAlpha(content)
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
	local shapes = {}
	button.look = look
	if look[1] then
		button.shape = Controls.Shape(button, look[1], 20)
		shapes[1] = button.shape
	end
	if look[3] then
		button.outline = Controls.Outline(button, look[3], 20, 1)
		shapes[#shapes + 1] = button.outline
	end
	button.label = Controls.Label(button, "labelLarge", look[2], words)
	if icon then
		button.glyph = Controls.Glyph(button, icon, 20, look[2])
	end
	Controls.Interactive(button, 20, look[2], shapes, 8)
	button.Restyle, button.SetLabel = restyle, setLabel
	Size.Bind(button, fit)
	button:SetScript("OnClick", onClick)
	return button
end

local function fitIcon(self)
	self:SetSize(T.dpEven(40), T.dpEven(40))
end

local function restyleIcon(self)
	self.glyph:SetAlpha(self.state.usable and 1 or Controls.DisabledContent)
end

function Controls.IconButton(parent, icon, onClick, tip)
	local button = CreateFrame("Button", nil, parent)
	button.glyph = Controls.Glyph(button, icon, 24, "onSurfaceVariant")
	button.glyph:SetPoint("CENTER")
	Controls.Interactive(button, 20, "onSurfaceVariant", {}, 8)
	button.Restyle = restyleIcon
	Size.Bind(button, fitIcon)
	button:SetScript("OnClick", onClick)
	if tip then
		Controls.Tip(button, tip)
	end
	return button
end
