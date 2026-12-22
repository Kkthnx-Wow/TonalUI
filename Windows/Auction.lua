--[[-----------------------------------------------------------------------------
	The auction house: searching, buying, selling, your own auctions and bids, the question
	before buying, and the bar while many are posted. The game fills its lists, sets the prices
	and takes the clicks. Nothing here is read by them, or buying could be blocked.
	Prices keep the game's numbers and colors, because it measures them. Only the coins are ours.
	The pages to sell and to buy goods measure what lies in them, so they get no parts of ours:
	those hang on the frames beside them.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Talk, Theme = T.HUD, T.Look, T.Talk, T.Theme
local ipairs, pairs, hooksecurefunc, CreateFrame, max = ipairs, pairs, hooksecurefunc, CreateFrame, math.max

-- In the units of the window. SIDE, END: from a page of the game to its panel, left and right,
-- so that two panels lie 8 apart. FOOT: the same below, above the buttons.
local SIDE, END, FOOT = 4, -3, 3
-- ROW: the corners of a line. TEXT, SMALL: the size of words in a line and in a heading.
local ROW, TEXT, SMALL = 4, 12, 11
-- A coin, the pill of an open tab, a field with a button beside it, and a star.
local COIN, PILL, HIGH, STAR = 12, 24, 22, 14
-- Between two buttons, and between two fields, whose shapes begin SIDE before them.
local GAP, FIELDS = 8, 10
-- A category, and how far each step below it is moved in.
local ENTRY, INDENT = 10, { category = 5, subCategory = 13, subSubCategory = 21 }
-- How dark the window gets behind a question.
local SCRIM = 0.32

-- ---------------------------------------------------------------------------
-- Small parts
-- ---------------------------------------------------------------------------

local function spotOn(host, around, left, top, right, bottom)
	local spot = CreateFrame("Frame", nil, host)
	spot:SetPoint("TOPLEFT", around, "TOPLEFT", left, top)
	spot:SetPoint("BOTTOMRIGHT", around, "BOTTOMRIGHT", right, bottom)
	return spot
end

-- The panel of a page. It hangs on the frame with the game's border, which has no pictures left.
local function panel(page, top, right)
	Look.Hide(page)
	local host = page.NineSlice
	Look.Hide(host)
	local spot = spotOn(host, page, SIDE, top or 0, right or END, FOOT)
	Look.Shape(host, "nightRaised", T.Character.PANEL, "BACKGROUND", -2):SetAllPoints(spot)
	return spot
end

local COINS = { GoldDisplay = "gold", SilverDisplay = "silver", CopperDisplay = "copper" }

local function dressCoins(money)
	for key, which in pairs(COINS) do
		local icon = money[key].Icon
		T.Coins.Set(icon, which)
		icon:SetSize(COIN, COIN)
	end
end

-- A box to write in. Its shape ends bottom above its lower edge, as the game's words do.
local function field(box, role, left, top, bottom)
	Look.Hide(box)
	local spot = spotOn(box, box, left, top, 0, bottom)
	Look.Shape(box, role, ROW):SetAllPoints(spot)
	Look.FocusRing(box, ROW, spot)
	Look.Face(box)
	box:SetTextColor(Theme.Color("onNight"))
end

local function moneyFields(money)
	for key, which in pairs({ GoldBox = "gold", SilverBox = "silver", CopperBox = "copper" }) do
		local box = money[key]
		field(box, "night", 0, 0, 5)
		box.Icon:SetAlpha(1)
		T.Coins.Set(box.Icon, which)
		box.Icon:SetSize(COIN, COIN)
	end
end

local function smallMoneyFields(money)
	for _, which in ipairs({ "gold", "silver", "copper" }) do
		local box = money[which]
		local over = (HIGH - box:GetHeight()) / 2
		field(box, "nightRaised", -SIDE, over, -over)
		box.texture:SetAlpha(1)
		T.Coins.Set(box.texture, which)
	end
end

local stars = {}

-- The game takes the picture away from what is no favorite until the pointer is on its line.
local function refreshStar(normal, atlas)
	local star = stars[normal]
	local on = atlas ~= nil and atlas:lower() == "auctionhouse-icon-favorite"
	star.on:SetShown(on)
	star.off:SetShown(atlas ~= nil and not on)
end

local function clear(texture)
	texture:SetTexture(nil)
end

local function dressStar(button)
	local normal, light = button.NormalTexture, button.HighlightTexture
	normal:SetAlpha(0)
	-- The game makes this one visible again with each new picture.
	clear(light)
	hooksecurefunc(light, "SetAtlas", clear)
	stars[normal] = {
		on = Look.Glyph(button, "star", STAR, "nightPrimary", true),
		off = Look.Glyph(button, "star", STAR, "onNightVariant"),
	}
	stars[normal].on:SetPoint("CENTER")
	stars[normal].off:SetPoint("CENTER")
	hooksecurefunc(normal, "SetAtlas", refreshStar)
	refreshStar(normal, normal:GetAtlas())
end

-- An item with its name as a card inside a panel, or as a panel of its own.
local function dressDisplay(display, own)
	if own then
		panel(display, 0, own)
	else
		Look.Hide(display)
		display.NineSlice:SetAlpha(0)
		-- Dark, because the name has the color of its quality.
		Look.Shape(display, "night", Talk.CARD)
	end
	Talk.BigItem(display.ItemButton)
	Look.Face(display.Name, true, T.Character.TITLE)
	if display.FavoriteButton then
		dressStar(display.FavoriteButton)
	end
end

-- ---------------------------------------------------------------------------
-- Lines and headings of a list
-- ---------------------------------------------------------------------------

local lines, cells, headings = {}, {}, {}

local function dressLine(row)
	lines[row] = true
	local spot = spotOn(row, row, SIDE, 0, 0, 0)
	-- The game shows stripes with this one.
	row.NormalTexture:SetAlpha(0)
	local chosen, now = row.SelectedHighlight, row.SelectedHighlight:GetAlpha()
	Look.Reuse(chosen, "nightContainer", ROW, spot, now)
	chosen:SetDrawLayer("BACKGROUND", 1)
	Look.Relight(row.HighlightTexture, ROW, spot)
	Look.Press(row, row.HighlightTexture)
end

local function dressCell(cell)
	cells[cell] = true
	if cell.MoneyDisplay then
		dressCoins(cell.MoneyDisplay)
	end
	if cell.Checkmark then
		Look.Sign(cell.Checkmark)
	end
	if cell.IconBorder then
		Look.Picture(cell.Icon, cell)
		cell.IconBorder:SetTexture(nil)
	end
	if cell.FavoriteButton then
		dressStar(cell.FavoriteButton)
	end
end

-- Runs for each line that scrolls into view, so it only makes something for a new one.
local function refreshLine(_, row)
	if not lines[row] then
		dressLine(row)
	end
	for _, cell in ipairs(row.cells) do
		if not cells[cell] then
			dressCell(cell)
		end
		Talk.Tone(cell.Text)
		Talk.Tone(cell.Prefix)
		Talk.Tone(cell.ExtraInfo)
	end
end

local function refreshArrow(header, state)
	local arrow = headings[header]
	arrow:SetShown(header.Arrow:IsShown())
	if state then
		Look.SetIcon(arrow, state == AuctionHouseSortOrderState.PrimaryReversed and "arrow_downward" or "arrow_upward")
	end
end

local function dressHeading(header)
	Look.Hide(header)
	-- Away from the round corner of the panel.
	Look.Press(header, Look.Light(header, ROW, spotOn(header, header, SIDE, -3, 0, 0)))
	header:SetNormalFontObject(Look.Font("onNightVariant", SMALL))
	header:SetHighlightFontObject(Look.Font("onNight", SMALL))
	header:SetDisabledFontObject(Look.Font("onNightVariant", SMALL))
	headings[header] = Look.Glyph(header, "arrow_upward", TEXT, "nightPrimary")
	headings[header]:SetPoint("LEFT", header.Text, "RIGHT", 2, 0)
	hooksecurefunc(header, "SetArrowState", refreshArrow)
	-- The game turns its picture upside down for what goes up.
	local _, top = header.Arrow:GetTexCoord()
	refreshArrow(header, top == 1 and AuctionHouseSortOrderState.PrimarySorted or AuctionHouseSortOrderState.PrimaryReversed)
end

local function paintLine(line)
	line:SetColorTexture(Theme.Color("nightLine"))
end

local tables = {}

-- The game makes the table of a list when it is shown for the first time.
local function hookTable(list)
	local builder = list.tableBuilder
	if tables[list] or not builder then
		return
	end
	tables[list] = true
	local line = list:CreateTexture(nil, "BORDER")
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", list.HeaderContainer, "BOTTOMLEFT", SIDE, -2)
	line:SetPoint("TOPRIGHT", list.HeaderContainer, "BOTTOMRIGHT", 0, -2)
	Theme.Bind(line, paintLine)
	-- The headings change with what is shown.
	local function refreshHeadings()
		local some = false
		for _, header in ipairs({ list.HeaderContainer:GetChildren() }) do
			some = some or header:IsShown()
			if headings[header] then
				refreshArrow(header)
			else
				dressHeading(header)
			end
		end
		line:SetShown(some)
	end
	hooksecurefunc(builder, "Arrange", refreshHeadings)
	hooksecurefunc(builder, "ArrangeCells", refreshLine)
	refreshHeadings()
	for _, row in ipairs(builder.rows) do
		refreshLine(builder, row)
	end
end

local function dressRefresh(frame)
	Look.Words(frame.TotalQuantity, "onNightVariant", false, SMALL)
	Look.IconButton(frame.RefreshButton, "refresh", 18, 12)
end

local function dressList(list, top)
	panel(list, top)
	Look.HideInside(list.ScrollBox)
	Look.ScrollBar(list.ScrollBar)
	Look.Words(list.ResultsText, "onNightVariant")
	Look.Words(list.LoadingSpinner.SearchingText, "onNightVariant", false, T.Character.TITLE)
	dressRefresh(list.RefreshFrame)
	list:HookScript("OnShow", hookTable)
	hookTable(list)
end

-- ---------------------------------------------------------------------------
-- Categories, and the names beside your own auctions
-- ---------------------------------------------------------------------------

local entries = {}

local function dressEntry(row)
	local spot = CreateFrame("Frame", nil, row)
	-- The game gives these two new pictures each time, but never changes how strong they are.
	row.SelectedTexture:SetAlpha(0)
	row.HighlightTexture:SetAlpha(0)
	row.Lines:SetAlpha(0)
	local pill = Look.Shape(row, "nightContainer", ENTRY, "BACKGROUND", 1)
	pill:SetAllPoints(spot)
	Look.Press(row, Look.Light(row, ENTRY, spot))
	-- The game's line is lower than our letters.
	row.Text:SetHeight(TEXT + 2)
	entries[row] = { spot = spot, pill = pill }
end

local function refreshEntry(row, info)
	if not entries[row] then
		dressEntry(row)
	end
	local entry, left = entries[row], INDENT[info.type] or INDENT.category
	row.NormalTexture:SetAlpha(0)
	entry.pill:SetShown(info.selected == true)
	entry.spot:SetPoint("TOPLEFT", left, 0)
	entry.spot:SetPoint("BOTTOMRIGHT")
	row.Text:SetPoint("LEFT", left + 8, 0)
	local main = info.type == "category"
	-- The game's blue for its token stays.
	if not info.isToken then
		row:SetNormalFontObject(Look.Font((main or info.selected) and "onNight" or "onNightVariant", main and TEXT or SMALL))
	end
	row:SetHighlightFontObject(Look.Font("onNight", main and TEXT or SMALL))
end

local function dressCategories(list)
	panel(list, 0, -4)
	Look.HideInside(list.ScrollBox)
	Look.ScrollBar(list.ScrollBar)
	hooksecurefunc("AuctionHouseFilterButton_SetUp", refreshEntry)
	list.ScrollBox:ForEachFrame(refreshEntry)
end

local function dressSummary(row)
	local spot = spotOn(row, row, 5, 0, 0, 0)
	Look.Reuse(row.SelectedHighlight, "nightContainer", ENTRY, spot)
	row.SelectedHighlight:SetDrawLayer("BACKGROUND", 1)
	Look.Relight(row.HighlightTexture, ENTRY, spot)
	Look.Press(row, row.HighlightTexture)
	Look.Picture(row.Icon, row)
	row.IconBorder:SetTexture(nil)
	Look.Words(row.Text, "onNight", false, TEXT)
end

-- The picture and the words begin inside the pill.
local function placeSummary(row)
	row.Icon:SetPoint("LEFT", 11, 0)
	if not row.Icon:IsShown() then
		row.Text:SetPoint("LEFT", 13, 0)
	end
	row.Text:SetPoint("RIGHT", -8, 0)
end

-- ---------------------------------------------------------------------------
-- Pages
-- ---------------------------------------------------------------------------

local function dressSearch(bar)
	local star = bar.FavoritesSearchButton
	Look.IconButton(star, "star", 18)
	Look.Search(bar.SearchBox, HIGH, TEXT)
	Talk.Main(bar.SearchButton)
	bar.SearchButton:SetPoint("RIGHT", SIDE, 0)
	local filter = bar.FilterButton
	filter:SetHeight(HIGH)
	Look.Dropdown(filter)
	for _, key in ipairs({ "ClearFiltersButton", "ResetButton" }) do
		if filter[key] then
			filter[key]:SetSize(16, 16)
			Look.IconButton(filter[key], "close", TEXT)
			Look.Shape(filter[key], "nightLine", 8)
		end
	end
end

local function dressBuyout(frame)
	Talk.Main(frame.BuyoutButton)
end

-- The fields of the game reach under the button beside them, so both get their own places.
local function dressBid(frame, buyout)
	local amount, button = frame.BidAmount, frame.BidButton
	smallMoneyFields(amount)
	Talk.Side(button)
	button:ClearAllPoints()
	button:SetPoint("RIGHT", buyout.BuyoutButton, "LEFT", -GAP, 0)
	amount.copper:ClearAllPoints()
	amount.copper:SetPoint("RIGHT", button, "LEFT", -GAP, 0)
	amount.silver:ClearAllPoints()
	amount.silver:SetPoint("RIGHT", amount.copper, "LEFT", -FIELDS, 0)
	amount.gold:ClearAllPoints()
	amount.gold:SetPoint("RIGHT", amount.silver, "LEFT", -FIELDS, 0)
end

local function dressBack(button)
	Talk.Side(button)
	button:SetPoint("TOPLEFT", SIDE, -9)
end

-- One line of the pages to sell and buy: words at the left, a field or a price at the right.
local function dressControl(control)
	Look.Face(control.Label)
	Look.Calm(control.Label)
	Look.Face(control.LabelTitle)
	Look.Calm(control.LabelTitle)
	Look.Words(control.Subtext, "onNightVariant")
	if control.InputBox then
		field(control.InputBox, "night", 0, 0, 5)
		Talk.Side(control.MaxButton)
	end
	if control.MoneyInputFrame then
		moneyFields(control.MoneyInputFrame)
		Look.Words(control.PerItemPostfix, "onNightVariant")
		-- Red words are a price the game does not take.
		hooksecurefunc(control, "SetLabelColor", function()
			Look.Calm(control.Label)
			Look.Calm(control.LabelTitle)
		end)
	end
	if control.MoneyDisplayFrame then
		dressCoins(control.MoneyDisplayFrame)
	end
	local list = control.Dropdown
	if list then
		Look.Hide(list)
		Look.Shape(list, "night", ROW)
		Look.Press(list, Look.Light(list, ROW))
		Look.Words(list.Text, "onNight", false, TEXT)
		Look.Glyph(list, "arrow_drop_down", 18, "onNightVariant"):SetPoint("RIGHT", -4, 0)
	end
end

local CONTROLS = { "QuantityInput", "PriceInput", "SecondaryPriceInput", "Duration", "Deposit", "UnitPrice", "TotalPrice" }

local function dressControls(page)
	for _, key in ipairs(CONTROLS) do
		if page[key] then
			dressControl(page[key])
		end
	end
end

local function dressSell(page)
	local spot = panel(page)
	dressDisplay(page.ItemDisplay)
	dressControls(page)
	Talk.Main(page.PostButton)
	local C, label = T.Character, page.CreateAuctionLabel
	Look.Words(label, "onNightVariant", false, C.LEVEL)
	label:ClearAllPoints()
	label:SetPoint("LEFT", _G.AuctionHouseFrame, "TOPLEFT", C.WORDS, -37)
	local check = page.BuyoutModeCheckButton
	if check then
		Look.Check(check)
		Look.Words(check.Text, "onNightVariant", false, TEXT)
	end
	if page.DisabledOverlay then
		Look.Reuse(page.DisabledOverlay:GetRegions(), "night", C.PANEL, spot, 0.5)
	end
end

local function dressBuyGoods(page)
	dressBack(page.BackButton)
	local display = page.BuyDisplay
	panel(display)
	dressDisplay(display.ItemDisplay)
	dressControls(display)
	Talk.Main(display.BuyButton)
	dressList(page.ItemList)
end

local function dressBuyItem(page)
	dressBack(page.BackButton)
	dressDisplay(page.ItemDisplay, -2)
	dressList(page.ItemList, 6)
	dressBuyout(page.BuyoutFrame)
	-- The page reaches past the window's edge, and its list hangs on this frame.
	page.BuyoutFrame.BuyoutButton:SetPoint("RIGHT", 1 - T.Character.EDGE, 0)
	dressBid(page.BidFrame, page.BuyoutFrame)
end

-- The two tabs above your auctions.
local pills = {}

local function refreshTab(tab)
	if pills[tab] then
		local open = tab.LeftActive:IsShown()
		pills[tab]:SetShown(open)
		tab:SetNormalFontObject(Look.Font("onNightVariant", TEXT))
		tab:SetHighlightFontObject(Look.Font("onNight", TEXT))
		tab:SetDisabledFontObject(Look.Font(open and "onNight" or "nightFaint", TEXT))
		tab.Text:SetPoint("CENTER", tab, "CENTER", 0, 0)
	end
end

local function dressTab(tab)
	Look.Hide(tab)
	local spot = CreateFrame("Frame", nil, tab)
	spot:SetPoint("LEFT")
	spot:SetPoint("RIGHT")
	spot:SetHeight(PILL)
	pills[tab] = Look.Shape(tab, "nightContainer", PILL / 2)
	pills[tab]:SetAllPoints(spot)
	Look.Press(tab, Look.Light(tab, PILL / 2, spot))
	refreshTab(tab)
end

local function dressAuctions(page)
	for _, name in ipairs({ "PanelTemplates_SelectTab", "PanelTemplates_DeselectTab", "PanelTemplates_SetDisabledTabState" }) do
		hooksecurefunc(name, refreshTab)
	end
	dressTab(page.AuctionsTab)
	dressTab(page.BidsTab)
	page.AuctionsTab:ClearAllPoints()
	page.AuctionsTab:SetPoint("TOPLEFT", T.Character.WORDS - 5, 3)
	page.BidsTab:ClearAllPoints()
	page.BidsTab:SetPoint("LEFT", page.AuctionsTab, "RIGHT", SIDE, 0)
	Talk.Side(page.CancelAuctionButton)
	page.CancelAuctionButton:SetPoint("BOTTOMRIGHT", -T.Character.EDGE, -22)
	dressBuyout(page.BuyoutFrame)
	dressBid(page.BidFrame, page.BuyoutFrame)
	panel(page.SummaryList, 0, -4)
	Look.Rows(page.SummaryList, dressSummary, placeSummary)
	dressDisplay(page.ItemDisplay, END)
	dressList(page.AllAuctionsList, 1)
	dressList(page.BidsList, 1)
	dressList(page.ItemList, 6)
	dressList(page.CommoditiesList, 6)
end

-- The question before something is bought.
local function dressQuestion(dialog, window)
	Look.Hide(dialog.Border)
	local card = Look.Card(dialog, T.Character.RADIUS, dialog.Border, "nightRaised")
	-- The rest of the window dims behind a question.
	local scrim = HUD.Layer(dialog.Border)
	scrim:SetAllPoints(window)
	scrim:SetFrameLevel(max(0, card:GetFrameLevel() - 1))
	T.Controls.Shape(scrim, "scrim", T.Character.RADIUS):SetAlpha(SCRIM)
	Look.Words(dialog.ItemDisplay.ItemText, "onNight")
	dressCoins(dialog.PriceFrame)
	Talk.Main(dialog.BuyNowButton)
	Talk.Side(dialog.CancelButton)
	Talk.Main(dialog.OkayButton)
	Look.Face(dialog.TimeLeftText)
	hooksecurefunc(dialog.Notification, "SetNotificationText", function(note)
		Look.Face(note.Text)
		Look.Calm(note.Text)
	end)
	Look.Reuse(dialog.DarkOverlay:GetRegions(), "night", Talk.CARD, dialog.DarkOverlay, 0.8)
end

local function dressPosting(window)
	local bar = window.ProgressBar
	Look.Hide(window)
	Look.Card(window, T.Character.RADIUS)
	Look.Hide(bar, bar.Icon)
	Look.Picture(bar.Icon, bar)
	Talk.Fill(bar, bar:GetHeight() / 2, "nightRaised")
	Look.Words(bar.Text, "onNight")
	Look.IconButton(window.CancelButton, "close", 16, 12)
	-- The game sets the bar higher than what stands beside it, to suit its own picture.
	bar:ClearAllPoints()
	bar:SetPoint("CENTER", window, "CENTER", 3, 0)
	bar.Icon:ClearAllPoints()
	bar.Icon:SetPoint("RIGHT", bar, "LEFT", -10, 0)
	window.CancelButton:ClearAllPoints()
	window.CancelButton:SetPoint("LEFT", bar, "RIGHT", 2, 0)
end

local function dress()
	local window = _G.AuctionHouseFrame
	Talk.Bare(window, Talk.ABOVE)
	Look.Hide(window.MoneyFrameInset)
	window.MoneyFrameInset.NineSlice:SetAlpha(0)
	Look.Hide(window.MoneyFrameBorder)
	dressCoins(window.MoneyFrameBorder.MoneyFrame)
	Talk.Tabs(window, { window.BuyTab, window.SellTab, window.AuctionsTab })
	T.SafeCall(dressSearch, window.SearchBar)
	T.SafeCall(dressCategories, window.CategoriesList)
	T.SafeCall(dressList, window.BrowseResultsFrame.ItemList, 1)
	T.SafeCall(dressBuyGoods, window.CommoditiesBuyFrame)
	T.SafeCall(dressBuyItem, window.ItemBuyFrame)
	T.SafeCall(dressSell, window.ItemSellFrame)
	T.SafeCall(dressSell, window.CommoditiesSellFrame)
	T.SafeCall(dressList, window.ItemSellList)
	T.SafeCall(dressList, window.CommoditiesSellList)
	T.SafeCall(dressAuctions, window.AuctionsFrame)
	T.SafeCall(dressQuestion, window.BuyDialog, window)
	T.SafeCall(dressPosting, _G.AuctionHouseMultisellProgressFrame)
end

HUD.Part(function()
	if not (T.Settings.Get("auction.on") and T.Character) then
		return
	end
	EventUtil.ContinueOnAddOnLoaded("Blizzard_AuctionHouseUI", function()
		HUD.WhenSafe(dress)
	end)
end)
