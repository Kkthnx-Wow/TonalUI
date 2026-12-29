--[[-----------------------------------------------------------------------------
	What every control is made of: painted shapes, text, icons, and the layer that
	reacts to the mouse. Sizes are in dp unless a name says pixels.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local pairs, max, sqrt = pairs, math.max, math.sqrt
local Theme, Size, Media, Tween, dp = T.Theme, T.Size, T.Media, T.Tween, T.dp

local Controls = {}
T.Controls = Controls

-- Material's state layer strengths (StateTokens.kt), and those of what cannot be used.
local HOVER, PRESSED, FOCUSED = 0.08, 0.1, 0.1
Controls.Hover, Controls.Pressed = HOVER, PRESSED
Controls.DisabledContent = 0.38
Controls.DisabledContainer = 0.12
-- What dims everything behind a question (ScrimTokens.kt).
Controls.ScrimOpacity = 0.32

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

local function sizeCircle(self, across)
	self:SetSize(across, across)
	Media.Disc(self, across)
end

-- Across sets its size. With a place of another kind it needs Media.Disc.
function Controls.Circle(frame, role, layer, level)
	local texture = frame:CreateTexture(nil, layer or "ARTWORK", nil, level)
	texture:SetTexture(Media.Circle)
	texture.Across = sizeCircle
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

-- A shadow under a frame. The frame must be at least 56 dp wide and high, times size.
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

-- Material's levels of elevation: 1, 3 and 6 dp. The game has no light that casts a shadow, so
-- strength and size are ours: one pair for each level, small enough for a frame of 12, 28 and
-- 37 dp.
local LEVELS = { { 0.4, 0.2 }, { 0.4, 0.5 }, { 0.5, 0.66 } }

-- The corners of the shadow shrink with it, and have to stay as round as those of the frame, or
-- they show beside them. At full size they are 28 dp.
local ROUND = 28

-- 1: low cards on the world. 2: cards on the world, menus. 3: windows, dialogs, messages.
function Controls.Elevate(frame, level, radius)
	local def = LEVELS[level]
	return Controls.Shadow(frame, def[1], max(def[2], (radius or 0) / ROUND))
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
end

-- A short click shows the whole circle before it fades.
local function release(state)
	if state.grow.moving then
		state.over = true
	else
		state.shine:To(0)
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
		if not self:IsMouseOver() then
			-- Pressed with a controller.
			state.x, state.y = width / 2, height / 2
		end
		state.toX, state.toY = width / 2, height / 2
		state.first, state.last = 0.3 * max(width, height), sqrt(width * width + height * height) / 2 + dp(10)
		state.over = false
		state.grow:Snap(0)
		state.grow:To(1)
		state.shine:Snap(0)
		state.shine:To(PRESSED)
	end
end

local function onMouseUp(self)
	local state = self.state
	state.pressed = false
	settle(self)
	if state.ripple then
		release(state)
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
		-- The game may not tell a button that is off when the pointer leaves.
		self.state.hovered = false
		self.state.pressed = false
		if self.state.ripple then
			release(self.state)
		end
	end
	settle(self)
	if self.Restyle then
		self:Restyle()
	end
end

-- The light of hover and press has the color of what lies on the control.
function methods:SetContent(role)
	Controls.Paint(self.state.layer, role)
	Controls.Paint(self.state.circle, role)
end

-- Lets a part of a window move the window. dropped() runs after, to save the place itself, so
-- the game should not keep one too. may(): whether it can be moved now, always when not given.
function Controls.Drag(handle, window, dropped, may)
	local moving = false
	local function stop()
		if moving then
			moving = false
			window:StopMovingOrSizing()
			window:SetUserPlaced(false)
			dropped()
		end
	end
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function()
		if may and not may(window) then
			return
		end
		moving = true
		window:StartMoving()
	end)
	handle:SetScript("OnDragStop", stop)
	handle:SetScript("OnHide", stop)
end

-- Adds hover, focus and press to a Button. role colors the layer: that of what lies on it.
function Controls.Interactive(frame, radius, role)
	local state = { usable = true, radius = radius }
	frame.state = state
	for name, method in pairs(methods) do
		frame[name] = method
	end

	local layer = Controls.Shape(frame, role, radius, "ARTWORK", 1)
	layer:SetAlpha(0)
	state.layer = layer
	state.fade = Tween.New("state", 0, function(value)
		layer:SetAlpha(value)
	end)

	local ripple = Controls.Circle(frame, role, "ARTWORK", 2)
	ripple:SetAlpha(0)
	state.circle = ripple
	local mask = Media.Clip(ripple, frame)
	if mask then
		mask.radius = radius
		Size.Bind(mask, roundShape)
		state.ripple = ripple
		state.shine = Tween.New("rippleFade", 0, function(value)
			ripple:SetAlpha(value)
		end)
		-- From where it was pressed to the middle, and past every corner.
		state.grow = Tween.New("ripple", 0, function(value)
			local size = 2 * (state.first + (state.last - state.first) * Tween.Ease(Tween.LEGACY, value))
			ripple:Across(size)
			ripple:SetPoint("CENTER", frame, "BOTTOMLEFT", state.x + (state.toX - state.x) * value, state.y + (state.toY - state.y) * value)
			if value == 1 and state.over then
				state.over = false
				state.shine:To(0)
			end
		end)
	end

	frame:SetScript("OnEnter", onEnter)
	frame:SetScript("OnLeave", onLeave)
	frame:SetScript("OnMouseDown", onMouseDown)
	frame:SetScript("OnMouseUp", onMouseUp)
	frame:SetScript("OnHide", onHide)
end
