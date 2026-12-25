--[[-----------------------------------------------------------------------------
	How one of the game's controller buttons looks: a rounded square on the d-pad side, a disc
	on the side of the face buttons. The game makes these buttons, sizes them and decides what
	they do. Nothing is written into its frames: what we know about a button is in a table here.

	Dress makes the parts, once, out of combat. Everything after that runs in hooks on the
	game's own functions, hundreds of times in a fight. So it makes no table, no function and
	no object, and it only touches pictures, texts and frames of our own, never the size, place
	or visibility of a button.
-----------------------------------------------------------------------------]]

local _, T = ...

T.Pad = T.Pad or {}

local Pad, Bars, Controls, HUD, Media, Theme, dp = T.Pad, T.Bars, T.Controls, T.HUD, T.Media, T.Theme, T.dp
local floor, ipairs, issecretvalue, max, min = math.floor, ipairs, issecretvalue, math.max, math.min

-- How much smaller than the button everything on it is, in the units of the button. The small
-- d-pad buttons stand 2 apart, so this makes an even gap of 4.
local INSET = 1
-- In dp, as on our own bars. The dark edge is always there: these buttons have no card behind
-- them, and without it a dark icon melts into dark ground and a ring into snow.
local EDGE, LEAD, RING, GLOW = 1, 1, 2, 3
local EDGE_ALPHA = 0.6
-- Darkens the icon below the target sign, so that the sign has a contrast of 3 to 1 on any icon.
local SHADE_ALPHA = 0.6
-- The light over the icon of a highlighted spell, as strong as that of a pressed button. A ring alone
-- looked like the one of an action in use.
local WASH = 0.24
-- The sign of the controller's button and the mark for out of range: their disc in dp, on a small
-- button, and how far it may reach out, in pixels.
local SIGN, SMALL_SIGN, OUTSIDE = 14, 12, 2
-- The mark is smaller there, or it would cover the first digit of a long cooldown.
local SMALL_MARK = 10
-- Material's smallest corner. A ring inside the edge is not rounder than that.
local LEAST = 4
-- From this size on, in dp, three signs of titleSmall fit into the middle of a round button. Below it
-- a button is small.
local ROOMY = 34
-- The cooldown number on a small button between a sign and a number of items, or above a name, in dp. Smaller
-- than Material's smallest text, because sign, "59m" and the number have only 27 pixels together there.
local TIGHT = 9
-- Below this size, in dp, a button with a sign or a name has no room for titleSmall above a number of items.
local CLOSE = 38
-- How much of a round button is wide enough for a name near its lower end.
local NAME = 0.7

-- button -> its parts.
local looks = {}

-- ---------------------------------------------------------------------------
-- The signs of the controllers
-- ---------------------------------------------------------------------------

-- Left, top, right, bottom, as the game numbers them (ActionBarButton.lua:43-83).
local ARROWS = { "arrow_back", "arrow_upward", "arrow_forward", "arrow_downward" }
local LETTERS = { "X", "Y", "B", "A" }
local FACES = {
	Generic = LETTERS,
	Letters = LETTERS,
	Reverse = { "Y", "X", "A", "B" },
	Shapes = { "square", "change_history", "circle", "close" },
}

-- These fill more of their box than the cross and the arrows, and would nearly touch the rim of a sign.
local FULL = { square = 5 / 6, change_history = 5 / 6, circle = 5 / 6 }

-- The game's picture of the inspect button, which reaches into the corners of its square.
local LOUPE = { crosshair_inspect_32 = true, crosshair_unableinspect_32 = true }

-- What stands on an empty button: "icon" or "text", and which one. set: the kind of controller,
-- nil for the one in use.
function Pad.Glyph(index, shape, set)
	if shape ~= "round" then
		return "icon", ARROWS[index]
	end
	set = set or InputDeviceIconSetManager:GetActiveInputDeviceIconSet()
	return set == "Shapes" and "icon" or "text", (FACES[set] or LETTERS)[index]
end

-- X and the cross have one color, B and the circle too. It belongs to the letter, wherever that stands.
local COLORS = {
	A = "nightGreen",
	B = "nightRed",
	X = "nightBlue",
	Y = "nightYellow",
	change_history = "nightTeal",
	circle = "nightRed",
	close = "nightBlue",
	square = "nightPink",
}

-- The color role for a letter or the icon of a shape. Nil for everything else, and while the player does
-- not want these colors: then it keeps the color it has without them.
function Pad.SignRole(value)
	return T.Settings.Get("pad.colors") and COLORS[value] or nil
end

-- size: of an icon or a letter, in pixels. scaled: how many pixels one unit of the text is.
local function mark(text, kind, value, size, scaled)
	if kind == "icon" then
		local _, factor = T.Size.Screen()
		Media.Icon(text, value, size * (FULL[value] or 1) / factor, false, scaled)
	else
		Media.Font(text, Media.Medium, size / scaled)
		-- An icon has a width of its own.
		text:SetWidth(0)
		text:SetJustifyH("CENTER")
		text:SetText(value or "")
	end
	-- For the tests: a field of our own text.
	text.icon = value
