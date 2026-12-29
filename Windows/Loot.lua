--[[-----------------------------------------------------------------------------
	Loot: the window with what a monster holds, the cards to roll for an item, the list for the
	master looter, and the history of rolls. The game fills them, takes the clicks and counts
	the time. All of it has to work in combat, so nothing here is protected or waits.
	The colors of qualities and classes are the game's.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Look, Media, Theme = T.HUD, T.Bars, T.Look, T.Media, T.Theme
local ipairs, hooksecurefunc, CreateFrame = ipairs, hooksecurefunc, CreateFrame
local GetLootSlotInfo = GetLootSlotInfo

-- RADIUS: for Look.Card, and where the title of the loot window begins. The rest in the units of the
-- windows. MIDDLE: from the upper edge to the middle of the title.
local RADIUS, CARD, MIDDLE = 16, 8, 18
local TITLE, WORDS, SMALL = 14, 12, 11
local CLOSE, BAR = 24, 4

-- What other bars of time share (Windows/Notices.lua, Windows/Toasts.lua).
local Loot = {}
T.Loot = Loot

-- ---------------------------------------------------------------------------
-- Parts for all of them
-- ---------------------------------------------------------------------------

-- Card, title and close button. left: where the title begins. y: its middle.
local function dressWindow(window, close, left, y, size)
	window.NineSlice:SetAlpha(0)
	window.Bg:SetAlpha(0)
	Look.Hide(window)
	Look.Card(window, RADIUS)
	local title = window.TitleContainer.TitleText
	title:ClearAllPoints()
	title:SetPoint("LEFT", window, "TOPLEFT", left, -y)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -size - 10, -y)
	title:SetJustifyH("LEFT")
	title:SetWordWrap(false)
	Look.Words(title, "onNight", true, TITLE)
	close:SetSize(size, size)
	close:ClearAllPoints()
	close:SetPoint("CENTER", window, "TOPRIGHT", -y, -y)
	Look.IconButton(close, "close", 16)
end

local function paintBar(bar)
	bar:SetLook(Theme.Color("nightPrimary"))
end

-- A progress bar as wide as a frame and in the middle of its height.
function Loot.Bar(around)
	local layer = HUD.Layer(around)
	layer:SetAllPoints(around)
	local bar = T.Bar.New(layer, BAR)
	bar:SetPoint("LEFT", layer, "LEFT")
	bar:SetPoint("RIGHT", layer, "RIGHT")
	Theme.Bind(bar, paintBar)
	return bar
end

local function setBar(bar, value)
	bar:SetEmpty(value <= 0)
	bar:SetValue(value)
end

-- A ring in the color that the game gave to a picture of its own, which is gone.
local rings = {}

local function newRing(frame, picture)
	local ring = frame:CreateTexture(nil, "OVERLAY", nil, 3)
	ring:SetAllPoints(picture)
	Bars.Ring(ring, picture:GetWidth(), 2)
	rings[frame] = ring
end

local function colorRing(frame, border)
	local r, g, b = border:GetVertexColor()
	rings[frame]:SetVertexColor(r, g, b)
end

-- ---------------------------------------------------------------------------
-- Loot
-- ---------------------------------------------------------------------------

local signs = {}

local function refreshRow(row)
	Look.RefreshItem(row.Item)
	local _, _, _, _, _, _, isQuest, quest, active = GetLootSlotInfo(row:GetSlotIndex())
	if quest or isQuest then
		Look.TintItem(row.Item, Look.QUEST_R, Look.QUEST_G, Look.QUEST_B)
	end
	signs[row]:SetShown(quest ~= nil and not active)
end

local function dressRow(row)
	local item, name, quality = row.Item, row.Text, row.QualityText
	-- An empty row of the game has no parts.
	if not item then
		return
	end
	-- Names in the blue and purple of the game are too dark for a lighter card.
	Look.Shape(row, "night", CARD, "BACKGROUND", -8)
	-- The game colors them again, which would bring them back.
	row.NameFrame:SetTexture(nil)
	row.BorderFrame:SetTexture(nil)
	row.IconQuestTexture:SetAlpha(0)
	Look.Relight(row.HighlightNameFrame, CARD, row)
	Look.Reuse(row.PushedNameFrame, "onNight", CARD, row, Look.HELD - Look.HOVER)
	item:ClearAllPoints()
	item:SetPoint("LEFT", row, "LEFT", 4.5, 0)
	Look.Item(item)

	local sign = item:CreateFontString(nil, "OVERLAY")
	Media.Font(sign, Media.Medium, 18, "OUTLINE")
	sign:SetPoint("TOPLEFT", 4, -1)
	sign:SetTextColor(Look.QUEST_R, Look.QUEST_G, Look.QUEST_B)
	sign:SetText("!")
	signs[row] = sign

	Look.Face(name, false, WORDS)
	name:SetWidth(148)
	name:SetHeight(0)
	name:SetMaxLines(2)
	name:ClearAllPoints()
	if quality then
		-- Up to two lines, with the quality below. Both together stand in the middle.
		row.QualityStripe:SetTexture(nil)
		name:SetPoint("LEFT", item, "RIGHT", 8, 6)
		quality:ClearAllPoints()
		quality:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, 0)
		Look.Words(quality, "onNightVariant", false, SMALL)
	else
		name:SetPoint("LEFT", item, "RIGHT", 8, 0)
	end
	hooksecurefunc(row, "Init", refreshRow)
	refreshRow(row)
