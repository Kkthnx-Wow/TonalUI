--[[-----------------------------------------------------------------------------
	An area that scrolls, with a thin bar at its right edge.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, Tween, dp = T.Controls, T.Tween, T.dp
local floor, max, min = math.floor, math.max, math.min

local function range(self)
	return max(0, self.content:GetHeight() - self:GetHeight())
end

local function placeBar(self, offset)
	local view, all = self:GetHeight(), self.content:GetHeight()
	if view <= 0 or all <= view then
		self.bar:Hide()
		return
	end
	local length = max(dp(32), floor(view * view / all))
	self.bar:SetSize(dp(12), length)
	self.bar:ClearAllPoints()
	self.bar:SetPoint("TOPLEFT", self, "TOPRIGHT", 0, -floor((view - length) * offset / (all - view)))
	self.bar:Show()
end

local function apply(self, value)
	local offset = min(range(self), max(0, value))
	self.placing = true
	self:SetVerticalScroll(floor(offset + 0.5))
	self.placing = false
	placeBar(self, offset)
	if self.moved then
		self:moved(offset)
	end
end

local function scrollTo(self, offset, instant)
	offset = min(range(self), max(0, offset))
	if instant then
		self.glide:Snap(offset)
	else
		self.glide:To(offset)
	end
end

-- With a controller the game scrolls by itself.
local function onScrolled(self, offset)
	if not self.placing then
		scrollTo(self, offset, true)
	end
end

-- Size of the content in pixels. The position is kept where it can be.
local function setContent(self, width, height)
	self.content:SetSize(width, max(1, height))
	scrollTo(self, self.glide.target, true)
end

local function onWheel(self, delta)
	if range(self) > 0 then
		scrollTo(self, self.glide.target - delta * dp(72))
	end
end

-- Scrolls until a frame inside the content can be seen.
local function reveal(self, frame)
	local start, edge = self.content:GetTop(), frame:GetTop()
	if not start or not edge then
		return
	end
	local top = start - edge
	local bottom = top + frame:GetHeight()
	local offset, view = self.glide.target, self:GetHeight()
	if top < offset then
		scrollTo(self, top - dp(16))
	elseif bottom > offset + view then
		scrollTo(self, bottom - view + dp(16))
	end
end

local function placeThumb(self)
	self:SetWidth(T.dpEven(4))
end

-- The bar sits just outside the area's right edge, 12 dp wide. area.moved(area, offset), when
-- set, hears of every new position.
function Controls.Scroll(parent)
	local area = CreateFrame("ScrollFrame", nil, parent)
	area.content = CreateFrame("Frame", nil, area)
	area.content:SetSize(1, 1)
	area:SetScrollChild(area.content)
	area.glide = Tween.New("scroll", 0, function(value)
		apply(area, value)
	end)

	local bar = CreateFrame("Button", nil, parent)
	local thumb = CreateFrame("Frame", nil, bar)
	thumb:SetPoint("TOP")
	thumb:SetPoint("BOTTOM")
	T.Size.Bind(thumb, placeThumb)
	Controls.Shape(thumb, "outline", 2)
	bar:Hide()
	area.bar = bar
	bar:SetScript("OnMouseDown", function(self)
		local startY, startOffset
		T.Drag(function(_, y)
			if not startY then
				startY, startOffset = y, area.glide.value
			end
			local free = area:GetHeight() - self:GetHeight()
			if free > 0 then
				scrollTo(area, startOffset + (startY - y) / free * range(area), true)
			end
		end, nil, self)
	end)

	area:EnableMouseWheel(true)
	area:SetScript("OnMouseWheel", onWheel)
	area:SetScript("OnVerticalScroll", onScrolled)
	T.Steer.Skip(bar)
	area.SetContent, area.ScrollTo, area.Reveal = setContent, scrollTo, reveal
	return area
end
