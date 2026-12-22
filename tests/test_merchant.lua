-- The merchant and the trade window in our look.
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

local function role(T, text, name, label)
	local r, g, b = T.Theme.Color(name)
	local r2, g2, b2 = text:GetTextColor()
	near(r2, r, 0.01, label); near(g2, g, 0.01, label); near(b2, b, 0.01, label)
end

local function color(text, r, g, b)
	local r2, g2, b2 = text:GetTextColor()
	near(r2, r, 0.01); near(g2, g, 0.01); near(b2, b, 0.01)
end

-- A part of ours on a frame: by its color role, or by a word in its picture.
local function shape(frame, name)
	for _, part in ipairs(frame.children) do if part.role == name then return part end end
end
local function picture(frame, word)
	for _, part in ipairs(frame.children) do
		if part.kind == "Texture" and not (frame.GetCheckedTexture and part == frame:GetCheckedTexture()) and tostring(part.texture):find(word) then return part end
	end
end

local BLUE, GREEN = { 0, 0.44, 0.87 }, { 0.12, 1, 0 }
local GOODS = { { "Sword", "Sword", BLUE }, { "Bread", "Bread", nil, poor = true }, { "Plate", "Plate", GREEN, usable = false } }

test("merchant: cards for the goods, rings, and the game's warnings stay", function()
	local client, T, env = start()
	local w = client:merchant(GOODS, { sold = { "Dagger", "Dagger", GREEN }, pages = true })
	for _, part in ipairs({ w.NineSlice, w.Bg, w.Inset.Bg, env.MerchantFrameBottomLeftBorder, env.BuybackBG, env.MerchantMoneyInset.NineSlice }) do equal(part.alpha, 0) end
	local one, two, three, four = env.MerchantItem1, env.MerchantItem2, env.MerchantItem3, env.MerchantItem4
	equal(shape(one, "night"):IsShown(), true); equal(shape(four, "night"):IsShown(), false)
	equal(one.SlotTexture.texture, nil); equal(env.MerchantItem1NameFrame.texture, nil)
	equal(picture(one.ItemButton, "Ring"):IsShown(), true); equal(one.ItemButton.IconBorder.alpha, 0)
	color(one.Name, unpack(BLUE)); role(T, two.Name, "onNightVariant")
	color(env.MerchantItem2MoneyFrame.GoldButton.words, 0.5, 0.5, 0.5); role(T, env.MerchantItem1MoneyFrame.GoldButton.words, "onNight")
	near(select(2, three.ItemButton.icon:GetVertexColor()), 0, 0.01)
	-- Both columns stand in the middle of the panel.
	near(one:GetLeft() - w:GetLeft(), w:GetRight() - two:GetRight(), 0.6)
	color(env.MerchantBuyBackItem.Name, unpack(GREEN))
	equal(shape(env.MerchantBuyBackItem, "night"):IsShown(), true)
	-- The next page.
	client:merchant({ { "Potion", "Potion" } }, { junk = true, noFilter = true })
	equal(shape(two, "night"):IsShown(), false); role(T, one.Name, "onNightVariant")
	equal(shape(env.MerchantBuyBackItem, "night"):IsShown(), false)
	equal(env.MerchantSellAllJunkButton.Icon.alpha ~= 0, true)
	noErrors(client)
end)

test("merchant: the buyback page and its tab", function()
	local client, _, env = start()
	client:merchant(GOODS)
	local first, second = env.MerchantFrameTab1, env.MerchantFrameTab2
	equal(shape(first, "nightContainer"):IsShown(), true); equal(shape(second, "nightContainer"):IsShown(), false)
	client:buyback({ GOODS[1] })
	equal(shape(first, "nightContainer"):IsShown(), false); equal(shape(second, "nightContainer"):IsShown(), true)
	for _, tab in ipairs({ first, second }) do for _, key in ipairs({ "Left", "MiddleActive" }) do equal(tab[key].alpha, 0) end end
	equal(first:GetTop() < env.MerchantFrame:GetBottom(), true)
	equal(env.MerchantItem12:IsShown(), true); equal(shape(env.MerchantItem12, "night"):IsShown(), false)
	noErrors(client)
end)

test("trade: two sides, rings, and a line around who has accepted", function()
	local client, T, env = start()
	local w = client:trade({ { "Sword", "Sword", BLUE } }, { [2] = { "Bread", "Bread" } })
	equal(w.NineSlice.alpha, 0); equal(env.TradePlayerItemsInset.NineSlice.alpha, 0); equal(w.RecipientOverlay.portraitFrame.alpha, 0)
	equal(picture(env.TradePlayerItem1ItemButton, "Ring"):IsShown(), true)
	color(env.TradePlayerItem1Name, unpack(BLUE)); role(T, env.TradeRecipientItem2Name, "onNightVariant")
	equal(env.TradePlayerItem1.SlotTexture.texture, nil)
	local ring = shape(env.TradeHighlightPlayer, "nightPrimary")
	equal(ring:IsVisible(), false)
	client:accept(true, false)
	equal(ring:IsVisible(), true); equal(shape(env.TradeHighlightRecipient, "nightPrimary"):IsVisible(), false)
	equal(env.TradeFrameTradeButton.WarningIcon.alpha, 1); equal(env.TradeFrameTradeButton.WarningIcon:IsShown(), false)
	-- Names stay on their own side.
	equal(env.TradeFramePlayerNameText:GetLeft() < env.TradeFrameRecipientNameText:GetLeft(), true)
	client:trade({}, {})
	equal(picture(env.TradePlayerItem1ItemButton, "Ring"):IsShown(), false)
	noErrors(client)
end)

test("merchant: switched off, the game's windows stay as they are", function()
	local client, _, env = start({ set = { ["merchant.on"] = false } })
	local w = client:merchant(GOODS)
	equal(w.NineSlice.alpha ~= 0, true); equal(env.MerchantItem1.SlotTexture.texture, "EmptySlot")
	equal(client:trade({}, {}).NineSlice.alpha ~= 0, true)
	noErrors(client)
end)
