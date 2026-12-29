--[[-----------------------------------------------------------------------------
	What stands around the controller buttons: LB and RB, the signs of the triggers, the buttons of
	the class with their signs, the display of the pages, and the box with hints.

	The game keeps showing, hiding and fading all of it. Our parts hang on its frames, so they follow
	by themselves, and the game's own pictures are see-through. As in Pad.lua nothing is written into
	its frames, and what runs with a trigger makes no table and no function.

	GP in the comments is Blizzard_GamepadActionBars.
-----------------------------------------------------------------------------]]

local _, T = ...

local Bars, Controls, HUD, Media, Pad, Shell, Theme, dp = T.Bars, T.Controls, T.HUD, T.Media, T.Pad, T.Shell, T.Theme, T.dp
local ceil, floor, huge, ipairs, issecretvalue = math.ceil, math.floor, math.huge, ipairs, issecretvalue
local max, min, next, pairs, select = math.max, math.min, next, pairs, select

-- The edge of the buttons, see Pad.lua.
local EDGE, RING, EDGE_ALPHA = 1, 2, 0.6
-- In dp. TAG: the signs of the triggers, as in the design. HINT: those in the box, as large as the signs on the
-- buttons. PAD: beside the words of a sign, Material's step of 8 less 2, because the ends are round.
local TAG, HINT, PAD = 20, 14, 6
-- Material's extra small corner, the one nearest to that of the large buttons for the d-pad, which is about 5.
local PLATE = 4
-- How far the game's plate for LB and RB lies inside its picture, in its units (measured in the game 2026-12-23).
local PLATE_X, PLATE_Y = 6, 7
-- Material's medium corner, as on all cards of ours, and the disc behind the number of the page in use.
local CARD, PAGE = 12, 24
-- The card behind the pages is at most as high as the disc with half of Material's step of 8 above and below.
local CARD_HIGH = 32
-- Between a sign and its words, and between the words and the next sign.
local GAP = 8
-- The game leaves about 4 between a button of the class and its signs, which are 24 of its units high
-- (GP/MainActionBarFrame.xml:119). In dp, and half of the 24.
local CLOSE, HALF = 4, 12
-- What the game's arrow measures across (Blizzard_ActionBar/Mainline/ActionButtonTemplate.xml:13), in its units.
local ARROW = 18

-- ---------------------------------------------------------------------------
-- New frames on those of the game
-- ---------------------------------------------------------------------------

-- With a controller the game looks for buttons again whenever a frame is made below one that had its
-- focus. During a fight it refuses that to an addon, and says so in the chat
-- (Blizzard_GamepadSmartNavigation/SmartNavigation.lua:255-265, SecureHelper.lua:26-28). It asks for the
-- restriction and not for the fight, and nothing tells that both end together.
local COMBAT = Enum.AddOnRestrictionType.Combat
local AGAIN = 0.5
local pending, counting = {}, false

function Pad.MayMake()
	return not Pad.On() or not InCombatLockdown() and not C_RestrictedActions.IsAddOnRestrictionActive(COMBAT)
end

local function catchUp()
	counting = false
	if not next(pending) then
		return
	end
	if Pad.MayMake() then
		local list = pending
		pending = {}
		for fn in pairs(list) do
			T.SafeCall(fn)
		end
	elseif InCombatLockdown() then
		HUD.WhenSafe(catchUp)
	else
		counting = true
		C_Timer.After(AGAIN, catchUp)
	end
end

-- Runs fn now, or once such a frame may be made. The same function waits only once.
function Pad.WhenMayMake(fn)
	if Pad.MayMake() then
		return fn()
	end
	pending[fn] = true
	if not counting then
		catchUp()
	end
end

-- ---------------------------------------------------------------------------
-- Loot rolls, swing timers and the like
-- ---------------------------------------------------------------------------

-- The game stands them on its small menu, also with a controller, where the menu itself is hidden. With
-- our status bar that is put away, and they would fall to the lower edge, onto the experience
-- (UIParentPanelManager.lua:807-814, Camelot/EditModeUtil.lua:26-29). With our bars Bars/Blizzard.lua
-- does this. WIDE is how wide the game makes that stack, in its units. It grows upwards, and a third of
-- the screen is kept clear for it.
local WIDE = 573
local raising
local function raise()
	local frame = BottomManagedFrameContainer
	if raising then
		return
	elseif not HUD.MayMove(frame) then
		return HUD.WhenSafe(raise)
	end
	local scale, wide, high = Bars.Scaled(frame), HUD.Root:GetSize()
	local low, half = max(Bars.Reach(), Bars.Floor()) + dp(GAP), WIDE / 2 * scale
	low = low + Pad.Rise(Pad.Areas(), wide / 2 - half, low, wide / 2 + half, low + high / 3, 0)
	raising = true
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, low / scale)
	raising = false
