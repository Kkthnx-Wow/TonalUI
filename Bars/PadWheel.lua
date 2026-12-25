--[[-----------------------------------------------------------------------------
	The wheels of the controller and the screen for assigning spells: the wheel of spells, the two
	of a pet, the menu wheel, and the second set of buttons on which the player puts actions.

	The game opens them, chooses in them and closes them. The wheels of spells are protected and open
	in combat, and some of their buttons are first made there. So what runs in a hook only changes
	pictures, texts and frames of ours, and a new button waits for the end of combat. As in Pad.lua
	nothing is written into the game's frames, and nothing here runs in every frame.

	GP in the comments is Blizzard_GamepadActionBars, GR is Blizzard_Gamepad/UI/Radials/GamepadRadial.
-----------------------------------------------------------------------------]]

local _, T = ...

local Bars, Controls, HUD, Media, Pad, Theme, dp = T.Bars, T.Controls, T.HUD, T.Media, T.Pad, T.Theme, T.dp
local ceil, cos, floor, ipairs, issecretvalue, max, min, pairs, sin = math.ceil, math.cos, math.floor, ipairs, issecretvalue, math.max, math.min, pairs, math.sin

-- As on the buttons, see Pad.lua: how far a picture lies inside its button in the button's units, and in dp the
-- dark edge, the ring and its thinner form on the squares.
local INSET, EDGE, RING, SQUARE_GLOW = 1, 1, 2, 3
local EDGE_ALPHA = 0.6
-- In dp, as in PadParts.lua: the signs of the keys and the room beside their words, cards, the disc of a page.
local TAG, PAD, CARD, PAGE = 20, 6, 12, 24
-- The lock on a fixed action, in dp: the disc and the icon on it, and both on a small button.
local LOCK, LOCK_ICON, SMALL_LOCK, SMALL_LOCK_ICON = 20, 16, 16, 13
-- The sign of the whole d-pad and its icon, which reaches into all four directions of its box.
local PAD_SIGN, PAD_ICON = 24, 18

-- frame of the game -> what we made for it.
local parts = {}

function Pad.Parts(frame)
	return parts[frame]
end

local function partsOf(frame)
	local part = parts[frame]
	if not part then
		part = {}
		parts[frame] = part
	end
	return part
end

-- ---------------------------------------------------------------------------
-- Discs and signs
-- ---------------------------------------------------------------------------

local function fitDisc(disc)
	disc:SetSize(disc.units, disc.units)
	Media.Disc(disc, disc.units * Bars.Scaled(disc:GetParent()))
end

-- units: how wide it is, in the units of the frame.
local function newDisc(frame, role, units, layer)
	local disc = Controls.Circle(frame, role, layer)
	disc.units = units
	HUD.Bind(disc, fitDisc)
	return disc
end

-- The dark ground of a wheel, one level below it.
local function newGround(wheel, around, units)
	local ground = CreateFrame("Frame", nil, wheel)
	ground:SetFrameLevel(max(0, wheel:GetFrameLevel() - 1))
	ground:SetSize(units, units)
	ground:SetPoint("CENTER", around, "CENTER")
	ground.disc = newDisc(ground, "night", units, "BACKGROUND")
	ground.disc:SetPoint("CENTER")
	HUD.Veil(ground.disc)
	return ground
end

-- LB and RB as they are printed on the controllers, the same in every language.
local SHOULDERS = { Shapes = { "L1", "R1" }, Reverse = { "L", "R" }, Letters = { "LB", "RB" } }

local READ = {
	left = function(set)
		return "text", (SHOULDERS[set] or SHOULDERS.Letters)[1]
	end,
	right = function(set)
		return "text", (SHOULDERS[set] or SHOULDERS.Letters)[2]
	end,
	shoulders = function(set)
		local names = SHOULDERS[set] or SHOULDERS.Letters
		return "text", names[1] .. " + " .. names[2]
	end,
	LeftIcon = function(set)
		return "text", (Pad.TriggerWords(set))
	end,
	RightIcon = function(set)
		return "text", (select(2, Pad.TriggerWords(set)))
	end,
	CenteredIcons = function(set)
		local left, right = Pad.TriggerWords(set)
		return "text", left .. " + " .. right
	end,
	dpad = function()
		return "icon", "open_with"
	end,
	back = function()
		return "icon", "arrow_back"
	end,
	forward = function()
		return "icon", "arrow_forward"
	end,
}

local signs = {}

local function light(sign, lit)
	if sign.lit ~= lit then
		sign.lit = lit
		Controls.Paint(sign.ground, lit and "nightPrimary" or "nightRaised")
		Pad.Dye(sign.words, lit and "night" or "onNight")
	end
end

local function write(sign)
	local kind, value = READ[sign.key](InputDeviceIconSetManager:GetActiveInputDeviceIconSet())
	local high = T.dpEven(sign.high)
	local wide = high
	if kind == "text" and #value > 1 then
		Media.Text(sign.words, "labelSmall")
		sign.words:SetWidth(0)
		sign.words:SetText(value)
		wide = max(high, ceil(sign.words:GetStringWidth()) + 2 * dp(PAD))
	else
		Pad.Mark(sign.words, kind, value, sign.icon and dp(sign.icon) or high - dp(kind == "icon" and 2 or 3), 1)
	end
	sign:SetSize(wide, high)