end
Pad.Mark = mark

-- ---------------------------------------------------------------------------
-- Making the parts
-- ---------------------------------------------------------------------------

local function paint(part)
	part:SetVertexColor(Theme.Color(part.role))
end

local function painted(part, role, alpha)
	part.role = role
	part:SetAlpha(alpha or 1)
	Theme.Bind(part, paint)
	return part
end

-- For pictures of the game, which cannot keep a role of ours.
local function paintGlow(texture)
	texture:SetVertexColor(Theme.Color("pictureGlow"))
end

-- What a pet can cast on its own, and what it does. The same color as on our own bar for pets.
local function paintPet(texture)
	texture:SetVertexColor(Theme.Color("pictureRing"))
end

local function paintText(text)
	text:SetTextColor(Theme.Color(text.role))
end

local function dye(text, role)
	text.role = role
	paintText(text)
end
Pad.Dye = dye

-- A text of ours in the middle of a sign.
function Pad.Words(frame, role)
	local text = frame:CreateFontString(nil, "OVERLAY")
	text.role = role
	-- It needs a font before it gets a word.
	Media.Text(text, "labelSmall")
	Theme.Bind(text, paintText)
	return text
end

-- A frame of ours in pixels over the whole button.
local function layer(parent, button, level)
	local frame = HUD.Layer(parent)
	frame:SetAllPoints(button)
	frame:SetFrameLevel(level)
	return frame
end

-- What the game names on a button and what stays its own. Everything else in the background is
-- the black disc that it puts behind its four fixed actions (MainActionBarFrame.lua:412-421).
local NAMED = { "icon", "SlotBackground", "SlotArt", "SpecialActionIcon", "IconOverlay", "CircleShadow", "CircleShadowFocus", "SquareShadow", "SquareShadowFocus" }
-- Pictures that are only set in XML. Taken off once, they stay off.
local ONCE = { "SlotBackground", "CircleShadow", "CircleShadowFocus", "CircleGlowFocus", "SquareShadow", "SquareShadowFocus", "SquareGlowFocus" }
local MASKS = { "IconMask", "CircleMask", "SquareMask" }
local MASKED = { "icon", "Flash", "SpecialActionIcon" }
local COOLDOWNS = { "cooldown", "chargeCooldown", "lossOfControlCooldown" }
local SIGNS = { "NormalTexture", "HoverTexture", "PressedTexture", "ActiveTexture", "DisabledTexture" }

local function hideBackdrop(button)
	for _, region in ipairs({ button:GetRegions() }) do
		if region:IsObjectType("Texture") and region:GetDrawLayer() == "BACKGROUND" and not region:GetAtlas() then
			local named = false
			for _, key in ipairs(NAMED) do
				named = named or region == button[key]
			end
			if not named then
				region:SetAlpha(0)
			end
		end
	end
end

local function unmask(button)
	for _, key in ipairs(MASKED) do
		for _, name in ipairs(MASKS) do
			-- The square mask of the whole game is only on the icon.
			if button[key] and button[name] and (name ~= "IconMask" or key == "icon") then
				button[key]:RemoveMaskTexture(button[name])
			end
		end
	end
end

local function newGlow(look, level)
	local glow = layer(look.button, look.button, level)
	look.wash = painted(glow:CreateTexture(nil, "BACKGROUND"), "pictureGlow", WASH)
	-- A round button gets a disc for its size in dress.
	look.wash:SetTexture(Media.IconShape)
	look.shine = painted(glow:CreateTexture(nil, "BORDER", nil, 1), "pictureGlow")
	glow:Hide()
	return Bars.Breathing(glow)
end

-- A disc of ours on the rim, with a sign on it.
local function newDisc(parent, level, role)
	local frame = HUD.Layer(parent)
	frame:SetFrameLevel(level)
	frame.disc = painted(frame:CreateTexture(nil, "BACKGROUND"), "nightRaised")
	frame.disc:SetAllPoints(frame)
	frame.edge = painted(frame:CreateTexture(nil, "BORDER"), "scrim", EDGE_ALPHA)
	frame.edge:SetAllPoints(frame)
	frame.words = Pad.Words(frame, role)
	frame.words:SetPoint("CENTER")
	return frame
end

local function newSign(look, level)
	local icon = look.button.ButtonIcon
	-- The game shows and hides its own sign, and ours hangs on that.
	for _, key in ipairs(SIGNS) do
		icon[key]:SetAlpha(0)
	end
	return newDisc(icon, level, "onNight")
end