end

-- After experience came or went. Does nothing where the game keeps the place.
Pad.RaiseGame = T.Nothing

HUD.Part(function()
	if not Pad.On() or not (Shell.IsOn("status") or Shell.IsOn("experience")) then
		return
	end
	Pad.RaiseGame = raise
	hooksecurefunc(BottomManagedFrameContainer, "SetPoint", raise)
	for _, message in ipairs({ "SizeChanged", "HudChanged", "PlacesChanged" }) do
		T.Listen(message, raise)
	end
	Pad.OnMoved(raise)
	-- When all parts have their places.
	C_Timer.After(0, raise)
end)

-- ---------------------------------------------------------------------------
-- What is printed on the controllers
-- ---------------------------------------------------------------------------

-- Generic and Letters, Shapes, Reverse. These are the names on the controllers, the same in every language. Only
-- a pressed stick is L3 and R3 on all of them, as in the names of the game's own pictures (stick-l3, stick-r3).
local COLUMN = { Shapes = 2, Reverse = 3 }
local NAMES = {
	PADLTRIGGER = { "LT", "L2", "ZL" },
	PADRTRIGGER = { "RT", "R2", "ZR" },
	PADLSHOULDER = { "LB", "L1", "L" },
	PADRSHOULDER = { "RB", "R1", "R" },
	PADLSTICK = { "L3", "L3", "L3" },
	PADRSTICK = { "R3", "R3", "R3" },
	PADRSTICKAXIS = { "RS", "RS", "RS" },
}
-- The two sheets on the button of an Xbox controller, a touchpad, and a minus.
local BACK = { "content_copy", "toolbar", "remove" }
-- Left, top, right, bottom, as Pad.Glyph counts.
local ARROWS = { PADDLEFT = 1, PADDUP = 2, PADDRIGHT = 3, PADDDOWN = 4 }
local FACES = { PAD3 = 1, PAD4 = 2, PAD2 = 3, PAD1 = 4 }

local function read(key, set)
	local column = COLUMN[set] or 1
	if ARROWS[key] then
		return Pad.Glyph(ARROWS[key], nil, set)
	elseif FACES[key] then
		return Pad.Glyph(FACES[key], "round", set)
	elseif key == "PADBACK" then
		return "icon", BACK[column]
	end
	return "text", NAMES[key] and NAMES[key][column] or GetBindingText(key)
end

-- set: the kind of controller, nil for the one in use.
function Pad.TriggerWords(set)
	set = set or InputDeviceIconSetManager:GetActiveInputDeviceIconSet()
	return select(2, read("PADLTRIGGER", set)), select(2, read("PADRTRIGGER", set))
end

-- ---------------------------------------------------------------------------
-- Signs
-- ---------------------------------------------------------------------------

local signs = {}

-- The words of an unlit sign have the color of their letter, where the player wants that.
local function paintSign(sign)
	Controls.Paint(sign.ground, sign.role)
	Pad.Dye(sign.words, sign.lit and "night" or sign.color or "onNight")
end

local function light(sign, lit)
	if sign.lit ~= lit then
		sign.lit, sign.role = lit, lit and "nightPrimary" or "nightRaised"
		paintSign(sign)
	end
end

-- One letter or icon stands on a disc. More makes it as wide as it has to be.
local function write(sign)
	local set = InputDeviceIconSetManager:GetActiveInputDeviceIconSet()
	local kind, value = read(sign.icons[1].mappedButtonKey, set)
	if sign.icons[2] then
		value = value .. " + " .. select(2, read(sign.icons[2].mappedButtonKey, set))
	end
	local high = T.dpEven(sign.high)
	local wide = high
	if kind == "text" and #value > 1 then
		Media.Text(sign.words, "labelSmall")
		sign.words:SetWidth(0)
		sign.words:SetText(value)
		wide = max(high, ceil(sign.words:GetStringWidth()) + 2 * dp(PAD))
	else
		-- As on the buttons.
		Pad.Mark(sign.words, kind, value, high - dp(kind == "icon" and 2 or 3), 1)
	end
	sign:SetSize(wide, high)
	local lower = 0
	if sign.close then
		-- Ours is higher than the game's and would come too near to the button above it.
		lower = max(0, floor(high / 2 + dp(CLOSE) - HALF * Bars.Scaled(sign:GetParent()) + 0.5))
	end
	sign:SetPoint("CENTER", sign.at, "CENTER", 0, -lower)
	sign.value, sign.color = value, Pad.SignRole(value)
	paintSign(sign)
