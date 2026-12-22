--[[-----------------------------------------------------------------------------
	The gear page of the character window: slots, the list that opens beside a slot, the model,
	values, titles and gear sets, with the window that names a set. Clicks stay the game's.
-----------------------------------------------------------------------------]]

local _, T = ...

local Bars, Controls, Look, Values = T.Bars, T.Controls, T.Look, T.Values
local ipairs, pairs, hooksecurefunc, CreateFrame, GetInventoryItemTexture = ipairs, pairs, hooksecurefunc, CreateFrame, GetInventoryItemTexture

local Gear = {}
T.Gear = Gear

-- In the units of the window. CARD, GROUP: the corners of a group of values, and the room above it.
-- EDGE: between the side of the window and what lies in its panel.
local CARD, GROUP, EDGE = 8, 10, 10
-- LINE: where the parts begin in the window that names a set.
local RING, DIALOG, LINE = 2, 28, 26

local SLOTS = { "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1",
	"Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged", "Ammo" }
local SIDES = { "monitoring", "checkroom", "crown", "pets" }

-- ---------------------------------------------------------------------------
-- Slots
-- ---------------------------------------------------------------------------

local slots, arrows = {}, {}

-- Shirt, tabard and ammunition have no level worth knowing.
local PLAIN = { [0] = true, [4] = true, [19] = true }
local levels, places = {}, {}

local function refreshLevel(button)
	local label, place = levels[button], places[button]
	if not place then
		return
	end
	local level = T.Settings.Get("gear.levels") and C_Item.DoesItemExist(place) and C_Item.GetCurrentItemLevel(place)
	label:SetText(level and not issecretvalue(level) and level > 1 and level or "")
end

local function addLevel(button)
	local id = button:GetID()
	if not PLAIN[id] then
		local label = button:CreateFontString(nil, "OVERLAY", nil, 7)
		T.Media.Font(label, T.Media.Medium, 11, "OUTLINE")
		label:SetPoint("BOTTOM", 0, 2)
		T.Theme.Bind(label, function(self)
			self:SetTextColor(T.Theme.Color("onNight"))
		end)
		levels[button], places[button] = label, ItemLocation:CreateFromEquipmentSlot(id)
	end
end

local function refreshSlot(button)
	if slots[button] then
		Look.RefreshItem(button, not GetInventoryItemTexture("player", button:GetID()))
		refreshLevel(button)
	end
end

T.Listen("HudChanged", function()
	for button in pairs(places) do
		refreshLevel(button)
	end
end)

local OPEN = { LEFT = "chevron_left", RIGHT = "chevron_right", UP = "keyboard_arrow_up", DOWN = "keyboard_arrow_down" }
local CLOSE = { LEFT = "chevron_right", RIGHT = "chevron_left", UP = "keyboard_arrow_down", DOWN = "keyboard_arrow_up" }

-- The arrow beside a slot. The game sets its pictures again for each state.
local function refreshArrow(arrow)
	local glyph = arrows[arrow]
	if glyph then
		for _, texture in ipairs({ arrow:GetNormalTexture(), arrow:GetPushedTexture(), arrow:GetHighlightTexture() }) do
			texture:SetAlpha(0)
		end
		Look.SetIcon(glyph, (arrow.flyoutLocked and CLOSE or OPEN)[arrow:GetParent().flyoutDirection] or "chevron_right")
	end
end

local function dressArrow(arrow, upright)
	local width, height = upright and 28 or 16, upright and 16 or 28
	Look.Place(Look.Shape(arrow, "nightLine", 8), width, height, arrow)
	local light = Look.Light(arrow, 8)
	Look.Place(light, width, height, arrow)
	Look.Press(arrow, light)
	arrows[arrow] = Look.Glyph(arrow, "chevron_right", 16, "onNight")
	arrows[arrow]:SetPoint("CENTER")
	refreshArrow(arrow)
end

-- A slot of gear, also of the inspect window. Its look after each fill comes from Look.RefreshItem.
function Gear.Slot(button)
	-- The stone around it: in a frame of its own, or for ammunition on the button.
	local plain = not button.BorderFrame
	if plain then
		for _, region in ipairs({ button:GetRegions() }) do
			if region:IsObjectType("Texture") and region:GetAtlas() then
				region:SetAlpha(0)
			end
		end
		Look.HideInside(button)
	else
		Look.Hide(button.BorderFrame)
	end
	Look.Item(button, plain)
	if button.popoutButton then
		dressArrow(button.popoutButton, button.flyoutDirection == "UP")
	end
	if button.ignoreTexture then
		button.ignoreTexture:ClearAllPoints()
		button.ignoreTexture:SetAllPoints(button)
	end
end

local function dressSlot(button)
	Gear.Slot(button)
	slots[button] = true
	addLevel(button)
	refreshSlot(button)