local function newAim(look, level)
	local reticle = look.button.TargetReticleAnimFrame
	reticle.Base:SetAlpha(0)
	reticle.Highlight:SetAlpha(0)
	local aim = layer(reticle, look.button, level)
	look.shade = painted(aim:CreateTexture(nil, "BACKGROUND"), "scrim", SHADE_ALPHA)
	-- A round button gets a disc for its size in dress.
	look.shade:SetTexture(Media.IconShape)
	look.aimRing = painted(aim:CreateTexture(nil, "BORDER"), "pictureRing")
	aim.words = Pad.Words(aim, "pictureRing")
	aim.words:SetPoint("CENTER")
	return aim
end

-- ---------------------------------------------------------------------------
-- Pictures and places
-- ---------------------------------------------------------------------------

local function measure(look)
	look.scaled = Bars.Scaled(look.button)
	-- The button and what is painted on it, both in pixels.
	look.across = look.button:GetWidth() * look.scaled
	look.size = look.across - 2 * INSET * look.scaled
	look.small = look.across < dp(ROOMY)
end

-- inside: how far from the edge of the button, in pixels, less than 0 for outside of it. per: how
-- many pixels one unit of the texture is. A texture has a scale that counts for its offsets.
local function place(look, texture, inside, per)
	local offset = inside / per / texture:GetScale()
	texture:ClearAllPoints()
	texture:SetPoint("TOPLEFT", look.button, "TOPLEFT", offset, -offset)
	texture:SetPoint("BOTTOMRIGHT", look.button, "BOTTOMRIGHT", -offset, offset)
end

-- A line around the button. from: how far inside the painted ground it begins, in pixels.
local function rim(look, texture, from, width, per)
	local file, margin, scale
	if look.shape == "round" then
		file, margin, scale = Media.RoundRing(texture, look.size / 2 - from, width)
	else
		file, margin, scale = Media.Ring(texture, max(LEAST, look.size * Bars.CORNER - from), width)
	end
	texture:SetScale(scale / per)
	place(look, texture, INSET * look.scaled + from, per)
	return file, margin, scale / per
end
Pad.Rim = rim

-- The pictures that the game fills with its own art at every change of shape. Which file they get is
-- only worked out when the size changed.
local function reclaim(look)
	for _, part in ipairs(look.taken) do
		local texture = part.texture
		texture:SetTexCoord(0, 1, 0, 1)
		texture:SetBlendMode("BLEND")
		texture:SetVertexColor(Theme.Color(part.role))
		if look.drawn ~= look.size then
			part.file, part.margin, part.scale = rim(look, texture, dp(EDGE), dp(part.width), look.scaled)
		else
			Media.Slice(texture, part.file, part.margin, part.scale)
			place(look, texture, INSET * look.scaled + dp(EDGE), look.scaled)
		end
	end
end

-- The sign for inspecting, far enough in for the whole square to lie in the disc, but for its empty
-- corners. The game places its marks for targets there too, and those stay as they are.
local placing = false
local function placeLoupe(look)
	local special = look.button.SpecialActionIcon
	if special and LOUPE[special:GetAtlas() or ""] then
		placing = true
		place(look, special, INSET * look.scaled + look.size * 0.12, look.scaled)
		placing = false
	end
end

-- All that hangs on the size of the button, apart from texts.
local function dress(look)
	local button, shape, scaled = look.button, look.shape, look.scaled
	button:GetNormalTexture():SetTexture(nil)
	button.SlotArt:SetTexture(nil)
	-- The game's mark for worn items, which our own bars do not have either.
	button.Border:SetTexture(nil)
	-- The corners come anew with every shape, the running line does not.
	if button.AutoCastOverlay then
		paintPet(button.AutoCastOverlay.Corners)
	end
	Bars.Hover(button, shape, INSET)
	-- Not IsShown: a cast whose cluster is hidden is over for the game.
	Bars.Sweeps(button, shape, button.SpellCastAnimFrame:IsVisible())
	if shape == "round" then
		local file = Media.DiscFile(look.size)
		look.ground:SetTexture(file)
		button.Flash:SetTexture(file)
		look.shade:SetTexture(file)
		look.wash:SetTexture(file)
		if look.mask then
			Media.Disc(look.mask, look.size)
		end
	end
	placeLoupe(look)
	reclaim(look)
	-- Nobody but us touches these, so they only follow the size.
	if look.drawn ~= look.size then
		look.drawn = look.size
		rim(look, look.edge, 0, dp(EDGE), 1)
		-- A little more on a large disc: the line of the nearest file would be only 0.76 pixels wide.
		rim(look, look.lead, dp(EDGE), dp(LEAD) * (shape == "round" and 1.15 or 1), 1)
		rim(look, look.leadLine, dp(EDGE) + dp(LEAD), dp(EDGE), 1)
		rim(look, look.ringLine, dp(EDGE) + dp(RING), dp(EDGE), 1)
		rim(look, look.shine, dp(EDGE), dp(look.glowing), 1)
		place(look, look.wash, INSET * scaled, 1)
		rim(look, look.aimRing, dp(EDGE), dp(RING), 1)
		place(look, look.shade, INSET * scaled, 1)
	end
end