end

local function newPlate(parent, high)
	local sign = HUD.Layer(parent)
	sign:SetFrameLevel(parent:GetFrameLevel() + 1)
	sign.lit = false
	sign.ground = Controls.Shape(sign, "nightRaised", high / 2)
	sign.edge = Controls.Outline(sign, "scrim", high / 2, EDGE)
	sign.edge:SetAlpha(EDGE_ALPHA)
	sign.words = Pad.Words(sign, "onNight")
	sign.words:SetPoint("CENTER")
	return sign
end

-- key: one of READ. parent: what the game shows and hides. high, icon: in dp, if not as large as the other signs.
-- The caller gives it a place.
local function newSign(parent, key, high, icon)
	local sign = newPlate(parent, high or TAG)
	sign.key, sign.high, sign.icon = key, high or TAG, icon
	signs[#signs + 1] = sign
	HUD.Bind(sign, write)
	return sign
end

local PICTURES = { "NormalTexture", "HoverTexture", "PressedTexture", "ActiveTexture", "DisabledTexture", "LoadBar", "HoldIndicatorBG",
	"LoadBarBG", "HoldIndicator", "SpinnerTip" }

-- The game sets these pictures again for every controller, but never their opacity (InputIconTexture.lua:596-795).
-- The glow gets its own from an animation, and its picture only comes from the XML.
local function empty(icon)
	for _, key in ipairs(PICTURES) do
		icon[key]:SetAlpha(0)
	end
	icon.LoadBarGlow:SetTexture(nil)
end

-- ---------------------------------------------------------------------------
-- The wheels of spells and pets
-- ---------------------------------------------------------------------------

-- In the units of the wheel: the buttons are 32 across and stand 60 from the middle, and 8 are free around them
-- (GP/FlyoutRadial.lua:29 and .xml).
local WHEEL = 2 * (60 + 16 + 8)
-- The box of the game's arrow (GP/FlyoutRadial.xml:71). Our file has the same proportions.
local ARROW_WIDE, ARROW_HIGH = 21, 35
-- Ours stands this much nearer to the middle, in the units of the wheel. Its tip would touch the button.
local BACK = 4

-- wheel -> "round", or false for the rounded square: the shape it was opened with last.
local shapes = {}
-- Buttons first made in a fight -> the shape they shall have, as above. The game makes a new list of its buttons
-- with every opening, so those of an earlier wheel are found nowhere else.
local waiting = {}

-- The ring of a spell in use, in dp: thinner and darker than that of the chosen one, so that not only the hue
-- tells them apart.
local QUIET = 1
-- The dark line inside it, in dp: solid and wider than the others, or so thin a ring is lost on a bright icon.
local QUIET_LINE = 2

local function paintQuiet(texture)
	texture:SetVertexColor(Theme.Color("nightFaint"))
end

-- The game puts the icon back into the middle, larger than the button (GP/FlyoutRadial.lua:63-156).
local function placeIcon(button)
	local icon = button.icon
	icon:ClearAllPoints()
	icon:SetPoint("TOPLEFT", button, "TOPLEFT", INSET, -INSET)
	icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -INSET, INSET)
end

-- The pointer or the stick came or went, or the mouse button went down.
local function onState(button)
	placeIcon(button)
	parts[button].chosen:SetShown(button.isSelected or false)
end

local function fitRing(chosen)
	local look = Pad.Look(chosen.button)
	Pad.Rim(look, chosen.ring, dp(EDGE), dp(RING), 1)
	Pad.Rim(look, chosen.line, dp(EDGE) + dp(RING), dp(EDGE), 1)
	-- That of a spell in use, inside its thinner ring.
	Pad.Rim(look, look.ringLine, dp(EDGE) + dp(QUIET), dp(QUIET_LINE), 1)
end

