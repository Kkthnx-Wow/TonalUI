-- The player's bags as data, for the inventory (Inventory/Store.lua). Not part of Fake.new:
-- a test calls it before it loads the addon, and it replaces the container functions.
-- client.held[bag] = { size, family, [slot] = { id, count, locked, enchant, suffix } }
-- client.known[id] = { name, quality, level, sell, class, subclass } for items the game has loaded;
-- any other ID is still on its way until client:arrive(id).
-- Changes send BAG_UPDATE for each bag touched and then BAG_UPDATE_DELAYED, as the game does.
return function(client)
	local env = client.env
	client.held = { [0] = { size = 16, family = 0 }, { size = 6, family = 1 }, { size = 0, family = 0 },
		{ size = 0, family = 0 }, { size = 0, family = 0 }, { size = 0, family = 0 }, [-1] = { size = 32, family = 0 } }
	client.known = {}
	-- client.classes[id] = Enum.ItemClass, which the game knows before the item is loaded.
	client.classes = {}
	env.IsAltKeyDown = function() return client.alt or false end
	env.IsControlKeyDown = function() return client.control or false end
	client.reads = 0

	local function link(item)
		return ("|cffffffff|Hitem:%d:%s:::::%s:%d:60:::::|h[Item %d]|h|r"):format(item.id, item.enchant or "",
			item.suffix or "", item.unique or 0, item.id)
	end
	local C = env.C_Container
	C.GetContainerNumSlots = function(bag) local b = client.held[bag]; return b and b.size or 0 end
	C.GetContainerNumFreeSlots = function(bag)
		local b = client.held[bag]
		if not b then return 0, nil end
		local free = 0
		for slot = 1, b.size do if not b[slot] then free = free + 1 end end
		return free, b.family
	end
	C.GetContainerItemInfo = function(bag, slot)
		client.reads = client.reads + 1
		local b = client.held[bag]
		local item = b and slot <= b.size and b[slot]
		if not item then return nil end
		local data = client.known[item.id]
		return { iconFileID = 1000 + item.id, stackCount = item.count or 1, isLocked = item.locked or false,
			quality = data and data.quality, isReadable = false, hasLoot = false, hyperlink = link(item),
			isFiltered = client.searching ~= nil and client.searching ~= "" and not (data and data.name or ""):lower():find(client.searching:lower(), 1, true),
			hasNoValue = false, itemID = item.id, isBound = item.bound or false, itemName = data and data.name or "" }
	end
	C.GetContainerItemQuestInfo = function(bag, slot)
		local b = client.held[bag]
		local item = b and b[slot] or {}
		return { isQuestItem = item.quest or false, questID = item.starts and 12 or nil, isActive = false }
	end
	C.GetContainerItemCooldown = function(bag, slot)
		local b = client.held[bag]
		local item = b and b[slot]
		if item and item.cooldown then return 100, item.cooldown, 1 end
		return 0, 0, 1
	end
	env.C_Item = env.C_Item or {}
	env.C_Item.GetItemInfoInstant = function(what)
		local id = tonumber(type(what) == "number" and what or what:match("item:(%d+)"))
		if not id then return nil end
		return id, "Type", "Sub", "", 1000 + id, client.classes[id] or 7, 0
	end
	env.C_Item.GetItemInfo = function(what)
		local id = tonumber(type(what) == "number" and what or what:match("item:(%d+)"))
		local d = id and client.known[id]
		if not d then return nil end
		return d.name, what, d.quality, d.level, 1, "Type", "Sub", d.stack or 20, "", 1000 + id, d.sell, d.class or client.classes[id] or 7, d.subclass or 0, 0, 0, nil, d.reagent or false
	end
	env.C_NewItems = { IsNewItem = function(bag, slot)
		local b = client.held[bag]
		return b and b[slot] and b[slot].new or false
	end }

	local function send(touched)
		for bag in pairs(touched) do client:event("BAG_UPDATE", bag) end
		client:event("BAG_UPDATE_DELAYED")
	end
	function client:arrive(id, data)
		self.known[id] = data or { name = "Item " .. id, quality = 1, level = 10, sell = 5 }
		self:event("GET_ITEM_INFO_RECEIVED", id, true)
	end
	function client:loot(bag, slot, id, count, extra)
		local item = { id = id, count = count }
		for k, v in pairs(extra or {}) do item[k] = v end
		self.held[bag][slot] = item
		send({ [bag] = true })
	end
	-- Moves a whole stack, or swaps two.
	function client:move(fromBag, fromSlot, toBag, toSlot)
		local a, b = self.held[fromBag], self.held[toBag]
		a[fromSlot], b[toSlot] = b[toSlot], a[fromSlot]
		send({ [fromBag] = true, [toBag] = true })
	end
	function client:split(bag, slot, toBag, toSlot, count)
		local item = self.held[bag][slot]
		item.count = item.count - count
		self.held[toBag][toSlot] = { id = item.id, count = count }
		send({ [bag] = true, [toBag] = true })
	end
	-- A bag of another size is put in a bag slot (its contents go elsewhere first, as in the game).
	function client:swapBag(bag, size, family)
		self.held[bag] = { size = size, family = family or 0 }
		self:event("BAG_CONTAINER_UPDATE")
		send({ [bag] = true })
	end
	function client:lock(bag, slot, on)
		self.held[bag][slot].locked = on
		self:event("ITEM_LOCK_CHANGED", bag, slot)
	end

	-- Picking up and putting down with the cursor. As in the game, both slots are locked until the server
	-- answers, client.latency seconds later. client.refuse(bag, slot, item) says that a slot does not take an
	-- item (it stays on the cursor), client.deaf that the server never moves anything.
	client.latency, client.moves = 0.1, {}
	env.SpellIsTargeting = env.SpellIsTargeting or function() return client.aiming or false end
	env.SOUNDKIT = env.SOUNDKIT or {}
	env.SOUNDKIT.IG_MAINMENU_OPTION = 852
	-- What the menu of a bag sets.
	env.Enum.BagSlotFlags = { DisableAutoSort = 0x1, ExcludeJunkSell = 0x40 }
	env.BAG_FILTER_IGNORE, env.BAG_FILTER_CLEANUP, env.SELL_ALL_JUNK_ITEMS_EXCLUDE_FLAG = "Ignore this bag", "Cleanup", "Sell Junk"
	client.bagFlags = {}
	C.GetBagSlotFlag = function(bag, flag) return client.bagFlags[bag .. ":" .. flag] or false end
	C.SetBagSlotFlag = function(bag, flag, on) client.bagFlags[bag .. ":" .. flag] = on end
	C.GetBackpackAutosortDisabled = function() return client.bagFlags.sort or false end
	C.SetBackpackAutosortDisabled = function(on) client.bagFlags.sort = on end
	C.GetBackpackSellJunkDisabled = function() return client.bagFlags.junk or false end
	C.SetBackpackSellJunkDisabled = function(on) client.bagFlags.junk = on end
	-- The game's sort: what is in the bags moves to the front, the highest ID first.
	-- client.sortLate: the answer comes later, as from the server.
	C.SortBags = function()
		client.sorts, client.sorted = (client.sorts or 0) + 1, true
		if client.sortLate then env.C_Timer.After(0.1, client.sortNow) else client.sortNow() end
	end
	function client.sortNow()
		local bag, list = client.held[0], {}
		for slot = 1, bag.size do list[#list + 1] = bag[slot]; bag[slot] = nil end
		table.sort(list, function(a, b) return a.id > b.id end)
		for slot, item in ipairs(list) do bag[slot] = item end
		send({ [0] = true })
	end
	C.GetContainerItemID = function(bag, slot)
		local b = client.held[bag]
		return b and slot <= b.size and b[slot] and b[slot].id or nil
	end
	C.GetContainerItemLink = function(bag, slot)
		local b = client.held[bag]
		return b and b[slot] and link(b[slot]) or nil
	end
	local onCursor
	local function same(a, b) return a and b and link(a) == link(b) end
	C.PickupContainerItem = function(bag, slot)
		local b = client.held[bag]
		if not onCursor then
			if b[slot] and not b[slot].locked then
				onCursor = { bag, slot }
				client.cursor, client.carried = "item", "item"
				b[slot].locked = true
			end
			return
		end
		local fromBag, from = client.held[onCursor[1]], onCursor[2]
		local item, there = fromBag[from], b[slot]
		if there and there.locked or client.refuse and client.refuse(bag, slot, item) then return end
		client.moves[#client.moves + 1] = ("%d:%d>%d:%d"):format(onCursor[1], from, bag, slot)
		local source = onCursor[1]
		onCursor, client.cursor, client.carried = nil, nil, nil
		if there then there.locked = true end
		env.C_Timer.After(client.latency, function()
			item.locked = false
			if there then there.locked = false end
			if client.deaf then return end
			-- What lies there now, which may have come after the click.
			there = b[slot]
			if same(item, there) then
				local most = client.known[item.id] and client.known[item.id].stack or 20
				local n = math.min(item.count or 1, most - (there.count or 1))
				there.count, item.count = (there.count or 1) + n, (item.count or 1) - n
				if item.count == 0 then fromBag[from] = nil end
			else
				fromBag[from], b[slot] = there, item
			end
			send({ [source] = true, [bag] = true })
		end)
	end
	env.ClearCursor = function()
		if onCursor then client.held[onCursor[1]][onCursor[2]].locked = false end
		onCursor, client.cursor, client.carried = nil, nil, nil
	end
	env.C_Item.GetItemFamily = function(what)
		local id = tonumber(type(what) == "number" and what or what:match("item:(%d+)"))
		return client.families and client.families[id] or 0
	end

	client.cooldowns, client.removed = {}, {}
	env.CooldownFrame_Set = function(cooldown, start, duration) client.cooldowns[cooldown] = duration end
	env.C_NewItems.RemoveNewItem = function(bag, slot)
		client.removed[#client.removed + 1] = bag .. ":" .. slot
		local item = client.held[bag] and client.held[bag][slot]
		if item then item.new = false end
	end
	env.C_ActionBar.ShouldShowKeyring = function() return true end
	env.CursorHasItem = function() return client.cursor ~= nil end
	env.PutItemInBackpack = function() client.backpacked = client.cursor; client.cursor = nil end

	-- The game's search (C_Container.SetItemSearch): it sends INVENTORY_SEARCH_UPDATE afterwards.
	env.C_Container.SetItemSearch = function(text)
		client.searching = text
		client:event("INVENTORY_SEARCH_UPDATE")
	end
	-- Bags 1-4 sit in inventory slots 31-34 on this client (bag + 30, ContainerIDToInventoryID).
	env.NUM_BAG_SLOTS, env.NUM_TOTAL_EQUIPPED_BAG_SLOTS = 4, 5
	env.C_Container.ContainerIDToInventoryID = function(bag) return bag + 30 end
	client.bagIcons = { [31] = 133639 }
	local oldTexture = env.GetInventoryItemTexture
	env.GetInventoryItemTexture = function(unit, id)
		if client.bagIcons[id] then return client.bagIcons[id] end
		return oldTexture and oldTexture(unit, id)
	end
	env.IsInventoryItemLocked = function() return false end
	env.NUM_TOTAL_BAG_FRAMES, env.KEYRING_CONTAINER = 5, -1
	env.PutItemInBag = function(id) client.bagged = id; client.cursor = nil end
	env.PickupBagFromSlot = function(id) client.cursor = "bag" .. id end
	env.SEARCH, env.BAG_CLEANUP_BAGS, env.EQUIP_CONTAINER, env.BACKPACK_TOOLTIP = "Search", "Clean Up Bags", "Equip Container", "Backpack"
	env.EQUIP_CONTAINER_REAGENT = "Equip Reagent Bag"
	env.SOUNDKIT = env.SOUNDKIT or {}
	env.SOUNDKIT.UI_BAG_SORTING_01 = 43937
	env.SOUNDKIT.IG_BACKPACK_OPEN, env.SOUNDKIT.IG_BACKPACK_CLOSE = 862, 863
	client.sounds = {}
	env.PlaySound = function(kit) client.sounds[#client.sounds + 1] = kit end
	env.GameTooltip_SetTitle = env.GameTooltip_SetTitle or function(tip, text) tip:AddLine(text) end
	if env.GameTooltip and not env.GameTooltip.SetInventoryItem then
		function env.GameTooltip:SetInventoryItem(unit, id)
			local icon = client.bagIcons[id]
			if icon then self:AddLine("Bag " .. id) end
			return icon ~= nil
		end
	end

	-- The currencies the player watches: client.watching[i] = { id, quantity }.
	client.watching = {}
	env.C_CurrencyInfo = {
		GetBackpackCurrencyInfo = function(i)
			local c = client.watching[i]
			if c then return { name = "Currency " .. c.id, quantity = c.quantity, iconFileID = 5000 + c.id, currencyTypesID = c.id } end
		end,
		GetCurrencyLink = function(id) return "currency:" .. id end,
		SetCurrencyBackpack = function() end,
		SetCurrencyBackpackByID = function(id, on)
			for i = #client.watching, 1, -1 do
				if client.watching[i].id == id and not on then table.remove(client.watching, i) end
			end
		end,
	}
	env.strlenutf8 = env.strlenutf8 or function(text) return select(2, text:gsub("[^\128-\191]", "")) end
	env.HandleModifiedItemClick = function(link) client.linked = link; return true end
	env.IsModifiedClick = function(action) return client.modified == action end
	if env.GameTooltip and not env.GameTooltip.SetBackpackToken then
		function env.GameTooltip:SetBackpackToken(i) client.tokenTip = i end
	end

	-- The game's open and close functions, as far as they show and hide its windows
	-- (ContainerFrame.lua:2150-2200). Its windows stay where they are put.
	env.NUM_CONTAINER_FRAMES = 7
	local function windows()
		local list = { env.ContainerFrameCombinedBags }
		for i = 1, 7 do list[#list + 1] = env["ContainerFrame" .. i] end
		return list
	end
	env.IsAnyBagOpen = function()
		for _, w in ipairs(windows()) do if w:IsShown() then return true end end
		return false
	end
	local function show(on) env.ContainerFrameCombinedBags:SetShown(on) end
	env.ToggleBackpack = function() show(not env.ContainerFrameCombinedBags:IsShown()) end
	env.ToggleBag = env.ToggleBackpack
	env.ToggleAllBags = env.ToggleBackpack
	env.OpenAllBags = function() if not env.IsAnyBagOpen() then show(true) end end
	env.OpenBackpack = function() show(true) end
	env.OpenBag = env.OpenBackpack
	env.CloseAllBags = function()
		local was = env.IsAnyBagOpen()
		for _, w in ipairs(windows()) do w:Hide() end
		return was
	end
	env.CloseBackpack = function() show(false) end
	env.CloseBag = env.CloseBackpack
	-- The world map takes the windows and gives them back (ContainerFrame.lua:137-161).
	env.ContainerFrame_SetFullScreenFrame = function(frame)
		for _, w in ipairs(windows()) do w:SetParent(frame) end
	end
	env.ContainerFrame_ClearFullScreenFrame = function()
		for _, w in ipairs(windows()) do w:SetParent(env.UIParent) end
	end
end