-- The ring of an action in use is the game's, which shows and hides it. Ours follow it: the dark line
-- inside of it, and the ring of the active cluster, which gives way.
local function rings(look)
	local checked = look.button:GetChecked()
	if issecretvalue(checked) then
		checked = false
	end
	-- The game hides the ring of its interact button by opacity.
	checked = checked and look.ring:GetAlpha() > 0 or false
	local bars = GamepadMainActionBarFrame
	local lead = look.active and not checked and bars and bars.showHighlight or false
	look.ringLine:SetShown(checked)
	look.lead:SetShown(lead)
	look.leadLine:SetShown(lead)
end

-- The game calls its sign disabled for an action without a range or out of range.
local function dim(look)
	if look.sign then
		look.sign.words:SetAlpha(look.button.ButtonIcon.DisabledTexture:IsShown() and Controls.DisabledContent or 1)
	end
end

-- The color of the glyph and of the sign, which belongs to the letter.
local function color(look)
	local role = Pad.SignRole(look.glyph.icon)
	dye(look.glyph, role or "onNightVariant")
	if look.sign then
		dye(look.sign.words, role or "onNight")
	end
end

-- What is written on an empty button and on the sign. Icons are drawn in two thirds of their box.
local function sign(look)
	local set = InputDeviceIconSetManager:GetActiveInputDeviceIconSet()
	if look.signed ~= look.size or look.set ~= set then
		look.signed, look.set = look.size, set
		local half = floor(look.across / 2 + 0.5)
		if look.index then
			local kind, value = Pad.Glyph(look.index, look.shape, set)
			mark(look.glyph, kind, value, half, look.scaled)
			if look.sign then
				-- The box of an icon leaves the edge of the disc free, a letter a little more, for the
				-- corners of its capitals.
				mark(look.sign.words, kind, value, look.disc - dp(kind == "icon" and 2 or 3), 1)
			end
			color(look)
		end
		mark(look.aim.words, "icon", "my_location", half, 1)
	end
	dim(look)
	-- A picture covers the glyph, but the signs of fixed actions have holes.
	local special = look.button.SpecialActionIcon
	look.glyph:SetShown(not (special and special:IsShown()))
end

-- side: 1 for the upper right, -1 for the upper left.
local function placeDisc(look, frame, side, size)
	frame:SetSize(size, size)
	Media.Disc(frame.disc, size)
	Media.RoundRing(frame.edge, size / 2, dp(EDGE))
	-- Its middle lies on the rim, 45 degrees up, as long as it does not reach out too far. On a small
	-- button it goes as far out as it may, away from the cooldown number.
	local radius = look.shape == "round" and look.size / 2 or look.size * Bars.CORNER
	local most = look.across / 2 + OUTSIDE - size / 2
	local at = look.small and most or min(look.size / 2 - radius * 0.293, most)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", look.button, "CENTER", floor(at) * side, floor(at))
end

local function write(look)
	local button, scaled, across, round, small = look.button, look.scaled, look.across, look.shape == "round", look.small
	Media.Text(button.Count, "labelSmall", "OUTLINE", scaled)
	button.Count:SetAlpha(T.Settings.Get("bars.counts") and 1 or 0)
	-- A large button has room for it inside its ring, on a small one it stands as low as it can.
	local x, y = dp(small and 2 or 4), small and 0 or dp(2)
	if round then
		-- The rim falls back by 0.146 of the size at 45 degrees. Below the digits their box is empty, so
		-- it needs less from below. Both judged by the pictures.
		x, y = small and dp(2) or floor(across * 0.13), small and -dp(1) or floor(across * 0.04)
	end
	button.Count:ClearAllPoints()
	button.Count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -x / scaled, y / scaled)

	Media.Text(look.name, "labelSmall", "OUTLINE")
	look.name:SetPoint("BOTTOM", button, "BOTTOM", 0, dp(3))
	look.room = round and floor(across * NAME) or across - 2 * dp(3)

	look.disc = T.dpEven(small and SMALL_SIGN or SIGN)
	if look.sign then
		placeDisc(look, look.sign, 1, look.disc)
	end
	local far = T.dpEven(small and SMALL_MARK or across < dp(CLOSE) and SMALL_SIGN or SIGN)
	placeDisc(look, look.far, -1, far)
	mark(look.far.words, "icon", "do_not_disturb_on", far, 1)
	-- In the same place: a button for markers has no range.
	if look.clears then
		placeDisc(look, look.clears, -1, far)
		mark(look.clears.words, "icon", "close", far - dp(2), 1)
	end
	look.signed = nil
end

