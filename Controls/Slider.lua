--[[-----------------------------------------------------------------------------
	Slider with a bar handle. Sizes: _md-comp-slider.scss.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, Size, dp = T.Controls, T.Size, T.dp
local ipairs, ceil, floor, max, min = ipairs, math.ceil, math.floor, math.max, math.min

local function place(self)
	local width = self:GetWidth()
	if width <= 0 then
		return
	end
	local gap = dp(6) + dp(2)
	-- The middle of the handle stays 2 dp inside both ends of the track.
	local x = floor(dp(2) + (width - 2 * dp(2)) * self.share + 0.5)
	self.handle:SetSize(self.dragging and dp(2) or T.dpEven(4), T.dpEven(44))
	self.handle:ClearAllPoints()
	self.handle:SetPoint("CENTER", self, "LEFT", x, 0)
	self.left:SetWidth(max(1, x - gap))
	self.left:SetShown(x > gap)
	self.right:SetWidth(max(1, width - x - gap))
	self.right:SetShown(width - x > gap)
	self.stop:SetShown(width - x > gap + dp(12))
end

local function resize(self)
	local track = T.dpEven(16)
	self:SetHeight(T.dpEven(44))
	self.track:SetHeight(track)
	self.left:SetHeight(track)
	self.right:SetHeight(track)
	self.stopFrame:SetSize(T.dpEven(4), T.dpEven(4))
	self.stopFrame:SetPoint("CENTER", self.track, "RIGHT", -dp(8), 0)
	self.bubble:SetHeight(T.dpEven(32))
	self.bubble:SetPoint("BOTTOM", self.handle, "TOP", 0, dp(4))
	place(self)
end

local function set(self, value)
	self.value = value
	self.share = (value - self.low) / (self.high - self.low)
	place(self)
end

local function showNumber(self)
	self.number:SetText(self.show(self.value))
	self.bubble:SetWidth(ceil(self.number:GetStringWidth()) + 2 * dp(12))
end

local function drag(self, x)
	local share = (x - self:GetLeft() - dp(2)) / max(1, self:GetWidth() - 2 * dp(2))
	local value = self.clean(self.low + min(1, max(0, share)) * (self.high - self.low))
	if value ~= self.value then
		set(self, value)
		showNumber(self)
		self.onMove(value)
	end
end

local function finish(self)
	if self.dragging then
		self.dragging = false
		self.bubble:Hide()
		place(self)
		self.onDone(self.value)
	end
end

local function setUsable(self, usable)
	self.usable = usable
	self:EnableMouse(usable)
	local content = usable and 1 or Controls.DisabledContent
	Controls.Paint(self.leftShape, usable and "primary" or "onSurface", content)
	Controls.Paint(self.rightShape, usable and "secondaryContainer" or "onSurface", usable and 1 or 0.12)
	Controls.Paint(self.handleShape, usable and "primary" or "onSurface", content)
	Controls.Paint(self.stop, usable and "primary" or "onSurface", content)
end

local function onMouseDown(self, mouse)
	if mouse ~= "LeftButton" or not self.usable then
		return
	end
	self.dragging = true
	showNumber(self)
	self.bubble:Show()
	place(self)
	T.Drag(function(x)
		drag(self, x)
	end, function()
		finish(self)
	end)
end

-- options: min, max, clean(value) -> allowed value, show(value) -> text,
-- onMove(value) while dragging, onDone(value) when let go.
function Controls.Slider(parent, options)
	local slider = CreateFrame("Frame", nil, parent)
	slider.low, slider.high = options.min, options.max
	slider.clean, slider.show = options.clean, options.show
	slider.onMove, slider.onDone = options.onMove or T.Nothing, options.onDone or T.Nothing
	slider.usable, slider.share, slider.value = true, 0, options.min

	slider.track = CreateFrame("Frame", nil, slider)
	slider.track:SetPoint("LEFT")
	slider.track:SetPoint("RIGHT")
	-- Each side shows its part of one full-length bar, so the outer ends stay round.
	for _, side in ipairs({ "left", "right" }) do
		local part = CreateFrame("Frame", nil, slider)
		part:SetPoint(side == "left" and "LEFT" or "RIGHT")
		part:SetClipsChildren(true)
		local bar = CreateFrame("Frame", nil, part)
		bar:SetAllPoints(slider.track)
		slider[side] = part
		slider[side .. "Shape"] = Controls.Shape(bar, side == "left" and "primary" or "secondaryContainer", 8)
	end
	local dot = CreateFrame("Frame", nil, slider)
	dot:SetAllPoints(slider.track)
	dot:SetFrameLevel(slider:GetFrameLevel() + 4)
	-- A shape of its own size: the large circle picture turns jagged this small.
	slider.stopFrame = CreateFrame("Frame", nil, dot)
	slider.stop = Controls.Shape(slider.stopFrame, "primary", 2)
	slider.handle = CreateFrame("Frame", nil, slider)
	slider.handleShape = Controls.Shape(slider.handle, "primary", 2)

	-- Not inside the slider, because a scrolling area would cut it off.
	local bubble = CreateFrame("Frame", nil, Size.Root)
	bubble:SetFrameStrata("TOOLTIP")
	Controls.Shape(bubble, "inverseSurface", 16)
	slider.number = Controls.Label(bubble, "labelLarge", "inverseOnSurface")
	slider.number:SetPoint("CENTER")
	bubble:Hide()
	slider.bubble = bubble

	slider.Set, slider.SetUsable = set, setUsable
	slider:EnableMouse(true)
	slider:SetScript("OnMouseDown", onMouseDown)
	slider:SetScript("OnSizeChanged", place)
	slider:SetScript("OnHide", finish)
	Size.Bind(slider, resize)
	return slider
end
