--[[-----------------------------------------------------------------------------
	How a button on a bar looks. LibActionButtonKit makes the button, and decides what it
	casts and when its parts show. Nothing here is read by a click.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, Media, Size, Theme, dp = T.Controls, T.Media, T.Size, T.Theme, T.dp
local pairs, GetBindingKey, GetBindingText = pairs, GetBindingKey, GetBindingText

local Kit = LibStub("LibActionButtonKit-1.0")

local Bars = { Kit = Kit }
T.Bars = Bars

-- The corners of Media.IconShape, as a share of its size.
local CORNER = 9 / 64
local HOVER, PRESSED = 0.1, 0.24
local RING, GLOW = 2, 3

-- What the player can switch is added in Bars.lua. The key is a text of ours.
-- Tints multiply the picture, so they are not colors of the theme.
Bars.Options = {
	showHotKey = false,
	colors = {
		range = { 0.9, 0.25, 0.2 },
		mana = { 0.4, 0.5, 1 },
		unusable = { 0.4, 0.4, 0.4 },
	},
}

-- button -> its parts, and the buttons whose glow is on.
local looks, lit = {}, {}

-- ---------------------------------------------------------------------------
-- Keys
-- ---------------------------------------------------------------------------

local MODIFIERS = { ["ALT-"] = "A", ["CTRL-"] = "C", ["SHIFT-"] = "S", ["META-"] = "M" }
local SHORT = {
	BACKSPACE = "BS",
	CAPSLOCK = "CL",
	DELETE = "Del",
	DOWN = "Dn",
	END = "End",
	ENTER = "Ent",
	HOME = "Hm",
	INSERT = "Ins",
	LEFT = "Lt",
	MOUSEWHEELDOWN = "WD",
	MOUSEWHEELUP = "WU",
	NUMLOCK = "NL",
	NUMPADDECIMAL = "N.",
	NUMPADDIVIDE = "N/",
	NUMPADMINUS = "N-",
	NUMPADMULTIPLY = "N*",
	NUMPADPLUS = "N+",
	PAGEDOWN = "PD",
	PAGEUP = "PU",
	RIGHT = "Rt",
	SPACE = "Sp",
	TAB = "Tab",
	UP = "Up",
}

-- SHIFT-MOUSEWHEELUP becomes SWU, so that it fits the corner of a button.
function Bars.ShortKey(key)
	local held = ""
	while true do
		local modifier = key:match("^%u+%-")
		if not MODIFIERS[modifier] or #key == #modifier then
			break
		end
		held, key = held .. MODIFIERS[modifier], key:sub(#modifier + 1)
	end
	local number = key:match("^BUTTON(%d+)$")
	local pad = key:match("^NUMPAD(%d)$")
	return held .. (SHORT[key] or number and "M" .. number or pad and "N" .. pad or GetBindingText(key))
end

function Bars.ShowKey(button, command)
	local key = T.Settings.Get("bars.keys") and GetBindingKey(command)
	looks[button].key:SetText(key and Bars.ShortKey(key) or "")
end

-- ---------------------------------------------------------------------------
-- Parts
-- ---------------------------------------------------------------------------

local function paintTile(tile)
	tile:SetVertexColor(Theme.Color("pictureSlot"))
end

local function paintRing(ring)
	ring:SetVertexColor(Theme.Color("pictureRing"))
end

local function paintFlash(flash)
	flash:SetVertexColor(Theme.Color("pictureFlash"))
end

local function sweep(cooldown, r, g, b, a)
	cooldown:SetDrawSwipe(true)
	cooldown:SetSwipeTexture(Media.IconShape, r, g, b, a)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
end

-- A ring for a button of this size. Both in the units of the button.
function Bars.Ring(texture, size, width)
	Media.Ring(texture, size * CORNER, width)
end

-- How many pixels one unit of a frame is.
function Bars.Scaled(frame)
	return frame:GetEffectiveScale() / T.HUD.Root:GetEffectiveScale()
end

local function fit(look)
	local button = look.button
	Bars.Ring(look.checked, dp(look.size), dp(RING))
	Media.Text(look.key, "labelSmall", "OUTLINE")
	Media.Text(button.Count, "labelSmall", "OUTLINE")
	Media.Text(button.cooldown:GetCountdownFontString(), "titleSmall", "OUTLINE")
	Media.Text(button.Name, "labelSmall", "OUTLINE")
	button.Name:ClearAllPoints()
	button.Name:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", dp(2), dp(1))
	button.Name:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -dp(2), dp(1))
	look.key:SetPoint("TOPRIGHT", button, "TOPRIGHT", -dp(2), -dp(1))
	button.Count:ClearAllPoints()
	button.Count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -dp(2), dp(1))
end

-- size in dp. The glow is made anew when it is needed.
function Bars.Resize(button, size)
	local look = looks[button]
	if look.size == size then
		return
	end
	look.size = size
	fit(look)
	local glow = look.glow
	if glow then
		look.glow = nil
		glow:Hide()
		glow.breath:Stop()
		if lit[glow] then
			lit[glow] = nil
			Bars.ShowGlow(button)
		end
	end
end

-- Over the whole button, without the size and the cut the game gave it.
local function spread(texture, button)
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetBlendMode("BLEND")
	texture:ClearAllPoints()
	texture:SetAllPoints(button)
end

function Bars.Hover(button)
	button:SetHighlightTexture(Media.IconShape, "BLEND")
	local light = button:GetHighlightTexture()
	spread(light, button)
	light:SetAlpha(HOVER)
	if button:GetPushedTexture() then
		button:SetPushedTexture(Media.IconShape)
		local press = button:GetPushedTexture()
		spread(press, button)
		press:SetAlpha(PRESSED)
	end
end

-- The plain place of an empty button.
function Bars.Tile(frame)
	local tile = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
	tile:SetAllPoints(frame)
	tile:SetTexture(Media.IconShape)
	Theme.Bind(tile, paintTile)
end

-- The parts that our buttons and the game's have in common.
function Bars.Picture(button)
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Media.ClipIcon(button.icon, button)
	Bars.Hover(button)
	local checked = button:GetCheckedTexture()
	spread(checked, button)
	Theme.Bind(checked, paintRing)

	-- Red while auto attack or auto shot runs.
	button.Flash:SetTexture(Media.IconShape)
	spread(button.Flash, button)
	button.Flash:SetAlpha(0.4)
	Theme.Bind(button.Flash, paintFlash)
	-- The library's mark for worn items.
	button.Border:SetTexture(nil)

	sweep(button.cooldown, 0, 0, 0, 0.65)
	sweep(button.chargeCooldown, 0, 0, 0, 0.35)
	sweep(button.lossOfControlCooldown, 0.2, 0, 0, 0.7)
end

-- size in dp.
function Bars.Dress(button, size)
	local look = { button = button, size = size, checked = button:GetCheckedTexture() }
	looks[button] = look
	Bars.Tile(button)
	Bars.Picture(button)

	look.key = button.TextOverlay:CreateFontString(nil, "OVERLAY")
	look.key:SetJustifyH("RIGHT")
	look.key:SetTextColor(1, 1, 1)
	button.Count:SetTextColor(1, 1, 1)
	button.Name:SetTextColor(1, 1, 1)
	button.Name:SetJustifyH("LEFT")
	button.Name:SetWordWrap(false)
	Size.Bind(look, fit)
end

-- ---------------------------------------------------------------------------
-- The glow when the game highlights a spell
-- ---------------------------------------------------------------------------

local function breathe(glow)
	if T.Settings.Get("motion.reduce") then
		glow.breath:Stop()
	else
		glow.breath:Play()
	end
end

local function newGlow(look)
	local button = look.button
	local glow = CreateFrame("Frame", nil, button)
	glow:SetAllPoints(button)
	glow:SetFrameLevel(button.cooldown:GetFrameLevel() + 1)
	Controls.Outline(glow, "pictureGlow", look.size * CORNER, GLOW)
	local halo = Controls.Shadow(glow, 0.8, 0.3)
	halo:SetFrameLevel(button:GetFrameLevel() - 1)
	Controls.Paint(halo.texture, "pictureGlow")
	glow.breath = glow:CreateAnimationGroup()
	glow.breath:SetLooping("BOUNCE")
	local fade = glow.breath:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.55)
	fade:SetDuration(0.8)
	fade:SetSmoothing("IN_OUT")
	return glow
end

local host = {}

function Bars.ShowGlow(button)
	local look = looks[button]
	if look then
		look.glow = look.glow or newGlow(look)
		look.glow:Show()
		lit[look.glow] = true
		breathe(look.glow)
	end
end

Kit.RegisterCallback(host, "GlowShown", function(_, button)
	Bars.ShowGlow(button)
end)

Kit.RegisterCallback(host, "GlowHidden", function(_, button)
	local look = looks[button]
	if look and look.glow then
		lit[look.glow] = nil
		look.glow.breath:Stop()
		look.glow:Hide()
	end
end)

local function rebreathe()
	for glow in pairs(lit) do
		breathe(glow)
	end
end

T.Listen("SettingChanged", function(key)
	if key == "motion.reduce" then
		rebreathe()
	end
end)
T.Listen("ProfileChanged", rebreathe)