end

local function dressLoot()
	local window, box, bar = _G.LootFrame, _G.LootFrame.ScrollBox, _G.LootFrame.ScrollBar
	dressWindow(window, window.ClosePanelButton, RADIUS, MIDDLE, CLOSE)
	-- The game makes the window 46 higher than its rows and the list 214 wide. The rows end 9
	-- from the edges, and they still all fit, so no scroll bar comes up.
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", 3, -30)
	box:SetPoint("BOTTOMLEFT", 3, 3)
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", window, "TOPRIGHT", -16, -36)
	bar:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT", -16, 9)
	Look.Rows(window, dressRow)
end

-- ---------------------------------------------------------------------------
-- Rolling for an item
-- ---------------------------------------------------------------------------

-- A card is 277 by 67. PAD: from its edge to what is on it. GAP: between two buttons.
local PAD, ICON, ROLL, GAP = 10, 34, 28, 4
local times = {}

local function setTime(timer, value)
	setBar(times[timer], value)
end

local function setTimes(timer, least, most)
	times[timer]:SetMinMaxValues(least, most)
end

local function readTimer(timer)
	setTimes(timer, timer:GetMinMaxValues())
	setTime(timer, timer:GetValue())
end

-- Our progress bar for the time that the game's own bar counts. spot: the frame it lies on.
function Loot.Timer(timer, spot)
	timer:SetAlpha(0)
	spot:SetHeight(BAR)
	times[timer] = Loot.Bar(spot)
	timer:HookScript("OnMinMaxChanged", setTimes)
	timer:HookScript("OnValueChanged", setTime)
	readTimer(timer)
end

local function refreshRoll(card)
	colorRing(card.IconFrame, card.Border)
	readTimer(card.Timer)
end

-- place: 0 is the last one in the row. The game fades a button that cannot be used by itself.
local function dressChoice(card, button, icon, place)
	button:SetSize(ROLL, ROLL)
	button:ClearAllPoints()
	button:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD - place * (ROLL + GAP), -PAD - (ICON - ROLL) / 2)
	Look.Hide(button)
	Look.Shape(button, "nightRaised", ROLL / 2)
	Look.Press(button, Look.Light(button, ROLL / 2))
	Look.Glyph(button, icon, 18, "onNight"):SetPoint("CENTER")
end

