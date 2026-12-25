--[[-----------------------------------------------------------------------------
	What the game announces by itself: the bonus roll, the large words in the middle of the
	screen (a new level, a new place on the map), and the lines that come out of the friends
	button when friends look for a group. The game fills, times and moves all of them.
	Whatever measures its children gets none of ours: there a card hangs on a frame that the
	game leaves out of its sums.
	The toasts for loot and achievements are in Shell/Toasts.lua.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Look, Media, dp = T.HUD, T.Bars, T.Look, T.Media, T.dp
local ipairs, max, hooksecurefunc, CreateFrame = ipairs, math.max, hooksecurefunc, CreateFrame

-- Material's corners for a card: for Look.Card, in dp on our own frames, and in the units of the
-- game's frame where one of its pictures becomes the card.
local RADIUS = 12

-- ---------------------------------------------------------------------------
-- Bonus roll
-- ---------------------------------------------------------------------------

-- The card is 286 by 76. PAD, ICON, ROLL, GAP: as on the cards to roll for an item.
local PAD, ICON, ROLL, GAP = 10, 40, 28, 4
local WORDS, HEAD = 12, 14
-- The game's picture of a die, and how large the sign on a button is.
local SIGN = 18
-- The room that the number of your coins takes at the lower right corner.
local COUNT = 82

local function crop(icon)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

local function dressChoice(card, button, place)
	button:SetSize(ROLL, ROLL)
	button:ClearAllPoints()
	button:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD - place * (ROLL + GAP), -PAD - (ICON - ROLL) / 2)
end

local function dimDie(button)
	button:GetNormalTexture():SetAlpha(button:IsEnabled() and 1 or T.Controls.DisabledContent)
end

-- Our icons have no die, so the game's own picture stays, also while it is held down.
local function dressDie(button)
	button:GetHighlightTexture():SetAlpha(0)
	for _, picture in ipairs({ button:GetNormalTexture(), button:GetPushedTexture() }) do
		picture:ClearAllPoints()
		picture:SetPoint("CENTER")
		picture:SetSize(SIGN, SIGN)
	end
	Look.Press(button, Look.Light(button, ROLL / 2))
	Look.Shape(button, "nightRaised", ROLL / 2)
	Look.OnUse(button, dimDie)
	dimDie(button)
end

local function dressBonus()
	local card = _G.BonusRollFrame
	local prompt, rolling = card.PromptFrame, card.RollingFrame
	local info, count, icon = prompt.InfoFrame, card.CurrentCountFrame, prompt.Icon
	card.Background:SetAlpha(0)
	card.IconBorder:SetAlpha(0)
	card.SpecRing:SetAlpha(0)
	rolling.DieIcon:SetAlpha(0)
	card.BlackBackgroundHoist.Background:SetAlpha(0)
	-- A white flash over the whole card at the end. The game animates its opacity.
	card.WhiteFade:SetTexture(nil)
	Look.Card(card, RADIUS)

	icon:SetSize(ICON, ICON)
	icon:ClearAllPoints()
	icon:SetPoint("TOPLEFT", PAD, -PAD)
	local mask = Media.ClipIcon(icon, prompt)
	if mask then
		mask:SetAllPoints(icon)
	end
	-- It shows a chest until the item is known. Only the icon of an item has an edge to cut off.
	hooksecurefunc(icon, "SetTexture", crop)
	Look.Picture(card.SpecIcon, card)

	-- Where the reels turn. The game shows it when the roll begins.
	local spot = CreateFrame("Frame", nil, card)
	spot:SetSize(ICON, ICON)
	spot:SetPoint("TOPLEFT", PAD, -PAD)
	Look.Reuse(card.LootSpinnerBG, "nightRaised", 8, spot)

	dressChoice(card, prompt.PassButton, 0)
	Look.IconButton(prompt.PassButton, "close", SIGN)
	Look.Shape(prompt.PassButton, "nightRaised", ROLL / 2)
	dressChoice(card, prompt.RollButton, 1)
	dressDie(prompt.RollButton)

	info:SetSize(card:GetWidth() - 2 * PAD - ICON - 2 * ROLL - GAP - 16, 38)
	info:ClearAllPoints()
	info:SetPoint("LEFT", icon, "RIGHT", 8, 0)
	Look.Words(info.Label, "onNight", true, HEAD)
	Look.Words(info.Cost, "onNightVariant", false, WORDS)
	Look.Words(count.Text, "onNightVariant", false, WORDS)
	-- It ends where the buttons end.
	count:ClearAllPoints()
	count:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -PAD, 6)

	Look.Words(rolling.Label, "onNight", true, HEAD)
	Look.Words(rolling.LootSpinnerFinalText, "onNight", true, HEAD)

	-- Beside the number of coins, and part of the question, so it fades with it.
	local line = CreateFrame("Frame", nil, prompt)
	line:SetPoint("LEFT", card, "BOTTOMLEFT", PAD, 15)
	line:SetPoint("RIGHT", card, "BOTTOMRIGHT", -PAD - COUNT, 15)
	T.Loot.Timer(prompt.Timer, line)