end

-- The items that fit a slot. The game makes their buttons when it needs them.
local function dressFlyout()
	local flyout = _G.EquipmentFlyoutFrame
	local frame, pages = flyout.buttonFrame, flyout.NavigationFrame

	local card = CreateFrame("Frame", nil, frame)
	card:SetPoint("TOPLEFT", -5, 5)
	card:SetPoint("BOTTOMRIGHT", 8, -5)
	card:SetFrameLevel(frame:GetFrameLevel())
	Look.Shape(card, "night", 12)

	Look.Hide(pages)
	local strip = CreateFrame("Frame", nil, pages)
	strip:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", -5, -8)
	strip:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 8, -8)
	strip:SetHeight(32)
	strip:SetFrameLevel(pages:GetFrameLevel())
	Look.Shape(strip, "night", 12)
	for button, icon in pairs({ [pages.PrevButton] = "chevron_left", [pages.NextButton] = "chevron_right" }) do
		Look.IconButton(button, icon, 20, 14)
		button:SetSize(28, 28)
		button:ClearAllPoints()
	end
	pages.PrevButton:SetPoint("LEFT", strip, "LEFT", 4, 0)
	pages.NextButton:SetPoint("RIGHT", strip, "RIGHT", -4, 0)
	for _, words in ipairs({ pages.PreviousPageText, pages.NextPageText }) do
		Look.Words(words, "onNightVariant")
		words:ClearAllPoints()
	end
	pages.PreviousPageText:SetPoint("LEFT", pages.PrevButton, "RIGHT", 4, 0)
	pages.NextPageText:SetPoint("RIGHT", pages.NextButton, "LEFT", -4, 0)

	flyout.Highlight:SetAlpha(0)
	local ring = Look.Shape(flyout, "nightPrimary", 8, "OVERLAY")
	Bars.Ring(ring, flyout:GetWidth(), RING)

	local known = {}
	hooksecurefunc("EquipmentFlyout_UpdateItems", function()
		-- Its pictures behind the items are made one by one as well, but ours lie elsewhere.
		Look.Hide(frame)
		for _, button in ipairs(flyout.buttons) do
			if not known[button] then
				known[button] = true
				Look.Item(button)
			end
			Look.RefreshItem(button)
		end
	end)
end

-- ---------------------------------------------------------------------------
-- The model
-- ---------------------------------------------------------------------------

local CONTROLS = { zoomInButton = "zoom_in", zoomOutButton = "zoom_out", rotateLeftButton = "undo", rotateRightButton = "redo", resetButton = "restart_alt" }
-- The roles of a mood on a card, and what they are on dark ground.
local ON_NIGHT = { danger = "nightDanger", onSurfaceVariant = "onNightVariant", primary = "nightPrimary" }

-- How the pet feels. It belongs to the page of the pet, but the game shows it again whenever it
-- changes, so on the page of your gear its edge looks out from behind the slot for the head.
local function dressMood(info)
	local items = _G.PaperDollItemsFrame
	info.Texture:SetAlpha(0)
	Look.Place(Look.Shape(info, "nightLine", 14), 28, 28, info)
	local glyph = Look.Glyph(info, "sentiment_satisfied", 20, "nightPrimary")
	glyph:SetPoint("CENTER")
	local function refresh()
		local icon, role = Values.Mood()
		if icon then
			Look.SetIcon(glyph, icon)
			Controls.Paint(glyph, ON_NIGHT[role])
		end
		info:SetAlpha(items:IsShown() and 0 or 1)
	end
	hooksecurefunc(info, "UpdateHappiness", refresh)
	items:HookScript("OnShow", refresh)
	items:HookScript("OnHide", refresh)
	refresh()
end

-- A round button to zoom or turn a model. size: of the disc, 24 unless the buttons stand closer.
function Gear.ModelButton(button, icon, size)
	size = size or 24
	Look.Hide(button)
	Look.Place(Look.Shape(button, "nightLine", size / 2), size, size, button)
	Look.Glyph(button, icon, size * 2 / 3, "onNight"):SetPoint("CENTER")
	local light = Look.Light(button, size / 2)
	Look.Place(light, size, size, button)
	Look.Press(button, light)
end

local function dressModel(scene)
	-- The game sets the pictures of the room again and leaves their strength alone. With the
	-- shade over them it is the other way round.
	for _, part in ipairs({ "BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight" }) do
		scene[part]:SetAlpha(0)
	end
	scene.BackgroundOverlay:SetTexture(nil)
	local controls = scene.ControlFrame
	for name, icon in pairs(CONTROLS) do
		Gear.ModelButton(controls[name], icon)
	end
	Look.Bar(_G.PetPaperDollFrameExpBar)
	dressMood(_G.PetPaperDollPetHappinessInfo)
