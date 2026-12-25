--[[-----------------------------------------------------------------------------
	The game's hints for a controller outside of the action bars: the bars below windows and the
	chat, the signs on buttons with words and beside search fields, the stick on scroll bars, and the
	button that skips a film.

	The game measures its bars by their words and makes the hints one by one, when they are first
	needed. So its frames, sizes and words stay as they are. Its pictures and letters turn see-through
	and ours lie in the same places. No frame of ours is made in a fight: what is new then keeps the
	game's look until the fight ends, and until the game lets addons make frames again (Pad.MayMake).

	GS in the comments is Blizzard_GamepadSharedUtility.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, HUD, Look, Media, Pad, Theme, dp = T.Controls, T.HUD, T.Look, T.Media, T.Pad, T.Theme, T.dp
local floor, ipairs, max, min, pairs, pcall, select = math.floor, ipairs, math.max, math.min, pairs, pcall, select
local issecretvalue = issecretvalue

local Hints = {}
T.Hints = Hints

-- Material's medium corner, as on all cards of ours, and the edge of the signs on the action bars, see Pad.lua.
local CARD, EDGE, EDGE_ALPHA = 12, 1, 0.6
-- In units of the game, because its words and places are: its sign (InputIconTexture.xml:4), ours in it, which
-- leaves some air as in PadParts.lua, the one on scroll bars, which the game draws in a box of 32, and how far its
-- slash hangs down.
local BOX, SIGN, SCROLL, DROP = 24, 20, 24, 2
-- The game leaves 3 units between its sign and the words of a button (GS/FrameReformUtility.lua:6), and a ring fills
-- the box of the sign. So one with a ring stands this much further away.
local AWAY = 2
-- The ring at rest on a filled button: 3.2:1 on it, and 3.1:1 to the ring that fills. Material has no value for
-- this, so it is calculated.
local REST = 0.55
-- The lowest bar, with one row of hints (GS/InputPrompts/InputLegendPromptGroup.lua:260-327).
local ROW = 44
-- The corners of a shadow of full size in dp, see Media.ShadowReach.
local SHADOW_ROUND = 28
-- In dp. The game's bar touches its window. Our card is this much lower at the top and the bottom.
local AIR = 4
-- Shares of the height of a sign, from the approved ones on the action bars: a letter of 11 and an icon of 12 in a
-- sign of 14, words of 11 with 6 beside them in one of 20.
local LETTER, ICON, WORDS, SIDE = 11 / 14, 12 / 14, 11 / 20, 6 / 20
-- Around the words of the button that skips a film, in units of the game.
local SKIP = 32
local SKIP_SIDE = 8

-- ---------------------------------------------------------------------------
-- What is printed on the controllers
-- ---------------------------------------------------------------------------

-- Generic and Letters, Shapes, Reverse. The keys are those of Blizzard_SharedXML/Shared/GamepadConstants.lua:7-41.
local COLUMN = { Shapes = 2, Reverse = 3 }
local STICK_VERTICAL, STICK_ACROSS = "<right-stick-vertical>", "<right-stick-horizontal>"
local NAMES = {
	PADLSHOULDER = { "LB", "L1", "L" },
	PADRSHOULDER = { "RB", "R1", "R" },
	PADLSTICK = { "L3", "L3", "L3" },
	PADRSTICK = { "R3", "R3", "R3" },
	PADLSTICKAXIS = { "LS", "LS", "LS" },
	PADRSTICKAXIS = { "RS", "RS", "RS" },
	[STICK_VERTICAL] = { "R", "R", "R" },
	[STICK_ACROSS] = { "R", "R", "R" },
}
local ICONS = {
	PADBACK = { "content_copy", "toolbar", "remove" },
	PADFORWARD = { "menu", "menu", "add" },
	CENTERBUTTON = { "home", "home", "home" },
	DIRPAD = { "open_with", "open_with", "open_with" },
}
-- Left, top, right, bottom, as Pad.Glyph counts.
local ARROWS = { PADDLEFT = 1, PADDUP = 2, PADDRIGHT = 3, PADDDOWN = 4 }
local FACES = { PAD3 = 1, PAD4 = 2, PAD2 = 3, PAD1 = 4 }
-- Two arrows, for what only goes up and down or left and right.
local UP, ACROSS = { "keyboard_arrow_up", "keyboard_arrow_down" }, { "chevron_left", "chevron_right" }
local WAYS = { DIRPADVERTICAL = UP, DIRPADHORIZONTAL = ACROSS, [STICK_VERTICAL] = UP, [STICK_ACROSS] = ACROSS }

local function read(key)
	local set = InputDeviceIconSetManager:GetActiveInputDeviceIconSet()
	local column = COLUMN[set] or 1
	if ARROWS[key] then
		return Pad.Glyph(ARROWS[key], nil, set)
	elseif FACES[key] then
		return Pad.Glyph(FACES[key], "round", set)
	elseif ICONS[key] then
		return "icon", ICONS[key][column]
	elseif key == "PADLTRIGGER" then
		return "text", (Pad.TriggerWords(set))
	elseif key == "PADRTRIGGER" then
		return "text", (select(2, Pad.TriggerWords(set)))
	end
	return "text", NAMES[key] and NAMES[key][column] or GetBindingText(key)
end

-- ---------------------------------------------------------------------------
-- Signs
-- ---------------------------------------------------------------------------

local function even(pixels)
	return 2 * floor(pixels / 2 + 0.5)
end

-- How many pixels a unit of the game's frame has. Not Bars.Scaled: a layer of ours knows a new size of the screen
-- before the HUD does, and the HUD has none before the interface was seen for the first time.
local function scaleOf(frame, layer)
	return frame:GetEffectiveScale() / layer:GetEffectiveScale()
end

-- at: the game's picture that ours takes the place of. key: nil for the scroll bar, which only has arrows.
local function newSign(frame, at, key)
	local sign = CreateFrame("Frame", nil, frame)
	sign:SetPoint("CENTER", at, "CENTER")
	sign.key, sign.ways = key, key and WAYS[key] or not key and UP or nil
	sign.ground = Controls.Shape(sign, "nightRaised", SIGN / 2)
	sign.edge = Controls.Outline(sign, "scrim", SIGN / 2, EDGE)
	sign.edge:SetAlpha(EDGE_ALPHA)
	sign.words = Pad.Words(sign, "onNight")
	if sign.ways then
		sign.first, sign.second = Pad.Words(sign, "onNight"), Pad.Words(sign, "onNight")
	end
	return sign
end

-- The arrows of the stick stand beside its letter, those alone around the middle.
local function drawWays(sign, high, letter)
	local first, second = sign.first, sign.second
	local size = high * (letter and 0.55 or 0.65)
	Pad.Mark(first, "icon", sign.ways[1], size, 1)
	Pad.Mark(second, "icon", sign.ways[2], size, 1)
	first:ClearAllPoints()
	second:ClearAllPoints()
	if sign.ways == UP then
		local x, y = letter and floor(high * 0.27 + 0.5) or 0, floor(high * 0.17 + 0.5)
		first:SetPoint("CENTER", x, y)
		second:SetPoint("CENTER", x, -y)
		return letter and -floor(high * 0.2 + 0.5) or 0
	end
	local x = floor(high * (letter and 0.4 or 0.19) + 0.5)
	first:SetPoint("CENTER", -x, 0)
	second:SetPoint("CENTER", x, 0)
	return 0
end

-- high: of the sign, box: how wide it may be at most, both in pixels. One letter or icon stands on a disc.
-- Returns the width, because the game may hide that of a sign on a tooltip.
local function drawSign(sign, high, box)
	local kind, value
	if sign.key and (not sign.ways or NAMES[sign.key]) then
		kind, value = read(sign.key)
	end
	local wide, x = high, 0
	if sign.ways then
		x = drawWays(sign, high, value)
		wide = value and box or high
	end
	if kind == "text" and (sign.ways or #value > 1) then
		Media.Font(sign.words, Media.Medium, high * (sign.ways and 0.6 or WORDS))
		sign.words:SetWidth(0)
		sign.words:SetText(value)
		if not sign.ways then
			-- A bar on a tooltip may hide its sizes.
			local length = sign.words:GetStringWidth()
			wide = issecretvalue(length) and box or min(box, max(high, even(length + 2 * SIDE * high)))
		end
	elseif value then
		Pad.Mark(sign.words, kind, value, high * (kind == "icon" and ICON or LETTER), 1)
	end
	sign.words:SetPoint("CENTER", x, 0)
	sign:SetSize(wide, high)
	-- The two set themselves again when the size of the screen changes, from a radius in dp.
	local _, factor = T.Size.Screen()
	sign.ground.radius, sign.edge.radius = high / 2 / factor, high / 2 / factor
	Media.Round(sign.ground, high / 2)
	Media.Ring(sign.edge, high / 2, dp(EDGE))
	Pad.Dye(sign.words, Pad.SignRole(value) or "onNight")
	return wide
end

-- Fills the air between the sign, which is this wide and high, and the box of the game's.
local function fitHold(sign, wide, high, box)
	local hold = sign.hold
	local line, _, factor = max(1, (box - high) / 2), T.Size.Screen()
	hold:SetSize(wide + box - high, box)
	hold.rest.radius, hold.rest.line = box / 2 / factor, line / factor
	-- The game only asks to hold the four round buttons, so the file of the ring fits as a whole.
	hold.fill.path = Media.Ring(hold.rest, box / 2, line)
	hold.fill:paint()
end

local function dimSign(sign, alpha)
	sign.words:SetAlpha(alpha)
	if sign.hold then
		sign.hold:SetAlpha(alpha)
	end
	if sign.ways then
		sign.first:SetAlpha(alpha)
		sign.second:SetAlpha(alpha)
	end
end

-- ---------------------------------------------------------------------------
-- Buttons that have to be held
-- ---------------------------------------------------------------------------

-- The game's sign -> the ring of ours that fills. held: those of them that were pressed last.
local fills, held = {}, {}

-- On a filled button the colors of all others would not show.
local function paintFill(fill)
	local filled = fill.button and Look.GroundOf(fill.button) == "nightPrimary"
	Controls.Paint(fill.rest, filled and "night" or "outline", filled and REST or 1)
	if fill.path then
		local r, g, b = Theme.Color(filled and "night" or "nightPrimary")
		fill:SetSwipeTexture(fill.path, r, g, b, 1)
	end
end

-- The game gives its own timer and its own picture this same time (GS/PromptedBindings/PromptedBinding.lua:213-218).
local function onBegin(icon, seconds)
	-- Its button may have got our look after the sign.
	if fills[icon].button then
		fills[icon]:paint()
	end
	fills[icon]:SetCooldownDuration(seconds)
	held[icon] = true
end

-- Only when the button comes up too early. At the end of the time the ring is empty again by itself, and giveUp()
-- empties it when the game drops the press.
local function onEnd(icon)
	fills[icon]:Clear()
	held[icon] = nil
end

-- The ring that says "hold this". One hint is used for several actions, so every one has it, and follow() shows it.
local function newHold(sign, icon)
	local hold = CreateFrame("Frame", nil, sign)
	hold:SetPoint("CENTER")
	hold.rest = Controls.Outline(hold, "outline", BOX / 2, EDGE)
	local fill = CreateFrame("Cooldown", nil, hold)
	fill:SetAllPoints(hold)
	fill:SetReverse(true)
	fill:SetDrawEdge(false)
	fill:SetDrawBling(false)
	fill:SetHideCountdownNumbers(true)
	fill.rest, fill.paint = hold.rest, paintFill
	Theme.Bind(fill, paintFill)
	sign.icon, sign.hold, hold.fill, fills[icon] = icon, hold, fill, fill
	-- The animation of the game raises the opacity of this picture (InputIconTexture.xml:63), so it has to be empty.
	icon.LoadBarGlow:SetTexture(nil)
	hooksecurefunc(icon, "BeginHold", onBegin)
	hooksecurefunc(icon, "EndHold", onEnd)
end

-- ---------------------------------------------------------------------------
-- The bars
-- ---------------------------------------------------------------------------

-- The game's bar -> our card on it.
local bars = {}

function Hints.Bar(legend)
	return bars[legend]
end

-- One of the game's hints. Its parts come with its template (GS/InputPrompts/InputPrompts.xml:33-140), so they are
-- there as soon as it is. The game sets the pictures again for every controller and state, but never their opacity
-- (InputIconTexture.lua:596-795).
local function newHint(prompt)
	local hint = HUD.Layer(prompt)
	hint:SetAllPoints(prompt)
	hint.prompt, hint.signs, hint.slashes = prompt, {}, {}
	for i, icon in ipairs(prompt.InputIcons) do
		hint.signs[i] = newSign(hint, icon, icon.mappedButtonKey)
		newHold(hint.signs[i], icon)
		Look.Hide(icon)
	end
	if prompt.IconDividers then
		for i, divider in ipairs(prompt.IconDividers) do
			hint.slashes[i] = Pad.Words(hint, "onNight")
			Look.Hide(divider)
		end
	end
	hint.words = Pad.Words(hint, "onNight")
	hint.words:SetPoint("LEFT", prompt.ControlDescText, "LEFT")
	hint.words:SetJustifyH("LEFT")
	-- The game measures this text for the width of its bar, so it keeps its font and only turns see-through.
	prompt.ControlDescText.FontString:SetAlpha(0)
	return hint
end

local function fitHint(hint, scaled)
	local high, box = even(SIGN * scaled), even(BOX * scaled)
	for _, sign in ipairs(hint.signs) do
		fitHold(sign, drawSign(sign, high, box), high, box)
	end
	local size = select(2, hint.prompt.ControlDescText.FontString:GetFont()) * scaled
	for i, slash in ipairs(hint.slashes) do
		local divider = hint.prompt.IconDividers[i]
		-- The game puts its slash lower than the signs (GS/InputPrompts/InputPrompts.lua:15). Ours stands between them.
		slash:SetPoint("CENTER", divider, "CENTER", 0, divider.mappedButtonKey == "PLUS" and 0 or DROP * scaled)
		Media.Font(slash, Media.Regular, size)
		slash:SetText(divider.mappedButtonKey == "PLUS" and "+" or "/")
	end
	Media.Font(hint.words, Media.Regular, size)
end

-- As Controls.Shadow places it, which only does so when the size of the screen changes. A window can also change its own.
local function fitShadow(shadow)
	local reach, drop = dp(Media.ShadowReach * shadow.size), dp(4 * shadow.size)
	shadow:SetPoint("TOPLEFT", shadow.owner, "TOPLEFT", -reach, reach - drop)
	shadow:SetPoint("BOTTOMRIGHT", shadow.owner, "BOTTOMRIGHT", reach, -reach - drop)
	Media.Shadow(shadow.texture, shadow.size)
end

-- The height comes from the game and the corners from us. The game would shrink corners that do not fit.
local function fitCorners(card)
	local _, factor = T.Size.Screen()
	local half = max(1, floor(ROW * card.scaled / 2) - dp(AIR))
	card.ground.radius = min(CARD, half / factor)
	Media.Round(card.ground, min(dp(CARD), half))
	-- One pixel less, because the shadow rounds its reach and its corners each on their own.
	card.shadow.size = min(card.deep, max(1, half - 1) / factor / SHADOW_ROUND)
	fitShadow(card.shadow)
end

local function fitBar(card)
	card.scaled = scaleOf(card.back, card)
	fitCorners(card)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", card.back, "TOPLEFT", 0, -dp(AIR))
	card:SetPoint("BOTTOMRIGHT", card.back, "BOTTOMRIGHT", 0, dp(AIR))
	for _, hint in ipairs(card.hints) do
		if hint then
			fitHint(hint, card.scaled)
		end
	end
end

-- Takes over the words and what is available. Runs whenever the player moves on to another button of a window,
-- also in a fight, so it only touches parts of ours and makes no table and no function. The words are passed on
-- without a look at them.
local function follow(card)
	local any, legend = false, card.legend
	for i, key in ipairs(legend.promptFramesAddOrder) do
		-- None for one that is still to be dressed or could not be. It lies on our card too.
		local hint = card.hints[i]
		if hint then
			local text = hint.prompt.ControlDescText
			-- The game takes half (GS/InputPrompts/InputPrompts.lua:122-134), Material 0.38.
			local alpha = text:GetAlpha() < 1 and Controls.DisabledContent or 1
			hint.words:SetText(text.FontString:GetText())
			hint.words:SetAlpha(alpha)
			for _, sign in ipairs(hint.signs) do
				dimSign(sign, alpha)
				sign.hold:SetShown(sign.icon.isHoldAction and true or false)
			end
		end
		any = any or legend.promptFrames[key]:IsShown()
	end
	-- Without a hint the game's bar is empty, but our shadow would still show.
	card:SetShown(any)
end

-- What is left to dress when the fight ends, and how.
local late = {}

local function catchUp()
	for frame, dress in pairs(late) do
		late[frame] = nil
		T.SafeCall(dress, frame)
	end
end

-- Now, or as soon as the game allows it.
local function dressSoon(dress, frame)
	if Pad.MayMake() then
		T.SafeCall(dress, frame)
	else
		late[frame] = dress
		Pad.WhenMayMake(catchUp)
	end
end

-- The game makes a hint when it first shows it and only adds to this list (InputLegendPromptGroup.lua:144-182).
local function complete(legend)
	local card, order = bars[legend], legend.promptFramesAddOrder
	for i = #card.hints + 1, #order do
		local ok, hint = T.SafeCall(newHint, legend.promptFrames[order[i]])
		-- One that failed is not tried again and again.
		card.hints[i] = ok and hint or false
	end
	fitBar(card)
	follow(card)
end

local function renew(card)
	-- Some windows change their size, such as the bags, and some bars move to another window.
	if scaleOf(card.back, card) ~= card.scaled then
		fitBar(card)
	end
	follow(card)
end

-- After every refresh the game binds the keys anew and drops a press that is still going on, without a word to the
-- sign (GS/PromptedBindings/PromptedBindingFooter.lua:359-364, PromptedBinding.lua:659-677). That holds for the bar
-- and for the buttons of its window, which have their keys from the bar. The ready window of a battleground has no
-- bar: its own timer runs on until the button comes up (PVPHelper.lua:515-532), and so does the ring.
local function giveUp(legend)
	local window = legend:GetParent()
	if window == UIParent then
		window = legend
	end
	for icon in pairs(held) do
		local parent = icon:GetParent()
		while parent and parent ~= window do
			parent = parent:GetParent()
		end
		if parent then
			onEnd(icon)
		end
	end
end

local function onRefresh(legend)
	local card = bars[legend]
	giveUp(legend)
	if #legend.promptFramesAddOrder > #card.hints then
		Hints.Dress(legend)
	end
	-- One that breaks says so once, not at every move of the stick, and goes on as soon as it can.
	if card.broken then
		card.broken = not pcall(renew, card)
	else
		card.broken = not T.SafeCall(renew, card)
	end
end

local function newBar(legend)
	local back = legend.promptContainerFrame
	local card = HUD.Layer(back)
	card:SetFrameLevel(back:GetFrameLevel())
	card.legend, card.back, card.hints, card.Follow = legend, back, {}, follow
	-- The parts of HUD.Backdrop, because their corners change with the height.
	card.ground, card.shadow = Controls.Shape(card, "night", CARD), Controls.Elevate(card, 2, CARD)
	card.deep = card.shadow.size
	HUD.Veil(card.ground)
	Look.Hide(back)
	bars[legend] = card
	card.fit = fitBar
	hooksecurefunc(legend, "RefreshWithPromptedBindings", onRefresh)
end

local function dress(legend)
	if not bars[legend] then
		newBar(legend)
	end
	complete(legend)
end

function Hints.Dress(legend)
	dressSoon(dress, legend)
end

-- ---------------------------------------------------------------------------
-- The signs on buttons with words and beside search fields
-- ---------------------------------------------------------------------------

-- The game's sign -> ours on it, for those that stand alone.
local singles = {}

function Hints.Sign(icon)
	return singles[icon]
end

-- The game makes its sign as high as four fifths of the button and puts it and the words in the middle together
-- (GS/FrameReformUtility.lua:25-130). Ours stays inside, so the words never touch it.
local function fitSingle(layer)
	layer.scaled = scaleOf(layer.icon, layer)
	local size = layer.icon:GetHeight() * layer.scaled
	local high, box = even(size * SIGN / BOX), even(size)
	local wide = drawSign(layer.sign, high, box)
	local hold = layer.sign.hold
	if hold then
		fitHold(layer.sign, wide, high, box)
		if hold.fill.button then
			layer.sign:SetPoint("CENTER", layer.icon, "CENTER", -floor(AWAY * layer.scaled + 0.5), 0)
		end
	end
end

-- A window that opens may have changed its scale, which says nothing, and its button may be filled only now.
local function onSign(layer)
	if scaleOf(layer.icon, layer) ~= layer.scaled then
		fitSingle(layer)
	elseif layer.sign.hold then
		layer.sign.hold.fill:paint()
	end
end

local function dressSingle(icon)
	if singles[icon] then
		return
	end
	local layer = HUD.Layer(icon)
	layer:SetAllPoints(icon)
	layer.icon, layer.sign = icon, newSign(layer, icon, icon.mappedButtonKey)
	-- The game says so when it makes the sign, and never changes it.
	if icon.isHoldAction then
		newHold(layer.sign, icon)
		layer.sign.hold.fill.button = icon:GetParent()
	end
	Look.Hide(icon)
	fitSingle(layer)
	singles[icon], layer.fit = layer, fitSingle
	layer:SetScript("OnShow", onSign)
	-- The signs of the search fields are 18, 22 or 28 high, and the game or we may change that.
	layer:SetScript("OnSizeChanged", fitSingle)
end

-- Only this function of the game gives its signs this field.
local function isOnButton(frame)
	return frame.gamepadShown ~= nil and frame.mappedButtonKey ~= nil
end

-- The function returns the sign it made, but a hook does not get to see that.
local function onAdd(button)
	if button:IsForbidden() then
		return
	end
	Look.Rehook(button)
	for _, icon in ipairs({ button:GetChildren() }) do
		if not icon:IsForbidden() and isOnButton(icon) and not singles[icon] then
			dressSoon(dressSingle, icon)
		end
	end
end

-- Addon that comes later, window, and the way to the sign in it. The filter in the row of a search field has one of the same kind.
local FIELDS = {
	{ false, "ContainerFrameCombinedBags", "SearchBoxIcon" },
	{ false, "QuestScrollFrame", "GamepadSearchFocusIcon" },
	{ "Blizzard_PlayerSpells", "PlayerSpellsFrame", "SpellBookFrame", "SearchBoxIcon" },
	{ "Blizzard_PlayerSpells", "PlayerSpellsFrame", "TalentsFrame", "SearchBoxIcon" },
	{ "Blizzard_Professions", "ProfessionsFrame", "CraftingPage", "RecipeList", "SearchBox", "GamepadFocusIcon" },
	{ "Blizzard_Professions", "ProfessionsFrame", "CraftingPage", "RecipeList", "FilterDropdown", "GamepadFocusIcon" },
	{ "Blizzard_LegacySystem", "LegacySystemFrame", "ChallengesPage", "CategoryList", "SearchBox", "GamepadFocusIcon" },
	{ "Blizzard_LegacySystem", "LegacySystemFrame", "ChallengesPage", "CategoryList", "FilterDropdown", "GamepadFocusIcon" },
	{ "Blizzard_LegacySystem", "LegacySystemFrame", "TreePage", "LegacyTreeTraitPanel", "SearchBox", "GamepadFocusIcon" },
}

local function takeField(path)
	local frame = _G[path[2]]
	for i = 3, #path do
		frame = frame and frame[path[i]]
	end
	if frame then
		dressSoon(dressSingle, frame)
	end
end

local function takeFields()
	for _, path in ipairs(FIELDS) do
		if path[1] then
			EventUtil.ContinueOnAddOnLoaded(path[1], function()
				takeField(path)
			end)
		else
			T.SafeCall(takeField, path)
		end
	end
end

-- How deep in windows the game has its bars, with some room (the quests in the map are the deepest, 5).
local DEEP = 6

local function search(parent, depth)
	for _, frame in ipairs({ parent:GetChildren() }) do
		if not frame:IsForbidden() and frame ~= HUD.Root then
			if frame.promptFramesAddOrder then
				Hints.Dress(frame)
			elseif isOnButton(frame) then
				dressSoon(dressSingle, frame)
			elseif depth < DEEP then
				search(frame, depth + 1)
			end
		end
	end
end

-- Dresses the bars and the signs on buttons that a window already has.
function Hints.Find(window)
	search(window, 1)
end

-- The bar is empty here. What the game puts on it comes with the first refresh (PromptedBindingFooter.lua:278-315).
local function onCreate(parent, key)
	if parent and not parent:IsForbidden() then
		Hints.Dress(parent[key])
	end
end

-- ---------------------------------------------------------------------------
-- The stick on scroll bars
-- ---------------------------------------------------------------------------

local scroll

function Hints.Scroll()
	return scroll and scroll.sign
end

local function fitScroll(layer)
	layer.scaled = scaleOf(layer.hint, layer)
	local high = even(SCROLL * layer.scaled)
	drawSign(layer.sign, high, high)
end

-- There is one for all scroll bars, and it moves from one to the next.
local function onOwner(hint)
	if scaleOf(hint, scroll) ~= scroll.scaled then
		fitScroll(scroll)
	end
end

local function takeScroll()
	local hint = GamepadScrollBarHint
	local layer = HUD.Layer(hint)
	layer:SetAllPoints(hint)
	layer.hint, layer.sign = hint, newSign(layer, hint)
	Look.Hide(hint)
	fitScroll(layer)
	scroll, layer.fit = layer, fitScroll
	hooksecurefunc(hint, "SetOwner", onOwner)
end

-- ---------------------------------------------------------------------------
-- The button that skips a film
-- ---------------------------------------------------------------------------

local SKIPS = { GamepadMovieSkipButton = true, GamepadCinematicSkipButton = true }
local skips = {}

function Hints.Skip(button)
	return skips[button]
end

local function paintWords(text)
	text:SetTextColor(Theme.Color("onNight"))
end

local function fitSkip(card)
	local scaled = scaleOf(card.button, card)
	local side = SKIP_SIDE * scaled
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", card.button, "TOPLEFT", -side, 0)
	card:SetPoint("BOTTOMLEFT", card.button, "BOTTOMLEFT", -side, 0)
	-- The button is narrower than its words (ConsoleTemplates.lua:92-95), and those change while it is held.
	card:SetPoint("RIGHT", card.button.text, "RIGHT", 1.5 * side, 0)
	local high = even(SIGN * scaled)
	drawSign(card.sign, high, SKIP * scaled)
end

-- The picture gets its atlas once, when the button is made, and may only get its opacity again (OnEnable). The
-- words are set in every frame, so nothing is hooked here and they keep the font that the game measures.
local function takeSkip(button)
	local card = HUD.Layer(button)
	card:SetFrameLevel(button:GetFrameLevel())
	card.button = button
	HUD.Backdrop(card, CARD, 2, "night")
	card.sign = newSign(card, button.icon1, "PADFORWARD")
	button.icon1:SetTexture(nil)
	button.text:SetShadowOffset(0, 0)
	Theme.Bind(button.text, paintWords)
	fitSkip(card)
	skips[button], card.fit = card, fitSkip
end

local function takeSkips()
	for name in pairs(SKIPS) do
		local button = _G[name]
		if button and not skips[button] then
			T.SafeCall(takeSkip, button)
		end
	end
end

local function onSkip(name)
	if SKIPS[name] then
		Pad.WhenMayMake(takeSkips)
	end
end

-- ---------------------------------------------------------------------------

local function wanted()
	return Pad.On() and T.Settings.Get("pad.on") and HUD.IsOn()
end

local function redraw()
	for _, card in pairs(bars) do
		T.SafeCall(fitBar, card)
	end
	for _, layer in pairs(singles) do
		T.SafeCall(fitSingle, layer)
	end
	if scroll then
		T.SafeCall(fitScroll, scroll)
	end
	for _, card in pairs(skips) do
		T.SafeCall(fitSkip, card)
	end
end

-- The game makes these two buttons once its settings are loaded and it knows the controller
-- (Blizzard_Gamepad/UI/CinematicMovie.lua:52-63), which may be before us or after us.
local function watchSkips()
	if wanted() then
		hooksecurefunc(GamepadMode, "CreateHoldButtonWithTextFromTemplate", onSkip)
		Pad.WhenMayMake(takeSkips)
	end
end

-- Not a part of the HUD: that waits until the interface is seen, and the first film of a new character comes before.
-- A frame later, because whether the HUD is on is only decided now (HUD/Conflicts.lua).
T.Listen("Ready", function()
	C_Timer.After(0, watchSkips)
end)

local function takeBars()
	hooksecurefunc(InputPromptLegends, "CreateInputLegend", onCreate)
	hooksecurefunc(GamepadMode, "AddGamepadIconToButton", onAdd)
	Hints.Find(UIParent)
end

-- Each on its own, so that one that fails leaves the other.
HUD.Part(function()
	if not wanted() then
		return
	end
	T.SafeCall(takeBars)
	T.SafeCall(takeFields)
	T.SafeCall(takeScroll)
	-- The game draws its own signs before this or after it. Neither touches what the other sets.
	InputDeviceIconSetManager:RegisterActiveInputDeviceIconSetUpdatedCallback(redraw, bars)
	T.Listen("HudChanged", redraw)
end)