local function dressRoll(card)
	local icon, name, timer, roll = card.IconFrame, card.Name, card.Timer, card.NeedRollAnim
	local choices = card.LootButtonContainer
	card.Background:SetTexture(nil)
	card.Border:SetTexture(nil)
	Look.Card(card, 12)

	icon.Border:SetAlpha(0)
	icon:ClearAllPoints()
	icon:SetPoint("TOPLEFT", PAD, -PAD)
	Look.Picture(icon.Icon, icon)
	Bars.Hover(icon)
	newRing(icon, icon.Icon)
	Media.Font(icon.Count, Media.Medium, WORDS, "OUTLINE")

	dressChoice(card, choices.NeedButton, "back_hand", 2)
	dressChoice(card, choices.GreedButton, "paid", 1)
	dressChoice(card, choices.TransmogButton, "checkroom", 1)
	dressChoice(card, choices.PassButton, "close", 0)

	name:SetSize(card:GetWidth() - 2 * PAD - ICON - 3 * ROLL - 2 * GAP - 16, 0)
	name:ClearAllPoints()
	name:SetPoint("LEFT", icon, "RIGHT", 8, 0)
	name:SetMaxLines(2)
	Look.Face(name, false, WORDS)

	local spot = CreateFrame("Frame", nil, card)
	spot:SetPoint("BOTTOMLEFT", PAD, PAD - 1)
	spot:SetPoint("BOTTOMRIGHT", -PAD, PAD - 1)
	Loot.Timer(timer, spot)

	-- What was rolled takes the place of the buttons. In its frame it stands 13 off the middle.
	roll:ClearAllPoints()
	roll:SetPoint("CENTER", choices.GreedButton, "CENTER", -13, 13)
	Look.Face(roll.RollNumber, true, 24)

	card:HookScript("OnShow", refreshRoll)
	if card:IsShown() then
		refreshRoll(card)
	end
end

local function dressRolls()
	for i = 1, 4 do
		dressRoll(_G["GroupLootFrame" .. i])
	end
end

-- ---------------------------------------------------------------------------
-- Master looter
-- ---------------------------------------------------------------------------

-- The most players in a raid.
local PLAYERS = 40
local players = {}

local function refreshMaster()
	local window = _G.MasterLooterFrame
	colorRing(window.Item, window.Item.IconBorder)
	-- The game makes the window as wide as its columns of players.
	window.Item.ItemName:SetWidth(window:GetWidth() - 2 * CARD - window.Item.Icon:GetWidth() - 8)
	for i = 1, PLAYERS do
		local button = window["player" .. i]
		if button and not players[button] then
			players[button] = true
			button.Bg:SetAlpha(0)
			Look.Relight(button.Highlight, 4, button)
			Look.Press(button, button.Highlight)
			button.Name:SetHeight(16)
			Look.Face(button.Name, false, WORDS)
		end
	end
end

local function dressMaster()
	local window = _G.MasterLooterFrame
	local item, first = window.Item, window.player1
	dressWindow(window, window.CloseButton, CARD, 13, 20)
	-- The icon stands 23 inside its frame. The game makes the window 63 higher than its rows.
	item:ClearAllPoints()
	item:SetPoint("TOPLEFT", CARD - 23, -24)
	item:SetPoint("TOPRIGHT", -CARD, -24)
	Look.Hide(item, item.Icon)
	item.IconBorder:SetTexture(nil)
	Look.Picture(item.Icon, item)
	newRing(item, item.Icon)
	item.ItemName:ClearAllPoints()
	item.ItemName:SetPoint("LEFT", item.Icon, "RIGHT", 8, 0)
	item.ItemName:SetMaxLines(2)
	Look.Face(item.ItemName, false, SMALL)
	first:ClearAllPoints()
	first:SetPoint("TOPLEFT", CARD, -55)
	-- The window has no size before it lists players for the first time.
	hooksecurefunc("MasterLooterFrame_UpdatePlayers", refreshMaster)
end

-- ---------------------------------------------------------------------------
-- History of rolls
-- ---------------------------------------------------------------------------

-- EDGE: from the edge of the window to its rows, as the game has it. FULL: the width of its
-- time bar when no time has passed.
local EDGE, HANDLE, FULL = 13, 14, 234
local BADGE = 18
local ROLLED = {
	["lootroll-rollicon-yourolled-need"] = "back_hand",
	["lootroll-rollicon-yourolled-greed"] = "paid",
	["lootroll-rollicon-yourolled-transmog"] = "checkroom",
}
local badges = {}

