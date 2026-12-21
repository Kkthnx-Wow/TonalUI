--[[-----------------------------------------------------------------------------
	Switch. Sizes: _md-comp-switch.scss.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, Size, Spring, dp = T.Controls, T.Size, T.Spring, T.dp
local ipairs, max, min = ipairs, math.max, math.min

local function place(self)
	self:SetSize(dp(52), T.dpEven(32))
	self.halo:SetSize(T.dpEven(40), T.dpEven(40))
	self.slide:Snap(self.on and 1 or 0)
end

-- value 0 is off, 1 is on. The handle grows on the way from 16 to 24, or is 28 while held.
local function move(self, value)
	local shown = min(1, max(0, value))
	local size = T.dpEven(self.held and 28 or 16 + 8 * shown)
	self.offDot:SetSize(size, size)
	self.onDot:SetSize(size, size)
	self.handle:SetPoint("CENTER", self, "LEFT", dp(16) + (dp(52) - 2 * dp(16)) * value, 0)
	local box = self.usable and 1 or 0.12
	local content = self.usable and 1 or Controls.DisabledContent
	self.track:SetAlpha(shown * box)
	self.base:SetAlpha((1 - shown) * (self.usable and 1 or 0.5))
	self.outline:SetAlpha((1 - shown) * box)
	self.onDot:SetAlpha(shown)
	self.offDot:SetAlpha((1 - shown) * content)
	self.check:SetAlpha(shown * content)
end

local function set(self, on, instant)
	self.on = on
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
	Controls.Paint(self.onDot, usable and "onPrimary" or "surface")
	Controls.Paint(self.offDot, usable and "outline" or "onSurface")
	Controls.Paint(self.check, usable and "primary" or "onSurface")
	move(self, self.slide.value)
end

local function hold(self, held)
	self.held = held and self.usable
	move(self, self.slide.value)
end

local function hover(self, hovered)
	self.glow:To(hovered and self.usable and 0.08 or 0)
end

local function onHide(self)
	self.held = false
	self.glow:Snap(0)
	self.slide:Snap(self.on and 1 or 0)
end

-- onChange(on) runs when the player changes it, not on Set.
function Controls.Switch(parent, onChange)
	local switch = CreateFrame("Button", nil, parent)
	switch.usable, switch.on, switch.onChange = true, false, onChange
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
	switch.check = Controls.Glyph(handle, "check", 16, "primary")
	for _, part in ipairs({ switch.halo, switch.offDot, switch.onDot, switch.check }) do
		part:SetPoint("CENTER")
	end
	switch.slide = Spring.New("spatialFast", 0, function(value)
		move(switch, value)
	end)
	switch.glow = Spring.New("effectsFast", 0, function(value)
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
