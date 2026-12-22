--[[-----------------------------------------------------------------------------
	Someone who teaches, the stable, and the two maps for flights: the old one is TaxiFrame,
	the one of whole continents FlightMapFrame. The server says for each master which one opens.
	The game fills the lists and takes the clicks. The pictures of the maps, their routes and
	places are never touched. Red words and prices are what is missing, so they stay.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Controls, Look, Media, Talk, Theme = T.HUD, T.Bars, T.Controls, T.Look, T.Media, T.Talk, T.Theme
local pairs, next, abs, min, max = pairs, next, math.abs, math.min, math.max
local hooksecurefunc, issecretvalue, CreateFrame = hooksecurefunc, issecretvalue, CreateFrame

local WHITE = "Interface\\Buttons\\WHITE8X8"
-- In the units of the window. TOP, FOOT: where a panel begins and ends. BAR: the height of the
-- bar for the skill, as in Look.Bar. GAP: between two cards. INSET: from a row to its card.
local TOP, FOOT, BAR, GAP, INSET = 62, 28, 14, 4, 3
-- The middle of what stands below the title of a trainer, and the list to choose from there.
local LINE, LIST = -45, -33
-- The model of the stable reaches from here to here, and the lines above it.
local SCENE_TOP, SCENE_FOOT, NAME, SECOND, THIRD = 68, 150, -17, -35, -51
-- The header of a map, up to where the picture begins, and the button to close in it.
local TAXI, FLIGHT, SMALL = 24, 22, 20
-- What a skill requires: its height, and how far the name above it moves up. Two lines need
-- 28.4, and the game keeps that text at its own size (measured 2026-12-21).
local REQUIRED, RAISE = 29, 3
-- The disc for the mood of a pet.
local MOOD = 28

-- ---------------------------------------------------------------------------
-- Also for the auction house: a window with a round picture and no inner frame, and a bar
-- ---------------------------------------------------------------------------

function Talk.Bare(window, y)
	local C = T.Character
	window.NineSlice:SetAlpha(0)
	Look.Hide(window)
	Look.Card(window, C.RADIUS)
	C.Portrait(window)
	local title = window.TitleContainer.TitleText
	title:SetJustifyH("LEFT")
	title:SetHeight(C.TITLE + 4)
	title:SetWordWrap(false)
	Look.Words(title, "onNight", true, C.TITLE)
	Talk.Title(window, y)
	Look.IconButton(window.CloseButton, "close", 16)
	window.CloseButton:ClearAllPoints()
	window.CloseButton:SetPoint("TOPRIGHT", -C.EDGE, -2)
end

local function paintFill(fill)
	fill:SetVertexColor(Theme.Color("nightFill"))
end

-- A bar of the game that fills. track: the role of what lies below it.
function Talk.Fill(bar, radius, track)
	bar:SetStatusBarTexture(WHITE)
	local fill = bar:GetStatusBarTexture()
	fill:SetAlpha(1)
	Theme.Bind(fill, paintFill)
	local mask = Media.Clip(fill, bar)
	if mask then
		Media.Round(mask, radius)
	end
	Look.Shape(bar, track, radius, "BACKGROUND", -8)
end

-- ---------------------------------------------------------------------------
-- For the auction house: the large picture of an item
-- ---------------------------------------------------------------------------

-- button -> its ring, and the sign while it is empty.
local rings, signs, qualities = {}, {}, {}

-- The color of the round border lies in its picture, so it comes from the quality it stands for.
local function readQualities()
	for quality in pairs(ITEM_QUALITY_COLORS) do
		local data = quality >= 0 and ColorManager.GetAtlasDataForAuctionHouseItemQuality(quality)
		if data and data.atlas then
			qualities[data.atlas:lower()] = data.overrideColor or ITEM_QUALITY_COLORS[quality]
		end
	end
end

local function refreshBig(button)
	local ring = rings[button]
	if not ring then
		return
	end
	local border = button.IconBorder
	local atlas = border:GetAtlas()
	local color = atlas and qualities[atlas:lower()]
	border:SetAlpha(0)
	ring:SetShown(border:IsShown())
	if color then
		ring:SetVertexColor(color.r, color.g, color.b)
	else
		local r, g, b = border:GetVertexColor()
		ring:SetVertexColor(r, g, b)
	end
	signs[button]:SetShown(not button.Icon:IsShown())
end

function Talk.BigItem(button)
	if not next(rings) then
		readQualities()
		hooksecurefunc("SetItemButtonQuality", refreshBig)
	end
	local icon = button.Icon
	local mask = button.CircleMask or button.IconMask
	if mask then
		icon:RemoveMaskTexture(mask)
	end
	if button.EmptyBackground then
		button.EmptyBackground:SetAlpha(0)
	end
	Look.Shape(button, "night", Talk.CARD):SetAllPoints(icon)
	Look.Picture(icon, button)
	local ring = button:CreateTexture(nil, "OVERLAY", nil, 3)
	ring:SetAllPoints(icon)
	Bars.Ring(ring, icon:GetWidth(), Talk.RING)
	rings[button] = ring
	signs[button] = Look.Glyph(button, "add", 24, "onNightVariant")
	signs[button]:SetPoint("CENTER", icon)
	if button.Highlight then
		Look.Relight(button.Highlight, Talk.CARD, icon)
		Look.Press(button, button.Highlight)
		button:GetPushedTexture():SetAlpha(0)
	end
	refreshBig(button)
end

-- ---------------------------------------------------------------------------
-- For the auction house: a text in a line of a list
-- ---------------------------------------------------------------------------

-- text -> its role, or false when the game's color says something.
local tones = {}

local function paintTone(text)
	if tones[text] then
		text:SetTextColor(Theme.Color(tones[text]))
	end
end

local function near(a, b)
	return abs(a - b) < 0.02
end

-- The game gives a cell its font again each time, in white or gray. Both become ours.
function Talk.Tone(text)
	if not text then
		return
	end
	Look.Face(text, false, 12)
	local r, g, b = text:GetTextColor()
	if issecretvalue(r) then
		return
	end
	local known, role = tones[text], false
	if near(r, g) and near(g, b) then
		role = r > 0.99 and "onNight" or near(r, 0.5) and "onNightVariant" or false
	end
	if not role and known then
		local x, y, z = Theme.Color(known)
		role = near(r, x) and near(g, y) and near(b, z) and known
	end
	tones[text] = role
	if known == nil then
		Theme.Bind(text, paintTone)
	else
		paintTone(text)
	end
end

-- ---------------------------------------------------------------------------
-- Trainer
-- ---------------------------------------------------------------------------

-- What a trainer teaches, and the headings above it.
local services, headings, priced = {}, {}, {}

-- The game measures the name in its own font the first time. These are its sums from
-- Blizzard_TrainerUI_Camelot.lua, and from the second time on it does them with ours.
local function fitName(row)
	local taken = 0
	if row.money:IsShown() then
		taken = row.money:GetWidth()
	elseif row.alternateCost:IsShown() then
		taken = row.alternateCost:GetStringWidth() + 15
	end
	local room = row:GetWidth() + 5 - taken - 48 - 5
	local width = max(1, min(row.name:GetUnboundedStringWidth(), room))
	row.name:SetWidth(width)
	local rest = room - width - 5
	if row.nameSubText:IsShown() then
		row.nameSubText:SetWidth(max(1, min(row.nameSubText:GetUnboundedStringWidth(), rest)))
	end
end

local function dressService(row)
	local spot = CreateFrame("Frame", nil, row)
	local gap = row == _G.ClassTrainerFrame.skillStepButton and 0 or GAP / 2
	spot:SetPoint("TOPLEFT", INSET, -gap)
	spot:SetPoint("BOTTOMRIGHT", 0, gap)
	Look.Hide(row, row.icon)
	-- Dark, because the game colors words on it: quality, or what you cannot afford.
	Look.Shape(row, "night", Talk.CARD, "BACKGROUND", -1):SetAllPoints(spot)
	-- The game lays its light for the chosen one over the words. Ours fills the card.
	Look.Reuse(row.selectedTex, "nightContainer", Talk.CARD, spot)
	row.selectedTex:SetDrawLayer("BACKGROUND", 1)
	local light = row:GetHighlightTexture()
	Look.Relight(light, Talk.CARD, spot)
	Look.Press(row, light)
	Look.Picture(row.icon, row)
	Look.Words(row.subText, "onNightVariant")
	Look.Words(row.nameSubText, "onNightVariant")
	Look.Face(row.alternateCost)
	-- What a skill requires often takes two lines, which the game lets run into its name.
	if gap > 0 then
		row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 6, -1 + RAISE)
		row.money:SetPoint("TOPRIGHT", 5, -7 + RAISE)
		row.subText:ClearAllPoints()
		row.subText:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT")
		row.subText:SetHeight(REQUIRED)
	end
end

-- What cannot be learned yet has a gray picture and quieter words.
local function refreshService(row)
	local known = services[row]
	if not known then
		services[row] = true
		dressService(row)
	end
	Look.Words(row.name, row.disabledBG:IsShown() and "onNightVariant" or "onNight", true)
	if not known then
		fitName(row)
	end
	-- Our color comes with the first price that is not red, or it would paint over that one.
	if not priced[row] then
		local _, green = row.money.CopperButton:GetFontString():GetTextColor()
		if green > 0.5 then
			priced[row] = true
			Talk.Coins(row.money)
		end
	end
end

local function turnArrow(icon)
	Look.SetIcon(headings[icon], Look.Shows(icon, "Professions-recipe-header-expand") and "keyboard_arrow_down" or "keyboard_arrow_up")
end

-- The game gives the words another font under the pointer.
local function paintHeading(label)
	Look.Words(label, "nightPrimary", true)
end

local function refreshHeading(row)
	local icon = row.CollapseIcon
	if not headings[icon] then
		Look.Hide(row)
		local spot = CreateFrame("Frame", nil, row)
		spot:SetPoint("TOPLEFT", INSET, -GAP / 2)
		spot:SetPoint("BOTTOMRIGHT", 0, GAP / 2)
		Look.Press(row, Look.Light(row, Talk.CARD, spot))
		local arrow = Look.Glyph(row, "keyboard_arrow_up", 18, "onNightVariant")
		arrow:SetPoint("RIGHT", -INSET * 2, 0)
		headings[icon] = arrow
		hooksecurefunc(icon, "SetAtlas", turnArrow)
		hooksecurefunc(row.Label, "SetFontObject", paintHeading)
	end
	row.Label:SetPoint("LEFT", INSET * 2, 0)
	paintHeading(row.Label)
	turnArrow(icon)
end

-- How far a skill is.
local function dressRank(bar)
	Look.Hide(bar)
	bar:SetHeight(BAR)
	bar:ClearAllPoints()
	bar:SetPoint("LEFT", bar:GetParent(), "TOPLEFT", T.Character.WORDS, LINE)
	Talk.Fill(bar, BAR / 2, "nightRaised")
	Look.Words(bar.rankText, "onNight")
end

local function dressTrainer()
	local window, C = _G.ClassTrainerFrame, T.Character
	Talk.Window(window, Talk.ABOVE)
	Talk.Panel(window, C.EDGE, -TOP, -C.EDGE, FOOT)
	Look.Hide(window.bottomInset)
	window.bottomInset.NineSlice:SetAlpha(0)
	T.SafeCall(dressRank, _G.ClassTrainerStatusBar)
	local filter = window.FilterDropdown
	Look.Dropdown(filter)
	filter:ClearAllPoints()
	filter:SetPoint("TOPRIGHT", -C.EDGE, LIST)
	window.TitleContainer.TitleText:SetWordWrap(false)
	Look.HideInside(window.ScrollBox)
	Look.ScrollBar(window.ScrollBar)
	Talk.Coins(window.money)
	Look.Words(window.trainingPoints.text, "onNightVariant")
	local train = window.TrainButton
	Talk.Main(train)
	train:ClearAllPoints()
	train:SetPoint("BOTTOMRIGHT", -C.EDGE, 3)
	hooksecurefunc("ClassTrainerFrame_InitServiceButton", refreshService)
	hooksecurefunc("ClassTrainerFrame_InitCategoryButton", refreshHeading)
	window.ScrollBox:ForEachFrame(function(row)
		if row.icon then
			refreshService(row)
		elseif row.CollapseIcon then
			refreshHeading(row)
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Stable
-- ---------------------------------------------------------------------------

local MOODS = {
	["ui-petmad"] = { "sentiment_dissatisfied", "nightDanger" },
	["ui-petneutral"] = { "sentiment_neutral", "onNightVariant" },
	["ui-pethappiness"] = { "sentiment_satisfied", "nightPrimary" },
}

local function dressMood(info)
	Look.Hide(info)
	Look.Place(Look.Shape(info, "nightLine", MOOD / 2), MOOD, MOOD, info)
	local glyph = Look.Glyph(info, "sentiment_satisfied", 20, "nightPrimary")
	glyph:SetPoint("CENTER")
	-- The game picks the picture for the pet it shows, which may be one in the stable.
	local function refresh()
		local atlas = info.Texture:GetAtlas()
		local mood = atlas and MOODS[atlas:lower()]
		if mood then
			Look.SetIcon(glyph, mood[1])
			Controls.Paint(glyph, mood[2])
		end
	end
	hooksecurefunc(info, "UpdateHappiness", refresh)
	refresh()
end

-- A place for a pet: a paw while it is empty, a lock while it is not bought.
local function dressSlot(slot)
	local icon = _G[slot:GetName() .. "IconTexture"]
	for _, key in pairs({ "currentGlow", "genericPetIcon", "unlockedBackground", "currentBackground", "lockedBackground", "lockIcon" }) do
		slot[key]:SetAlpha(0)
	end
	Bars.Tile(slot)
	Look.Picture(icon, slot)
	Bars.Hover(slot)
	local chosen = slot:GetCheckedTexture()
	chosen:SetBlendMode("BLEND")
	chosen:ClearAllPoints()
	chosen:SetAllPoints(slot)
	Bars.Ring(chosen, slot:GetWidth(), Talk.RING)
	Theme.Bind(chosen, Look.PaintPrimary)
	if slot.Text then
		Look.Words(slot.Text, "onNightVariant")
	end
	local sign = Look.Glyph(slot, "pets", 20, "nightFaint")
	sign:SetPoint("CENTER")
	local function refresh()
		Look.SetIcon(sign, slot.lockIcon:IsShown() and "lock" or "pets")
		sign:SetShown(C_StableInfo.GetStablePetInfo(slot:GetID()) == nil)
	end
	hooksecurefunc(slot, "Update", refresh)
	refresh()
end

local function dressScene(scene)
	Look.Hide(scene, scene.PetShadow)
	Look.Hide(scene.Inset)
	scene.Inset.NineSlice:SetAlpha(0)
	Look.Hide(scene.PetModelSceneShadow)
	local controls = scene.ControlFrame
	for key, icon in pairs({ zoomInButton = "zoom_in", zoomOutButton = "zoom_out", rotateLeftButton = "undo", rotateRightButton = "redo", resetButton = "restart_alt" }) do
		if controls[key] then
			T.Gear.ModelButton(controls[key], icon)
		end
	end
end

local function dressStable()
	local window, C = _G.PetStableFrame, T.Character
	Talk.Bare(window, NAME)
	Look.Hide(window.BottomDividerFrame)
	Look.Hide(window.TopDividerFrame)
	Talk.Panel(window, C.EDGE, -SCENE_TOP, -C.EDGE, SCENE_FOOT)
	Talk.Panel(window, C.EDGE, SCENE_FOOT - GAP - window:GetHeight(), -C.EDGE, FOOT)
	-- Name, level and family of the pet, and how loyal it is, as lines below the title.
	for name, y in pairs({ PetStableLevelText = SECOND, PetStableLoyaltyText = THIRD }) do
		local words = _G[name]
		words:ClearAllPoints()
		words:SetPoint("LEFT", window, "TOPLEFT", C.WORDS, y)
		words:SetPoint("RIGHT", window, "TOPRIGHT", -C.EDGE * 2, y)
		words:SetJustifyH("LEFT")
		words:SetWordWrap(false)
	end
	Look.Words(_G.PetStableLevelText, "onNight", false, C.LEVEL)
	Look.Words(_G.PetStableLoyaltyText, "onNightVariant", false, C.LEVEL)
	Talk.Texts("onNightVariant", "PetStableSlotText", "PetStableCostLabel")
	T.SafeCall(dressScene, window.modelScene)
	T.SafeCall(dressMood, window.diet)
	-- In line with the buttons for the model.
	window.diet:ClearAllPoints()
	window.diet:SetPoint("CENTER", window.modelScene, "TOPLEFT", MOOD, -26)
	T.SafeCall(Look.Bar, window.expBar)
	for _, name in pairs({ "PetStableCurrentPet", "PetStableStabledPet1", "PetStableStabledPet2" }) do
		T.SafeCall(dressSlot, _G[name])
	end
	Talk.Side(window.purchaseButton)
	local money, cost = _G.PetStableMoneyFrame, _G.PetStableCostMoneyFrame
	Look.Hide(money.Border)
	Talk.Coins(money)
	Talk.Coins(cost)
	-- The game colors the price by the parts of a color, which gives it its own white font.
	hooksecurefunc(window.purchaseButton, "Update", function()
		Talk.Coins(cost)
	end)
end

-- ---------------------------------------------------------------------------
-- Flights
-- ---------------------------------------------------------------------------

-- The map has square corners and reaches the sides of its window. So the card reaches a
-- little further, or the corners would show outside its round ones. header: its height.
local function dressMap(window, header, title, close, anchor)
	local C = T.Character
	local spot = CreateFrame("Frame", nil, window)
	spot:SetPoint("TOPLEFT", -C.EDGE, 0)
	spot:SetPoint("BOTTOMRIGHT", C.EDGE, -C.EDGE)
	spot:SetFrameLevel(window:GetFrameLevel())
	Look.Card(spot, C.RADIUS, window)
	close:SetSize(SMALL, SMALL)
	close:ClearAllPoints()
	close:SetPoint("RIGHT", anchor, "TOPRIGHT", -2, -header / 2)
	Look.IconButton(close, "close", 16)
	title:ClearAllPoints()
	title:SetPoint("LEFT", anchor, "TOPLEFT", C.EDGE, -header / 2)
	title:SetPoint("RIGHT", close, "LEFT", -C.EDGE, 0)
	title:SetJustifyH("LEFT")
	title:SetHeight(C.TITLE + 4)
	title:SetWordWrap(false)
	Look.Words(title, "onNight", true, C.TITLE)
end

local function dressTaxi()
	local window = _G.TaxiFrame
	-- This one picture is the map.
	Look.Hide(window, window.InsetBg)
	dressMap(window, TAXI, window.TitleText, window.CloseButton, window)
end

local function dressFlight()
	local window = _G.FlightMapFrame
	local border = window.BorderFrame
	border.NineSlice:SetAlpha(0)
	Look.Hide(border, border.Underlay)
	-- The game hangs the background on the window itself, below the map.
	border.Bg:SetAlpha(0)
	-- The same feather for every master, half over the map.
	border.PortraitContainer:SetAlpha(0)
	dressMap(window, FLIGHT, border.TitleContainer.TitleText, border.CloseButton, border)
end

-- ---------------------------------------------------------------------------
-- Starting
-- ---------------------------------------------------------------------------

-- Opened for the first time in combat, a window keeps the game's look until it ends.
local function later(name, addon, dress)
	if _G[name] then
		HUD.WhenSafe(dress)
	else
		EventUtil.ContinueOnAddOnLoaded(addon, function()
			HUD.WhenSafe(dress)
		end)
	end
end

HUD.Part(function()
	if not (T.Settings.Get("trainer.on") and T.Character) then
		return
	end
	later("ClassTrainerFrame", "Blizzard_TrainerUI", dressTrainer)
	later("PetStableFrame", "Blizzard_StableUI", dressStable)
	later("TaxiFrame", "Blizzard_UIPanels_Game", dressTaxi)
	later("FlightMapFrame", "Blizzard_FlightMap", dressFlight)
end)