end

-- ---------------------------------------------------------------------------
-- The side
-- ---------------------------------------------------------------------------

-- The small ones above the values: the pill of Material, 56 to 32, in the room there is.
-- It stands above the middle of the panel, which is a little left of that of the window's side.
local function dressSide(tab, icon)
	Look.Hide(tab)
	local spot = CreateFrame("Frame", nil, tab)
	spot:SetPoint("TOPLEFT", 1, -5)
	spot:SetPoint("BOTTOMRIGHT", -5, 5)
	Look.Reuse(tab:GetCheckedTexture(), "nightContainer", 16, spot)
	Look.Light(tab, 16, spot)
	Look.Glyph(tab, icon, 20, "onNight"):SetPoint("CENTER", spot)
end

-- Each group of values is a card: a strip with its name, and shaded lines below it.
local function dressStat(row)
	if row.Title then
		row.Background:SetAlpha(0)
		row.Title:ClearAllPoints()
		row.Title:SetPoint("LEFT", 11, -GROUP / 2)
		Look.Words(row.Title, "nightPrimary", true)
	else
		local spot = CreateFrame("Frame", nil, row)
		spot:SetPoint("TOPLEFT", 3, -1)
		spot:SetPoint("BOTTOMRIGHT", -3, 1)
		Look.Reuse(row.Background, "nightRaised", 4, spot)
		Look.Words(row.Label, "onNightVariant")
		Look.Words(row.Value, "onNight", true)
	end
end

-- The game puts its own colors into some values, such as green for a bonus, and those stay.
local function refreshStat(row, data, box)
	if row.Title then
		Look.Segment(row, "nightLine", CARD, GROUP, true, false)
		return
	end
	local at = box:FindElementDataIndex(data)
	local below = at and box:FindElementData(at + 1)
	Look.Segment(row, "night", CARD, 0, false, not below or below.isHeader)
end

local function dressTitle(row)
	row.Stripe:SetAlpha(0)
	local spot = CreateFrame("Frame", nil, row)
	spot:SetPoint("TOPLEFT", -2, 0)
	spot:SetPoint("BOTTOMRIGHT")
	Look.Reuse(row.SelectedBar, "nightContainer", CARD, spot)
	row.SelectedBar:SetDrawLayer("BACKGROUND", 2)
	Look.Relight(row:GetHighlightTexture(), CARD, spot)
	Look.Words(row.text, "onNight")
	Look.Sign(row.Check)
end

-- A small button on a set. The game fades its picture, so ours takes its place.
local function dressTool(button, icon)
	button.texture:SetTexture(nil)
	Look.Press(button, Look.Light(button, 8))
	Look.Glyph(button, icon, 14, "onNightVariant"):SetPoint("CENTER")
end

local function dressSet(row)
	for _, region in ipairs({ row:GetRegions() }) do
		if region:IsObjectType("Texture") then
			if Look.Shows(region, "UI-Character-Info-OutfitCard") or Look.Shows(region, "UI-Character-Info-OutfitIcon-Frame") then
				region:SetAlpha(0)
			end
		end
	end
	-- As wide as the buttons below, which leaves the scroll bar free.
	local spot = CreateFrame("Frame", nil, row)
	spot:SetPoint("TOPLEFT", 1, -1)
	spot:SetPoint("BOTTOMRIGHT", -10, 1)
	-- Dark, because the game writes in red what is missing.
	Look.Shape(row, "night", CARD, "BACKGROUND", -2):SetAllPoints(spot)
	Look.Relight(row.HighlightBar, CARD, spot)
	Look.Reuse(row.SelectedBar, "nightContainer", CARD, spot)
	Look.Picture(row.icon, row)
	Look.Face(row.text, true)
	Look.Sign(row.Check)
	dressTool(row.DeleteButton, "delete")
	dressTool(row.EditButton, "edit")
end

local function refreshSet(row)
	Look.Calm(row.text)
end

local function dressSets(sets)
	Look.Hide(sets)
	Look.Rows(sets, dressSet, refreshSet)
	Look.Button(sets.EquipSet, "nightPrimary", "night", 12)
	Look.Button(sets.SaveSet, "nightLine", "onNight", 12)
	sets.EquipSet:SetSize(100, 28)
	sets.EquipSet:ClearAllPoints()
	sets.EquipSet:SetPoint("BOTTOMLEFT", EDGE, 16)
	sets.SaveSet:SetSize(100, 28)
	sets.SaveSet:ClearAllPoints()
	sets.SaveSet:SetPoint("BOTTOMRIGHT", -EDGE - 4, 16)

	local new = sets.NewSet
	new:SetSize(209, 34)
	new:ClearAllPoints()
	new:SetPoint("BOTTOMLEFT", EDGE, 52)
	Look.Hide(new)
	Look.Shape(new, "nightLine", 17)
	Look.Press(new, Look.Light(new, 17))
	Look.Glyph(new, "add", 18, "nightPrimary"):SetPoint("LEFT", 12, 0)
	for _, region in ipairs({ new:GetRegions() }) do
		if region:IsObjectType("FontString") and region:GetText() == PAPERDOLL_NEWEQUIPMENTSET then
			Look.Words(region, "onNight", true)
		end
	end
