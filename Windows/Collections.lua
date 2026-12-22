--[[-----------------------------------------------------------------------------
	The game's window of collections: appearances with their sets, mounts, pets, toys and
	heirlooms. Forever shows the pages that have something to show, so each is dressed by itself.
	Toys and heirlooms are used by a protected click. Their buttons get pictures and nothing else,
	and because of them the game guards the whole window in combat. Frames are only moved while
	the window is dressed; what happens on every refill touches pictures and texts.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Controls, Look, Media, Theme = T.HUD, T.Bars, T.Controls, T.Look, T.Media, T.Theme
local ipairs, pairs, select, hooksecurefunc, CreateFrame = ipairs, pairs, select, hooksecurefunc, CreateFrame

local WHITE = "Interface\\Buttons\\WHITE8X8"
-- The rail beside the window, with the same numbers as that of the professions.
local RAIL, PILL_W, PILL_H, ICON, SHIFT, GAP = 60, 52, 32, 24, 4, 12
-- The tabs with words: Material's 32 would touch the title and the panel.
local LOW, WORDS = 28, 14
-- HIGH: search boxes and menus. ROW: the corners of a line in a list and of a card.
local HIGH, ROW, RING = 24, 8, 2
-- A list in the left panel: where it starts below the game's box around it, and how far from the
-- side. FIELD, MENU: the width of the search box and the menu above it, SPACE: between them.
local TOP, SIDE, FIELD, MENU, SPACE = 40, 10, 156, 90, 6
-- A picture among toys and heirlooms, and how strong the drawing in a slot is.
local PICTURE, DRAWING = 44, 1
-- What lies above the model of a set: its name and its items.
local HEAD = 132

-- ---------------------------------------------------------------------------
-- Shared parts
-- ---------------------------------------------------------------------------

-- Texts that change their role. What a text says is kept here and not on the text.
local tones = {}

local function paintTone(text)
	text:SetTextColor(Theme.Color(tones[text]))
end

local function tone(text, role)
	local known = tones[text]
	tones[text] = role
	if known then
		paintTone(text)
	else
		Theme.Bind(text, paintTone)
	end
end

local function place(frame, ...)
	frame:ClearAllPoints()
	frame:SetPoint(...)
end

-- One of the game's pictures as a ring in the shape of an icon. size: of what it lies on.
local function ringed(texture, around, size)
	texture:ClearAllPoints()
	texture:SetAllPoints(around)
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetBlendMode("BLEND")
	Bars.Ring(texture, size, RING)
	Theme.Bind(texture, Look.PaintPrimary)
end

-- NEW, without the glow behind it.
local function dressNew(words, glow)
	Look.Words(words, "nightPrimary", true)
	glow:SetTexture(nil)
end

-- Search boxes and menus lie on the panels, so they are one step lighter than elsewhere.
local function lift(frame)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region.role == "nightRaised" then
			Controls.Paint(region, "nightLine")
		end
	end
end

local function dressSearch(box)
	box:SetHeight(HIGH)
	Look.Search(box, HIGH, 12)
	lift(box)
end

-- The game gives the words of a filter their font again when it can be used again.
local function refreshMenu(button)
	Look.Face(button.Text, false, 12)
	tone(button.Text, button:IsEnabled() and "onNight" or "nightFaint")
end

local function dressMenu(button)
	button:SetHeight(HIGH)
	Look.Dropdown(button)
	lift(button)
	if button.ResetButton then
		place(button.Text, "CENTER", -8, 0)
		Look.IconButton(button.ResetButton, "close", 12)
		button:HookScript("OnEnable", refreshMenu)
		button:HookScript("OnDisable", refreshMenu)
		refreshMenu(button)
	end
end

local function dressPaging(pages)
	Look.IconButton(pages.PrevPageButton, "chevron_left", 24)
	Look.IconButton(pages.NextPageButton, "chevron_right", 24)
	Look.Words(pages.PageText, "onNightVariant")
end

-- How many there are.
local function dressCount(count)
	Look.Hide(count)
	Look.Shape(count, "nightRaised", 8)
	Look.Words(count.Label, "onNightVariant")
	Look.Words(count.Count, "onNight", true)
end

local function paintFill(fill)
	fill:SetVertexColor(Theme.Color("nightFill"))
end

local function dressBar(bar, words)
	bar:SetStatusBarTexture(WHITE)
	local fill, radius = bar:GetStatusBarTexture(), 6
	Look.Hide(bar, fill)
	Look.Shape(bar, "nightLine", radius)
	Theme.Bind(fill, paintFill)
	local mask = Media.Clip(fill, bar)
	if mask then
		Media.Round(mask, radius)
	end
	Look.Words(words, "onNight")
end

-- The ground with the ornaments in its corners. The rest: how far our panel stays inside it.
-- The boxes above a list belong to the page, so the panel lies as low as the window does.
local function dressGround(ground, ...)
	Look.Hide(ground)
	ground.NineSlice:SetAlpha(0)
	T.Character.Panel(ground, ...):SetFrameLevel(_G.CollectionsJournal:GetFrameLevel())
end

-- ---------------------------------------------------------------------------
-- The pages beside the window
-- ---------------------------------------------------------------------------

local function refreshSide(tab)
	tab.Icon:SetSize(ICON, ICON)
	tab.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

-- By the id of the tab. Mounts keep the game's picture: our icon font has none for them.
local SIDES = { [2] = "pets", [3] = "extension", [4] = "crown", [5] = "checkroom", [6] = "home" }

local function dressSide(tab)
	local icon = SIDES[tab:GetID()]
	Look.Hide(tab, not icon and tab.Icon or nil)
	local spot = CreateFrame("Frame", nil, tab)
	spot:SetSize(PILL_W, PILL_H)
	spot:SetPoint("CENTER", -SHIFT, 0)
	Look.Reuse(tab.SelectedTexture, "nightContainer", PILL_H / 2, spot)
	-- The game draws it above the icon; the pill belongs behind it.
	tab.SelectedTexture:SetDrawLayer("BACKGROUND", 1)
	Look.Relight(tab.HighlightTexture, PILL_H / 2, spot)
	if icon then
		Look.Glyph(tab, icon, ICON, "onNight"):SetPoint("CENTER", spot)
		return
	end
	tab.Icon:RemoveMaskTexture(tab.Mask)
	Look.Picture(tab.Icon, tab)
	refreshSide(tab)
	hooksecurefunc(tab, "SetChecked", refreshSide)
end

local function dressRail(window)
	local host = window.TabContainer
	for _, tab in ipairs(host.Tabs) do
		dressSide(tab)
	end
	-- The game hangs the tabs on their container each time the window opens, so that one moves.
	host:ClearAllPoints()
	host:SetPoint("TOPLEFT", window, "TOPRIGHT", GAP, 0)
	host:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT", GAP, 0)
	local rail = CreateFrame("Frame", nil, window)
	rail:SetFrameLevel(window:GetFrameLevel())
	rail:SetWidth(RAIL)
	Look.Shape(rail, "night", 16)
	local function fit()
		local first, last
		for _, tab in ipairs(host.Tabs) do
			if tab:IsShown() then
				first, last = first or tab, tab
			end
		end
		rail:SetShown(first ~= nil)
		if first then
			rail:SetPoint("TOP", first, "TOP", -SHIFT, 4)
			rail:SetPoint("BOTTOM", last, "BOTTOM", -SHIFT, -4)
		end
	end
	fit()
	hooksecurefunc("CollectionsJournal_CheckAndDisplayTabs", fit)
end

-- ---------------------------------------------------------------------------
-- Lists of mounts, pets and sets
-- ---------------------------------------------------------------------------

-- Row -> whether it is dressed.
local rows = {}

-- The picture of a row lies beside it. The light and the ground of the open row reach around it.
local function dressRow(row, selected, light)
	rows[row] = true
	local spot = CreateFrame("Frame", nil, row)
	spot:SetPoint("TOPLEFT", -45, -1)
	spot:SetPoint("BOTTOMRIGHT", 0, 1)
	Look.Reuse(selected, "nightContainer", ROW, spot)
	-- Above the words with the game, behind them with us.
	selected:SetDrawLayer("BACKGROUND", 1)
	Look.Relight(light, ROW, spot)
end

-- The button over the picture of a mount or a pet, to drag it or to call it.
local function dressDrag(row, button)
	local light = button:GetHighlightTexture()
	light:SetTexture(Media.IconShape)
	light:SetBlendMode("BLEND")
	light:SetAlpha(Look.HOVER)
	light:ClearAllPoints()
	light:SetAllPoints(row.icon)
	ringed(button.ActiveTexture, row.icon, 38)
	if button.Cooldown then
		button.Cooldown:SetSwipeTexture(Media.IconShape, 0, 0, 0, 0.65)
	end
end

local function dressCreature(row)
	-- The game colors this one again with full strength, so it loses its picture.
	row.background:SetTexture(nil)
	row.iconBorder:SetTexture(nil)
	dressRow(row, row.selectedTexture, row:GetHighlightTexture())
	Look.Picture(row.icon, row)
	dressDrag(row, row.DragButton or row.dragButton)
	dressNew(row.new, row.newGlow)
	local under = row.SteadyFlightLabel or row.subName
	if under then
		Look.Words(under, "onNightVariant")
	end
end

-- The game picks a font for the name each time. What the player does not have cannot be dragged.
local function refreshCreature(row)
	if rows[row] then
		Look.Face(row.name, true, 12)
		tone(row.name, (row.DragButton or row.dragButton):IsEnabled() and "onNight" or "onNightVariant")
	end
end

local function dressSet(row)
	local icon = row.IconFrame
	row.Background:SetTexture(nil)
	dressRow(row, row.SelectedTexture, row.HighlightTexture)
	Look.Picture(icon.Icon, icon)
	icon.Cover:SetTexture(Media.IconShape)
	icon.Cover:SetVertexColor(0, 0, 0, 0.5)
	ringed(row.New, icon, 38)
	Look.Face(row.Name, true)
	Look.Words(row.Label, "onNightVariant")
	-- How much of the set the player has. The game sets its width.
	local bar = row.ProgressBar
	bar:SetTexture(WHITE)
	Theme.Bind(bar, Look.PaintPrimary)
	place(bar, "BOTTOMLEFT", row, "BOTTOMLEFT", 6, 2)
	-- A little higher than with the game's font, or the bar would touch the second line.
	place(row.Name, "LEFT", 6, 8)
end

local function refreshSet(row)
	tone(row.Name, row.IconFrame.Cover:IsShown() and "onNightVariant" or "onNight")
end

-- owner: what holds the list and its scroll bar. box: what sets their size. inset: the game's box
-- around them, and foot: how far they stay above its end.
local function dressList(owner, box, inset, foot, first, each)
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", inset, "TOPLEFT", SIDE, -TOP)
	box:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", 2, foot)
	local bar = owner.ScrollBar
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", owner.ScrollBox, "TOPRIGHT", 4, 0)
	bar:SetPoint("BOTTOMLEFT", owner.ScrollBox, "BOTTOMRIGHT", 4, 0)
	Look.Rows(owner, first, each)
end

local function dressHead(search, menu, inset)
	dressSearch(search)
	dressMenu(menu)
	search:ClearAllPoints()
	search:SetPoint("TOPLEFT", inset, "TOPLEFT", SIDE - 1, -10)
	search:SetWidth(menu:IsShown() and FIELD or FIELD + SPACE + MENU)
	menu:SetWidth(MENU)
	place(menu, "LEFT", search, "RIGHT", SPACE, 0)
end

-- ---------------------------------------------------------------------------
-- Mounts and pets
-- ---------------------------------------------------------------------------

local MODEL = { zoomInButton = "zoom_in", zoomOutButton = "zoom_out", rotateLeftButton = "undo", rotateRightButton = "redo", resetButton = "restart_alt" }

-- The list at the left and the picture at the right, with the button below the list.
local function dressJournal(page, count, button)
	local left, right = page.LeftInset, page.RightInset
	dressGround(left, 4, -4, 16, 10)
	dressGround(right, 4, -4, -2, -18)
	dressCount(count)
	dressHead(page.searchBox, page.FilterDropdown, left)
	dressList(page, page.ScrollBox, left, 14, dressCreature, refreshCreature)
	Look.Button(button, "nightPrimary", "night", 12)
	button:SetHeight(HIGH)
	place(button, "BOTTOMLEFT", T.Character.EDGE, T.Character.EDGE)
end

-- The name over the picture, and what is known about it.
local function dressCreatureCard(icon, info, name, new, glow)
	Look.Picture(icon, info)
	Look.Words(name, "onNight", true, 16)
	dressNew(new, glow)
end

local function dressMounts(page)
	dressJournal(page, page.MountCount, page.MountButton)
	hooksecurefunc("MountJournal_InitMountButton", refreshCreature)
	local display = page.MountDisplay
	Look.Hide(display)
	Look.Hide(display.ShadowOverlay)
	Look.Words(display.NoMounts, "onNightVariant")
	local info, scene = display.InfoButton, display.ModelScene
	dressCreatureCard(info.Icon, info, info.Name, info.New, info.NewGlow)
	Look.Words(info.Source, "onNight")
	Look.Words(info.Lore, "onNightVariant")
	for key, icon in pairs(MODEL) do
		T.Gear.ModelButton(scene.ControlFrame[key], icon)
	end
	Look.Check(scene.TogglePlayer)
	Look.Words(scene.TogglePlayer.TogglePlayerText, "onNightVariant")
	-- Where the game puts the gear of mounts, if this client has it. Its slot stays the game's.
	local gear = page.BottomLeftInset
	if gear:IsShown() then
		dressGround(gear, 4, -2, -3, 10)
		Look.Words(gear.SlotLabel, "onNight")
	end
end

local function dressPets(page)
	dressJournal(page, page.PetCount, page.SummonButton)
	hooksecurefunc("PetJournal_InitPetButton", refreshCreature)
	local card = page.PetCard
	Look.Hide(card)
	Look.Hide(card.ShadowOverlay)
	local info = card.PetInfo
	dressCreatureCard(info.icon, info, info.name, info.new, info.newGlow)
	Look.Words(info.subName, "onNightVariant")
	T.Gear.ModelButton(card.modelScene.RotateLeftButton, "undo")
	T.Gear.ModelButton(card.modelScene.RotateRightButton, "redo")
end

-- ---------------------------------------------------------------------------
-- Toys and heirlooms
-- ---------------------------------------------------------------------------

-- Protected: pictures and texts only, no scripts and no children.
local dressed = {}

local function paintTile(tile)
	tile:SetVertexColor(Theme.Color("nightLine"))
end

local function centered(texture, button, size)
	texture:ClearAllPoints()
	texture:SetPoint("CENTER", button, "CENTER")
	texture:SetSize(size, size)
end

local function dressThing(button)
	dressed[button] = true
	-- The game fades the frame of a new toy in, so it loses its picture and not its strength.
	for _, key in ipairs({ "slotFrameCollected", "slotFrameUncollected", "slotFrameUncollectedInnerGlow" }) do
		button[key]:SetTexture(nil)
	end
	local tile = button:CreateTexture(nil, "BACKGROUND")
	centered(tile, button, PICTURE)
	tile:SetTexture(Media.IconShape)
	Theme.Bind(tile, paintTile)
	for _, icon in ipairs({ button.iconTexture, button.iconTextureUncollected }) do
		centered(icon, button, PICTURE)
		Look.Picture(icon, button)
	end
	-- What is missing says so by its picture. The game's 0.18 is for its bright paper.
	button.iconTextureUncollected:SetAlpha(Controls.DisabledContent)
	Bars.Hover(button)
	button:SetCheckedTexture(Media.IconShape)
	button:GetCheckedTexture():SetAlpha(0)
	centered(button:GetHighlightTexture(), button, PICTURE)
	centered(button:GetPushedTexture(), button, PICTURE)
	button.cooldown:SetSwipeTexture(Media.IconShape, 0, 0, 0, 0.65)
	button.cooldown:ClearAllPoints()
	button.cooldown:SetPoint("TOPLEFT", 3, -3)
	button.cooldown:SetPoint("BOTTOMRIGHT", -3, 3)
	dressNew(button.new, button.newGlow)
	Look.Face(button.name, true)
end

local function refreshThing(button)
	tone(button.name, button.iconTextureUncollected:IsShown() and "onNightVariant" or "onNight")
end

local function dressShelf(page, search)
	dressGround(page.iconsFrame, 4, -4, -2, 3)
	dressSearch(search)
	dressMenu(page.FilterDropdown)
	place(page.FilterDropdown, "TOPRIGHT", -T.Character.EDGE, -32)
	place(search, "RIGHT", page.FilterDropdown, "LEFT", -SPACE, 0)
	dressPaging(page.PagingFrame)
end

local function dressToys(page)
	dressShelf(page, page.searchBox)
	dressCount(page.ProgressTracker)
	place(page.ProgressTracker, "TOPLEFT", T.Character.WORDS, -34)
	for i = 1, 18 do
		local button = page.iconsFrame["spellButton" .. i]
		dressThing(button)
		refreshThing(button)
		-- Each button keeps the function that fills it, so a hook on the global one would miss
		-- most calls. The name is the last thing that function sets.
		hooksecurefunc(button.name, "SetText", function()
			refreshThing(button)
		end)
	end
end

-- Heirloom -> the ground behind its level.
local plates = {}

local function refreshHeirloom(_, button)
	if not dressed[button] then
		dressThing(button)
		Look.Words(button.special, "onNightVariant")
		button.levelBackground:SetAlpha(0)
		plates[button] = Look.Shape(button, "night", 8, "OVERLAY", 3)
		Look.Place(plates[button], 30, 16, button, 12, -17)
		button.level:SetDrawLayer("OVERLAY", 4)
		place(button.level, "CENTER", button, "CENTER", 12, -17)
	end
	refreshThing(button)
	tone(button.special, "onNightVariant")
	plates[button]:SetShown(button.level:IsShown())
	Look.Face(button.level, true, 12)
	tone(button.level, "onNight")
end

local function dressHeadings(page)
	for _, heading in ipairs(page.heirloomHeaderFrames) do
		if not dressed[heading] then
			dressed[heading] = true
			Look.Hide(heading)
			Look.Words(heading.text, "onNight", true, 16)
		end
	end
end

local function dressHeirlooms(page)
	dressShelf(page, page.SearchBox)
	dressBar(page.progressBar, page.progressBar.text)
	dressMenu(page.ClassDropdown)
	place(page.ClassDropdown, "TOPLEFT", T.Character.WORDS, -32)
	hooksecurefunc(page, "UpdateButton", refreshHeirloom)
	hooksecurefunc(page, "LayoutCurrentPage", dressHeadings)
	for _, button in ipairs(page.heirloomEntryFrames) do
		refreshHeirloom(page, button)
	end
	dressHeadings(page)
end

-- ---------------------------------------------------------------------------
-- Appearances: tabs, slots and models
-- ---------------------------------------------------------------------------

local pills = {}

-- The game moves the words up and down with its own picture. The open tab is a disabled button.
local function refreshTab(tab)
	local pill = pills[tab]
	if pill then
		local open = tab.LeftActive:IsShown()
		pill:SetShown(open)
		tab:SetNormalFontObject(Look.Font("onNightVariant", WORDS))
		tab:SetHighlightFontObject(Look.Font("onNight", WORDS))
		tab:SetDisabledFontObject(Look.Font(open and "onNight" or "nightFaint", WORDS))
		tab.Text:SetPoint("CENTER", tab, "CENTER", 0, 0)
	end
end

local function dressTab(tab)
	Look.Hide(tab)
	local spot = CreateFrame("Frame", nil, tab)
	spot:SetPoint("LEFT", 2, 0)
	spot:SetPoint("RIGHT", -2, 0)
	spot:SetHeight(LOW)
	pills[tab] = Look.Shape(tab, "nightContainer", LOW / 2)
	pills[tab]:SetAllPoints(spot)
	Look.Press(tab, Look.Light(tab, LOW / 2, spot))
	refreshTab(tab)
end

local function dressSlot(button)
	local size = button:GetWidth()
	local small = size < 30
	if not small then
		-- The drawing of the empty slot, as in the character window.
		local tile = Look.Shape(button, "nightLine", size * 9 / 64)
		tile:SetAllPoints(button)
		local drawing = button.NormalTexture
		drawing:SetTexture((select(2, C_PaperDollInfo.GetInventorySlotInfo(button.slot))))
		drawing:ClearAllPoints()
		drawing:SetAllPoints(button)
		-- Dark as they are, the drawings only show when they lighten the slot.
		drawing:SetBlendMode("ADD")
		drawing:SetAlpha(DRAWING)
		Look.Picture(drawing, button)
		ringed(button.SelectedTexture, button, size)
	else
		-- What an enchantment looks like: a small round button on the corner of its weapon.
		Media.Ring(button.SelectedTexture, size / 2, RING)
		button.SelectedTexture:ClearAllPoints()
		button.SelectedTexture:SetAllPoints(button)
		Theme.Bind(button.SelectedTexture, Look.PaintPrimary)
	end
	Look.Relight(button.Highlight, small and size / 2 or size * 9 / 64, button)
end

-- Model -> the card behind it and the line around it.
local cards, lines = {}, {}

local function refreshModels(page)
	for _, model in ipairs(page.Models) do
		local info = model.visualInfo
		if info and cards[model] then
			-- Filled: the player has it. Only a line: not yet. Red: this character cannot wear it.
			local usable = info.isCollected and info.isUsable
			cards[model]:SetShown(info.isCollected and true or false)
			lines[model]:SetShown(not usable)
			Controls.Paint(lines[model], info.isCollected and "nightDanger" or "nightLine")
		end
	end
end

local function dressModel(model)
	for _, region in ipairs({ model:GetRegions() }) do
		local layer = region:GetDrawLayer()
		if layer == "BACKGROUND" then
			region:SetAlpha(0)
		elseif layer == "HIGHLIGHT" then
			Look.Relight(region, ROW, model)
		end
	end
	model.Border:SetAlpha(0)
	cards[model] = Look.Shape(model, "nightLine", ROW)
	lines[model] = Look.Shape(model, "nightLine", ROW, "OVERLAY", -1)
	Media.Ring(lines[model], ROW, RING)
	lines[model]:Hide()
	dressNew(model.NewString, model.NewGlow)
end

local function dressItems(page)
	dressGround(page, 4, -4, -2, 3)
	dressPaging(page.PagingFrame)
	dressMenu(page.WeaponDropdown)
	-- Below the last slot, with the same end.
	place(page.WeaponDropdown, "TOPRIGHT", -19, -58)
	for _, button in ipairs(page.SlotsFrame.Buttons) do
		dressSlot(button)
	end
	for _, model in ipairs(page.Models) do
		dressModel(model)
	end
	refreshModels(page)
	hooksecurefunc(page, "UpdateItems", refreshModels)
end

-- ---------------------------------------------------------------------------
-- Appearances: sets
-- ---------------------------------------------------------------------------

-- The item of a set -> the ring in the color of its quality.
local rings = {}

local function refreshItem(_, item)
	local ring = rings[item]
	if not ring then
		Look.Picture(item.Icon, item)
		ring = item:CreateTexture(nil, "OVERLAY", nil, 3)
		ring:SetAllPoints(item.Icon)
		Bars.Ring(ring, item.Icon:GetWidth(), RING)
		rings[item] = ring
		ringed(item.New, item, item:GetWidth())
	end
	item.IconBorder:SetAlpha(0)
	local quality = item.collected and C_TransmogCollection.GetSourceInfo(item.sourceID).quality
	local color = quality and ITEM_QUALITY_COLORS[quality]
	ring:SetShown(color and true or false)
	if color then
		ring:SetVertexColor(color.r, color.g, color.b)
	end
end

local function dressDetails(page)
	local details = page.DetailsFrame
	details.IconRowBackground:SetAlpha(0)
	-- The game fades the model out under the words. Ours is plain, in the color of the panel.
	local spot = CreateFrame("Frame", nil, details)
	spot:SetPoint("TOPLEFT", 2, -1)
	spot:SetPoint("TOPRIGHT", 1, -1)
	spot:SetHeight(HEAD)
	Look.Reuse(details.ModelFadeTexture, "nightRaised", T.Character.PANEL, spot)
	Look.Words(details.Name, "onNight", false, 22)
	Look.Words(details.LongName, "onNight", true, 16)
	Look.Words(details.Label, "onNightVariant")
	dressMenu(details.VariantSetsDropdown)
	for item in details.itemFramesPool:EnumerateActive() do
		refreshItem(page, item)
	end
	hooksecurefunc(page, "SetItemFrameQuality", refreshItem)
end

local function dressSets(page)
	dressGround(page.LeftInset, 4, -4, 16, 3)
	dressGround(page.RightInset, 2, -4, -2, 3)
	-- The list fills its container, which has a size of its own.
	dressList(page.ListContainer, page.ListContainer, page.LeftInset, 7, dressSet, refreshSet)
	T.SafeCall(dressDetails, page)
end

-- The search box and the menus belong to both tabs, and the game moves them from one to the
-- other. In combat they stay where it puts them.
local function placeHead(page)
	local search, class = page.SearchBox, page.ClassDropdown
	if not (HUD.MayMove(search) and HUD.MayMove(class)) then
		return
	end
	if page.selectedCollectionTab == 2 then
		place(search, "TOPLEFT", SIDE + 3, -70)
		search:SetWidth(FIELD)
		place(class, "BOTTOMRIGHT", page.SetsCollectionFrame, "TOPRIGHT", -2, 4)
	else
		place(search, "TOPRIGHT", -T.Character.EDGE - MENU - SPACE, -32)
	end
end

local function dressLoading(frame)
	Look.Hide(frame)
	Look.Shape(frame, "nightRaised", ROW)
	Look.Words(frame.LoadingFrame.Text, "onNight")
	dressBar(frame.ProgressBar, frame.ProgressBar.text)
end

local function dressWardrobe(page)
	T.SafeCall(T.Spells.Help, page.InfoButton, "RIGHT", _G.CollectionsJournal.CloseButton, "LEFT", -4, 0)
	dressTab(page.ItemsTab)
	dressTab(page.SetsTab)
	Look.Hide(page.SetsTab.FlashFrame)
	for _, name in ipairs({ "PanelTemplates_SelectTab", "PanelTemplates_DeselectTab", "PanelTemplates_SetDisabledTabState" }) do
		hooksecurefunc(name, refreshTab)
	end
	dressSearch(page.SearchBox)
	T.SafeCall(dressLoading, page.SearchBox.ProgressFrame)
	dressMenu(page.FilterButton)
	page.FilterButton:SetWidth(MENU)
	place(page.FilterButton, "LEFT", page.SearchBox, "RIGHT", SPACE, 0)
	dressMenu(page.ClassDropdown)
	placeHead(page)
	hooksecurefunc(page, "SetTab", placeHead)
	T.SafeCall(dressItems, page.ItemsCollectionFrame)
	T.SafeCall(dressSets, page.SetsCollectionFrame)
end

-- ---------------------------------------------------------------------------

local function dress()
	local window = _G.CollectionsJournal
	if not (window and T.Character and T.Spells) then
		return
	end
	-- Each part on its own: one that the game changes leaves the others alone.
	T.SafeCall(T.Spells.Frame, window, 76)
	T.SafeCall(dressRail, window)
	for name, part in pairs({ MountJournal = dressMounts, PetJournal = dressPets, ToyBox = dressToys, HeirloomsJournal = dressHeirlooms, WardrobeCollectionFrame = dressWardrobe }) do
		if _G[name] then
			T.SafeCall(part, _G[name])
		end
	end
end

HUD.Part(function()
	if not T.Settings.Get("collections.on") then
		return
	end
	EventUtil.ContinueOnAddOnLoaded("Blizzard_Collections", function()
		-- Opened for the first time in combat, the window keeps the game's look until it ends.
		HUD.WhenSafe(dress)
	end)
end)
