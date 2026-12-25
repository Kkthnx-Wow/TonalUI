--[[-----------------------------------------------------------------------------
	Swatches for the nine classes, and a hue bar with a code field for any color.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, Size, Theme, Color, dp = T.Controls, T.Size, T.Theme, T.Color, T.dp
local ipairs, floor, max, min = ipairs, math.floor, math.max, math.min
local GetTime = GetTime

Controls.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
-- The hue bar shows and gives colors of this strength and brightness, in this many strips.
local CHROMA, TONE, STRIPS = 48, 60, 24
-- The least seconds between two colors while dragging, because each one paints the whole interface anew.
local PACE = 0.05
-- How far one press of the d-pad turns the hue, in degrees.
local TURN = 10

-- ---------------------------------------------------------------------------
-- Swatches
-- ---------------------------------------------------------------------------

-- A swatch shows the main color the theme would get, not the raw class color.
local function paintSwatch(self)
	local color = self.color
	self:SetVertexColor(Theme.Primary(color.r, color.g, color.b, T.Settings.Get("theme.dark")))
end

local function arrangeSwatches(self, width)
	local size, gap = T.dpEven(40), dp(12)
	local x, y = 0, 0
	for _, swatch in ipairs(self.swatches) do
		if x > 0 and x + size > width then
			x, y = 0, y + size + gap
		end
		swatch:SetSize(size, size)
		swatch:ClearAllPoints()
		swatch:SetPoint("TOPLEFT", x, -y)
		x = x + size + gap
	end
	return y + size
end

local function setSwatch(self, hex)
	for _, swatch in ipairs(self.swatches) do
		swatch.check:SetShown(swatch.hex == hex)
	end
end

-- onPick("#RRGGBB")
function Controls.Swatches(parent, onPick)
	local row = CreateFrame("Frame", nil, parent)
	row.swatches = {}
	for _, class in ipairs(Controls.CLASSES) do
		local color = RAID_CLASS_COLORS[class]
		if color then
			local swatch = CreateFrame("Button", nil, row)
			swatch.ringOut = true
			swatch.hex = Color.ToHex(color.r, color.g, color.b)
			local disc = swatch:CreateTexture(nil, "BACKGROUND")
			disc:SetAllPoints(swatch)
			T.Media.Disc(disc, T.dp(40))
			disc.color = color
			Theme.Bind(disc, paintSwatch)
			swatch.check = Controls.Glyph(swatch, "check", 24, "onPrimary")
			swatch.check:SetPoint("CENTER")
			Controls.Interactive(swatch, 20, "onPrimary")
			swatch:SetScript("OnClick", function(self)
				onPick(self.hex)
			end)
			Controls.Tip(swatch, LOCALIZED_CLASS_NAMES_MALE[class] or class)
			row.swatches[#row.swatches + 1] = swatch
		end
	end
	row.Arrange, row.Set = arrangeSwatches, setSwatch
	return row
end

-- ---------------------------------------------------------------------------
-- Hue bar and code field
-- ---------------------------------------------------------------------------

local function placeHandle(self)
	local width = self.bar:GetWidth()
	self.handle:SetSize(dp(4), T.dpEven(44))
	self.handle:SetPoint("CENTER", self.bar, "LEFT", floor(dp(2) + (width - 2 * dp(2)) * self.hue / 360 + 0.5), 0)
end

local function arrangePicker(self, width)
	local bar, height = self.bar, T.dpEven(16)
	local above = (T.dpEven(44) - height) / 2
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", 0, -above)
	bar:SetSize(width, height)
	bar:SetHitRectInsets(0, 0, -above, -above)
	for i, strip in ipairs(self.strips) do
		local left, right = floor(width * (i - 1) / STRIPS), floor(width * i / STRIPS)
		strip:SetPoint("TOPLEFT", left, 0)
		strip:SetSize(max(1, right - left), height)
	end
	placeHandle(self)
	local fieldWidth, fieldTop = min(width, dp(240)), T.dpEven(44) + dp(8)
	local fieldHeight = self.field:Arrange(fieldWidth)
	self.field:SetPoint("TOPLEFT", 0, -fieldTop)
	self.field:SetSize(fieldWidth, fieldHeight)
	return fieldTop + fieldHeight
end

local function setPicker(self, hex)
	if hex ~= self.hex then
		self.hex = hex
		local hue, chroma = Color.ToHCT(Color.FromHex(hex))
		-- Grey has no hue, so the handle stays where it is.
		if chroma > 1 then
			self.hue = hue
		end
		placeHandle(self)
	end
	if not self.field.box:HasFocus() then
		self.field:SetProblem(nil)
		self.field:SetText(hex)
	end
end

local function hueColor(step)
	return CreateColor(Color.FromHCT(step / STRIPS * 360, CHROMA, TONE))
end

local function readCode(words)
	local digits = words:match("^%s*#?(%x%x%x%x%x%x)%s*$")
	return digits and "#" .. digits:upper()
end

local function roundBar(self)
	T.Media.Round(self, dp(8))
end

-- surface is the color role behind the picker. onPick("#RRGGBB") runs while dragging too.
function Controls.ColorPicker(parent, surface, onPick)
	local picker = CreateFrame("Frame", nil, parent)
	picker.hue = 0
	local bar = CreateFrame("Frame", nil, picker)
	picker.bar, picker.strips = bar, {}
	for i = 1, STRIPS do
		local strip = bar:CreateTexture(nil, "BACKGROUND")
		strip:SetTexture("Interface\\Buttons\\WHITE8X8")
		strip:SetGradient("HORIZONTAL", hueColor(i - 1), hueColor(i))
		picker.strips[i] = strip
	end
	-- Only the two ends need rounding.
	for _, strip in ipairs({ picker.strips[1], picker.strips[STRIPS] }) do
		local mask = T.Media.Clip(strip, bar)
		if mask then
			Size.Bind(mask, roundBar)
		end
	end
	picker.handle = CreateFrame("Frame", nil, bar)
	Controls.Shape(picker.handle, "onSurface", 2)

	picker.field = Controls.TextField(picker, {
		label = T.L["Color code"],
		surface = surface,
		letters = 9,
		-- Leaving the field uses a good code and puts back the old one otherwise.
		onLeave = function(words)
			local hex = readCode(words)
			if hex and hex ~= picker.hex then
				onPick(hex)
			end
			picker.field.problem = nil
			picker.field.box:SetText(picker.hex)
		end,
		onEscape = function()
			picker.field.box:SetText(picker.hex)
			picker.field.box:ClearFocus()
		end,
		onCommit = function(words)
			if readCode(words) then
				picker.field.box:ClearFocus()
			else
				picker.field:SetProblem(T.L["Use six digits, such as #3FC7EB"])
			end
		end,
	})
	bar:EnableMouse(true)
	bar:SetScript("OnMouseDown", function(self)
		picker.field.box:ClearFocus()
		local given, waiting = 0, nil
		local function give()
			if waiting then
				local hex = waiting
				given, waiting = GetTime(), nil
				picker.hex = hex
				onPick(hex)
			end
		end
		-- Runs on every frame, also while the pointer rests, so what waits always gets its turn.
		T.Drag(function(x)
			local share = min(1, max(0, (x - self:GetLeft()) / max(1, self:GetWidth())))
			picker.hue = min(359.9, share * 360)
			placeHandle(picker)
			local hex = Color.ToHex(Color.FromHCT(picker.hue, CHROMA, TONE))
			waiting = hex ~= picker.hex and hex or nil
			if GetTime() - given >= PACE then
				give()
			end
		end, give, self)
	end)
	bar.ringRadius, bar.ringOut = 8, true
	T.Steer.Slide(bar, function(direction)
		picker.hue = (picker.hue + direction * TURN) % 360
		placeHandle(picker)
		picker.hex = Color.ToHex(Color.FromHCT(picker.hue, CHROMA, TONE))
		onPick(picker.hex)
	end)
	picker.Arrange, picker.Set = arrangePicker, setPicker
	return picker
end