-- The cooldown number. It gets smaller and moves up a little when a sign or a name leaves it less room.
local function number(look)
	local button, scaled, small = look.button, look.scaled, look.small
	local named = look.name:IsShown()
	local close = look.across < dp(CLOSE) and (named or look.sign ~= nil and button.ButtonIcon:IsShown())
	local tight = close and small and (named or look.counted)
	if look.numbered == look.across and look.close == close and look.named == named and look.tight == tight then
		return
	end
	look.numbered, look.close, look.named, look.tight = look.across, close, named, tight
	local text = button.cooldown:GetCountdownFontString()
	if tight then
		Media.Font(text, Media.Medium, dp(TIGHT) / scaled, "OUTLINE")
	else
		Media.Text(text, (small or close) and "labelSmall" or "titleSmall", "OUTLINE", scaled)
	end
	-- On a small button it also makes room for the number of items below it, or without one for the sign above.
	local up = small and 2 or 0
	if tight or named or close and not small then
		up = 1
	elseif close then
		up = -2
	end
	text:ClearAllPoints()
	text:SetPoint("CENTER", button.cooldown, "CENTER", 0, dp(up) / scaled)
end

-- A name only shows when all of it fits and no number stands there: the first letters alone say nothing.
local function showName(look)
	local name, count = look.name, look.button.Count:GetText()
	local counted = T.Settings.Get("bars.counts") and (issecretvalue(count) or (count or "") ~= "")
	look.counted = counted
	name:SetText(look.button.Name:GetText() or "")
	name:SetShown(look.active and not counted and T.Settings.Get("bars.names") and name:GetStringWidth() <= look.room or false)
end

-- All that can change while the button keeps its size.
local function label(look)
	sign(look)
	showName(look)
	number(look)
	rings(look)
end

-- Ring, fonts and places for the width the button has now. active: whether its cluster is the one
-- the triggers have chosen, nil for no change.
function Pad.Fit(button, active)
	local look = looks[button]
	if not look then
		return
	end
	if active ~= nil then
		look.active = active
	end
	measure(look)
	dress(look)
	if look.written ~= look.across then
		look.written = look.across
		write(look)
	end
	label(look)
end

-- After the game has put its own pictures back, after a cast, or when another controller was connected.
-- It leaves the texts alone. Call Fit when the button has grown or shrunk, its macro has changed, a number
-- of items appears or goes, its cluster was chosen or left, or the game shows or hides its sign.
function Pad.Refresh(button)
	local look = looks[button]
	if look and not look.written then
		-- Nothing has a size yet.
		Pad.Fit(button)
	elseif look then
		measure(look)
		dress(look)
		sign(look)
		rings(look)
	end
end

-- After the game has checked the button or taken that back.
function Pad.Check(button)
	local look = looks[button]
	if look then
		rings(look)
	end
end

-- After another size of the screen or of the interface, and after a changed option.
local function refit(look)
	look.written, look.drawn, look.signed, look.numbered = nil, nil, nil, nil
	Pad.Fit(look.button)
end

-- All signs at once, also in a fight: the rest of a changed option waits for its end, and a button that grows
-- asks for the option before that.
T.Listen("SettingChanged", function(key)
	if key == "pad.colors" then
		for _, look in pairs(looks) do
			color(look)
		end
	end
end)

-- state: "range", "mana", "unusable", or nil for an action that can be used. Out of range also gets a
-- mark, because red and grey look alike to some players.
function Pad.Tint(button, state)
	local tint = Bars.Options.colors[state or 0]
	if tint then
		button.icon:SetVertexColor(tint[1], tint[2], tint[3])
	else
		button.icon:SetVertexColor(1, 1, 1)
	end
	if looks[button] then
		looks[button].far:SetShown(state == "range")
	end
end

-- The glow of a spell that the game highlights in a fight.
function Pad.Glow(button, on)
	local look = looks[button]
	if look then
		Bars.Light(look.glow, on)
	end
end

function Pad.Look(button)
	return looks[button]
end

