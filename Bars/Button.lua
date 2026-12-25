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
Bars.CORNER = CORNER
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
	tile:SetVertexColor(Theme.Color(tile.role or "pictureSlot"))
end

local function paintRing(ring)
	ring:SetVertexColor(Theme.Color("pictureRing"))
end

local function paintFlash(flash)
	flash:SetVertexColor(Theme.Color("pictureFlash"))
end

-- A ring for a button of this size. Both in the units of the button.
function Bars.Ring(texture, size, width)
	Media.Ring(texture, size * CORNER, width)
end

-- How many pixels one unit of a frame is.
function Bars.Scaled(frame)
	return frame:GetEffectiveScale() / T.HUD.Root:GetEffectiveScale()
end

-- The same as Bars.Ring for a round button: a whole circle. The file is chosen by pixels, because
-- a circle drawn larger than its file is soft all around.
function Bars.RoundRing(texture, size, width)
	local scaled = Bars.Scaled(texture:GetParent())
	Media.RoundRing(texture, size / 2 * scaled, width * scaled)
	texture:SetScale(texture:GetScale() / scaled)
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

-- The controller buttons of the game are round or square and lie close together. So the parts
-- below take two more arguments. shape: "round", or nil for the rounded square. inset: how much
-- smaller than the button a part is on each side, in the units of the button, nil for not at all.

-- The picture of a part on a frame, for the size the frame has now.
local function shapeFile(frame, shape, inset)
	if shape ~= "round" then
		return Media.IconShape
	end
	return Media.DiscFile((frame:GetWidth() - 2 * (inset or 0)) * Bars.Scaled(frame))
end

local function place(region, frame, inset)
	region:ClearAllPoints()
	if inset then
		region:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
		region:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
	else
		region:SetAllPoints(frame)
	end
end

-- Over the whole button, without the size and the cut the game gave it.
local function spread(texture, button, inset)
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetBlendMode("BLEND")
	place(texture, button, inset)
end

-- With a shape or an inset it may run in combat, on protected buttons. There it only touches the
-- pictures the button has: its own setters may change the parent of a picture, which is guarded.
function Bars.Hover(button, shape, inset)
	local file, direct = shapeFile(button, shape, inset), shape or inset
	if direct and button:GetHighlightTexture() then
		button:GetHighlightTexture():SetTexture(file)
	else
		button:SetHighlightTexture(file, "BLEND")
	end
	local light = button:GetHighlightTexture()
	spread(light, button, inset)
	light:SetAlpha(HOVER)
	if button:GetPushedTexture() then
		if direct then
			button:GetPushedTexture():SetTexture(file)
		else
			button:SetPushedTexture(file)
		end
		local press = button:GetPushedTexture()
		spread(press, button, inset)
		press:SetAlpha(PRESSED)
	end
end

-- shape as above. The color is that of the part still to wait for.
function Bars.Sweep(cooldown, shape, r, g, b, a)
	cooldown:SetDrawSwipe(true)
	cooldown:SetSwipeTexture(shapeFile(cooldown, shape), r, g, b, a)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
end

-- The plain place of an empty button. role: its color, nil for the one on our cards. Returns it.
function Bars.Tile(frame, shape, role, inset)
	local tile = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
	place(tile, frame, inset)
	tile:SetTexture(shapeFile(frame, shape, inset))
	tile.role = role
	Theme.Bind(tile, paintTile)
	return tile
end

-- What is still to wait for, on all three cooldowns. May run in combat. casting: the game takes the
-- shade of the first one away while it fills the button with a cast (ActionButton.lua:1227).
function Bars.Sweeps(button, shape, casting)
	Bars.Sweep(button.cooldown, shape, 0, 0, 0, casting and 0 or 0.65)
	Bars.Sweep(button.chargeCooldown, shape, 0, 0, 0, 0.35)
	Bars.Sweep(button.lossOfControlCooldown, shape, 0.2, 0, 0, 0.7)
end

-- The parts that our buttons and the game's have in common. Once for each button, because it
-- makes a mask, which it returns (nil when clipping is off).
function Bars.Picture(button, shape, inset)
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local mask = (shape == "round" and Media.ClipDisc or Media.ClipIcon)(button.icon, button)
	Bars.Hover(button, shape, inset)
	local checked = button:GetCheckedTexture()
	spread(checked, button)
	if inset then
		place(button.icon, button, inset)
		if mask then
			place(mask, button, inset)
			-- The disc was chosen for the whole button.
			if shape == "round" then
				Media.Disc(mask, (button:GetWidth() - 2 * inset) * Bars.Scaled(button))
			end
		end
		-- A ring has a scale, which would count for an inset of its own.
		place(checked, button.icon)
	end
	Theme.Bind(checked, paintRing)

	-- Red while auto attack or auto shot runs.
	button.Flash:SetTexture(shapeFile(button, shape, inset))
	spread(button.Flash, button, inset)
	button.Flash:SetAlpha(0.4)
	Theme.Bind(button.Flash, paintFlash)
	-- The library's mark for worn items.
	button.Border:SetTexture(nil)

	Bars.Sweeps(button, shape)
	return mask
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
	return Bars.Breathing(glow)
end

-- Gives a frame the slow movement of a glow. Returns it.
function Bars.Breathing(glow)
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

-- on: whether the glow shows. Makes nothing, so it may run in combat.
function Bars.Light(glow, on)
	glow:SetShown(on)
	lit[glow] = on or nil
	if on then
		breathe(glow)
	else
		glow.breath:Stop()
	end
end

function Bars.ShowGlow(button)
	local look = looks[button]
	if look then
		look.glow = look.glow or newGlow(look)
		Bars.Light(look.glow, true)
	end
end

Kit.RegisterCallback(host, "GlowShown", function(_, button)
	Bars.ShowGlow(button)
end)

Kit.RegisterCallback(host, "GlowHidden", function(_, button)
	local look = looks[button]
	if look and look.glow then
		Bars.Light(look.glow, false)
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
