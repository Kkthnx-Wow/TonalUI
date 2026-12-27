--[[-----------------------------------------------------------------------------
	Switch. Sizes and colors: SwitchTokens.kt of Compose Material3 1.3.2.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, Size, Tween, dp = T.Controls, T.Size, T.Tween, T.dp
local ipairs, max, min = ipairs, math.max, math.min

local function place(self)
	self:SetSize(dp(52), T.dpEven(32))
	self.halo:Across(T.dpEven(40))
	self.slide:Snap(self.on and 1 or 0)
end

-- value 0 is off, 1 is on. The handle grows on the way from 16 to 24, or is 28 while held.
local function move(self, value)
	local shown = min(1, max(0, value))
	local size = T.dpEven(self.held and 28 or 16 + 8 * shown)
	self.offDot:Across(size)
	self.onDot:Across(size)
	self.handle:SetPoint("CENTER", self, "LEFT", dp(16) + (dp(52) - 2 * dp(16)) * value, 0)
	local box = self.usable and 1 or Controls.DisabledContainer
	local content = self.usable and 1 or Controls.DisabledContent
	self.track:SetAlpha(shown * box)
	self.base:SetAlpha((1 - shown) * box)
	self.outline:SetAlpha((1 - shown) * box)
	self.onDot:SetAlpha(shown)
	self.offDot:SetAlpha((1 - shown) * content)
	self.check:SetAlpha(shown * content)
end

-- The handle and the round light behind it, under the pointer or held.
local function paintHandle(self)
	local usable, touched = self.usable, self.usable and (self.hovered or self.held)
	Controls.Paint(self.onDot, not usable and "surface" or touched and "primaryContainer" or "onPrimary")
	Controls.Paint(self.check, not usable and "onSurface" or touched and "onPrimaryContainer" or "checkOnHandle")
	Controls.Paint(self.offDot, not usable and "onSurface" or touched and "onSurfaceVariant" or "outline")
	Controls.Paint(self.halo, self.on and "primary" or "onSurface")
	self.glow:To(not usable and 0 or self.held and Controls.Pressed or self.hovered and Controls.Hover or 0)
end

local function set(self, on, instant)
	self.on = on
	paintHandle(self)
	if instant then
		self.slide:Snap(on and 1 or 0)
	else
		self.slide:To(on and 1 or 0)
	end
end

local function toggle(self)
	set(self, not self.on)
	self.onChange(self.on)
end

local function setUsable(self, usable)
	self.usable = usable
	self:SetEnabled(usable)
	Controls.Paint(self.track, usable and "primary" or "onSurface")
	Controls.Paint(self.outline, usable and "outline" or "onSurface")
	paintHandle(self)
	move(self, self.slide.value)
end

local function hold(self, held)
	self.held = held and self.usable
	paintHandle(self)
	move(self, self.slide.value)
end

local function hover(self, hovered)
	self.hovered = hovered
	paintHandle(self)
end

local function onHide(self)
	self.held, self.hovered = false, false
	paintHandle(self)
	self.glow:Snap(0)
	self.slide:Snap(self.on and 1 or 0)
end

-- onChange(on) runs when the player changes it, not on Set.
function Controls.Switch(parent, onChange)
	local switch = CreateFrame("Button", nil, parent)
	switch.usable, switch.on, switch.onChange = true, false, onChange
	switch.ringRadius, switch.ringOut = 16, true
	switch.base = Controls.Shape(switch, "surfaceContainerHighest", 16, "BACKGROUND", 0)
	switch.track = Controls.Shape(switch, "primary", 16, "BACKGROUND", 1)
	switch.outline = Controls.Outline(switch, "outline", 16, 2)
	local handle = CreateFrame("Frame", nil, switch)
	handle:SetSize(1, 1)
	switch.handle = handle
	switch.halo = Controls.Circle(handle, "onSurface", "BACKGROUND")
	switch.halo:SetAlpha(0)
	switch.offDot = Controls.Circle(handle, "outline", "ARTWORK", 1)
	switch.onDot = Controls.Circle(handle, "onPrimary", "ARTWORK", 2)
	switch.check = Controls.Glyph(handle, "check", 16, "checkOnHandle")
	for _, part in ipairs({ switch.halo, switch.offDot, switch.onDot, switch.check }) do
		part:SetPoint("CENTER")
	end
	switch.slide = Tween.New("switch", 0, function(value)
		move(switch, value)
	end)
	switch.glow = Tween.New("state", 0, function(value)
		switch.halo:SetAlpha(value)
	end)
	switch.Set, switch.Toggle, switch.SetUsable, switch.Hold, switch.Hover = set, toggle, setUsable, hold, hover
	Size.Bind(switch, place)

	switch:SetScript("OnClick", toggle)
	switch:SetScript("OnEnter", function(self)
		hover(self, true)
	end)
	switch:SetScript("OnLeave", function(self)
		hover(self, false)
	end)
	switch:SetScript("OnMouseDown", function(self)
		hold(self, true)
	end)
	switch:SetScript("OnMouseUp", function(self)
		hold(self, false)
	end)
	switch:SetScript("OnHide", onHide)
	return switch
end
