-- The auction house in our look.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function noErrors(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
end

local function role(T, text, name)
	local r, g, b = T.Theme.Color(name)
	local r2, g2, b2 = text:GetTextColor()
	near(r2, r, 0.01, name); near(g2, g, 0.01, name); near(b2, b, 0.01, name)
end

local function shape(frame, name)
	for _, part in ipairs(frame.children) do if part.role == name then return part end end
end
local function glyphs(frame)
	local found = {}
	for _, part in ipairs(frame.children) do if part.icon and part.units then found[#found + 1] = part end end
	return found
end

local function browse(name, gray, star, own)
	return { { 123456, gray = gray, own = own }, { name, "Icon1" }, { "37", gray = gray }, star or false }
end
local ROBE, SILK = { "Mageweave Robe", "Icon3", 3, true }, { "Silk Cloth", "Icon1", 1 }

test("auction: window, search, categories and money are ours", function()
	local client, T = start()
	local w, list = client:auction("browse", { rows = { browse("Silk Cloth") } })
	for _, part in ipairs({ w.NineSlice, w.Bg, w.MoneyFrameInset.NineSlice, w.CategoriesList.Background, list.Background }) do equal(part.alpha, 0) end
	-- Two panels, 8 apart and 8 from the sides of the window.
	local left, right = shape(w.CategoriesList.NineSlice, "nightRaised"), shape(list.NineSlice, "nightRaised")
	near(left:GetLeft() - w:GetLeft(), 8, 0.01); near(right:GetLeft() - left:GetRight(), 8, 0.01); near(w:GetRight() - right:GetRight(), 8, 0.01)
	near(left:GetTop(), right:GetTop(), 0.01); near(left:GetBottom(), right:GetBottom(), 0.01)
	near(w.SearchBar.SearchButton:GetRight(), right:GetRight(), 0.01)
	local coin = w.MoneyFrameBorder.MoneyFrame.GoldDisplay.Icon
	equal(coin.texture:find("Coin%-Gold") ~= nil, true); near(coin:GetWidth(), 12, 0.01)
	local rows = w.CategoriesList.ScrollBox.rows
	equal(shape(rows[4], "nightContainer"):IsShown(), true); equal(shape(rows[1], "nightContainer"):IsShown(), false)
	equal(rows[1].NormalTexture.alpha, 0); equal(rows[4].SelectedTexture.alpha, 0)
	role(T, rows[1].Text, "onNight"); role(T, rows[5].Text, "onNightVariant")
	-- The blue of the token says something.
	near(select(3, rows[9].Text:GetTextColor()), 1, 0.01)
	equal(rows[7].Text:GetLeft() > rows[5].Text:GetLeft(), true)
	noErrors(client)
end)

test("auction: a line keeps the game's prices, and the rest is ours", function()
	local client, T = start()
	local _, list = client:auction("browse", { rows = { browse("Silk Cloth", false, true, true), browse("Copper Bar", true) }, chosen = 1 })
	local one, two = unpack(list.ScrollBox.rows)
	equal(one.NormalTexture.alpha, 0)
	equal(one.SelectedHighlight:IsShown(), true); equal(one.SelectedHighlight.layer, "BACKGROUND"); equal(two.SelectedHighlight:IsShown(), false)
	local price, name, count, star = unpack(one.cells)
	equal(select(1, price.MoneyDisplay.GoldDisplay.Text:GetTextColor()), 1)
	near(select(1, two.cells[1].MoneyDisplay.GoldDisplay.Text:GetTextColor()), 0.5, 0.01)
	equal(price.Checkmark:IsShown(), true); equal(name.IconBorder.texture, nil)
	role(T, name.Text, "onNight"); role(T, count.Text, "onNight"); role(T, two.cells[3].Text, "onNightVariant")
	equal(name.Text:GetRight() <= count.Text:GetLeft(), true)
	local on, off = unpack(glyphs(star.FavoriteButton))
	equal(on:IsShown(), true); equal(off:IsShown(), false); equal(star.FavoriteButton.HighlightTexture.texture, nil)
	on, off = unpack(glyphs(two.cells[4].FavoriteButton))
	equal(on:IsShown(), false); equal(off:IsShown(), false)
	-- The pointer on the line shows an empty star.
	two.cells[4].FavoriteButton.NormalTexture:SetAtlas("auctionhouse-icon-favorite-off")
	equal(off:IsShown(), true)
	noErrors(client)
end)

test("auction: lines are filled again without new parts", function()
	local client, T = start()
	local _, list = client:auction("browse", { rows = { browse("Silk Cloth"), browse("Copper Bar", true, true) }, chosen = 1 })
	local one, two = unpack(list.ScrollBox.rows)
	local before = #client.widgets
	for _ = 1, 3 do
		list:fill({ browse("Copper Bar", true, true), browse("Silk Cloth") }, 2)
	end
	equal(#client.widgets, before)
	role(T, one.cells[3].Text, "onNightVariant"); role(T, two.cells[3].Text, "onNight")
	equal(glyphs(one.cells[4].FavoriteButton)[1]:IsShown(), true); equal(glyphs(two.cells[4].FavoriteButton)[1]:IsShown(), false)
	equal(two.SelectedHighlight:IsShown(), true); equal(one.SelectedHighlight:IsShown(), false)
	-- A red text says something, and is ours again when the line shows another item.
	local red = browse("Silk Cloth"); red[3] = { "3", red = true }
	list:fill({ red }); near(select(2, one.cells[3].Text:GetTextColor()), 0.1, 0.01)
	list:fill({ browse("Silk Cloth") }); role(T, one.cells[3].Text, "onNight")
	noErrors(client)
end)

test("auction: headings show what the list is sorted by", function()
	local client = start()
	local _, list = client:auction("browse", { rows = {} })
	local price, name, count = unpack(list.tableBuilder.heads)
	equal(price.Left.alpha, 0); equal(price.Arrow.alpha, 0)
	equal(glyphs(price)[1]:IsShown(), true); equal(glyphs(price)[1].icon, "arrow_upward"); equal(glyphs(name)[1]:IsShown(), false)
	local states = client.env.AuctionHouseSortOrderState
	price:SetArrowState(states.PrimaryReversed); equal(glyphs(price)[1].icon, "arrow_downward")
	price:SetArrowState(states.None); equal(glyphs(price)[1]:IsShown(), false)
	name:SetArrowState(states.PrimarySorted); equal(glyphs(name)[1]:IsShown(), true); equal(glyphs(count)[1]:IsShown(), false)
	list.sorted = 1; list.tableBuilder:Arrange()
	equal(glyphs(price)[1]:IsShown(), true); equal(glyphs(name)[1]:IsShown(), false); equal(#glyphs(price), 1)
	noErrors(client)
end)

test("auction: the page of an item, its color and the fields for a bid", function()
	local client, T = start()
	local w = client:auction("item", { rows = { { { 9000 }, { 12345 }, { "" }, true, { "Short", gray = true } } }, item = ROBE })
	local page = w.ItemBuyFrame
	local button = page.ItemDisplay.ItemButton
	local ring
	for _, part in ipairs(button.children) do if part.layer == "OVERLAY" and part.sub == 3 then ring = part end end
	equal(ring:IsShown(), true); equal(button.IconBorder.alpha, 0)
	-- The game's picture of the border is blue itself, so its own color is white.
	near(ring.painted[3], 0.87, 0.01); near(ring.painted[1], 0, 0.01)
	equal(button.Icon.mask ~= nil and button.Icon.mask ~= button.CircleMask, true)
	equal(glyphs(page.ItemDisplay.FavoriteButton)[1]:IsShown(), true)
	-- From the right: buy, bid, and three fields, all with room between them.
	local amount, bid, buy = page.BidFrame.BidAmount, page.BidFrame.BidButton, page.BuyoutFrame.BuyoutButton
	near(buy:GetLeft() - bid:GetRight(), 8, 0.01); equal(amount.copper:GetRight() < bid:GetLeft(), true); equal(amount.silver:GetRight() < amount.copper:GetLeft(), true); equal(amount.gold:GetRight() < amount.silver:GetLeft(), true)
	near(w:GetRight() - buy:GetRight(), 8, 0.01)
	near(buy:GetTop(), bid:GetTop(), 0.01); near(amount.copper:GetTop() - amount.copper:GetBottom(), 20, 0.01)
	equal(amount.gold.texture.alpha, 1); role(T, amount.gold, "onNight")
	noErrors(client)
end)

test("auction: pages that measure what lies in them get no parts of ours", function()
	local client, T = start()
	local w = client:auction("sell", {})
	local sell = w.ItemSellFrame
	equal(#sell.children, sell.own); equal(#w.CommoditiesSellFrame.children, w.CommoditiesSellFrame.own); equal(#w.CommoditiesBuyFrame.BuyDisplay.children, w.CommoditiesBuyFrame.BuyDisplay.own)
	equal(sell.CreateAuctionTabLeft.alpha, 0); equal(sell.NineSlice.alpha, 1); equal(shape(sell.NineSlice, "nightRaised") ~= nil, true)
	-- An empty place shows a plus until an item lies in it.
	local button = sell.ItemDisplay.ItemButton
	equal(button.EmptyBackground.alpha, 0); equal(glyphs(button)[1]:IsShown(), true)
	client:auction("sell", { item = ROBE }); equal(glyphs(button)[1]:IsShown(), false)
	client:auction("sell", {}); equal(glyphs(button)[1]:IsShown(), true)
	-- Red words are a price that is not taken, and turn quiet again.
	local label = sell.PriceInput.Label
	role(T, label, "onNightVariant")
	sell.PriceInput:SetLabelColor({ 1, 0.1, 0.1 }); near(select(2, label:GetTextColor()), 0.1, 0.01)
	sell.PriceInput:SetLabelColor({ 1, 0.82, 0 }); role(T, label, "onNightVariant")
	equal(sell.PriceInput.MoneyInputFrame.GoldBox.Icon.alpha, 1)
	client:auction("goods", { item = SILK, rows = { { { 4200 }, { "20" } } } })
	noErrors(client)
end)

test("auction: your auctions, bids and the two tabs", function()
	local client, T = start()
	local items = { { "All Auctions" }, { "Silk Cloth", "Icon1" } }
	local w = client:auction("mine", { rows = { { { "Silk Cloth", "Icon1" }, { 90 }, { 120 }, { "23h", gray = true } } }, items = items, open = 2 })
	local page = w.AuctionsFrame
	equal(shape(page.AuctionsTab, "nightContainer"):IsShown(), true); equal(shape(page.BidsTab, "nightContainer"):IsShown(), false)
	local all, silk = unpack(page.SummaryList.ScrollBox.rows)
	role(T, all.Text, "onNight"); equal(silk.SelectedHighlight:IsShown(), true); equal(silk.IconBorder.texture, nil)
	equal(silk.Text:GetLeft() > silk.Icon:GetRight(), true)
	near(w:GetRight() - page.CancelAuctionButton:GetRight(), 8, 0.01)
	client:auction("bids", { items = items })
	equal(shape(page.AuctionsTab, "nightContainer"):IsShown(), false); equal(shape(page.BidsTab, "nightContainer"):IsShown(), true)
	equal(silk.SelectedHighlight:IsShown(), false)
	noErrors(client)
end)

test("auction: the question before buying, and the bar while posting", function()
	local client, T = start()
	local w = client:auction("ask", { rows = { browse("Silk Cloth") } })
	local ask = w.BuyDialog
	equal(ask.Border.children[1].alpha, 0); role(T, ask.ItemDisplay.ItemText, "onNight")
	ask.Notification:SetNotificationText("The price has changed", { "Game", 12, { 1, 0.82, 0 } }); role(T, ask.Notification.Text, "onNightVariant")
	near(select(1, ask.TimeLeftText:GetTextColor()), 1, 0.01)
	local bar = client:posting(7)
	equal(bar.Fill.alpha, 0); equal(bar.ProgressBar.Icon.alpha, 1); equal(bar.ProgressBar:GetStatusBarTexture().alpha, 1)
	noErrors(client)
end)

test("auction: what dims the window has the corners of the window at every scale, and lies below the question", function()
	local client, T = start({ set = { ["size.scale"] = 1.4 } })
	local w = client:auction("ask", { rows = { browse("Silk Cloth") } })
	local border, corners, scrim, card = w.BuyDialog.Border
	local function round(part) return part.slice * part:GetScale() end
	for _, part in ipairs(w.children) do
		if part.isFrame and part.shape and shape(part, "night") then corners = shape(part, "night") end
	end
	for _, part in ipairs(border.children) do
		if part.isFrame and shape(part, "scrim") then scrim = part elseif part.isFrame and part.shadow then card = part end
	end
	for _, scale in ipairs({ 1.4, 0.8, 1 }) do
		T.Settings.Set("size.scale", scale)
		near(round(shape(scrim, "scrim")), round(corners), 0.001, "at " .. scale)
	end
	assert(scrim:GetFrameLevel() < card.shadow:GetFrameLevel(), "the shadow of the question lies above")
	noErrors(client)
end)

test("auction: opened for the first time in combat, it waits", function()
	local client, T = start()
	client.combat = true
	client.env.InCombatLockdown = function() return client.combat end
	local w, list = client:auction("browse", { rows = { browse("Silk Cloth") }, chosen = 1 })
	equal(w.NineSlice.alpha, 1); equal(list.ScrollBox.rows[1].NormalTexture.alpha, 1)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	-- What was filled before is dressed as well.
	equal(w.NineSlice.alpha, 0); equal(list.ScrollBox.rows[1].NormalTexture.alpha, 0); role(T, list.ScrollBox.rows[1].cells[2].Text, "onNight")
	equal(shape(w.CategoriesList.ScrollBox.rows[4], "nightContainer"):IsShown(), true); equal(shape(w.CategoriesList.ScrollBox.rows[1], "nightContainer"):IsShown(), false)
	noErrors(client)
end)

test("auction: switched off, it stays as it is", function()
	local client = start({ set = { ["auction.on"] = false } })
	local w, list = client:auction("browse", { rows = { browse("Silk Cloth") } })
	equal(w.NineSlice.alpha, 1); equal(list.ScrollBox.rows[1].NormalTexture.alpha, 1); equal(w.SearchBar.SearchButton.Left.alpha, 1)
	noErrors(client)
end)
