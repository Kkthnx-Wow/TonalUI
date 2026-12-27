-- What Shell/Helpers.lua and shared profiles use: client.shop (cost, can, junk), client:shop_open(), client:invite(guid, roles).
return function(_, client, env)
	local shop = { cost = 0, can = true, junk = 0, repaired = 0, sold = 0 }
	client.shop = shop
	env.NUM_BAG_SLOTS = env.NUM_BAG_SLOTS or 4
	-- client.keepsJunk[bag]: its gray items are left out of the sale.
	client.keepsJunk = {}
	env.Enum.BagSlotFlags = rawget(env.Enum, "BagSlotFlags") or { DisableAutoSort = 0x1, ExcludeJunkSell = 0x40 }
	env.C_Container.GetBackpackSellJunkDisabled = env.C_Container.GetBackpackSellJunkDisabled or function() return client.keepsJunk[0] or false end
	env.C_Container.GetBagSlotFlag = env.C_Container.GetBagSlotFlag or function(bag) return client.keepsJunk[bag] or false end
	env.CanMerchantRepair = function() return shop.can end
	env.GetRepairAllCost = function() return shop.cost, shop.cost > 0 end
	env.RepairAllItems = function() shop.repaired = shop.repaired + 1 end
	env.C_MerchantFrame = env.C_MerchantFrame or {}
	env.C_MerchantFrame.IsSellAllJunkEnabled = function() return true end
	env.C_MerchantFrame.GetNumJunkItems = function() return shop.junk end
	env.C_MerchantFrame.SellAllJunkItems = function() shop.sold = shop.sold + shop.junk; shop.junk = 0 end
	env.C_CurrencyInfo = env.C_CurrencyInfo or {}
	env.C_CurrencyInfo.GetCoinTextureString = env.C_CurrencyInfo.GetCoinTextureString or function(amount) return amount .. "c" end

	client.known = {}
	env.C_FriendList.IsFriend = function(guid) return client.known[guid] == true end
	env.C_BattleNet.GetAccountInfoByGUID = function() return client.account end
	env.IsGuildMember = function() return false end
	function client:invite(guid, tank)
		self.accepted = self.accepted or 0
		local button = { IsEnabled = function() return true end, Click = function() self.accepted = self.accepted + 1 end }
		env.StaticPopup_FindVisible = function(which) return which == "PARTY_INVITE" and { GetButton1 = function() return button end } or nil end
		self:event("PARTY_INVITE_REQUEST", "Kess", tank or false, false, false, true, false, guid, false)
		self:settle()
	end

	-- Each step only marks the text, so that a wrong order shows.
	local kept = {}
	local function copy(value)
		if type(value) ~= "table" then return value end
		local out = {}
		for k, v in pairs(value) do out[k] = copy(v) end
		return out
	end
	local function strip(mark) return function(text) if text:sub(1, 1) ~= mark then error("bad data") end return text:sub(2) end end
	env.C_EncodingUtil = {
		SerializeCBOR = function(value) kept[#kept + 1] = copy(value); return "s" .. #kept end,
		DeserializeCBOR = function(text) return copy(kept[tonumber(strip("s")(text))]) end,
		CompressString = function(text) return "c" .. text end, DecompressString = strip("c"),
		EncodeBase64 = function(text) return "b" .. text end, DecodeBase64 = strip("b"),
	}

	env.ItemLocation = env.ItemLocation or {}
	env.ItemLocation.CreateFromEquipmentSlot = env.ItemLocation.CreateFromEquipmentSlot or function(_, slot) return { slot = slot } end
	env.C_Item = env.C_Item or {}
	client.itemLevels = {}
	env.C_Item.DoesItemExist = env.C_Item.DoesItemExist or function(place) return client.itemLevels[place.slot] ~= nil end
	env.C_Item.GetCurrentItemLevel = env.C_Item.GetCurrentItemLevel or function(place) return client.itemLevels[place.slot] end
end
