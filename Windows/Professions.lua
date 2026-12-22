--[[-----------------------------------------------------------------------------
	The game's window of the professions: the book with all of them, and the page where things
	are made. The game fills it, casts what is clicked and makes what is ordered.
	The buttons in the book are protected, so the game guards the whole window in combat.
	They and the tabs beside the window cast: they get no scripts of ours, and frames of the
	game are only moved while the window is dressed, outside of combat. What happens on every
	refill touches pictures, texts and frames of our own.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Look, Media, Theme, Spells = T.HUD, T.Bars, T.Look, T.Media, T.Theme, T.Spells
local ipairs, min, hooksecurefunc, CreateFrame = ipairs, math.min, hooksecurefunc, CreateFrame

local WHITE = "Interface\\Buttons\\WHITE8X8"
-- The rail beside the window, with the numbers of the character window and the bank. The game
-- draws the icon of a tab 4 to the left of its middle, so the pill lies there as well, and the
-- first tab stands that much further out.
local RAIL, PILL_W, PILL_H, ICON, SHIFT, GAP = 60, 52, 32, 24, 4, 12
-- Where the panels of the page begin below the top of the window, and the room for the buttons
-- below the recipe. Both are where the game puts its list and its recipe.
local TOP, FOOT = 72, 40
-- The game's cards in the book overlap a little. This much inside them, ours stand apart.
-- The first one begins below the portrait.
local INSET, FIRST = 5, 10
local BAR, RING = 14, 2
local NAME, SUB = 14, 12
-- The game's icon in the book is this much smaller than its button on every side, and the words
-- begin 60 inside the card. SKILL: how wide the bar beside them is and where it begins, counted
-- from the button. The game's 441 leaves too little room for a long name.
local TRIM, WORDS, SKILL, FROM = 3, 60, 390, 179

-- ---------------------------------------------------------------------------
-- The bar of a skill
-- ---------------------------------------------------------------------------

local function paintFill(fill)
	fill:SetVertexColor(Theme.Color("nightFill"))
end

local function paintTile(tile)
	tile:SetVertexColor(Theme.Color("nightLine"))
end

-- The game sets the picture of the profession again when another one is shown.
local function refreshBar(bar)
	bar.Fill:SetTexture(WHITE)
	paintFill(bar.Fill)
	bar.Flare:SetTexture(nil)
	bar.Fill:SetAlpha(bar.ratio == 0 and 0 or 1)
end

-- With the first points of a skill the game makes its mask less than 0 wide, and such a mask lets
-- a haze of the color through everywhere (1 of 75, seen in the game, 2026-12-22).
local function keepWidth(mask, width)
	if width < BAR / 2 then
		mask:SetWidth(BAR / 2)
	end
end

-- The game shows progress by making a mask wider, so the mask stays and only gets straight
-- ends. A second one, as wide as the bar, gives the round ones.
local function dressBar(bar)
	local fill = bar.Fill
	-- The bar on the page of recipes is wider than its picture, which begins 1 before the mask.
	local across = min(bar:GetWidth() + (bar.overrideMaskRightOffset or 0), fill:GetWidth() - 1)
	bar.Background:SetAlpha(0)
	bar.Border:SetAlpha(0)
	bar.Mask:SetTexture(WHITE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	bar.Mask:SetHeight(fill:GetHeight())
	hooksecurefunc(bar.Mask, "SetWidth", keepWidth)
	-- Filled before the window was dressed: the game only measures again when the skill changes.
	if bar.ratio then
		bar.Mask:SetWidth(bar:GetWidth() * bar.ratio + (bar.overrideMaskRightOffset or 0))
	end
	-- A frame of its own, because the place of a shape would count its scale as well.
	local spot = CreateFrame("Frame", nil, bar)
	spot:SetFrameLevel(bar:GetFrameLevel())
	spot:SetPoint("LEFT", fill, "LEFT", 1, 0)
	spot:SetSize(across, BAR)
	Look.Shape(spot, "night", BAR / 2)
	local mask = Media.Clip(fill, bar)
	if mask then
		mask:SetAllPoints(spot)
		Media.Round(mask, BAR / 2)
	end
	Theme.Bind(fill, paintFill)
	local words = bar.Rank.Text
	Look.Words(words, "onNight", true)
	words:SetShadowColor(0, 0, 0, 0.8)
	words:SetShadowOffset(1, -1)
	-- Only there when a profession has more than one part.
	Look.IconButton(bar.ExpansionDropdownButton, "arrow_drop_down", 18)
	refreshBar(bar)
	hooksecurefunc(bar, "Update", refreshBar)
end

-- ---------------------------------------------------------------------------
-- The book
-- ---------------------------------------------------------------------------

-- The game colors the name and sets its light again each time. A passive one is darker.
local function refreshSpell(button)
	local _, green = button.spellString:GetTextColor()
	Look.Words(button.spellString, green > 0.8 and "onNight" or "onNightVariant", true, NAME)
	button.highlightTexture:SetTexture(Media.IconShape)
end

-- A line below the name -> its button. Without such a line the name stands level with the icon.
local owners = {}

local function placeName(line)
	local button, text = owners[line], line:GetText()
	button.spellString:SetPoint("LEFT", button, "RIGHT", 5, text and text ~= "" and 7 or 0)
end

-- wide: the room for the words.
local function dressSpell(button, wide)
	local icon, line = button.IconTexture, button.subSpellString
	-- The game's own mask is a square inside the button, so round corners never showed.
	icon:RemoveMaskTexture(button.OutlineMask)
	icon:ClearAllPoints()
	icon:SetPoint("TOPLEFT", TRIM, -TRIM)
	icon:SetPoint("BOTTOMRIGHT", -TRIM, TRIM)
	Look.Picture(icon, button)
	button.IconBorder:SetAlpha(0)
	button.IconTextureOverlay:SetAlpha(0)
	Bars.Hover(button)
	button:GetHighlightTexture():SetAllPoints(icon)
	button:GetPushedTexture():SetAllPoints(icon)
	button.cooldown:SetSwipeTexture(Media.IconShape, 0, 0, 0, 0.65)
	button.cooldown:SetAllPoints(icon)
	button.spellString:SetWidth(wide)
	line:SetWidth(wide)
	Look.Words(line, "onNightVariant", false, SUB)
	refreshSpell(button)
	hooksecurefunc(button, "UpdateButton", refreshSpell)
	-- The game learns the rank of a spell a little later.
	owners[line] = button
	placeName(line)
	hooksecurefunc(line, "SetText", placeName)
end

-- The two cards above: the bar level with the first icon, which the game moves depending on how
-- many there are, and the name as far below the edge in both.
local function placeMain(card, top)
	local bar = card.StatusBar
	bar:SetWidth(SKILL)
	-- What is drawn lies 3 below the middle of the bar.
	bar:ClearAllPoints()
	bar:SetPoint("LEFT", card.SpellButton1, "RIGHT", FROM, 3)
	card.UnlearnButton:ClearAllPoints()
	card.UnlearnButton:SetPoint("LEFT", bar, "RIGHT", 1, -3)
	for _, words in ipairs({ card.ProfessionName, card.missingHeader }) do
		words:ClearAllPoints()
		words:SetPoint("TOPLEFT", 15 + TRIM, -top - 12)
	end
end

-- The three cards below: the game stacks the icons up from the bottom, clear of its drawing. Ours
-- hang below the bar, 12 under it and in line with its left end. The game places them only once,
-- when it makes the card, so they stay.
local function placeSmall(card)
	local last
	for _, button in ipairs(card.spellButtons) do
		button:ClearAllPoints()
		if last then
			button:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -4)
		else
			button:SetPoint("TOPLEFT", 18, -75)
		end
		last = button
	end
end

local function dressProfession(card, top)
	card.Background:SetAlpha(0)
	T.Character.Panel(card, INSET, -top, -INSET, INSET)
	Look.Words(card.ProfessionName, "onNight", true, 16)
	Look.Words(card.missingHeader, "onNight", true, 16)
	Look.Words(card.missingText, "onNightVariant", false, SUB)
	if card.specialization then
		Look.Words(card.specialization, "onNightVariant", false, SUB)
	end
	-- Up to the bar, or up to the edge of a small card.
	local wide = card:GetWidth() - WORDS - 5 - INSET - 12
	if card.isPrimary then
		placeMain(card, top)
		wide = FROM - 5 - 12
	else
		placeSmall(card)
	end
	for _, button in ipairs(card.spellButtons) do
		dressSpell(button, wide)
	end
	dressBar(card.StatusBar)
	if card.UnlearnButton then
		Look.IconButton(card.UnlearnButton, "delete", 16)
	end
end

local function dressBook(window)
	local content = window.BookPage.ProfessionsContentFrame
	for i, key in ipairs({ "PrimaryProfession1", "PrimaryProfession2", "SecondaryProfession1", "SecondaryProfession2", "SecondaryProfession3" }) do
		T.SafeCall(dressProfession, content[key], i == 1 and FIRST or INSET)
	end
end

-- ---------------------------------------------------------------------------
-- The tabs beside the window
-- ---------------------------------------------------------------------------

-- The game sets size and crop of the icon each time a tab is selected, and always the same place.
local function refreshTab(tab)
	tab.Icon:SetSize(ICON, ICON)
	tab.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

local function dressTab(tab)
	Look.Hide(tab, tab.Icon)
	local spot = CreateFrame("Frame", nil, tab)
	spot:SetSize(PILL_W, PILL_H)
	spot:SetPoint("CENTER", -SHIFT, 0)
	Look.Reuse(tab.SelectedTexture, "nightContainer", PILL_H / 2, spot)
	-- The game draws the selected look above the icon; the pill belongs behind it.
	tab.SelectedTexture:SetDrawLayer("BACKGROUND", 1)
	Look.Relight(tab.HighlightTexture, PILL_H / 2, spot)
	tab.Icon:RemoveMaskTexture(tab.Mask)
	Look.Picture(tab.Icon, tab)
	refreshTab(tab)
	hooksecurefunc(tab, "SetChecked", refreshTab)
end

local function dressRail(window)
	local first, tabs = window.ProfessionsOverviewTab, window.rightProfessionTabs
	dressTab(first)
	for _, tab in ipairs(tabs) do
		dressTab(tab)
	end
	-- The others hang below the first.
	first:ClearAllPoints()
	first:SetPoint("TOPLEFT", window, "TOPRIGHT", GAP, -60)
	local rail = CreateFrame("Frame", nil, window)
	rail:SetFrameLevel(window:GetFrameLevel())
	rail:SetWidth(RAIL)
	rail:SetPoint("TOP", first, "TOP", -SHIFT, 4)
	Look.Shape(rail, "night", 16)
	-- One tab for each profession the player has.
	local function fit()
		local last = first
		for _, tab in ipairs(tabs) do
			if tab:IsShown() then
				last = tab
			end
		end
		rail:SetPoint("BOTTOM", last, "BOTTOM", -SHIFT, -4)
	end
	fit()
	hooksecurefunc(window, "RefreshRightTabs", fit)
end

-- ---------------------------------------------------------------------------
-- The list of recipes
-- ---------------------------------------------------------------------------

local function paintRank(bar)
	bar:SetStatusBarColor(Theme.Color("nightFill"))
end

local arrows = {}

local function turnArrow(button)
	Look.SetIcon(arrows[button], button.collapsed and "keyboard_arrow_down" or "keyboard_arrow_up")
end

-- The game paints the title again when the pointer leaves it.
local function calmHeading(row)
	Look.Calm(row:GetFontString())
end

local function dressHeading(row)
	Look.Hide(row)
	Look.Shape(row, "nightContainer", 4)
	Look.Light(row, 4)
	Look.Face(row:GetFontString(), true, SUB)
	row:HookScript("OnLeave", calmHeading)
	local fold = row.CollapseButton
	Look.Hide(fold)
	arrows[fold] = Look.Glyph(fold, "keyboard_arrow_up", 16, "onNightVariant")
	arrows[fold]:SetPoint("CENTER")
	turnArrow(fold)
	hooksecurefunc(fold, "UpdateCollapsedState", turnArrow)
	local bar = row.RankBar
	for _, key in ipairs({ "BorderLeft", "BorderMid", "BorderRight" }) do
		bar[key]:SetAlpha(0)
	end
	local track = bar:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints(bar)
	track:SetTexture(WHITE)
	Theme.Bind(track, paintTile)
	bar:SetStatusBarTexture(WHITE)
	Theme.Bind(bar, paintRank)
	Look.Words(bar.Rank, "onNight", false, SUB)
end

-- What can be learned from a recipe, and whether it is known, are the game's signs and colors.
local function dressRecipe(row)
	Look.Reuse(row.SelectedOverlay, "nightContainer", 4, row)
	row.SelectedOverlay:SetDrawLayer("BACKGROUND")
	Look.Relight(row.HighlightOverlay, 4, row)
	Look.Face(row.Label)
	Look.Face(row.Count)
	Look.Face(row.SkillUps.Text)
end

-- Headings, recipes, and a line above those the player does not know yet.
local function firstRow(row)
	if row.SkillUps then
		dressRecipe(row)
	elseif row.CollapseButton then
		dressHeading(row)
	elseif row.Label then
		Look.Hide(row)
		Look.Words(row.Label, "onNightVariant", true, SUB)
	end
end

local function eachRow(row)
	if row.CollapseButton then
		calmHeading(row)
	end
end

local function dressList(page)
	local list = page.RecipeList
	Look.Hide(list)
	list.BackgroundNineSlice:SetAlpha(0)
	Look.Words(list.NoResultsText, "onNightVariant")
	Look.Dropdown(list.FilterDropdown)
	if list.FilterDropdown.ResetButton then
		Look.IconButton(list.FilterDropdown.ResetButton, "close", 14)
	end
	Look.Search(list.SearchBox, 20, SUB)
	Look.Rows(list, firstRow, eachRow)
end

-- ---------------------------------------------------------------------------
-- The recipe
-- ---------------------------------------------------------------------------

local rings = {}

local function ringQuality(button, quality)
	local color = quality and ITEM_QUALITY_COLORS[quality]
	-- The game has just given its own a color, which can make it visible again.
	button.IconBorder:SetAlpha(0)
	rings[button]:SetShown(color ~= nil)
	if color then
		rings[button]:SetVertexColor(color.r, color.g, color.b)
	end
end

local function addRing(button, icon)
	local ring = button:CreateTexture(nil, "OVERLAY", nil, 3)
	ring:SetAllPoints(icon)
	Bars.Ring(ring, icon:GetWidth(), RING)
	ring:Hide()
	rings[button] = ring
	button.IconBorder:SetAlpha(0)
end

-- An empty one shows no quality.
local function emptied(button)
	if not button.IconBorder:IsShown() then
		rings[button]:Hide()
	end
end

-- The game sets these pictures again for each recipe. A plus says that something must be chosen.
local function relight(button)
	if not button.showLargeAddIcon then
		button:GetNormalTexture():SetAlpha(0)
		Bars.Hover(button)
	else
		-- The plus has a second picture while it is held down, which the game lays on the icon.
		local held = button:GetPushedTexture()
		button:GetNormalTexture():SetAlpha(1)
		held:SetAlpha(1)
		held:ClearAllPoints()
		held:SetAllPoints(button.Icon)
	end
end

local function dressReagent(slot)
	local button = slot.Button
	button.SlotBackground:SetAlpha(0)
	local tile = button:CreateTexture(nil, "BACKGROUND", nil, -1)
	tile:SetAllPoints(button)
	tile:SetTexture(Media.IconShape)
	Theme.Bind(tile, paintTile)
	Look.Picture(button.Icon, button)
	addRing(button, button)
	Media.Font(button.Count, Media.Medium, SUB, "OUTLINE")
	relight(button)
	hooksecurefunc(button, "SetModifyingRequired", relight)
	hooksecurefunc(button, "SetSlotQuality", ringQuality)
	hooksecurefunc(button, "Update", emptied)
	Look.Face(slot.Name, false, SUB)
	Look.Check(slot.Checkbox)
end

local reagents = {}

local function dressSlot(slot)
	if slot and not reagents[slot] then
		reagents[slot] = true
		dressReagent(slot)
		-- The game has just filled it, before anything of ours could listen.
		local reagent = slot.Button.reagent
		if reagent and reagent.itemID then
			ringQuality(slot.Button, C_Item.GetItemQualityByID(reagent.itemID))
		end
	end
end

local function refreshForm(form)
	for slot in form.reagentSlotPool:EnumerateActive() do
		dressSlot(slot)
	end
	dressSlot(form.salvageSlot)
	dressSlot(form.enchantSlot)
end

local function dressTick(button)
	Look.Check(button)
	button:GetHighlightTexture():SetAlpha(0)
	Look.Face(button.Text)
end

-- The boxes with the numbers of what is being made.
local function dressDetails(details)
	for _, key in ipairs({ "BackgroundTop", "BackgroundMiddle", "BackgroundBottom", "BackgroundMinimized", "Line" }) do
		details[key]:SetAlpha(0)
	end
	Look.Shape(details, "nightContainer", 8)
	Look.Words(details.Label, "onNight", true)
	for _, line in ipairs({ details.StatLines.DifficultyStatLine, details.StatLines.SkillStatLine, details.StatLines.ConcentrationStatLine }) do
		Look.Words(line.LeftLabel, "onNightVariant")
		Look.Words(line.RightLabel, "onNight")
	end
end

local function dressForm(page)
	local form = page.SchematicForm
	Look.Hide(form)
	form.NineSlice:SetAlpha(0)
	local output = form.OutputIcon
	-- Rounded like every other item, instead of the game's circle.
	output.Icon:RemoveMaskTexture(output.CircleMask)
	Look.Picture(output.Icon, output)
	output.CountShadow:SetAlpha(0)
	Media.Font(output.Count, Media.Medium, NAME, "OUTLINE")
	addRing(output, output.Icon)
	Look.Relight(output:GetHighlightTexture(), 8, output.Icon)
	hooksecurefunc(output, "SetItemButtonQuality", ringQuality)

	Look.Words(form.OutputText, "onNight", true)
	for _, key in ipairs({ "OutputSubText", "RequiredTools", "Description" }) do
		Look.Words(form[key], "onNightVariant")
	end
	Look.Face(form.Cooldown)
	for _, key in ipairs({ "Reagents", "OptionalReagents", "FinishingReagents" }) do
		Look.Words(form[key].Label, "onNightVariant", true)
	end
	Look.Words(form.RecipeSourceButton.Text, "onNightVariant")
	Look.Words(form.FirstCraftBonus.Text, "onNightVariant")
	dressTick(form.TrackRecipeCheckbox)
	dressTick(form.AllocateBestQualityCheckbox)
	refreshForm(form)
	hooksecurefunc(form, "Init", refreshForm)
	T.SafeCall(dressDetails, form.Details)
end

-- ---------------------------------------------------------------------------
-- Making things
-- ---------------------------------------------------------------------------

local tools = {}

local function refreshTool(button)
	if tools[button] then
		Look.RefreshItem(button, not GetInventoryItemTexture("player", button:GetID()))
	end
end

local function dressCommands(page)
	Look.Button(page.CreateButton, "nightPrimary", "night", SUB)
	Look.Button(page.CreateAllButton, "nightLine", "onNight", SUB)
	Look.Button(page.ViewGuildCraftersButton, "nightLine", "onNight", SUB)
	local amount = page.CreateMultipleInputBox
	Look.Field(amount, 5, 0)
	Look.IconButton(amount.DecrementButton, "remove", 16)
	Look.IconButton(amount.IncrementButton, "add", 16)
	Look.IconButton(page.LinkButton, "chat", 16)
end

-- The tools the player wears for this profession.
local function dressTools(page)
	for _, button in ipairs(page.InventorySlots) do
		Look.Item(button)
		tools[button] = true
		refreshTool(button)
	end
	Look.Hide(page.GearSlotDivider)
	hooksecurefunc("PaperDollItemSlotButton_Update", refreshTool)
end

local function refreshResult(item)
	Look.RefreshItem(item)
end

local function dressResult(row)
	local box = row.ItemContainer
	box.NameFrame:SetAlpha(0)
	box.BorderFrame:SetAlpha(0)
	Look.Shape(box, "nightRaised", 8)
	Look.Face(box.Text)
	Look.Item(box.Item)
	-- The game learns the quality a little later.
	hooksecurefunc(box.Item, "SetItemButtonQuality", refreshResult)
end

local function eachResult(row)
	refreshResult(row.ItemContainer.Item)
end

-- What was made, in a small window beside this one.
local function dressLog(page)
	local C, log = T.Character, page.CraftingOutputLog
	log.NineSlice:SetAlpha(0)
	Look.Hide(log.Bg)
	Look.Card(log, C.RADIUS)
	Look.Words(log.TitleContainer.TitleText, "onNight", true, NAME)
	Look.IconButton(log.ClosePanelButton, "close", 16)
	Look.Rows(log, dressResult, eachResult)
end

local function dressCrafter(row)
	Look.Relight(row:GetHighlightTexture(), 4, row)
	Look.Face(row:GetFontString())
end

-- Who in the guild can make it.
local function dressGuild(page)
	local frame = page.GuildFrame
	Look.Hide(frame)
	Look.Card(frame, T.Character.RADIUS)
	Look.Words(frame.Title, "onNight", true)
	frame.Container.NineSlice:SetAlpha(0)
	Look.Rows(frame.Container, dressCrafter)
end

-- ---------------------------------------------------------------------------
-- Starting
-- ---------------------------------------------------------------------------

local function dressCrafting(window)
	local C, page = T.Character, window.CraftingPage
	Look.Hide(page)
	local list, form = page.RecipeList, page.SchematicForm
	local left = C.Panel(page, C.EDGE, -TOP, 0, 0)
	left:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -1, C.EDGE - 5)
	local right = C.Panel(page, 0, 0, -C.EDGE, FOOT)
	right:SetPoint("TOPLEFT", form, "TOPLEFT", 1, 0)
	T.SafeCall(Spells.Help, page.TutorialButton, "RIGHT", window.CloseButton, "LEFT", -4, 0)
	T.SafeCall(dressBar, page.RankBar)
	for _, part in ipairs({ dressList, dressForm, dressCommands, dressTools, dressLog, dressGuild }) do
		T.SafeCall(part, page)
	end
end

local function dress()
	local window = _G.ProfessionsFrame
	if not (window and T.Character) then
		return
	end
	-- Each part on its own: one that the game changes leaves the others alone.
	T.SafeCall(Spells.Frame, window, 76)
	T.SafeCall(dressRail, window)
	T.SafeCall(dressBook, window)
	T.SafeCall(dressCrafting, window)
end

HUD.Part(function()
	if not T.Settings.Get("professions.on") then
		return
	end
	EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", function()
		-- Opened for the first time in combat, the window keeps the game's look until it ends.
		HUD.WhenSafe(dress)
	end)
end)