-- shape: "round", or nil for the rounded square. index: 1 to 4 for left, top, right, bottom, nil
-- for a button without a sign. Once for each button, out of combat.
function Pad.Dress(button, shape, index)
	if looks[button] then
		return
	end
	local level = button:GetFrameLevel()
	local look = { button = button, shape = shape, index = index, active = false }

	for _, key in ipairs(ONCE) do
		if button[key] then
			button[key]:SetTexture(nil)
		end
	end
	hideBackdrop(button)
	unmask(button)

	-- Ground and glyph lie one level below the button, so any picture of the game covers them.
	local under = CreateFrame("Frame", nil, button)
	under:SetAllPoints(button)
	under:SetFrameLevel(max(0, level - 1))
	look.ground = Bars.Tile(under, shape, "nightRaised", INSET)
	look.glyph = Pad.Words(under, "onNightVariant")
	look.glyph:SetPoint("CENTER")

	look.mask = Bars.Picture(button, shape, INSET)
	-- The buttons of the spell wheels have neither this picture nor the dot below (FlyoutRadial.xml:4).
	if look.mask and button.SpecialActionIcon then
		button.SpecialActionIcon:AddMaskTexture(look.mask)
	end
	-- The game draws the flash of its interact button half as large again.
	button.Flash:SetScale(1)
	for _, key in ipairs(COOLDOWNS) do
		button[key]:ClearAllPoints()
		button[key]:SetAllPoints(button.icon)
	end
	-- The files for rounded squares draw 3 as 2 pixels, those for circles come close to what is asked.
	look.glowing = shape == "round" and RING or GLOW
	button:GetCheckedTexture():SetDrawLayer("OVERLAY")
	look.ring = button:GetCheckedTexture()
	-- New and highlighted both mark a spell to look for: one that was just learned, and one picked in the
	-- spellbook.
	Theme.Bind(button.NewActionTexture, paintGlow)
	Theme.Bind(button.SpellHighlightTexture, paintGlow)
	if button.AutoCastOverlay then
		Theme.Bind(button.AutoCastOverlay.Corners, paintPet)
		Theme.Bind(button.AutoCastOverlay.Shine, paintPet)
	end
	look.taken = {
		{ texture = look.ring, width = RING, role = "pictureRing" },
		{ texture = button.NewActionTexture, width = RING, role = "pictureGlow" },
		{ texture = button.SpellHighlightTexture, width = look.glowing, role = "pictureGlow" },
	}

	button.Count:SetTextColor(1, 1, 1)
	button.Name:SetAlpha(0)
	-- A dot that turns red out of range. We have a tint and a mark for that.
	if button.RangeIndicator then
		button.RangeIndicator:SetAlpha(0)
	end

	-- Above the cooldown, whose shade would darken a part of the lines.
	local over = layer(button, button, level + 1)
	look.edge = painted(over:CreateTexture(nil, "BORDER"), "scrim", EDGE_ALPHA)
	-- Grey, because blue is the ring of an action in use. The dark lines inside let both show on a bright icon.
	look.lead = painted(over:CreateTexture(nil, "BORDER", nil, 1), "onNightVariant")
	look.leadLine = painted(over:CreateTexture(nil, "BORDER"), "scrim", EDGE_ALPHA)
	look.ringLine = painted(over:CreateTexture(nil, "BORDER"), "scrim", EDGE_ALPHA)
	look.name = over:CreateFontString(nil, "OVERLAY")
	look.name:SetTextColor(1, 1, 1)
	look.name:SetWordWrap(false)
	look.glow = newGlow(look, level + 2)
	look.aim = newAim(look, level + 3)
	look.sign = button.ButtonIcon and newSign(look, level + 4)
	look.far = newDisc(button, level + 4, "nightDanger")
	look.far:Hide()
	looks[button] = look
	HUD.Bind(look, refit)
end

-- After the game has shown or hidden its picture on a fixed button.
function Pad.Sign(button)
	local look = looks[button]
	if look then
		sign(look)
	end
end

-- The sign on a button whose next press takes a marker away. Returns it hidden.
function Pad.AddClears(button)
	local look = looks[button]
	look.clears = newDisc(button, look.far:GetFrameLevel(), "onNight")
	look.clears:Hide()
	refit(look)
	return look.clears
end

-- ---------------------------------------------------------------------------
-- On the game's buttons
-- ---------------------------------------------------------------------------

-- cluster -> { active, highlight, signs, passed }: what was true when its buttons were labeled last, and
-- whether the game is past the question in ShowHighlight.
local clusters = {}
-- The functions of the game that carry a hook of ours and that the game may change.
local checked = setmetatable({}, { __mode = "k" })
-- Whether our own castbar shows the casts of the player.
local casting = false

-- The game's glow around a highlighted spell (ActionButtonSpellAlertTemplate).
local ALERT = { "ProcStartFlipbook", "ProcLoopFlipbook", "ProcAltGlow" }

-- What lies behind a whole cluster: when it is chosen, and behind the stances. Both are only set in XML.
local BACKS = { "BackgroundFocus", "BackgroundWatermark" }

-- Calls fn(button, shape, index, cluster) for the eight buttons of every cluster. The first four are those
-- of the d-pad. unit: the page unit they belong to, nil for the one on the main bar.
function Pad.Each(fn, unit)
	for _, cluster in pairs((unit or GamepadMainActionBarFrame.PageUnit).actionBars) do
		for i, button in ipairs(cluster.actionButtons) do
			fn(button, i > 4 and "round" or nil, (i - 1) % 4 + 1, cluster)
		end
	end
end

-- Part of every change of shape, and called alone when another controller was connected.
local function onSlotArt(button)
	button.SlotArt:SetTexture(nil)
end

-- The game gives a button its shape, then its size, and calls Expand or Collapse at the end
-- (ActionBarStyles.lua:150-154). So one hook there is enough for the art that came back with the shape.
local function onSize(button)
	Pad.Fit(button)
	if casting then
		button.InterruptDisplay.Base.Base:SetTexture(nil)
	end
end

-- A cluster that grows moves the rings after it has sized the buttons (ActionBarStyles.lua:374-378). One that
-- shrinks moves nothing of ours after them.
local function onCluster(cluster)
	for _, button in ipairs(cluster.actionButtons) do
		local look = looks[button]
		if look then
			place(look, look.ring, INSET * look.scaled + dp(EDGE), look.scaled)
		end
	end