end

-- ---------------------------------------------------------------------------
-- The window that names a set
-- ---------------------------------------------------------------------------

local function dressChoice(button)
	Look.Hide(button, button.Icon)
	Look.Picture(button.Icon, button)
	-- 5: the corners of the game's pictures.
	Look.Light(button, 5)
	Look.Reuse(button.SelectedTexture, "nightPrimary", 5, button)
	Bars.Ring(button.SelectedTexture, button:GetWidth(), RING)
end

local function dressNaming(popup)
	local box, choices = popup.BorderBox, popup.IconSelector
	popup.BG:SetAlpha(0)
	Look.Hide(box)
	Look.Card(popup, DIALOG)
	-- Beside the pages of the window instead of over them.
	popup:ClearAllPoints()
	popup:SetPoint("TOPLEFT", popup:GetParent(), "TOPRIGHT", 76, 0)
	popup:SetClampedToScreen(true)

	Look.Words(box.EditBoxHeaderText, "onNightVariant")
	Look.Words(box.IconSelectionText, "onNightVariant")
	-- Words, field and icons begin on one line, and end on one.
	box.EditBoxHeaderText:ClearAllPoints()
	box.EditBoxHeaderText:SetPoint("TOPLEFT", LINE, -16)
	box.IconSelectionText:ClearAllPoints()
	box.IconSelectionText:SetPoint("TOPLEFT", LINE, -79)
	box.IconSelectorEditBox:ClearAllPoints()
	box.IconSelectorEditBox:SetPoint("TOPLEFT", LINE + 8, -38)
	Look.Field(box.IconSelectorEditBox, 8, 8)
	Look.Dropdown(box.IconTypeDropdown)
	box.IconTypeDropdown:ClearAllPoints()
	box.IconTypeDropdown:SetPoint("TOPRIGHT", -24, -68)
	Look.Button(box.OkayButton, "nightPrimary", "night", 12)
	Look.Button(box.CancelButton, "nightLine", "onNight", 12)
	-- Away from the round corner, and as far apart as in a dialog of Material.
	box.CancelButton:ClearAllPoints()
	box.CancelButton:SetPoint("BOTTOMRIGHT", -24, 13)
	box.OkayButton:ClearAllPoints()
	box.OkayButton:SetPoint("RIGHT", box.CancelButton, "LEFT", -8, 0)

	local area = box.SelectedIconArea
	area:ClearAllPoints()
	area:SetPoint("TOPRIGHT", -19.5, -14)
	Look.Hide(area.SelectedIconButton, area.SelectedIconButton.Icon)
	Look.Picture(area.SelectedIconButton.Icon, area.SelectedIconButton)
	Look.Light(area.SelectedIconButton, 5)
	Look.Face(area.SelectedIconText.SelectedIconHeader)
	Look.Calm(area.SelectedIconText.SelectedIconHeader)

	Look.ScrollBar(choices.ScrollBar)
	-- The game makes the list when it shows for the first time.
	local ready
	choices:HookScript("OnShow", function()
		if not ready then
			ready = true
			Look.List(choices.ScrollBox, dressChoice)
		end
	end)
end

-- ---------------------------------------------------------------------------

function Gear.Dress()
	local doll = _G.PaperDollFrame
	Look.Hide(doll.TopBackgroundStripHost)
	dressModel(doll.CharacterModelScene)
	for _, name in ipairs(SLOTS) do
		local button = _G["Character" .. name .. "Slot"]
		if button then
			dressSlot(button)
		end
	end
	hooksecurefunc("PaperDollItemSlotButton_Update", refreshSlot)
	hooksecurefunc("EquipmentFlyoutPopoutButton_RefreshVisualState", refreshArrow)

	for i, icon in ipairs(SIDES) do
		dressSide(_G["PaperDollSidebarTab" .. i], icon)
	end
	for _, name in ipairs({ "CharacterStatsPaneScrollBox", "CharacterStatsPanePetScrollBox" }) do
		Look.Hide(_G[name])
		Look.Rows(_G[name], dressStat, refreshStat)
	end
	Look.Hide(doll.TitleManagerPane)
	Look.Rows(doll.TitleManagerPane, dressTitle)
	dressSets(doll.EquipmentManagerPane)

	T.SafeCall(dressFlyout)
	T.SafeCall(dressNaming, _G.GearManagerPopupFrame)
end