end

-- ---------------------------------------------------------------------------
-- Announcements in the middle of the screen
-- ---------------------------------------------------------------------------

-- Material's padding of a card, in dp.
local INSET = 16
-- How strong the game's shadow behind the words is.
local SHADE = 0.6
-- headlineSmall in Material, for the large words beside an icon.
local LARGE = 24

-- The kinds that are only words and an icon. The others, for scenarios, weekly rewards, houses and
-- score lists, have pictures of their own around them.
local KINDS = {}

for _, name in ipairs({
	"NormalSingleLine", "NormalBlockText", "NormalTitleAndSubTitle", "NormalTextWithIcon", "LargeTextWithIcon",
	"NormalTextWithIconAndRarity", "CapstoneUnlocked", "SingleLineWithIcon", "FlightpointDiscovered",
}) do
	local kind = Enum.EventToastDisplayType and Enum.EventToastDisplayType[name]
	if kind then
		KINDS[kind] = true
	end
end

-- What the card has to hold, by the game's names. The spacers are the room around a capstone.
local PARTS = { "Icon", "Title", "SubTitle", "InstructionalText", "RarityIcon", "RarityValue", "WidgetContainer", "Spacer", "BottomSpacer" }

local cards = {}

local function isOurs(toast)
	local custom = toast and toast.CustomBackground
	if not toast or not toast.toastInfo or custom and custom:IsShown() then
		return false
	end
	return KINDS[toast.toastInfo.displayType] or false
end

local function isLarge(toast)
	return toast.toastInfo.displayType == Enum.EventToastDisplayType.LargeTextWithIcon
end

-- The game also keeps room for a line that has no words.
local function isSeen(part)
	if not part:IsShown() then
		return false
	end
	return not part:IsObjectType("FontString") or (part:GetText() or "") ~= ""
end

-- Hangs one side of the card on the part that reaches furthest there. A long line of instructions
-- is centered below another text, so it can reach past the toast, and the game does not always
-- measure it.
local function hang(card, side, read, sign, parts)
	local furthest, best, room
	for _, part in ipairs(parts) do
		-- The announcement around a flight point is a card of its own already.
		local inset = part == _G.EventToastManagerFrame and 0 or dp(INSET)
		local edge = part[read](part)
		edge = edge and edge * sign + inset / Bars.Scaled(card.toast)
		if edge and (not best or edge > best) then
			furthest, best, room = part, edge, inset
		end
	end
	if furthest then
		local away = room * sign
		local across = side == "LEFT" or side == "RIGHT"
		card:SetPoint(side, furthest, side, across and away or 0, across and 0 or away)
	end
end

