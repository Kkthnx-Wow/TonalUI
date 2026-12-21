--[[-----------------------------------------------------------------------------
	What every control is made of: painted shapes, text, icons, and the layer that
	reacts to the mouse. Sizes are in dp unless a name says pixels.
-----------------------------------------------------------------------------]]

local _, T = ...

local ipairs, pairs, max, sqrt = ipairs, pairs, math.max, math.sqrt
local Theme, Size, Media, Spring, dp = T.Theme, T.Size, T.Media, T.Spring, T.dp

local Controls = {}
T.Controls = Controls

-- Material's state layer strengths (_md-sys-state.scss).
local HOVER, PRESSED, FOCUSED = 0.08, 0.1, 0.1
Controls.DisabledContent = 0.38
Controls.DisabledContainer = 0.1

-- ---------------------------------------------------------------------------
-- Painted parts
-- ---------------------------------------------------------------------------

local function paintTexture(self)
	self:SetVertexColor(Theme.Color(self.role))
end

local function paintText(self)
	self:SetTextColor(Theme.Color(self.role))
end

local function roundShape(self)
	Media.Round(self, dp(self.radius))
end

local function roundOutline(self)
	Media.Ring(self, dp(self.radius), dp(self.line))
end

-- Gives a part another color role, and optionally a strength.
function Controls.Paint(part, role, alpha)
	part.role = role
	part.paint(part)
	if alpha then
		part:SetAlpha(alpha)
	end
end

local function painted(part, role, paint)
	part.role, part.paint = role, paint
	Theme.Bind(part, paint)
	return part
end

function Controls.Shape(frame, role, radius, layer, level)
	local texture = frame:CreateTexture(nil, layer or "BACKGROUND", nil, level)
	texture:SetAllPoints(frame)
	texture.radius = radius
	Size.Bind(texture, roundShape)
	return painted(texture, role, paintTexture)
end

function Controls.Outline(frame, role, radius, line, level)
	local texture = frame:CreateTexture(nil, "BORDER", nil, level)
	texture:SetAllPoints(frame)
	texture.radius, texture.line = radius, line
	Size.Bind(texture, roundOutline)
	return painted(texture, role, paintTexture)
end

function Controls.Circle(frame, role, layer, level)
	local texture = frame:CreateTexture(nil, layer or "ARTWORK", nil, level)
	texture:SetTexture(Media.Circle)
	return painted(texture, role, paintTexture)
end

function Controls.Line(frame, role)
	local texture = frame:CreateTexture(nil, "BORDER")
	texture:SetTexture("Interface\\Buttons\\WHITE8X8")
	return painted(texture, role, paintTexture)
end

local function styleLabel(self)
	Media.Text(self, self.style)
end

function Controls.Label(frame, style, role, words)
	local label = frame:CreateFontString(nil, "OVERLAY")
	label.style = style
	label:SetJustifyH("LEFT")
	Size.Bind(label, styleLabel)
	label:SetText(words or "")
	return painted(label, role, paintText)
end

local function styleGlyph(self)
	Media.Icon(self, self.icon, self.size, self.filled)
end

function Controls.Glyph(frame, icon, size, role, filled)
	local glyph = frame:CreateFontString(nil, "OVERLAY")
	glyph.icon, glyph.size, glyph.filled = icon, size, filled
	Size.Bind(glyph, styleGlyph)
	return painted(glyph, role, paintText)
end

function Controls.SetIcon(glyph, icon, filled)
	glyph.icon, glyph.filled = icon, filled
	styleGlyph(glyph)
end

local function placeShadow(self)
	local reach, drop = dp(Media.ShadowReach * self.size), dp(4 * self.size)
	self:ClearAllPoints()
	self:SetPoint("TOPLEFT", self.owner, "TOPLEFT", -reach, reach - drop)
	self:SetPoint("BOTTOMRIGHT", self.owner, "BOTTOMRIGHT", reach, -reach - drop)
	Media.Shadow(self.texture, self.size)
end

-- A shadow under a frame. The frame must be at least 72 dp wide and high, times size.
function Controls.Shadow(frame, alpha, size)
	local shadow = CreateFrame("Frame", nil, frame)
	shadow.size = size or 1
	shadow:SetFrameLevel(max(0, frame:GetFrameLevel() - 1))
	shadow.owner = frame
	shadow.texture = painted(shadow:CreateTexture(nil, "BACKGROUND"), "shadow", paintTexture)
	shadow.texture:SetAllPoints(shadow)
	shadow.texture:SetAlpha(alpha)
	Size.Bind(shadow, placeShadow)
	return shadow
