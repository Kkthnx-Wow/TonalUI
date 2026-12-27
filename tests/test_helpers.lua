-- What TonalUI does by itself, and profiles as text.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = { version = 1, profiles = { Default = set or {} } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

test("a merchant repairs and buys gray items only when wanted, and not with Shift", function()
	local client, T, env = start()
	client.shop.cost, client.shop.junk = 100, 3
	env.GetMoney = function() return 500 end
	client:event("MERCHANT_SHOW")
	equal(client.shop.repaired, 0)
	equal(client.shop.sold, 0)
	T.Settings.Set("auto.repair", true)
	T.Settings.Set("auto.junk", true)
	env.IsShiftKeyDown = function() return true end
	client:event("MERCHANT_SHOW")
	equal(client.shop.repaired, 0)
	env.IsShiftKeyDown = function() return false end
	client:event("MERCHANT_SHOW")
	equal(client.shop.repaired, 1)
	equal(client.shop.sold, 3)
	client.shop.cost = 900
	client:event("MERCHANT_SHOW")
	equal(client.shop.repaired, 1, "no money")
	equal(client.errors[1], nil)
end)

test("gray items stay when one of them is a favorite", function()
	local client, T, env = start({ ["auto.junk"] = true })
	client.shop.junk = 2
	env.Enum.ItemQuality = { Poor = 0 }
	env.C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end
	env.C_Container.GetContainerItemInfo = function(_, slot) return slot == 2 and { quality = 0, hyperlink = "|Hitem:32::::::::|h[Tooth]|h" } or nil end
	local record = { key = T.Inventory.Store.Key("|Hitem:32::::::::|h[Tooth]|h") }
	T.Inventory.Rules.NextMark(record)
	client:event("MERCHANT_SHOW")
	equal(client.shop.sold, 0)
	T.Inventory.Rules.NextMark(record)
	client:event("MERCHANT_SHOW")
	equal(client.shop.sold, 2, "marked as junk")
	equal(client.errors[1], nil)
end)

test("a favorite in a bag that is left out of the sale does not stop it", function()
	local client, T, env = start({ ["auto.junk"] = true })
	client.shop.junk = 2
	env.Enum.ItemQuality = { Poor = 0 }
	env.C_Container.GetContainerNumSlots = function(bag) return bag == 1 and 1 or 0 end
	env.C_Container.GetContainerItemInfo = function() return { quality = 0, hyperlink = "|Hitem:32::::::::|h[Tooth]|h" } end
	T.Inventory.Rules.NextMark({ key = T.Inventory.Store.Key("|Hitem:32::::::::|h[Tooth]|h") })
	client:event("MERCHANT_SHOW")
	equal(client.shop.sold, 0)
	env.C_Container.GetBagSlotFlag = function(bag, flag) return bag == 1 and flag == env.Enum.BagSlotFlags.ExcludeJunkSell end
	client:event("MERCHANT_SHOW")
	equal(client.shop.sold, 2)
	equal(client.errors[1], nil)
end)

test("a repair waits for the money of the gray items", function()
	local client, _, env = start({ ["auto.junk"] = true, ["auto.repair"] = true })
	local money = 50
	env.GetMoney = function() return money end
	client.shop.cost, client.shop.junk = 100, 3
	client:event("MERCHANT_SHOW")
	equal(client.shop.repaired, 0)
	money = 80
	client:event("PLAYER_MONEY")
	equal(client.shop.repaired, 0)
	money = 120
	client:event("PLAYER_MONEY")
	equal(client.shop.repaired, 1)
	client:event("PLAYER_MONEY")
	client:settle()
	equal(client.shop.repaired, 1, "once")
	-- Away from the merchant nothing is left waiting.
	money, client.shop.junk = 50, 3
	client:event("MERCHANT_SHOW")
	client:event("MERCHANT_CLOSED")
	money = 500
	client:event("PLAYER_MONEY")
	client:settle()
	equal(client.shop.repaired, 1)
	equal(client.errors[1], nil)
end)

test("invitations: from friends, without a role to choose, not twice from the same", function()
	local client, T = start({ ["auto.invite"] = true })
	client:invite("Player-1")
	equal(client.accepted, 0, "a stranger")
	client.known["Player-1"] = true
	client:invite("Player-1", true)
	equal(client.accepted, 0, "asks for a role")
	client:invite(Fake.hide("Player-1"))
	equal(client.accepted, 0, "hidden")
	client:invite("Player-1")
	equal(client.accepted, 1)
	client:event("GROUP_ROSTER_UPDATE")
	client:invite("Player-1")
	equal(client.accepted, 1, "again after leaving")
	client.account = { isFriend = false }
	client:invite("Player-3")
	equal(client.accepted, 1, "an account that is no friend")
	client.account = { isFriend = true }
	client:invite("Player-3")
	equal(client.accepted, 2, "a Battle.net friend")
	T.Settings.Set("auto.invite", false)
	client.known["Player-2"] = true
	client:invite("Player-2")
	equal(client.accepted, 2)
	equal(client.errors[1], nil)
end)

test("errors stay away in combat and come back after it", function()
	local client, T, env = start({ ["auto.quiet"] = true })
	local heard = true
	env.UIErrorsFrame = env.UIErrorsFrame or {}
	env.UIErrorsFrame.UnregisterEvent = function(_, event) if event == "UI_ERROR_MESSAGE" then heard = false end end
	env.UIErrorsFrame.RegisterEvent = function(_, event) if event == "UI_ERROR_MESSAGE" then heard = true end end
	client.combat = true
	client:event("PLAYER_REGEN_DISABLED")
	equal(heard, false)
	T.Settings.Set("auto.quiet", false)
	equal(heard, true, "turned off in combat")
	T.Settings.Set("auto.quiet", true)
	equal(heard, false)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(heard, true)
	equal(client.errors[1], nil)
end)

test("a profile goes out as text and comes back, and nothing foreign with it", function()
	local client, T, env = start({ ["plate.width"] = 200, ["place.player"] = "CENTER 10.00 -20.50" })
	local text = T.Settings.Export()
	equal(T.Settings.Import("Copy", text), true)
	equal(T.Settings.Import("Copy", text), false, "the name is taken")
	T.Settings.Switch("Copy")
	equal(T.Settings.Get("plate.width"), 200)
	equal((select(3, T.Settings.Position("player"))), -20.5)
	equal(T.Settings.Import("Bad", "hello"), false)
	equal(T.Settings.Import("Bad", "TonalUI1:rubbish"), false)
	equal(T.Settings.Has("Bad"), false)
	local code = env.C_EncodingUtil
	local odd = "TonalUI1:" .. code.EncodeBase64(code.CompressString(code.SerializeCBOR({ ["plate.width"] = "|cffff0000", ["no.such"] = 1, [3] = true, ["auto.junk"] = true, ["place.x"] = "CENTER /run 1", ["theme.dark"] = false })))
	equal(T.Settings.Import("Odd", odd), true)
	local taken, n = env.TonalUIDB.profiles.Odd, 0
	for _ in pairs(taken) do n = n + 1 end
	equal(n, 1)
	equal(taken["theme.dark"], false)
	equal(client.errors[1], nil)
end)

test("errors stay away after a reload in a fight", function()
	local client = Fake.new({ saved = { version = 1, profiles = { Default = { ["auto.quiet"] = true } } } })
	local heard = true
	client:loadAll()
	client.env.UIErrorsFrame = client.env.UIErrorsFrame or {}
	client.env.UIErrorsFrame.UnregisterEvent = function(_, event) if event == "UI_ERROR_MESSAGE" then heard = false end end
	client.env.UIErrorsFrame.RegisterEvent = function(_, event) if event == "UI_ERROR_MESSAGE" then heard = true end end
	client.combat = true
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	equal(heard, false)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(heard, true)
end)
