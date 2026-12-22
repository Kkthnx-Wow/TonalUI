-- The game's merchant and trade windows, built like Blizzard_UIPanels_Game/Mainline.
-- client:merchant(goods, data): goods = { { name, icon, color, usable = false, poor = true } }, data = { sold, junk, pages }.
-- client:buyback(goods). client:trade(mine, theirs), client:accept(player, target).
return function(Fake, client, env, options)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets

	-- What SetItemButtonNormalTexture, -Slot- and -NameFrameVertexColor do in the game: opacity comes back.
	local function tint(item, v) env[item:GetName() .. "NameFrame"]:SetVertexColor(v, v, v, 1); item.SlotTexture:SetVertexColor(v, v, v, 1) end
	local function put(name, width, height, parent)
		local item = child(parent, "Frame", name, width, height)
		item.SlotTexture = at(pic(item, "EmptySlot", "BACKGROUND", 64, 64), "TOPLEFT", -13, 13)
		env[name .. "NameFrame"] = at(pic(item, "NameFrame", "BACKGROUND", 128, 78), "LEFT", item.SlotTexture, "RIGHT", -9, -10)
		item.Name = at(words(item, "", B.GOLD, 10), "LEFT", item.SlotTexture, "RIGHT", -5, 7)
		env[name .. "Name"] = item.Name
		item.ItemButton = at(B.item(item, name .. "ItemButton"), "TOPLEFT")
		return item
	end

	-- -------------------------------------------------------------- merchant
	local shop = B.window("MerchantFrame", 336, 444)
	env.BuybackBG = pic(shop, "Black", "BACKGROUND"); env.BuybackBG:Hide()
	env.MerchantFrameBottomLeftBorder = pic(shop, "BottomBorder", "BORDER", 256, 128)
	words(shop, "", B.GOLD, 10, "MerchantPageText")
	local filter = client.windowButton(shop, nil, 130, 25)
	at(filter, "TOPRIGHT", -8, -32)
	filter.Arrow, filter.Background = pic(filter, "arrow"), pic(filter, "back", "BACKGROUND")
	filter.Text = words(filter, "All", B.WHITE); filter.words = filter.Text
	shop.FilterDropdown = filter
	for i = 1, 12 do
		local item = put("MerchantItem" .. i, 153, 44, shop)
		if i == 1 then at(item, "TOPLEFT", 11, -69)
		elseif i % 2 == 0 then at(item, "TOPLEFT", env["MerchantItem" .. i - 1], "TOPRIGHT", 12, 0)
		else at(item, "TOPLEFT", env["MerchantItem" .. i - 2], "BOTTOMLEFT", 0, -8) end
		B.money(item, "MerchantItem" .. i .. "MoneyFrame")
	end
	local sold = put("MerchantBuyBackItem", 115, 37, shop)
	at(sold, "TOPLEFT", env.MerchantItem10, "BOTTOMLEFT", 30, -53)
	B.money(sold, "MerchantBuyBackItemMoneyFrame")
	for i, name in ipairs({ "MerchantSellAllJunkButton", "MerchantRepairAllButton", "MerchantRepairItemButton", "MerchantGuildBankRepairButton" }) do
		local b = at(client.windowButton(shop, name, 36, 36), "BOTTOMLEFT", 10 + 40 * i, 33)
		pic(b, "EmptySlot", "BACKGROUND")
		b.Icon = pic(b, "Tool" .. i, "BORDER")
	end
	at(B.arrow(shop, "MerchantPrevPageButton", "Prev"), "CENTER", shop, "BOTTOMLEFT", 25, 96)
	at(B.arrow(shop, "MerchantNextPageButton", "Next"), "CENTER", shop, "BOTTOMLEFT", 310, 96)
	B.inset(shop, "MerchantMoneyInset"); B.inset(shop, "MerchantExtraCurrencyInset")
	B.edge(shop, "MerchantMoneyBg"); B.edge(shop, "MerchantExtraCurrencyBg")
	B.money(shop, "MerchantMoneyFrame")
	local tabs = { B.tab(shop, "MerchantFrameTab1", "Merchant"), B.tab(shop, "MerchantFrameTab2", "Buyback") }

	env.MerchantFrameItem_UpdateQuality = function(item, color)
		item.Name:SetTextColor(unpack(color or B.GOLD))
		env.SetItemButtonQuality(item.ItemButton, color)
	end
	local function fill(item, good)
		local button = item.ItemButton
		button:SetShown(good ~= nil)
		env[item:GetName() .. "MoneyFrame"]:SetShown(good ~= nil)
		item.Name:SetText(good and good[1] or "")
		if not good then tint(item, 0.5); return end
		env.SetItemButtonTexture(button, good[2])
		env.SetMoneyFrameColor(item:GetName() .. "MoneyFrame", good.poor and "gray" or "white")
		env.MerchantFrameItem_UpdateQuality(item, good[3])
		local v = good.usable == false and 0 or 1
		tint(item, v == 0 and 0 or 0.5)
		button.icon:SetVertexColor(v == 0 and 0.9 or 1, v, v)
	end
	local data = {}
	env.MerchantFrame_Update = function()
		filter:SetShown(not data.noFilter)
		for i = 1, 12 do
			env["MerchantItem" .. i]:SetShown(i <= (data.back and 12 or 10))
			fill(env["MerchantItem" .. i], data.goods[i])
		end
		shop:SetTitle(data.back and "Buyback" or "Innkeeper")
		sold:SetShown(not data.back)
		if not data.back then fill(sold, data.sold) end
		env.BuybackBG:SetShown(data.back or false)
		env.MerchantSellAllJunkButton.Icon:SetDesaturated(not data.junk)
		env.MerchantSellAllJunkButton:SetEnabled(data.junk or false)
		env.MerchantPageText:SetShown(data.pages or false)
		env.MerchantPrevPageButton:SetShown(data.pages or false); env.MerchantNextPageButton:SetShown(data.pages or false)
	end
	local function open(goods, more, back)
		data = more or {}
		data.goods, data.back = goods, back
		shop:Show(); B.setTab(tabs, back and 2 or 1)
		env.MerchantFrame_Update()
		return shop
	end
	function client:merchant(goods, more) return open(goods, more, false) end
	function client:buyback(goods) return open(goods, nil, true) end

	-- ----------------------------------------------------------------- trade
	local trade = B.window("TradeFrame", 344, 446)
	for _, side in ipairs({ "Player", "Recipient" }) do
		local mine = side == "Player"
		for _, part in ipairs(mine and { "ItemsInset", "EnchantInset", "InputMoneyInset" } or { "ItemsInset", "EnchantInset", "MoneyInset" }) do B.inset(trade, "Trade" .. side .. part) end
		at(words(trade, side, B.GOLD, 12, "TradeFrame" .. side .. "NameText"), "TOPLEFT", mine and 60 or 220, -6)
		words(trade, "Will not be traded", B.GOLD, 10, "TradeFrame" .. side .. "EnchantText")
		for id = 1, 7 do
			local item = put("Trade" .. side .. "Item" .. id, 153, 45, trade)
			at(item, "TOPLEFT", mine and 10 or 178, -40 - 46 * id)
			if id == 7 then pic(item, "EnchantDrawing") end
		end
		local light = at(child(trade, "Frame", "TradeHighlight" .. side, 160, 280), "TOPLEFT", mine and 8 or 176, -80)
		for _ = 1, 3 do pic(light, "Glow") end
		pic(child(trade, "Frame", "TradeHighlight" .. side .. "Enchant", 160, 50), "Glow")
		light:Hide()
	end
	B.edge(trade, "TradeRecipientMoneyBg"); B.money(trade, "TradeRecipientMoneyFrame")
	local other = at(child(trade, "Frame", nil, 60, 60), "TOPLEFT", 168, 7)
	other.portrait, other.portraitFrame = at(pic(other, "OtherFace", "OVERLAY", 60, 60), "TOPLEFT", 5, -5), pic(other, "Metal", "OVERLAY")
	trade.RecipientOverlay = other
	B.button(trade, "TradeFrameTradeButton", "Trade", 85); B.button(trade, "TradeFrameCancelButton", "Cancel", 80)
	env.TradeFrameTradeButton.WarningIcon = pic(env.TradeFrameTradeButton, "Warning", "OVERLAY", 16, 16); env.TradeFrameTradeButton.WarningIcon:Hide()
	-- The game forbids it: whoever reads anything of it gets an error.
	env.TradePlayerInputMoneyFrame = setmetatable({}, { __index = function(_, key) error("forbidden: " .. tostring(key)) end, __newindex = function() error("forbidden") end })
	local offers = {}
	local function offer(side, id)
		local name, good = "Trade" .. side .. "Item" .. id, offers[side][id]
		env[name .. "Name"]:SetText(good and good[1] or "")
		env[name .. "Name"]:SetTextColor(unpack(good and good[3] or B.GOLD))
		env.SetItemButtonTexture(env[name .. "ItemButton"], good and good[2])
		env.SetItemButtonQuality(env[name .. "ItemButton"], good and good[3])
		tint(env[name], 1)
	end
	env.TradeFrame_UpdatePlayerItem = function(id) offer("Player", id) end
	env.TradeFrame_UpdateTargetItem = function(id) offer("Recipient", id) end
	function client:trade(mine, theirs)
		offers = { Player = mine, Recipient = theirs }
		trade:Show()
		for id = 1, 7 do env.TradeFrame_UpdatePlayerItem(id); env.TradeFrame_UpdateTargetItem(id) end
		return trade
	end
	function client:accept(player, target) env.TradeHighlightPlayer:SetShown(player); env.TradeHighlightRecipient:SetShown(target) end
	client:remember(before)
end