end

-- ---------------------------------------------------------------------------
-- Reaction to the mouse
-- ---------------------------------------------------------------------------

local function settle(self)
	local state = self.state
	local strength = 0
	if state.usable then
		if state.pressed and not (state.ripple and not T.Settings.Get("motion.reduce")) then
			strength = PRESSED
		elseif state.focused then
			strength = FOCUSED
		elseif state.hovered then
			strength = HOVER
		end
	end
	state.fade:To(strength)
	if state.corners then
		state.corners:To(state.pressed and state.usable and state.pressedRadius or state.layer.radius)
	end
end

local function onEnter(self)
	self.state.hovered = true
	settle(self)
end

local function onLeave(self)
	self.state.hovered = false
	settle(self)
end

local function onMouseDown(self)
	local state = self.state
	if not state.usable then
		return
	end
	state.pressed = true
	settle(self)
	if state.ripple and not T.Settings.Get("motion.reduce") then
		local scale = self:GetEffectiveScale()
		local x, y = GetCursorPosition()
		local width, height = self:GetWidth(), self:GetHeight()
		state.x, state.y = x / scale - self:GetLeft(), y / scale - self:GetBottom()
		state.reach = 2 * sqrt(width * width + height * height)
		state.grow:Snap(0.1)
		state.grow:To(1)
		state.shine:Snap(PRESSED)
	end
end

local function onMouseUp(self)
	local state = self.state
	state.pressed = false
	settle(self)
	if state.ripple then
		state.shine:To(0)
	end
end

local function onHide(self)
	local state = self.state
	state.hovered, state.pressed = false, false
	state.fade:Snap(0)
	if state.ripple then
		state.grow:Stop()
		state.shine:Snap(0)
	end
	if state.corners then
		state.corners:Snap(state.layer.radius)
	end
end

local methods = {}

function methods:SetFocused(focused)
	self.state.focused = focused
	settle(self)
end

-- A control that cannot be used ignores the mouse and looks faded.
function methods:SetUsable(usable)
	self.state.usable = usable
	self:SetEnabled(usable)
	if not usable then
		self.state.pressed = false
	end
	settle(self)
	if self.Restyle then
		self:Restyle()
	end
end

-- Adds hover, focus and press to a Button. role colors the layer. shapes are the textures
-- whose corners change to pressedRadius while the button is held.
function Controls.Interactive(frame, radius, role, shapes, pressedRadius)
	local state = { usable = true, pressedRadius = pressedRadius }
	frame.state = state
	for name, method in pairs(methods) do
		frame[name] = method
	end

	local layer = Controls.Shape(frame, role, radius, "ARTWORK", 1)
	layer:SetAlpha(0)
	state.layer = layer
	state.fade = Spring.New("effectsFast", 0, function(value)
		layer:SetAlpha(value)
	end)

	local ripple = Controls.Circle(frame, role, "ARTWORK", 2)
	ripple:SetAlpha(0)
	local mask = Media.Clip(ripple, frame)
	if mask then
		mask.radius = radius
		Size.Bind(mask, roundShape)
		state.ripple = ripple
		state.grow = Spring.New("spatialSlow", 0, function(value)
			local size = max(1, state.reach * value)
			ripple:SetSize(size, size)
			ripple:SetPoint("CENTER", frame, "BOTTOMLEFT", state.x, state.y)
		end, 0.005)
		state.shine = Spring.New("effectsSlow", 0, function(value)
			ripple:SetAlpha(value)
		end)
		state.x, state.y, state.reach = 0, 0, 1
	end

	if pressedRadius then
		local last
		state.corners = Spring.New("spatialFast", radius, function(value)
			local pixels = dp(value)
			if pixels == last then
				return
			end
			last = pixels
			for _, shape in ipairs(shapes) do
				if shape.line then
					Media.Ring(shape, pixels, dp(shape.line))
				else
					Media.Round(shape, pixels)
				end
			end
			Media.Round(layer, pixels)
			if mask then
				Media.Round(mask, pixels)
			end
		end, 0.05)
	end

	frame:SetScript("OnEnter", onEnter)
	frame:SetScript("OnLeave", onLeave)
	frame:SetScript("OnMouseDown", onMouseDown)
	frame:SetScript("OnMouseUp", onMouseUp)
	frame:SetScript("OnHide", onHide)
end