end

-- Another place can have another scale. The stances have none at all until the player gives them one
-- (StanceBar.lua:3).
local function onPlace(cluster)
	for _, button in ipairs(cluster.actionButtons) do
		Pad.Fit(button)
	end
end

-- Whether the triggers have chosen this cluster.
function Pad.IsChosen(cluster)
	return clusters[cluster] ~= nil and clusters[cluster].active or false
end

local function choose(cluster, active)
	local state, bars = clusters[cluster], GamepadMainActionBarFrame
	local highlight, signs = bars.showHighlight, bars.showButtonIcons
	-- Every trigger tells all clusters, most of them twice.
	if state.active == active and state.highlight == highlight and state.signs == signs then
		return
	end
	state.active, state.highlight, state.signs = active, highlight, signs
	Pad.Light(cluster, active)
	for _, button in ipairs(cluster.actionButtons) do
		local look = looks[button]
		-- A button that could not be dressed keeps the game's look.
		if look then
			look.active = active
			label(look)
		end
	end
end

-- While a window has the controller, ShowHighlight ends before it shows or hides the signs. To ask
-- IsActionBarUsable again would make a function each time.
local function onSigns(cluster)
	clusters[cluster].passed = true
end

local function onChosen(cluster)
	local state = clusters[cluster]
	if state.passed then
		state.passed = false
		choose(cluster, true)
	end
end

local function onLeft(cluster)
	clusters[cluster].passed = false
	choose(cluster, false)
end

local function tint(button, look)
	Pad.Tint(button, look.outside and "range" or look.use)
end

-- The game has just colored the icon: white, blue without the mana for it, or grey
-- (ActionButton.lua:721-734).
local function onUse(button)
	local look = looks[button]
	local red, _, blue = button.icon:GetVertexColor()
	if issecretvalue(red) or issecretvalue(blue) then
		return
	end
	look.use = red < 0.9 and (blue > 0.9 and "mana" or "unusable") or nil
	tint(button, look)
end

-- The game shows a dot for an action with a range, and a red one when the target is too far away. We only
-- made it see-through.
local function onRange(button)
	local look, dot = looks[button], button.RangeIndicator
	local _, green = dot:GetVertexColor()
	look.outside = dot:IsShown() and not issecretvalue(green) and green < 0.3
	tint(button, look)
	dim(look)
end

-- No action, so nothing is too far away or too expensive.
local function clear(button)
	local look = looks[button]
	if (look.outside or look.use) and not button.icon:IsShown() then
		look.outside, look.use = false, nil
		tint(button, look)
	end
end

-- Another macro, or a number that appears or goes. The number itself is the game's.
local function onWords(button)
	local look, count, macro = looks[button], button.Count:GetText(), button.Name:GetText() or ""
	local counted = issecretvalue(count) or (count or "") ~= ""
	if look.hasCount ~= counted or look.macro ~= macro then
		look.hasCount, look.macro = counted, macro
		Pad.Fit(button)
	end
end

local function onUpdate(button)
	clear(button)
	onWords(button)
end

-- A possessed creature: one function of the game does all of it.
local function onPet(button)
	onUse(button)
	clear(button)
end

local function onAlert(_, button)
	-- The game tells this about every button, also those that are not ours.
	if not looks[button] then
		return
	end
	for i = 1, 2 do
		local parent = i == 1 and button or button.AssistedCombatRotationFrame
		local alert = parent and parent.SpellActivationAlert
		if alert then
			for _, key in ipairs(ALERT) do
				alert[key]:SetTexture(nil)
			end
		end
	end
	Pad.Glow(button, true)
end

local function onAlertEnd(_, button)
	Pad.Glow(button, false)
end

-- An opacity of ours would not last, because the game's animations write their own.
local function onCast(cast)
	cast.Fill.CastFill:SetTexture(nil)
	cast.Fill.InnerGlowTexture:SetTexture(nil)
	cast.EndBurst.GlowRing:SetTexture(nil)
end

-- The game makes the shade of the cooldown black again.
local function onCastEnd(cast)
	Pad.Refresh(cast:GetParent())
end

-- The game places the sign again with every target, from a function that nobody can hook.
local function onLoupe(texture, point)
	if point == "BOTTOMRIGHT" and not placing then
		placeLoupe(looks[texture:GetParent()])
	end
end

local function onDevice()
	Pad.Each(Pad.Refresh)
end

local function hookCasts(button)
	local cast, display, mask = button.SpellCastAnimFrame, button.InterruptDisplay, looks[button].mask
	cast:HookScript("OnHide", onCastEnd)
	if casting then
		hooksecurefunc(cast, "SetupAnimAtlases", onCast)
		onCast(cast)
		display.Highlight.HighlightTexture:SetTexture(nil)
	elseif mask then
		cast.Fill.CastFill:AddMaskTexture(mask)
		cast.Fill.InnerGlowTexture:AddMaskTexture(mask)
		cast.EndBurst.GlowRing:AddMaskTexture(mask)
		display.Base.Base:AddMaskTexture(mask)
		display.Highlight.HighlightTexture:AddMaskTexture(mask)
	end
