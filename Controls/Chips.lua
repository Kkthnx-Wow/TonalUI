--[[-----------------------------------------------------------------------------
	A row of filter chips of which one is on. Sizes: FilterChipTokens.kt of Compose Material3 1.3.2.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, Size, dp = T.Controls, T.Size, T.dp
local ipairs, ceil = ipairs, math.ceil

local function fit(self)
	local left = self.on and dp(8) or dp(16)
	local icon = self.on and dp(18) + dp(8) or 0
	self.check:ClearAllPoints()
	self.check:SetPoint("LEFT", left, 0)
	self.label:ClearAllPoints()
	self.label:SetPoint("LEFT", left + icon, 0)
	self:SetSize(left + icon + ceil(self.label:GetStringWidth()) + dp(16), T.dpEven(32))
end

local function setOn(self, on)
	self.on = on
	self.shape:SetAlpha(on and 1 or 0)
	self.outline:SetAlpha(on and 0 or 1)
	self.check:SetShown(on)
	local role = on and "onSecondaryContainer" or "onSurfaceVariant"
	Controls.Paint(self.label, role)
	self:SetContent(role)
	fit(self)
end

local function newChip(parent, words)
	local chip = CreateFrame("Button", nil, parent)
	chip.shape = Controls.Shape(chip, "secondaryContainer", 8)
	chip.outline = Controls.Outline(chip, "outline", 8, 1)
	chip.label = Controls.Label(chip, "labelLarge", "onSurfaceVariant", words)
	chip.check = Controls.Glyph(chip, "check", 18, "onSecondaryContainer")
	Controls.Interactive(chip, 8, "onSurfaceVariant")
	Size.Bind(chip, fit)
	setOn(chip, false)
	return chip
end

-- Places the chips next to each other, on a new line when one does not fit.
local function arrange(self, width)
	self.room = width
	local x, y, gap, height = 0, 0, dp(8), T.dpEven(32)
	for _, chip in ipairs(self.chips) do
		local wide = chip:GetWidth()
		if x > 0 and x + wide > width then
			x, y = 0, y + height + gap
		end
		chip:ClearAllPoints()
		chip:SetPoint("TOPLEFT", x, -y)
		x = x + wide + gap
	end
	return y + height
end

local function set(self, value)
	self.value = value
	for _, chip in ipairs(self.chips) do
		setOn(chip, chip.value == value)
	end
	if self.room then
		arrange(self, self.room)
	end
end

-- items: { { value, text }, ... }. onPick(value) runs when the player picks another one.
function Controls.Choice(parent, items, onPick)
	local row = CreateFrame("Frame", nil, parent)
	row.chips = {}
	for i, item in ipairs(items) do
		local chip = newChip(row, item[2])
		chip.value = item[1]
		chip:SetScript("OnClick", function(self)
			if row.value ~= self.value then
				set(row, self.value)
				onPick(self.value)
			end
		end)
		row.chips[i] = chip
	end
	row.Set, row.Arrange = set, arrange
	return row
end
