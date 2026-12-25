--[[-----------------------------------------------------------------------------
	A row with a title, a description, and something at either end.
	Sizes: ListTokens.kt and ListItem.kt of Compose Material3 1.3.2. The 40 dp disc is its avatar.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, dp = T.Controls, T.dp
local ceil, floor, max = math.ceil, math.floor, math.max

-- Two lines of text or more: then everything stands at the top, as in Material's item of three lines.
local function isLong(self)
	return ceil(self.desc:GetStringHeight()) > dp(24)
end

local function arrange(self, width)
	local pad = dp(self.inset)
	local left, right = pad, pad
	if self.disc then
		local size = T.dpEven(40)
		self.disc:SetSize(size, size)
		left = pad + size + dp(16)
	end
	if self.trailing then
		right = pad + self.trailing:GetWidth() + dp(16)
	end
	local room = max(1, width - left - right)
	self.title:SetWidth(room)
	self.desc:SetWidth(room)
	local hasDesc = (self.desc:GetText() or "") ~= ""
	local words = ceil(self.title:GetStringHeight())
	if hasDesc then
		words = words + dp(2) + ceil(self.desc:GetStringHeight())
	end
	local long = hasDesc and isLong(self)
	local edge = dp(long and 12 or 8)
	-- Material's 88 for three lines counts on taller lines than ours, and left a gap below.
	local height = max(dp(self.least or hasDesc and 72 or 56), words + 2 * edge)
	local side, top = long and "TOP" or "", long and -edge or 0
	if self.disc then
		self.disc:ClearAllPoints()
		self.disc:SetPoint(side .. "LEFT", pad, top)
	end
	if self.trailing then
		self.trailing:ClearAllPoints()
		self.trailing:SetPoint(side .. "RIGHT", -pad, top)
	end
	self.title:ClearAllPoints()
	self.title:SetPoint("TOPLEFT", left, long and -edge or -floor((height - words) / 2))
	self.desc:ClearAllPoints()
	self.desc:SetPoint("TOPLEFT", self.title, "BOTTOMLEFT", 0, -dp(2))
	self.desc:SetShown(hasDesc)
	return height
end

local function setSelected(self, selected)
	self.shape:SetAlpha(selected and 1 or 0)
	Controls.Paint(self.title, selected and "onSecondaryContainer" or "onSurface")
	Controls.Paint(self.desc, selected and "onSecondaryContainer" or "onSurfaceVariant")
	self:SetContent(selected and "onSecondaryContainer" or "onSurface")
	-- In the light theme a primaryContainer disc would vanish on the selected row.
	if self.disc then
		Controls.Paint(self.discShape, selected and "primary" or "primaryContainer")
		Controls.Paint(self.glyph, selected and "onPrimary" or "onPrimaryContainer")
	end
end

local function setWords(self, title, desc)
	self.title:SetText(title)
	self.desc:SetText(desc or "")
end

local function restyle(self)
	local alpha = self.state.usable and 1 or Controls.DisabledContent
	self.title:SetAlpha(alpha)
	self.desc:SetAlpha(alpha)
	if self.disc then
		self.disc:SetAlpha(alpha)
	end
end

local function flash(self)
	self.mark:Snap(0.3)
	self.mark:To(0)
end

local function stopFlash(self)
	self.mark:Snap(0)
end

-- Lets a row light up for a moment, to show the player where a search result is: row:Flash().
function Controls.AddFlash(row, radius)
	local glow = Controls.Shape(row, "primary", radius, "BORDER")
	glow:SetAlpha(0)
	row.mark = T.Tween.New("mark", 0, function(value)
		glow:SetAlpha(value)
	end)
	row.Flash = flash
	row:HookScript("OnHide", stopFlash)
end

-- options: icon, title, desc, inset (16), height (at least, in dp), onClick, trailing (a frame with a width),
-- radius: of the shape behind it, 12 as the card it lies on (28 for an entry that opens a page).
function Controls.ListItem(parent, options)
	local row = CreateFrame("Button", nil, parent)
	local radius = options.radius or 12
	row.inset, row.least = options.inset or 16, options.height
	row.shape = Controls.Shape(row, "secondaryContainer", radius)
	row.title = Controls.Label(row, "bodyLarge", "onSurface", options.title)
	row.desc = Controls.Label(row, "bodyMedium", "onSurfaceVariant", options.desc)
	if options.icon then
		row.disc = CreateFrame("Frame", nil, row)
		row.discShape = Controls.Shape(row.disc, "primaryContainer", 20)
		row.glyph = Controls.Glyph(row.disc, options.icon, 24, "onPrimaryContainer", true)
		row.glyph:SetPoint("CENTER")
	end
	Controls.Interactive(row, radius, "onSurface")
	Controls.AddFlash(row, radius)
	row.Arrange, row.SetSelected, row.SetWords, row.Restyle = arrange, setSelected, setWords, restyle
	row:SetScript("OnClick", options.onClick)
	row.trailing = options.trailing
	setSelected(row, false)
	return row
end