end

local function writeAll()
	for _, sign in ipairs(signs) do
		write(sign)
	end
end

-- Also in a fight, as in Pad.lua.
T.Listen("SettingChanged", function(key)
	if key == "pad.colors" then
		for _, sign in ipairs(signs) do
			sign.color = Pad.SignRole(sign.value)
			paintSign(sign)
		end
	end
end)

local PICTURES = { "NormalTexture", "HoverTexture", "PressedTexture", "ActiveTexture", "DisabledTexture", "LoadBar", "HoldIndicatorBG",
	"LoadBarBG", "HoldIndicator", "SpinnerTip" }

-- The game sets these pictures again for every controller, but never their opacity (InputIconTexture.lua:596-795).
-- Only the glow gets its own from an animation. Its picture comes from the XML and stays off.
function Pad.EmptyIcon(icon)
	for _, key in ipairs(PICTURES) do
		icon[key]:SetAlpha(0)
	end
	icon.LoadBarGlow:SetTexture(nil)
end

-- The ground and the edge that all signs have.
local function newGround(parent, high)
	local sign = HUD.Layer(parent)
	sign:SetFrameLevel(parent:GetFrameLevel() + 1)
	sign.high, sign.role = high, "nightRaised"
	sign.ground = Controls.Shape(sign, sign.role, high / 2)
	sign.edge = Controls.Outline(sign, "scrim", high / 2, EDGE)
	sign.edge:SetAlpha(EDGE_ALPHA)
	return sign
end