end

-- Hooks the function a button has now, unless it carries our hook already.
local function watch(button, name, fn)
	if not checked[button[name]] then
		hooksecurefunc(button, name, fn or Pad.Check)
		checked[button[name]] = true
		return true
	end
end

-- The button for the spell of a pet gets another function for this with every pet
-- (Camelot/PetSpellFlyout.lua, Update).
function Pad.WatchUse(button)
	if watch(button, "UpdateUsable", onUse) then
		onUse(button)
	end
end

-- The button to shoot is checked through a function that the game kept before our hook, so its UpdateState
-- counts. When the player swaps d-pad and face buttons for hostile targets, the game sets these functions
-- anew on both buttons, and may put back one with our hook (HostileTargetingActionBar.lua:157-229).
local function onShootButton(cluster)
	for i = 1, 2 do
		local button = i == 1 and cluster.faceLeftButton or cluster.dpadLeftButton
		watch(button, "SetChecked")
		watch(button, "UpdateState")
		Pad.Check(button)
	end
end

-- index: nil for a button without a sign, as those of the class.
local function adopt(button, shape, index)
	Pad.Dress(button, shape, index)
	hooksecurefunc(button, "UpdateEmptySlotBackgroundTexture", onSlotArt)
	hooksecurefunc(button, "Expand", onSize)
	hooksecurefunc(button, "Collapse", onSize)
	-- Not UpdateState: after a click the game calls that past the button (ActionButton.lua:1567), and its back
	-- button is checked without it.
	watch(button, "SetChecked")
	hooksecurefunc(button, "RefreshRange", onRange)
	if button.UpdateButtonState then
		hooksecurefunc(button, "UpdateButtonState", onPet)
	else
		watch(button, "UpdateUsable", onUse)
		hooksecurefunc(button, "Update", onUpdate)
		hooksecurefunc(button, "UpdateCount", onWords)
	end
	hookCasts(button)
	onSize(button)
	onUse(button)
	onRange(button)
	onUpdate(button)
	if ActionButtonSpellAlertManager:HasAlert(button) then
		onAlert(nil, button)
	end
end
Pad.Adopt = adopt

local function takeCluster(cluster)
	clusters[cluster] = { passed = false }
	for _, key in ipairs(BACKS) do
		if cluster[key] then
			cluster[key]:SetTexture(nil)
		end
	end
	hooksecurefunc(cluster, "ExpandActionButtons", onCluster)
	hooksecurefunc(cluster, "ShowButtonIcons", onSigns)
	hooksecurefunc(cluster, "HideButtonIcons", onSigns)
	hooksecurefunc(cluster, "ShowHighlight", onChosen)
	hooksecurefunc(cluster, "HideHighlight", onLeft)
	if cluster.UpdateOverrideBarPositioning then
		hooksecurefunc(cluster, "UpdateOverrideBarPositioning", onPlace)
	end
	choose(cluster, GamepadMainActionBarFrame.PageUnit:GetActiveBar() == cluster and cluster:IsActionBarUsable() or false)
end

local function takeShoot(cluster)
	hooksecurefunc(cluster, "SetUpFaceLeft", onShootButton)
	onShootButton(cluster)
end

local function takeLoupe(cluster)
	hooksecurefunc(cluster.Right.ActionButton2.SpecialActionIcon, "SetPoint", onLoupe)
end

-- Every button and every cluster on its own: one that fails is reported and leaves the others alone.
local function takeOver()
	local try, player = T.SafeCall, HUD.Frames.player
	casting = player ~= nil and player.Castbar ~= nil
	Pad.Each(function(button, shape, index)
		try(adopt, button, shape, index)
	end)
	local clustersOfGame = GamepadMainActionBarFrame:GetActionBars()
	for _, cluster in pairs(clustersOfGame) do
		try(takeCluster, cluster)
	end
	try(takeShoot, clustersOfGame.hostileTargetingBar)
	try(takeLoupe, clustersOfGame.topBar)
	hooksecurefunc(ActionButtonSpellAlertManager, "ShowAlert", onAlert)
	hooksecurefunc(ActionButtonSpellAlertManager, "HideAlert", onAlertEnd)
	InputDeviceIconSetManager:RegisterActiveInputDeviceIconSetUpdatedCallback(onDevice, clusters)
end

HUD.Part(function()
	if not Pad.On() or not T.Settings.Get("pad.on") or not GamepadMainActionBarFrame then
		return
	end
	-- The game sets up its fixed buttons when its settings are loaded, and asked for that before us.
	EventUtil.ContinueOnVariablesLoaded(function()
		HUD.WhenSafe(takeOver)
	end)
end)