local function refreshDrop(row)
	Look.RefreshItem(row.Item)
	local atlas = row.PlayerRoll.PlayerRollIcon:GetAtlas()
	local icon = atlas and ROLLED[atlas:lower()]
	if icon then
		Look.SetIcon(badges[row], icon)
	end
end

-- What you chose, as a badge on the corner of the item.
local function dressBadge(row)
	local roll = row.PlayerRoll
	roll.PlayerRollIcon:SetAlpha(0)
	local spot = CreateFrame("Frame", nil, roll)
	spot:SetSize(BADGE, BADGE)
	spot:SetPoint("CENTER", row.Item, "TOPLEFT", 5, -5)
	Look.Shape(spot, "nightContainer", BADGE / 2)
	badges[row] = Look.Glyph(spot, "paid", 12, "onNight")
	badges[row]:SetPoint("CENTER")
end

local function dressDrop(row)
	local item, art, waiting = row.Item, row.BackgroundArtFrame, row.PendingRollInfo
	if not item then
		-- The line above what you passed on, or the room above it.
		for _, region in ipairs({ row:GetRegions() }) do
			if region:IsObjectType("FontString") then
				Look.Words(region, "onNightVariant", true, WORDS)
			end
		end
		return
	end
	Look.Hide(art)
	Look.Shape(art, "night", CARD)
	Look.Item(item)
	Look.Face(row.ItemName, false, WORDS)
	Look.Face(row.WinningRollInfo.WinningRoll, false, WORDS)
	Look.Face(row.AllPassedInfo.AllPassedText, false, WORDS)
	waiting.CurrentWinnerText:SetPoint("RIGHT")
	Look.Words(waiting.CurrentWinnerText, "onNightVariant", false, WORDS)
	Look.Sign(waiting.WaitDot1)
	Look.Sign(waiting.WaitDot2)
	dressBadge(row)
	hooksecurefunc(row, "Init", refreshDrop)
	refreshDrop(row)
end

local function dressTime(timer, dropdown)
	Look.Hide(timer)
	timer:ClearAllPoints()
	timer:SetPoint("TOPLEFT", dropdown, "BOTTOMLEFT", 0, -2)
	timer:SetPoint("TOPRIGHT", dropdown, "BOTTOMRIGHT", 0, -2)
	local bar, fill = Loot.Bar(timer), timer.Fill
	setBar(bar, fill:IsShown() and fill:GetWidth() / FULL or 0)
	hooksecurefunc(fill, "SetWidth", function(_, width)
		setBar(bar, width / FULL)
	end)
	hooksecurefunc(fill, "Hide", function()
		setBar(bar, 0)
	end)
end

local function dressHistory()
	local window = _G.GroupLootHistoryFrame
	local box, dropdown, handle = window.ScrollBox, window.EncounterDropdown, window.ResizeButton
	dressWindow(window, window.ClosePanelButton, EDGE, MIDDLE, CLOSE)
	Look.Words(window.NoInfoString, "onNightVariant", false, WORDS)
	Look.Dropdown(dropdown)
	dropdown:SetWidth(window:GetWidth() - 2 * EDGE)
	dropdown:ClearAllPoints()
	dropdown:SetPoint("TOP", 0, -36)
	dressTime(window.Timer, dropdown)

	-- The list ends above the handle that makes the window higher.
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", 6, -73)
	box:SetPoint("BOTTOMRIGHT", window, "BOTTOMLEFT", 238, HANDLE)
	Look.Hide(handle)
	handle:ClearAllPoints()
	handle:SetPoint("BOTTOM", 0, 1)
	local spot = CreateFrame("Frame", nil, handle)
	spot:SetSize(32, BAR)
	spot:SetPoint("CENTER")
	Look.Shape(spot, "nightFaint", BAR / 2)
	Look.Press(handle, Look.Light(handle, 6))

	Look.Rows(window, dressDrop)
	-- A copy of a row that the game lays over it when somebody rolls 100.
	dressDrop(window.PerfectAnimFrame)
end

HUD.Part(function()
	if T.Settings.Get("loot.on") then
		T.SafeCall(dressLoot)
		T.SafeCall(dressRolls)
		T.SafeCall(dressMaster)
		T.SafeCall(dressHistory)
	end
end)