-- In place of one or two of the game's signs. parent: what the game shows and hides. at: what it stands on.
local function newSign(parent, at, high, icons)
	local sign = newGround(parent, high)
	sign.at, sign.icons, sign.lit = at, icons, false
	sign.words = Pad.Words(sign, "onNight")
	sign.words:SetPoint("CENTER")
	for _, icon in ipairs(icons) do
		Pad.EmptyIcon(icon)
	end
	signs[#signs + 1] = sign
	HUD.Bind(sign, write)
	return sign
end

-- For a frame with one sign, or with two and a plus between them.
local function signOn(frame, high)
	local first, second = frame.InputIcon1 or frame, frame.InputIcon2
	if second then
		Pad.EmptyIcon(frame.IconDivider1)
		return newSign(frame, frame.IconDivider1, high, { first, second })
	end
	return newSign(frame, first, high, { first })
end

-- For other parts: our sign in place of the game's on a frame, for LB and RB beside the names of the chat.
function Pad.SignOn(frame)
	return signOn(frame, TAG)
end

-- The arrows are as large as on the sign for scroll bars in Windows/Hints.lua, and as far from the middle.
local WAY, AWAY = 0.65, 0.17

local function fitStick(sign)
	local high = T.dpEven(sign.high)
	sign:SetSize(high, high)
	Pad.Mark(sign.up, "icon", "keyboard_arrow_up", high * WAY, 1)
	Pad.Mark(sign.down, "icon", "keyboard_arrow_down", high * WAY, 1)
	sign.up:SetPoint("CENTER", 0, floor(high * AWAY + 0.5))
	sign.down:SetPoint("CENTER", 0, -floor(high * AWAY + 0.5))
end

-- The stick that scrolls, where the game has no sign to stand on. It has no place yet. high: in dp.
function Pad.StickSign(parent, high)
	local sign = newGround(parent, high)
	sign.up, sign.down = Pad.Words(sign, "onNight"), Pad.Words(sign, "onNight")
	-- Not HUD.Bind: a chat window may open in a fight, and this frame is not protected.
	sign.fit = fitStick
	sign:fit()
	return sign
end

-- ---------------------------------------------------------------------------
-- The triggers below their clusters
-- ---------------------------------------------------------------------------

-- The game's sign -> ours.
local tags = {}
local SIDES = { left = "LeftIcon", right = "RightIcon", both = "CenteredIcons" }

-- which: "left", "right" or "both".
function Pad.Tag(which)
	return tags[GamepadMainActionBarFrame.PageUnit[SIDES[which]]]
end

-- Called when the triggers have chosen or left a cluster. The game itself only marks its sign when the
-- clusters may grow (GP/ActionBarStyles.lua:409).
function Pad.Light(cluster, active)
	local icon = cluster.modifierIcon
	-- A cluster that stood in for another one still names its sign after that got it back
	-- (GP/GamepadOverrideBarMixin.lua:110).
	if icon and tags[icon] and icon:GetParent() == cluster then
		light(tags[icon], active)
	end
end

-- A cluster that takes the place of another one gets its sign after it was chosen
-- (GP/GamepadOverrideBarMixin.lua:82-96).
local function onTag(tag)
	light(tag, Pad.IsChosen(tag:GetParent():GetParent()))
end

local function clearTexture(texture)
	texture:SetTexture(nil)
end

-- The glows of a trigger whose pictures are off. The game makes the lower one when a cluster first shrinks and the
-- upper one when it first grows, so mostly after us and also in combat (GP/ActionBarFocusFX.lua:249-319).
local dimmed = {}

-- Animations write their opacity, and the upper one gets its picture again with every controller, from a callback
-- that may run after ours.
function Pad.DimIcon(icon)
	local top, bottom = icon.animatedGlowTop, icon.animatedGlowBottom
	if top and not dimmed[top] then
		dimmed[top] = true
		clearTexture(top.GlowTopTexture)
		hooksecurefunc(top.GlowTopTexture, "SetAtlas", clearTexture)
	end
	if bottom and not dimmed[bottom] then
		dimmed[bottom] = true
		clearTexture(bottom.GlowBottomTexture)
	end
end

-- The game has set up the animations of a cluster and is about to play them (GP/ActionBar.lua:380-410).
local function onGlows(cluster)
	local tag = cluster.modifierIcon and tags[cluster.modifierIcon]
	if tag then
		for _, icon in ipairs(tag.icons) do
			Pad.DimIcon(icon)
		end
	end
end

local function takeTag(unit, key)
	local icon = unit[key]
	local tag = signOn(icon, TAG)
	tags[icon] = tag
	tag:SetScript("OnShow", onTag)
	onTag(tag)
	for _, one in ipairs(tag.icons) do
		Pad.DimIcon(one)
	end
end

-- Any cluster may get the sign of a trigger, see onTag.
local function watchGlows(cluster)
	hooksecurefunc(cluster, "SetExpandSequence", onGlows)
	hooksecurefunc(cluster, "SetCollapseSequence", onGlows)
	hooksecurefunc(cluster, "ReinitializeSequences", onGlows)
end

-- ---------------------------------------------------------------------------
-- LB and RB
-- ---------------------------------------------------------------------------

local function paintRing(texture)
	texture:SetVertexColor(Theme.Color("pictureRing"))
end

-- Both plates have the shape of a button for the d-pad. The game's has one round side, which baseline Material
-- does not know.
local function fitPlate(plate)
	local scaled = Bars.Scaled(plate:GetParent())
	local x, y = PLATE_X * scaled, PLATE_Y * scaled
	plate:ClearAllPoints()
	plate:SetPoint("TOPLEFT", plate.back, "TOPLEFT", x, -y)
	plate:SetPoint("BOTTOMRIGHT", plate.back, "BOTTOMRIGHT", -x, y)
	-- Pad.Rim counts with the unit that the ground of a button lies inside of it. This one fills its frame.
	plate.scaled, plate.size = scaled, (dp(PLATE) - scaled) / Bars.CORNER
	Pad.Rim(plate, plate.ring, dp(EDGE) - scaled, dp(RING), scaled)
end

-- The game's picture for what a button points at -> our icon and its color. Friend and foe differ in shape as
-- well, so nobody has to tell green from red. The third is shown while the other button is held
-- (GP/MainActionBarFrame.lua:638-649).
local AIMS = {
	["gamepad-targeting-friendly"] = { "location_searching", "nightGreen" },
	["gamepad-targeting-hostile"] = { "my_location", "nightRed" },
	["gamepad-targeting-shortcuts"] = { "apps", "onNight" },
}
-- The game's texture -> our glyph in its place.
local aims = {}

local function onAim(icon)
	local glyph, aim = aims[icon], AIMS[icon:GetAtlas()]
	-- One that we do not know stays the game's.
	icon:SetAlpha(aim and 0 or 1)
	glyph:SetShown(aim ~= nil)
	if aim then
		Controls.SetIcon(glyph, aim[1])
		Controls.Paint(glyph, aim[2])
	end
end

local function takeAim(plate, icon)
	local glyph = Controls.Glyph(plate, "my_location", 24, "onNight")
	glyph:SetPoint("CENTER")
	aims[icon] = glyph
	hooksecurefunc(icon, "SetAtlas", onAim)
	onAim(icon)
end

-- The ring lies in the picture that the game shows while the button is held, so it needs no hook
-- (GP/MainActionBarFrame.lua:631).
local function takeShoulder(unit, side)
	local back = unit[side .. "ShoulderBackground"]
	-- Its size may hang on its picture, so that stays.
	back:SetAlpha(0)
	local plate = HUD.Layer(unit)
	-- Below what the game draws on the frame itself.
	plate:SetFrameLevel(max(0, unit:GetFrameLevel() - 1))
	-- The ring goes around the plate, not around the game's larger picture.
	plate.back, plate.button, plate.ring = back, plate, unit[side .. "ShoulderHighlight"]
	-- The darkest ground, or a red sign would not stand out from it.
	plate.ground = Controls.Shape(plate, "night", PLATE)
	plate.edge = Controls.Outline(plate, "scrim", PLATE, EDGE)
	plate.edge:SetAlpha(EDGE_ALPHA)
	Theme.Bind(plate.ring, paintRing)
	HUD.Bind(plate, fitPlate)
	if unit[side .. "ShoulderIcon"] then
		takeAim(plate, unit[side .. "ShoulderIcon"])
	end
	return plate
end

-- ---------------------------------------------------------------------------
-- The pages
-- ---------------------------------------------------------------------------

-- The game's slot -> ours.
local pages = {}
-- GP/PageUnit.lua:16
local ACTIVE, DISABLED = 1, 3
local SLOT = { "NormalTexture", "SelectedTexture", "DisabledTexture", "Background", "ActiveHighlight" }

local function onPages()
	for slot, page in pairs(pages) do
		local state = slot.currentState
		page.ground:SetShown(state == ACTIVE)
		Controls.Paint(page.words, state == ACTIVE and "night" or "onNight", state == DISABLED and Controls.DisabledContent or 1)
		if slot.text then
			-- The game writes a color with an opacity.
			slot.text:SetAlpha(0)
		end
	end
end

-- The slots follow the scale of the interface and our size does not, so a disc is never larger than its slot.
local function fitPage(page)
	local size = min(T.dpEven(PAGE), 2 * floor(PAGE * Bars.Scaled(page:GetParent()) / 2 + 0.5))
	page:SetSize(size, size)
end

-- As wide as the game's frame, which grows with the pages, but not as high: it came near to the buttons above.
local function fitPages(card)
	local tracker = card:GetParent()
	card:SetHeight(min(tracker:GetHeight() * Bars.Scaled(tracker), T.dpEven(CARD_HIGH)))
end

local function takePages(unit)
	local tracker = unit.PageTracker
	local card = HUD.Layer(tracker)
	card:SetPoint("LEFT")
	card:SetPoint("RIGHT")
	card:SetFrameLevel(tracker:GetFrameLevel())
	HUD.Backdrop(card, CARD, 2, "night")
	HUD.Bind(card, fitPages)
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
		pages[slot] = page
	end
	hooksecurefunc(unit, "RefreshPageTracker", onPages)
	onPages()
	return card
end

-- ---------------------------------------------------------------------------
-- The buttons of the class
-- ---------------------------------------------------------------------------

-- The game's button -> our sign below it.
local prompts = {}

local function paintArrow(arrow)
	arrow:SetVertexColor(Theme.Color("nightYellow"))
end

-- The game gives the arrow another picture when a button is pressed (Blizzard_Flyout/Flyout.lua:183). In case new
-- corners take the turn away, it is set again, as in GP/ActionBarButton.lua:778.
-- The buttons for a possessed creature have no turn (GP/ActionBarButton.lua:1053, 1156).
local function onArrow(arrow)
	local button = arrow:GetParent()
	arrow:SetTexCoord(0, 1, 0, 1)
	arrow:SetRotation(-(button.flyoutArrowAngleRads or 0))
	Media.Arrow(arrow, ARROW * Bars.Scaled(button))
	paintArrow(arrow)
end

function Pad.TakeArrow(button)
	local arrow = button.Arrow
	hooksecurefunc(arrow, "SetAtlas", onArrow)
	onArrow(arrow)
	Theme.Bind(arrow, paintArrow)
end

-- Only runs when both of its keys are pressed and when one is let go (GP/ClassActionFlyout.lua). Its OnUpdate
-- runs in every frame and is left alone.
local function onPress(button, pressed)
	light(prompts[button], pressed or false)
end

local function takeClass(unit, side)
	local button = unit[side .. "ClassAction"]
	Pad.Adopt(button, "round")
	hooksecurefunc(button, "Update", Pad.WatchUse)
	Pad.TakeArrow(button)
	local sign = signOn(unit[side .. "InputPrompt"], TAG)
	sign.close = true
	write(sign)
	prompts[button] = sign
	hooksecurefunc(button, "ApplyPressedStyle", onPress)
end

-- ---------------------------------------------------------------------------
-- Marks on the buttons of the clusters
-- ---------------------------------------------------------------------------

-- Whether a cluster has buttons for markers.
local TARGETS = { friendlyTargetingBar = true, hostileTargetingBar = true, shortcutsBar = false }
local MARK = "gamepad-actionbar-circleslot-permabound"

-- The game's mark -> our sign with a cross.
local clears = {}

-- Whether it shows hangs on the marker of the target, which the game may hide from addons.
local function onClears(mark, shown)
	local sign = clears[mark]
	if issecretvalue(shown) then
		sign:Show()
		sign:SetAlphaFromBoolean(shown, 1, 0)
	else
		sign:SetAlpha(1)
		sign:SetShown(shown)
	end
end

local function onNoClears(mark)
	clears[mark]:Hide()
end

-- The game shows this mark with SetShown. Show it only calls for a frame over a portrait, which it draws with
-- the same picture and which has no sign of ours (GP/TargetActionBars/Shared.lua:67).
local function takeMark(button, mark)
	clears[mark] = Pad.AddClears(button)
	hooksecurefunc(mark, "SetShown", onClears)
	hooksecurefunc(mark, "Hide", onNoClears)
	if mark:GetAtlas() == MARK then
		onClears(mark, mark:IsShown())
	end
	mark:SetAlpha(0)
end

local function onPicture(texture)
	Pad.Sign(texture:GetParent())
end

local function takeTarget(cluster, marked)
	for i, button in ipairs(cluster.actionButtons) do
		-- One that could not be dressed keeps the game's look, and the error was reported.
		if Pad.Look(button) then
			button.IconOverlay:SetAlpha(0)
			-- Portraits of pet, focus and party and the weapon to shoot come and go, each from a function of
			-- its own. Without them our sign shows.
			local special = button.SpecialActionIcon
			hooksecurefunc(special, "Show", onPicture)
			hooksecurefunc(special, "Hide", onPicture)
			hooksecurefunc(special, "SetShown", onPicture)
			onPicture(special)
			-- Markers are on the upper button, on the right or, when the player has swapped the sides, on the left.
			if marked and (i - 1) % 4 == 1 then
				takeMark(button, button.IconOverlay)
			end
		end
	end
end

-- The mark on the button to inspect has no name (GP/MainActionBarFrame.lua:579).
local function takeInspect(clusters)
	local inspect = clusters.topBar.Right.ActionButton2
	if not Pad.Look(inspect) then
		return
	end
	for _, region in ipairs({ inspect:GetRegions() }) do
		if region:IsObjectType("Texture") and region ~= inspect.PermaboundOverlay and region:GetAtlas() == MARK then
			takeMark(inspect, region)
		end
	end
end

-- The frame of the action that picks the next spell. It is only made when it is first needed, and its icon is
-- that of the spell, so nothing of ours takes its place.
local function onHelper(_, button)
	local helper = button.AssistedCombatRotationFrame
	if helper and Pad.Look(button) then
		clearTexture(helper.InactiveTexture)
		clearTexture(helper.ActiveFrame.Border)
		clearTexture(helper.ActiveFrame.Glow)
	end
end

local function findHelper(button)
	onHelper(nil, button)
end

-- ---------------------------------------------------------------------------
-- The box with hints
-- ---------------------------------------------------------------------------

local function paintHint(text)
	text:SetTextColor(Theme.Color("onNight"))
end

-- The game's hint -> our sign, and our cards behind the groups.
local hints, cards = {}, {}

-- The game's gap between the parts of a hint (InputPrompts.xml:107-128), and the middle of a sign that stands alone,
-- 18 wide (GamepadPersistentInputLegend.lua:5). In its units.
local BESIDE, MIDDLE = 4, 9

-- Dims the words more than the game does, which takes half (InputPrompts.lua:158-193).
local function onDisabled(entry)
	entry.ControlDescText:SetAlpha(Controls.DisabledContent)
	hints[entry].words:SetAlpha(Controls.DisabledContent)
end

local function onEnabled(entry)
	hints[entry].words:SetAlpha(1)
end

-- Set further down.
local fitGroup

-- The player can swap keys, and then a hint gets another one. A wider sign needs more room.
local ofIcon = {}
local function onKey(icon)
	local sign = ofIcon[icon]
	local before = sign:GetWidth()
	write(sign)
	if sign:GetWidth() ~= before then
		fitGroup(sign.card)
	end
end

-- One line, and dots where it is longer than its room. A short text has no width of its own, because the
-- picture of a marker hangs on its end.
local function fitWords(entry)
	local text, room = entry.ControlDescText.FontString, hints[entry].room
	text:SetWidth(0)
	if room and text:GetStringWidth() > room then
		text:SetWidth(room)
	end
end

-- columns: the offset of a column in the box -> its table.
local function takeHint(entry, card, columns)
	local sign = signOn(entry, HINT)
	hints[entry], sign.card = sign, card
	for _, icon in ipairs(sign.icons) do
		ofIcon[icon] = sign
		hooksecurefunc(icon, "SetInputKey", onKey)
	end
	-- From the left end of the hint to the middle of its sign, and from there to where the game begins the words.
	local wide = entry.InputIcon1:GetWidth()
	sign.middle, sign.reach = wide / 2, wide / 2 + BESIDE
	if sign.icons[2] then
		local half = entry.IconDivider1:GetWidth() / 2
		sign.middle, sign.reach = wide + BESIDE + half, half + BESIDE + sign.icons[2]:GetWidth() + BESIDE
	end
	local x = select(4, entry:GetPoint(1))
	columns[x] = columns[x] or { x = x }
	sign.column = columns[x]
	hooksecurefunc(entry, "EnablePrompt", onEnabled)
	hooksecurefunc(entry, "DisablePrompt", onDisabled)
	if entry.ControlDescText:GetAlpha() < 1 then
		onDisabled(entry)
	end
	local text = entry.ControlDescText.FontString
	-- Ours lies on a plain ground.
	text:SetShadowOffset(0, 0)
	text:SetWordWrap(false)
	Theme.Bind(text, paintHint)
	-- The hint for markers changes its words with the target.
	hooksecurefunc(entry, "SetPromptText", fitWords)
end

-- Fonts, and room for the signs: ours are wider than the game's. The words of a column begin at one line.
function fitGroup(card)
	local list, back, scaled = card.list, card.back, Bars.Scaled(card:GetParent())
	for _, column in pairs(card.columns) do
		column.widest, column.left = 0, huge
	end
	for i = 2, #list do
		local sign = hints[list[i]]
		if sign then
			local column, wide = sign.column, sign:GetWidth()
			column.left = min(column.left, sign.middle - wide / 2 / scaled)
			if not sign.icons[2] then
				column.widest = max(column.widest, wide)
			end
		end
	end
	for i = 2, #list do
		local entry = list[i]
		local sign, text = hints[entry], entry.ControlDescText.FontString
		-- One that could not be dressed keeps the game's look, and the error was reported.
		if sign then
			local column, marker = sign.column, entry.MarkerDisplayTexture
			local half = (sign.icons[2] and sign:GetWidth() or column.widest) / 2
			local from = max(0, (half + dp(GAP)) / scaled - sign.reach)
			Media.Text(text, card.header and i == 2 and "titleSmall" or "bodySmall", nil, scaled)
			text:ClearAllPoints()
			text:SetPoint("LEFT", entry.ControlDescText, "LEFT", from, 0)
			local finish = back:GetWidth() - dp(CARD) / scaled
			if column.next then
				finish = column.next.x + column.next.left - dp(GAP) / scaled
			end
			sign.room = finish - column.x - sign.middle - sign.reach - from
			if marker then
				marker:ClearAllPoints()
				marker:SetPoint("LEFT", text, "RIGHT", dp(GAP) / scaled, 0)
				sign.room = sign.room - dp(GAP) / scaled - marker:GetWidth()
			end
			fitWords(entry)
		end
	end
	if card.line then
		-- From the left end of the widest sign below it, and as far from the other side. Both ends hang on the
		-- same edge, or they would give it a height.
		local first, trim = card.first, back.HeaderTrim
		local _, _, _, _, y = trim:GetPoint(1)
		local x = floor((first.x + MIDDLE) * scaled - first.widest / 2 + 0.5)
		local down = floor((y - trim:GetHeight() / 2) * scaled + 0.5)
		card.line:SetHeight(dp(1))
		card.line:ClearAllPoints()
		card.line:SetPoint("TOPLEFT", card, "TOPLEFT", x, down)
		card.line:SetPoint("TOPRIGHT", card, "TOPRIGHT", -x, down)
	end
end

-- The first in the list of a group is its background, the second its heading, if it has one.
local function takeGroup(list)
	local back = list[1]
	HUD.Strip(back.Background)
	local card = HUD.Layer(back)
	card:SetAllPoints(back)
	card.back, card.list, card.header, card.columns = back, list, back.HeaderTrim:IsShown(), {}
	HUD.Backdrop(card, CARD, 2, "night")
	back.HeaderTrim:SetAlpha(0)
	for i = 2, #list do
		T.SafeCall(takeHint, list[i], card, card.columns)
	end
	for _, column in pairs(card.columns) do
		for _, other in pairs(card.columns) do
			if other.x > column.x and (not column.next or other.x < column.next.x) then
				column.next = other
			end
		end
		if not card.first or column.x < card.first.x then
			card.first = column
		end
	end
	if card.header and card.first then
		card.line = Controls.Line(card, "nightLine")
	end
	cards[#cards + 1] = card
	HUD.Bind(card, fitGroup)
end

-- How wide the widest group of the box is, in the game's units.
local wide = 0

-- What it keeps from the edges, in the game's units: with our status bar the same as the map on the other
-- side, else what the game gives it (GamepadPersistentInputLegend.xml).
local THEIRS = 5
local function edge()
	return Shell.Top() > 0 and dp(Shell.MARGIN) / Bars.Scaled(GamepadPersistentInputLegend) or THEIRS
end

-- How far from the left edge the box with hints reaches, in the game's units. 0 without one.
function Pad.HintsReach()
	local box, reach = GamepadPersistentInputLegend, 0
	if Pad.On() and box and box.groups then
		for _, list in pairs(box.groups) do
			reach = max(reach, edge() + list[1]:GetWidth())
		end
	end
	return reach
end

-- Below our status bar, and below the map where that reaches as far. Not in combat.
local function placeBox()
	local box = GamepadPersistentInputLegend
	local scaled = Bars.Scaled(box)
	local across, down = Shell.MapReach()
	local under = Shell.Top()
	local away = edge()
	if across > 0 and (away + wide) * scaled > HUD.Root:GetWidth() - across then
		under = max(under, down)
	end
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", UIParent, "TOPLEFT", away, -away - under / scaled)
end

local function place()
	HUD.WhenSafe(placeBox)
end

local function takeBox()
	for _, list in pairs(GamepadPersistentInputLegend.groups) do
		wide = max(wide, list[1]:GetWidth())
	end
	placeBox()
	for _, message in ipairs({ "SizeChanged", "HudChanged", "PlacesChanged" }) do
		T.Listen(message, place)
	end
end

-- ---------------------------------------------------------------------------

local function onDevice()
	writeAll()
	for _, card in ipairs(cards) do
		fitGroup(card)
	end
	for button in pairs(prompts) do
		Pad.Refresh(button)
	end
end

-- Every part on its own: one that fails is reported and leaves the others alone.
local function takeOver()
	local try = T.SafeCall
	local bars = GamepadMainActionBarFrame
	local unit, clusters, box = bars.PageUnit, bars:GetActionBars(), GamepadPersistentInputLegend
	for _, key in pairs(SIDES) do
		try(takeTag, unit, key)
	end
	for _, cluster in pairs(clusters) do
		try(watchGlows, cluster)
	end
	try(takeShoulder, unit, "Left")
	try(takeShoulder, unit, "Right")
	try(takePages, unit)
	for called, marked in pairs(TARGETS) do
		try(takeTarget, clusters[called], marked)
	end
	try(takeInspect, clusters)
	Pad.Each(function(button)
		try(Pad.TakeArrow, button)
		try(findHelper, button)
	end)
	EventRegistry:RegisterCallback("ActionButton.OnAssistedCombatRotationFrameChanged", onHelper, tags)
	if box and box.groups then
		for _, list in pairs(box.groups) do
			try(takeGroup, list)
		end
	end
	InputDeviceIconSetManager:RegisterActiveInputDeviceIconSetUpdatedCallback(onDevice, tags)
end

local function takeClasses()
	local unit = GamepadMainActionBarFrame.PageUnit
	T.SafeCall(takeClass, unit, "Left")
	T.SafeCall(takeClass, unit, "Right")
end

-- Our status bar would lie on it, so it moves even when it keeps the game's look.
HUD.Part(function()
	local box = GamepadPersistentInputLegend
	if Pad.On() and box and box.groups and (T.Settings.Get("pad.on") or Shell.IsOn("status")) then
		EventUtil.ContinueOnVariablesLoaded(function()
			HUD.WhenSafe(takeBox)
		end)
	end
end)

HUD.Part(function()
	if not Pad.On() or not T.Settings.Get("pad.on") or not GamepadMainActionBarFrame then
		return
	end
	-- As in Pad.lua.
	EventUtil.ContinueOnVariablesLoaded(function()
		HUD.WhenSafe(takeOver)
		-- A frame later: at login the game gives these buttons functions that replace the ones they have
		-- (Camelot/ClassSpellFlyout.lua), and nothing says whether that comes before us.
		C_Timer.After(0, function()
			HUD.WhenSafe(takeClasses)
		end)
	end)
end)