-- The same button serves wheels of both shapes. Pad.Fit sets the files of a disc, those of a square are set here.
local function reshape(look, shape)
	look.shape = shape
	look.glowing = shape and RING or SQUARE_GLOW
	look.taken[3].width = look.glowing
	if not shape then
		look.ground:SetTexture(Media.IconShape)
		look.button.Flash:SetTexture(Media.IconShape)
		look.shade:SetTexture(Media.IconShape)
		look.wash:SetTexture(Media.IconShape)
		if look.mask then
			look.mask:SetTexture(Media.IconShape, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		end
	end
	look.drawn, look.written, look.signed, look.numbered = nil, nil, nil, nil
end

-- After the game has put its own pictures on a button. Makes nothing, so it may run in combat.
local function restore(button, shape)
	local look = Pad.Look(button)
	if look.shape ~= shape then
		reshape(look, shape)
	end
	local drawn = look.drawn
	-- Its layers for these two lie below the icon.
	button.CheckedTexture:SetDrawLayer("OVERLAY")
	button.PushedTexture:SetDrawLayer("ARTWORK")
	Pad.Fit(button)
	-- Its rings are drawn anew for another shape or size.
	if drawn ~= look.drawn then
		fitRing(parts[button].chosen)
	end
	onState(button)
end

-- Once for each button, out of combat.
local function dressButton(button, shape)
	Pad.Dress(button, shape)
	local look = Pad.Look(button)
	-- Our color is only the ring of the chosen spell. One in use, such as a stance, keeps a grey one.
	look.taken[1].role, look.taken[1].width = "nightFaint", QUIET
	look.drawn = nil
	look.ringLine:SetAlpha(1)
	Theme.Bind(button.CheckedTexture, paintQuiet)
	-- That of the attack of a pet is half see-through (GP/Camelot/PetClassFlyouts.xml).
	button.CheckedTexture:SetAlpha(1)
	button.CheckedOverlayTexture:SetAlpha(0)
	button.DisabledTexture:SetAlpha(0)

	local chosen = HUD.Layer(button)
	chosen:SetAllPoints(button)
	chosen:SetFrameLevel(button:GetFrameLevel() + 2)
	chosen.button = button
	chosen.ring = Controls.Circle(chosen, "pictureRing", "BORDER", 1)
	chosen.line = Controls.Circle(chosen, "scrim", "BORDER")
	chosen.line:SetAlpha(EDGE_ALPHA)
	parts[button] = { chosen = chosen, ring = chosen.ring }
	HUD.Bind(chosen, fitRing)

	hooksecurefunc(button, "UpdateMouseState", onState)
	hooksecurefunc(button, "SetChecked", Pad.Check)
	Pad.WatchUse(button)
	restore(button, shape)
end

-- The game makes the buttons of a wheel when it first needs them (Blizzard_ActionBar/Shared/SpellFlyout.lua:278).
-- One that fails is left to the game.
local function dressMissing()
	for button, shape in pairs(waiting) do
		waiting[button] = nil
		T.SafeCall(dressButton, button, shape or nil)
		parts[button] = parts[button] or false
	end
end

local function paintBack(back)
	local red, green, blue = Theme.Color("night")
	back:SetVertexColor(red, green, blue)
end

-- The ground is the game's own picture with our disc in it. A frame of ours has no place on a wheel: with every
-- opening, also in combat, the game goes through all its children (Blizzard_Flyout/Flyout.lua:223 and
-- Blizzard_SharedXML/LayoutFrame.lua:33).
local function onBack(wheel)
	local back = wheel.Background
	Media.Disc(back, WHEEL * Bars.Scaled(wheel))
	back:SetTexCoord(0, 1, 0, 1)
	back:SetSize(WHEEL, WHEEL)
	paintBack(back)
end

local function onLayout(wheel, from)
	local shape = from.activeButtonShape ~= "Square" and "round" or nil
	shapes[wheel] = shape or false
	onBack(wheel)
	local missing = false
	for _, button in ipairs(wheel.buttons) do
		if parts[button] then
			restore(button, shape)
		elseif parts[button] == nil then
			waiting[button] = shape or false
			missing = true
		end
	end
	if missing then
		HUD.WhenSafe(dressMissing)
	end
end

local function paintArrow(arrow)
	arrow:SetVertexColor(Theme.Color("nightYellow"))
end

-- Runs when the stick has chosen another button, after the game has placed and turned its arrow
-- (GP/FlyoutRadial.lua, UpdateSelection).
local function onArrow(frame)
	local arrow = frame.Texture
	local turn = arrow:GetRotation()
	arrow:SetPoint("CENTER", frame, "CENTER", -BACK * cos(turn), -BACK * sin(turn))
end

local function fitArrow(arrow)
	Media.Chevron(arrow, ARROW_HIGH * Bars.Scaled(arrow:GetParent()))
end

-- Our file in the game's own picture. So only the game shows, hides and turns it, and there is no second one
-- that could stay behind. The game sets its atlas once, in the XML, and never its size.
local function takeArrow(wheel)
	local frame = wheel.SelectionArrow
	local arrow = frame.Texture
	arrow:SetTexCoord(0, 1, 0, 1)
	arrow:ClearAllPoints()
	arrow:SetSize(ARROW_WIDE, ARROW_HIGH)
	arrow:SetPoint("CENTER")
	Theme.Bind(arrow, paintArrow)
	HUD.Bind(arrow, fitArrow)
	partsOf(wheel).arrow = arrow
	hooksecurefunc(frame, "Show", onArrow)
end

local function takeBack(wheel)
	local back = wheel.Background
	partsOf(wheel).ground = back
	Theme.Bind(back, paintBack)
	HUD.Veil(back)
	onBack(wheel)
	-- The game changes the atlas of the others with every opening, never their opacity.
	wheel.SelectionIndicator:SetAlpha(0)
	for _, backdrop in ipairs(wheel.SlotBackdrops) do
		backdrop:SetAlpha(0)
	end
end

-- A wheel has no parent until it first opens, and gets one after its layout. Only now it has its scale on the
-- screen (Blizzard_ActionBar/Shared/SpellFlyout.lua:383, GP/FlyoutRadial.lua:200).
local function onAttach(wheel)
	onBack(wheel)
	local arrow = partsOf(wheel).arrow
	if arrow then
		fitArrow(arrow)
	end
	for _, button in ipairs(wheel.buttons) do
		if parts[button] then
			restore(button, shapes[wheel] or nil)
		end
	end
end

local function takeButtons(wheel)
	shapes[wheel] = "round"
	hooksecurefunc(wheel, "UpdateLayout", onLayout)
	hooksecurefunc(wheel, "AttachToButton", onAttach)
	-- Those of the commands for a pet are there from the start.
	for _, button in ipairs(wheel.buttons or {}) do
		waiting[button] = "round"
	end
	dressMissing()
end

-- ---------------------------------------------------------------------------
-- The menu wheel
-- ---------------------------------------------------------------------------

-- In its units. The parts stand 150 from the middle, those in the corners 158, and 115 apart (GR.xml). So discs of
-- 104 leave a gap of 11, and the ground reaches 8 beyond the farthest.
local MENU, SEGMENT = 2 * (158 + 52 + 8), 104
-- On a disc: the icon, how high its middle stands, and the name below it, in Material's label medium or, if that is
-- too wide, label small. Inside its ring the disc is 90 wide where the first line ends and 76 for a second one. The
-- small lines end higher, where it is wider.
local ICON, ICON_UP, NAME_HIGH, NAME_TOP = 32, 13, 30, -5
local NAME_SIZE, NAME_WIDE, SECOND_WIDE = 12, 90, 76
local SMALL_NAME, SMALL_WIDE, SMALL_SECOND = 11, 94, 80
-- A point for news, on the upper right of the icon.
local POINT, POINT_X, POINT_Y = 10, 16, 27
-- In the middle: the title, Material's title medium, and the points of the pages below it.
local TITLE_WIDE, TITLE_SIZE, TITLE_UP, PAGES_UP, DOT = 150, 16, 22, -14, 8
-- The menu below: its card, the light behind an entry, high enough for two lines, and Material's title and label sizes.
local BOX_WIDE, BOX_HIGH, LIGHT_WIDE, LIGHT_HIGH, SIDE_WIDE = 220, 100, 140, 32, 100
local HEAD = 24

-- The name of the game's picture in small letters -> our icon.
local ICONS = {}
for name, icon in pairs({
	bags = "backpack",
	calendar = "assignment",
	character = "person",
	chat = "chat",
	collections = "collections_bookmark",
	communities = "shield",
	gamemenu = "menu",
	groupfinder = "groups",
	legacy = "history_edu",
	minimapsettings = "my_location",
	professions = "handyman",
	quests = "map",
	shop = "shopping_cart",
	social = "group",
	spellbook = "menu_book",
	stopwatch = "hourglass_top",
	talents = "star",
	viewbuffs = "cardiology",
}) do
	for _, state in ipairs({ "", "-down", "-disabled" }) do
		ICONS["gamepad-radial-icon-" .. name .. state] = icon
	end
end
ICONS.crosshair_pvp_128 = "swords"
ICONS.crosshair_unablepvp_128 = "swords"
-- The picture of all emotes.
local EMOTE = 3750314

local function iconOf(texture)
	local atlas = texture:GetAtlas()
	if atlas then
		return ICONS[atlas:lower()]
	end
	return texture:GetTexture() == EMOTE and "sentiment_satisfied" or nil
end

-- The game's texture -> the part of the menu it belongs to.
local segments = {}

local function paintLight(part)
	Controls.Paint(part.light.disc, part.off and "nightRaised" or "nightContainer")
end

-- The disc alone is only a little lighter than the ground, so it gets the ring of a chosen button.
local function fitLight(light)
	Bars.RoundRing(light.ring, SEGMENT, dp(RING) / Bars.Scaled(light))
end

local function newLight(segment)
	local light = CreateFrame("Frame", nil, segment)
	light:SetFrameLevel(max(0, segment:GetFrameLevel() - 1))
	light:SetSize(SEGMENT, SEGMENT)
	light:SetPoint("CENTER")
	light.disc = newDisc(light, "nightContainer", SEGMENT, "BACKGROUND")
	light.disc:SetPoint("CENTER")
	light.ring = Controls.Circle(light, "nightPrimary", "BORDER")
	light.ring:SetAllPoints(light)
	HUD.Bind(light, fitLight)
	light:Hide()
	return light
end

-- The last thing the game does when it draws a part, for the game menu once a second (GR.lua:85-108, 273-334).
local function onSegment(texture, off)
	local segment = segments[texture]
	local part, picture, label = parts[segment], segment.SegmentIcon, segment.IconLabel
	local icon = iconOf(picture)
	part.glyph:SetShown(icon ~= nil)
	if icon then
		T.Look.SetIcon(part.glyph, icon)
		picture:SetTexture(nil)
	elseif picture:GetTexture() then
		-- One we do not know, such as that of a download, stays the game's.
		picture:SetScale(1)
		picture:SetSize(ICON, ICON)
		picture:ClearAllPoints()
		picture:SetPoint("CENTER", segment, "CENTER", 0, ICON_UP)
	end
	label:ClearAllPoints()
	label:SetPoint("TOP", segment, "CENTER", 0, NAME_TOP)
	label:SetTextColor(Theme.Color("onNight"))
	off = off or false
	local alpha = off and Controls.DisabledContent or 1
	label:SetAlpha(alpha)
	part.glyph:SetAlpha(alpha)
	if part.off ~= off then
		part.off = off
		paintLight(part)
	end
end

local ruler

local function widthOf(words, size)
	Media.Font(ruler, Media.Medium, size, "")
	ruler:SetText(words)
	return ruler:GetStringWidth()
end

-- Whether a name fits in one line, or in two as the game breaks them.
local function fits(name, size, wide, second)
	local line, lines = nil, 1
	for word in name:gmatch("%S+") do
		local longer = line and line .. " " .. word or word
		if widthOf(longer, size) > wide then
			if not line or lines == 2 or widthOf(word, size) > second then
				return false
			end
			lines, longer, wide = 2, word, second
		end
		line = longer
	end
	return true
end

-- Two lines, then smaller, then cut: the game ends with dots what is wider or higher than the box. It shall not break
-- a single word, so that one gets no second line.
local function onName(label, name)
	if issecretvalue(name) then
		return
	end
	name = name or ""
	local words = name:find("%s") ~= nil
	local size, wide = NAME_SIZE, NAME_WIDE
	if not fits(name, size, wide, SECOND_WIDE) then
		size, wide = SMALL_NAME, SMALL_WIDE
		if words and not fits(name, size, wide, SMALL_SECOND) then
			wide = SMALL_SECOND
		end
	end
	Media.Font(label, Media.Medium, size, "")
	label:SetWidth(wide)
	label:SetWordWrap(words)
end

local function choose(radial, chosen)
	for i, segment in ipairs(radial.SegmentList) do
		local part = parts[segment]
		if part then
			part.light:SetShown(i == chosen)
		end
	end
end

-- Only runs for another part or page, not with every movement of the stick (GR.lua:1010-1040).
local function onBegin(radial, i)
	choose(radial, i)
end

-- Nothing is chosen any more, or the wheel has just opened.
local function onEnd(highlight)
	choose(highlight:GetParent(), nil)
end

local function onPulse(picture)
	local segment = segments[picture]
	if segment then
		parts[segment].point:Show()
	end
end

local function onPulseEnd(picture)
	local segment = segments[picture]
	if segment then
		parts[segment].point:Hide()
	end
end

local function paintDanger(texture)
	texture:SetVertexColor(Theme.Color("nightDanger"))
end

local function takeSegment(segment)
	local part = { off = false, light = newLight(segment) }
	part.glyph = T.Look.Glyph(segment, "menu", ICON, "onNight")
	part.glyph:SetPoint("CENTER", segment, "CENTER", 0, ICON_UP)
	-- For what the game shows by a pulse of its picture.
	part.point = newDisc(segment, "nightDanger", POINT, "OVERLAY")
	part.point:SetPoint("CENTER", segment, "CENTER", POINT_X, POINT_Y)
	part.point:Hide()

	-- Its own sign for news only comes from the XML and is shown and hidden.
	local news = segment.NotificationOverlay
	Media.Disc(news, POINT * Bars.Scaled(segment))
	news:ClearAllPoints()
	news:SetAllPoints(part.point)
	Theme.Bind(news, paintDanger)

	-- Hidden like the light, and as large as the names.
	ruler = ruler or part.light:CreateFontString(nil, "OVERLAY")
	local label = segment.IconLabel
	T.Look.Words(label, "onNight", true, NAME_SIZE)
	label:SetSize(NAME_WIDE, NAME_HIGH)
	label:SetJustifyH("CENTER")
	label:SetJustifyV("TOP")
	hooksecurefunc(label, "SetText", onName)
	onName(label, label:GetText())

	parts[segment] = part
	segments[segment.SegmentDisabled], segments[segment.SegmentIcon] = segment, segment
	segment.SegmentDisabled:SetAlpha(0)
	hooksecurefunc(segment.SegmentDisabled, "SetShown", onSegment)
end

local function takeMenuBack(radial)
	partsOf(radial).ground = newGround(radial, radial.Background, MENU)
	radial.Background:SetAlpha(0)
	radial.SegmentHighlight:SetAlpha(0)
	radial.PageIndicatorBackground:SetAlpha(0)
	hooksecurefunc(radial, "BeginSelection", onBegin)
	hooksecurefunc(radial.SegmentHighlight, "Hide", onEnd)
end

-- The wheel for emotes has no page (GR.lua:889).
local function onPage(radial)
	local page = radial.currentMainMenuPageIndex
	for i, dot in ipairs(parts[radial].dots) do
		dot:SetShown(page ~= nil)
		Controls.Paint(dot, i == page and "nightPrimary" or "nightFill")
	end
end

-- Title, points and keys stood above the wheel, in the open. The points hang on the middle one, and the keys on them.
local function takeTitle(radial)
	local title = radial.HeaderText
	T.Look.Words(title, "onNight", true, TITLE_SIZE)
	title:SetWidth(TITLE_WIDE)
	title:ClearAllPoints()
	title:SetPoint("CENTER", radial.Background, "CENTER", 0, TITLE_UP)
	radial.PageIndicatorCenter:ClearAllPoints()
	radial.PageIndicatorCenter:SetPoint("CENTER", radial.Background, "CENTER", 0, PAGES_UP)

	local part = partsOf(radial)
	part.dots = {}
	for i, key in ipairs({ "PageIndicatorLeft", "PageIndicatorCenter", "PageIndicatorRight" }) do
		radial[key]:SetAlpha(0)
		part.dots[i] = newDisc(radial, "nightFill", DOT, "OVERLAY")
		part.dots[i]:SetPoint("CENTER", radial[key], "CENTER")
	end
	hooksecurefunc(radial, "ActivateRadial", onPage)
	onPage(radial)
end

local function takeMenuKeys(radial)
	for key, name in pairs({ left = "PageLeftInputPrompt", right = "PageRightInputPrompt" }) do
		empty(radial[name])
		local sign = newSign(radial[name], key)
		sign:SetPoint("CENTER", radial[name], "CENTER", 0, 2)
		partsOf(radial)[key] = sign
	end
end

local function paintEntry(texture)
	texture:SetVertexColor(Theme.Color("nightContainer"))
end

-- What the d-pad does. The group finder changes it while a search runs (GR.lua:414).
local function onOptions(menu)
	local part, icon = parts[menu], menu.ContextIcon
	local ours = icon:IsShown() and iconOf(icon)
	part.icon:SetShown(ours and true or false)
	icon:SetAlpha(ours and 0 or 1)
	if ours then
		T.Look.SetIcon(part.icon, ours)
	end
end

local function takeOptions(radial)
	local menu = radial.ContextActionSelector
	local part = partsOf(menu)
	menu.RadialSelectorBackground:SetAlpha(0)
	local box = CreateFrame("Frame", nil, menu)
	box:SetSize(BOX_WIDE, BOX_HIGH)
	box:SetPoint("CENTER")
	part.card = HUD.Layer(menu)
	part.card:SetAllPoints(box)
	part.card:SetFrameLevel(menu:GetFrameLevel())
	HUD.Backdrop(part.card, CARD, 2, "night")

	for key, x in pairs({ IndicatorTop = 0, IndicatorBottom = 0, IndicatorLeft = 45, IndicatorRight = -45 }) do
		local entry = menu[key]
		T.Look.Words(entry.Label, "onNight", true, NAME_SIZE)
		Media.Round(entry.Highlight, LIGHT_HIGH / 2)
		entry.Highlight:SetTexCoord(0, 1, 0, 1)
		-- The two at the sides stand as far in as the game has them (GR.lua:511).
		T.Look.Place(entry.Highlight, x == 0 and LIGHT_WIDE or SIDE_WIDE, LIGHT_HIGH, entry, x, 0)
		Theme.Bind(entry.Highlight, paintEntry)
	end

	part.icon = T.Look.Glyph(menu, "groups", HEAD, "onNight")
	part.icon:SetPoint("LEFT", box, "LEFT", CARD, 0)
	empty(menu.InputIndicator)
	part.key = newSign(menu.InputIndicator, "dpad", PAD_SIGN, PAD_ICON)
	part.key:SetPoint("CENTER")
	hooksecurefunc(menu, "SetMenuOptions", onOptions)
	onOptions(menu)
end

-- ---------------------------------------------------------------------------
-- The screen for assigning spells
-- ---------------------------------------------------------------------------

local SIDES = { "LeftIcon", "RightIcon", "CenteredIcons" }
-- GP/PageUnit.lua:16
local ACTIVE, DISABLED = 1, 3
local SLOT = { "NormalTexture", "SelectedTexture", "DisabledTexture", "Background", "ActiveHighlight" }
-- What the game's arrow measures across (Blizzard_Flyout/Flyout.xml), in its units.
local ARROW = 18

local function wipe(texture)
	texture:SetTexture(nil)
end

-- The game shows the ring there without checking the button (GP/ActionBarStyles.lua:392). The dark line follows it.
local function onRing(button)
	local look = Pad.Look(button)
	if not look then
		return
	end
	local shown = look.ring:IsShown()
	if not issecretvalue(shown) then
		look.ringLine:SetShown(shown)
	end
end

local function placeLock(lock)
	local look = Pad.Look(lock.button)
	local size = T.dpEven(look.small and SMALL_LOCK or LOCK)
	lock:SetSize(size, size)
	Pad.Mark(lock.words, "icon", "lock", dp(look.small and SMALL_LOCK_ICON or LOCK_ICON), 1)
	-- On the rim, 45 degrees down, as the sign on the other side.
	local at = floor(min(look.size / 2 * 0.707, look.across / 2 + 2 - size / 2))
	lock:ClearAllPoints()
	lock:SetPoint("CENTER", lock.button, "CENTER", -at, -at)
end

-- The glows of the triggers come with the first movement of their cluster (GP/ActionBarFocusFX.lua:249-319).
-- Animations write their opacity, and the upper one gets its picture again with every controller.
local dimmed = {}

local function dim(icon)
	local top, bottom = icon.animatedGlowTop, icon.animatedGlowBottom
	if top and not dimmed[top] then
		dimmed[top] = true
		wipe(top.GlowTopTexture)
		hooksecurefunc(top.GlowTopTexture, "SetAtlas", wipe)
	end
	if bottom and not dimmed[bottom] then
		dimmed[bottom] = true
		wipe(bottom.GlowBottomTexture)
	end
end

local function dimTag(cluster, active)
	local frame = cluster.modifierIcon
	local part = frame and parts[frame]
	if not part then
		return
	end
	dim(frame.InputIcon1 or frame)
	if frame.InputIcon2 then
		dim(frame.InputIcon2)
	end
	light(part.key, active)
end

local function onCluster(cluster, active)
	for _, button in ipairs(cluster.actionButtons) do
		local look, part = Pad.Look(button), parts[button]
		if look then
			-- The game moves the rings after it has sized the buttons (GP/ActionBarStyles.lua:374).
			Pad.Rim(look, look.ring, dp(EDGE), dp(RING), look.scaled)
			onRing(button)
			if part then
				placeLock(part.lock)
			end
		end
	end
	dimTag(cluster, active)
end

local function onExpand(cluster)
	onCluster(cluster, true)
end

local function onCollapse(cluster)
	onCluster(cluster, false)
end

-- As on the main bar, see PadParts.lua.
local function onFlyout(arrow)
	local button = arrow:GetParent()
	arrow:SetTexCoord(0, 1, 0, 1)
	arrow:SetRotation(-(button.flyoutArrowAngleRads or 0))
	Media.Arrow(arrow, ARROW * Bars.Scaled(button))
	paintArrow(arrow)
end

local function takeSlot(button, shape, index)
	Pad.Adopt(button, shape, index)
	hooksecurefunc(button, "SetChecked", onRing)
	-- A number or a macro that comes or goes has the button drawn again, with the line of one that is not checked.
	for _, name in ipairs({ "Update", "UpdateCount" }) do
		if button[name] then
			hooksecurefunc(button, name, onRing)
		end
	end
	onRing(button)
	if button.IconOverlay then
		button.IconOverlay:SetAlpha(0)
	end
	hooksecurefunc(button.Arrow, "SetAtlas", onFlyout)
	onFlyout(button.Arrow)
	Theme.Bind(button.Arrow, paintArrow)
end

-- The game shows its mark on the four fixed actions once, when this screen loads (GP/ActionBarEditFrame.lua:537-580).
local function takeLock(button)
	local mark = button.PermaboundOverlay
	if not mark then
		return
	end
	mark:SetAlpha(0)
	if mark:IsShown() then
		local lock = newPlate(button, LOCK)
		lock:SetFrameLevel(Pad.Look(button).far:GetFrameLevel())
		lock.button = button
		parts[button] = { lock = lock }
		HUD.Bind(lock, placeLock)
	end
end

local function strip(frame)
	if frame then
		HUD.Strip(frame)
	end
end

local function takeCluster(cluster)
	hooksecurefunc(cluster, "ExpandActionButtons", onExpand)
	hooksecurefunc(cluster, "CollapseActionButtons", onCollapse)
	for _, key in ipairs({ "BackgroundFocus", "BackgroundWatermark" }) do
		if cluster[key] then
			wipe(cluster[key])
		end
	end
	-- Their pictures only come from the XML, their opacity from animations.
	strip(cluster.EditModeFocusBackground)
	strip(cluster.Left.EditModeFocusParticlesSingle)
	strip(cluster.Right.EditModeFocusParticlesSingle)
end

local function takeTrigger(unit, key)
	local frame = unit[key]
	local first, second = frame.InputIcon1 or frame, frame.InputIcon2
	local sign = newSign(frame, key)
	sign:SetPoint("CENTER", second and frame.IconDivider1 or first, "CENTER")
	parts[frame] = { key = sign }
	empty(first)
	dim(first)
	if second then
		empty(second)
		empty(frame.IconDivider1)
		dim(second)
	end
end

local function fitPage(page)
	local size = T.dpEven(PAGE)
	page:SetSize(size, size)
end

local function onPages(unit)
	for _, slot in ipairs(unit.PageTracker.slots) do
		local page, state = parts[slot], slot.currentState
		page.ground:SetShown(state == ACTIVE)
		Controls.Paint(page.words, state == ACTIVE and "night" or "onNight", state == DISABLED and Controls.DisabledContent or 1)
		if slot.text then
			-- The game writes a color with an opacity.
			slot.text:SetAlpha(0)
		end
	end
end

local function takePages(unit)
	local tracker = unit.PageTracker
	local card = HUD.Layer(tracker)
	card:SetAllPoints(tracker)
	card:SetFrameLevel(tracker:GetFrameLevel())
	HUD.Backdrop(card, CARD, 2, "night")
	for i, slot in ipairs(tracker.slots) do
		for _, key in ipairs(SLOT) do
			if slot[key] then
				slot[key]:SetAlpha(0)
			end
		end
		local page = HUD.Layer(slot)
		page:SetPoint("CENTER")
		page.ground = Controls.Shape(page, "nightPrimary", PAGE / 2)
		page.words = Controls.Label(page, "titleSmall", "onNight", slot.text and slot.text:GetText() or i)
		page.words:SetPoint("CENTER")
		page.fit = fitPage
		fitPage(page)
		parts[slot] = page
	end
	hooksecurefunc(unit, "RefreshPageTracker", onPages)
	onPages(unit)
end

-- Both keys on one sign, and the two ways of the d-pad beside it.
local function takePrompt(unit)
	local prompt = unit.PageTracker.SwitchPagePrompt
	for _, key in ipairs({ "InputIcon1", "InputIcon2", "InputIcon3", "IconDivider1", "IconDivider2" }) do
		empty(prompt[key])
	end
	local key, back, forward = newSign(prompt, "shoulders"), newSign(prompt, "back"), newSign(prompt, "forward")
	forward:SetPoint("RIGHT", prompt, "RIGHT", -dp(4), 0)
	back:SetPoint("RIGHT", forward, "LEFT", -dp(4), 0)
	key:SetPoint("RIGHT", back, "LEFT", -dp(8), 0)
	parts[prompt] = { key = key, back = back, forward = forward }
end

-- In the units of the window: where the middle of the title stands below its upper edge. The game's title has a
-- frame of its own across that edge.
local TITLE_DOWN = 28

-- Material's title large, body medium and title medium. A dialog has the largest corner.
local function takeInfo(info)
	info.Border:SetAlpha(0)
	info.HighlightFrame:SetAlpha(0)
	local box = info.TitleBox
	box.Border:SetAlpha(0)
	box.HighlightFrame:SetAlpha(0)
	box:ClearAllPoints()
	box:SetPoint("CENTER", info, "TOP", 0, -TITLE_DOWN)
	local card = T.Look.Card(info, 28)
	-- The black ground of the screen lies one level below the window.
	card:SetFrameLevel(info:GetFrameLevel())
	parts[info] = { card = card }
	T.Look.Words(box.TitleText, "onNight", false, 22)
	for _, key in ipairs({ "BindInstructionText", "PickupInstructionText" }) do
		if info[key] then
			T.Look.Words(info[key], "onNightVariant", false, 14)
		end
	end
	if info.ActionName then
		T.Look.Words(info.ActionName, "onNight", true, 16)
		T.Look.Picture(info.ActionIcon, info)
	end
end

-- ---------------------------------------------------------------------------

local function onDevice()
	for _, sign in ipairs(signs) do
		write(sign)
	end
	local edit = GamepadActionBarEditFrame
	if edit then
		Pad.Each(function(button)
			Pad.Refresh(button)
			onRing(button)
		end, edit.PageUnit)
	end
end

-- Every part on its own: one that fails is reported and leaves the others alone.
local function takeOver()
	local try = T.SafeCall
	for _, wheel in pairs({ GamepadSpellFlyout, GamepadPetActionFlyout, GamepadPetSpellFlyout }) do
		try(takeBack, wheel)
		try(takeArrow, wheel)
		try(takeButtons, wheel)
	end

	local radial = GamepadRadial
	if radial then
		for _, segment in ipairs(radial.SegmentList) do
			try(takeSegment, segment)
		end
		hooksecurefunc("UIFrameFlash", onPulse)
		hooksecurefunc("UIFrameFlashStop", onPulseEnd)
		try(takeMenuBack, radial)
		try(takeTitle, radial)
		try(takeMenuKeys, radial)
		try(takeOptions, radial)
	end

	local edit = GamepadActionBarEditFrame
	if edit then
		local unit = edit.PageUnit
		Pad.Each(function(button, shape, index)
			try(takeSlot, button, shape, index)
			try(takeLock, button)
		end, unit)
		for _, cluster in pairs(unit.actionBars) do
			try(takeCluster, cluster)
		end
		for _, key in ipairs(SIDES) do
			try(takeTrigger, unit, key)
		end
		try(takePages, unit)
		try(takePrompt, unit)
		try(takeInfo, edit.BindingInfoFrame)
		try(takeInfo, edit.EditActionBarsInfoFrame)
	end
	InputDeviceIconSetManager:RegisterActiveInputDeviceIconSetUpdatedCallback(onDevice, parts)
end

HUD.Part(function()
	if not Pad.On() or not T.Settings.Get("pad.on") or not GamepadMainActionBarFrame then
		return
	end
	-- As in Pad.lua, and after it.
	EventUtil.ContinueOnVariablesLoaded(function()
		HUD.WhenSafe(takeOver)
	end)
end)