local function placeCard(card)
	local toast, parts = card.toast, {}
	for _, key in ipairs(PARTS) do
		local part = toast[key]
		if part and isSeen(part) then
			parts[#parts + 1] = part
		end
	end
	if toast.TopIcon then
		-- A flight point lies between two lines of the game, at the edges of the whole announcement.
		parts[#parts + 1] = _G.EventToastManagerFrame
	end
	card:ClearAllPoints()
	hang(card, "LEFT", "GetLeft", -1, parts)
	hang(card, "RIGHT", "GetRight", 1, parts)
	hang(card, "TOP", "GetTop", 1, parts)
	hang(card, "BOTTOM", "GetBottom", -1, parts)
	Media.Ring(card.ring, dp(RADIUS), dp(2))
end

-- The frame that takes the pointer over the title fades with the toast, and is not measured.
local function newCard(toast)
	local card = HUD.Layer(toast.TitleTextMouseOverFrame)
	card:SetFrameLevel(max(0, toast:GetFrameLevel() - 1))
	HUD.Backdrop(card, RADIUS, 2, "night")
	card.toast = toast
	card.ring = card:CreateTexture(nil, "BORDER")
	card.ring:SetAllPoints(card)
	card.fit = placeCard
	return card
end

-- What stays the same as long as the game uses the toast again.
local function dressOnce(toast)
	for _, picture in ipairs({ toast.Filigree or false, toast.FiligreeGlow or false }) do
		if picture then
			picture:SetAlpha(0)
		end
	end
	local border = toast.IconBorder
	if border then
		-- The game colors it by quality, and shows it only then.
		Bars.Ring(border, toast.Icon:GetWidth(), 2)
	end
	-- That of a Legacy capstone is a drawing with a shape of its own.
	if toast.Icon and not toast.BottomSpacer then
		Look.Picture(toast.Icon, toast)
	end
end

local function refreshWords(toast)
	Look.Words(toast.Title, "onNight", true)
	for _, text in ipairs({ toast.SubTitle or false, toast.InstructionalText or false, toast.RarityValue or false }) do
		if text then
			Look.Face(text)
			Look.Calm(text)
		end
	end
end

-- The game's shadow and its two lines, which our card replaces.
local function refreshGround(manager)
	local ours = isOurs(manager.currentDisplayingToast)
	manager.BlackBG:SetAlpha(ours and 0 or SHADE)
	manager.GLine:SetAlpha(ours and 0 or 1)
	manager.GLine2:SetAlpha(ours and 0 or 1)
end

-- The last thing the game does before it measures the toast, so our fonts count.
local function refreshToast(manager, tint)
	refreshGround(manager)
	local toast = manager.currentDisplayingToast
	local card = cards[toast]
	if not isOurs(toast) then
		if card then
			card:Hide()
		end
		return
	end
	if not card then
		card = newCard(toast)
		cards[toast] = card
		dressOnce(toast)
	end
	card:Show()
	-- The game's color for its lines says what it is about.
	card.ring:SetShown(tint ~= nil)
	if tint then
		card.ring:SetVertexColor(tint.r, tint.g, tint.b)
	end
	refreshWords(toast)
	-- The game's large words touch the line above them in our font.
	if isLarge(toast) then
		Look.Face(toast.SubTitle, false, LARGE)
	end
	-- Last, because it reads how far the words reach.
	placeCard(card)
end

local function dressAnnouncements()
	local manager = _G.EventToastManagerFrame
	hooksecurefunc(manager, "SetColorTint", refreshToast)
	-- When another announcement of the game was in the way, this comes later.
	hooksecurefunc(manager, "SetupBlackBGAtlas", refreshGround)
end

-- ---------------------------------------------------------------------------
-- Friends who look for a group
-- ---------------------------------------------------------------------------

-- The opacity of the picture and of the text is what the game animates, not that of the frame
-- around them. So the card is the game's own picture, and it has no shadow.
local function dressLine(toast)
	local ground, text = toast.Background, toast.Text
	-- The words lie 2 above the middle.
	local spot = CreateFrame("Frame", nil, toast)
	spot:SetPoint("TOPLEFT", 0, 2)
	spot:SetPoint("BOTTOMRIGHT", 0, 2)
	Look.Reuse(ground, "night", RADIUS, spot, ground:GetAlpha())
	toast.Line:SetTexture(nil)
	Look.Words(text, "onNight")
	text:SetHeight(16)
end

local function dressLines()
	local button = _G.QuickJoinToastButton
	dressLine(button.Toast)
	dressLine(button.Toast2)
end

HUD.Part(function()
	if T.Settings.Get("toasts.on") then
		T.SafeCall(dressBonus)
		T.SafeCall(dressAnnouncements)
		T.SafeCall(dressLines)
	end
end)
