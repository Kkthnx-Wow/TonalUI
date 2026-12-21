--[[-----------------------------------------------------------------------------
	A row with a title, a description, and something at either end.
	Sizes: _md-comp-list.scss. The 40 dp icon disc follows the approved preview.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, dp = T.Controls, T.dp
local ceil, floor, max = math.ceil, math.floor, math.max

local function arrange(self, width)
	local pad = dp(self.inset)
	local left, right = pad, pad
	if self.disc then
		local size = T.dpEven(40)
		self.disc:SetSize(size, size)
		self.disc:ClearAllPoints()
		self.disc:SetPoint("LEFT", pad, 0)
		left = pad + size + dp(16)
	end
	if self.trailing then
		self.trailing:ClearAllPoints()
		self.trailing:SetPoint("RIGHT", -pad, 0)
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
	local height = max(dp(self.least or hasDesc and 64 or 56), words + 2 * dp(10))
	self.title:ClearAllPoints()
	self.title:SetPoint("TOPLEFT", left, -floor((height - words) / 2))
	self.desc:ClearAllPoints()
	self.desc:SetPoint("TOPLEFT", self.title, "BOTTOMLEFT", 0, -dp(2))
	self.desc:SetShown(hasDesc)
	return height
end

local function setSelected(self, selected)
	self.shape:SetAlpha(selected and 1 or 0)
	Controls.Paint(self.title, selected and "onSecondaryContainer" or "onSurface")
	Controls.Paint(self.desc, selected and "onSecondaryContainer" or "onSurfaceVariant")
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

-- Lights up for a moment, to show the player where a search result is.
local function flash(self)
	self.mark:Snap(0.3)
	self.mark:To(0)
end

-- options: icon, title, desc, inset (16), height (at least, in dp), onClick, trailing (a frame with a width)
function Controls.ListItem(parent, options)
	local row = CreateFrame("Button", nil, parent)
	row.inset, row.least = options.inset or 16, options.height
	row.shape = Controls.Shape(row, "secondaryContainer", 20)
	row.title = Controls.Label(row, "bodyLarge", "onSurface", options.title)
	row.desc = Controls.Label(row, "bodyMedium", "onSurfaceVariant", options.desc)
	if options.icon then
		row.disc = CreateFrame("Frame", nil, row)
		row.discShape = Controls.Shape(row.disc, "primaryContainer", 20)
		row.glyph = Controls.Glyph(row.disc, options.icon, 24, "onPrimaryContainer", true)
		row.glyph:SetPoint("CENTER")
	end
	local glow = Controls.Shape(row, "primary", 20, "BORDER")
	glow:SetAlpha(0)
	row.mark = T.Spring.New("effectsSlow", 0, function(value)
		glow:SetAlpha(value)
	end)
	-- Slower than any of Material's springs: the mark has to be noticed.
	row.mark.stiffness = 12
	Controls.Interactive(row, 20, "onSurface")
	row:HookScript("OnHide", function(self)
		self.mark:Snap(0)
	end)
	row.Arrange, row.SetSelected, row.SetWords, row.Restyle, row.Flash = arrange, setSelected, setWords, restyle, flash
	row:SetScript("OnClick", options.onClick)
	row.trailing = options.trailing
	setSelected(row, false)
	return row
end
