--[[-----------------------------------------------------------------------------
	The inventory's data: one record per bag slot, read from the game and kept up to date.
	A bag that changed is marked dirty, and all dirty bags are read once per batch of events
	(BAG_UPDATE_DELAYED, or the next frame). Only slots that differ from their last record are
	handed on, in "InventoryChanged". Nothing here draws, and nothing reads the container API
	but this file.

	A record is the place (bag, slot) and what lies there: the item's identity (item ID with
	enchant and suffix, `key`), its link, count, lock and the rest. An empty slot keeps its record
	with `key` nil. Values the game did not give stay nil, never zero.

	Item data that does not change (name, level, class, sell price) is in a bounded cache, keyed
	by identity. Until the game has loaded an item, the cache has only what GetItemInfoInstant
	tells, with `loaded` false; "InventoryItemsLoaded" names the items that came in since.
-----------------------------------------------------------------------------]]

local _, T = ...

local pairs, ipairs, next, type, wipe = pairs, ipairs, next, type, wipe
local match = string.match
local C_Container, C_Item, C_NewItems, C_Timer = C_Container, C_Item, C_NewItems, C_Timer

local Inventory = T.Inventory or {}
T.Inventory = Inventory
local Store = {}
Inventory.Store = Store

-- The bags of the player in the order they are shown: backpack, bags, reagent bag, keyring.
-- On Forever the keyring is bag -1 and the bank's bags are 6-14 (docs/inventory/research).
Store.BAGS = { 0, 1, 2, 3, 4, 5, -1 }
Store.KEYRING = -1
-- How many items the cache holds before the oldest go. To be set from measurement (design,
-- phase 8); a few thousand is the expected size.
Store.CACHE = 4000

local bags = {}       -- bag -> { size, family, [slot] = record }
local dirty = {}      -- bag -> true
local wanted = false  -- false while no view needs the records: dirty bags then wait
local started = false
local pending = false -- a flush on the next frame is already asked for
local flushing = false -- listeners are hearing a flush; another waits until they are done
local changed = {}    -- records handed on by the last flush
local resized = {}    -- bags whose size or family changed in the last flush

-- ---------------------------------------------------------------------------
-- Identity
-- ---------------------------------------------------------------------------

-- "item:ID:enchant:gem1:gem2:gem3:gem4:suffix:unique:..." -> "ID:enchant:suffix". The unique
-- number differs between two copies of one item, so it is left out; ID, enchant and suffix
-- make the item what it is. nil for anything that is not an item link.
function Store.Key(link)
	if type(link) ~= "string" then return nil end
	local id, enchant, suffix = match(link, "item:(%-?%d+):(%-?%d*):%-?%d*:%-?%d*:%-?%d*:%-?%d*:(%-?%d*)")
	if not id then
		id = match(link, "item:(%-?%d+)")
		if not id then return nil end
		return id .. "::"
	end
	if enchant == "0" then enchant = "" end
	if suffix == "0" then suffix = "" end
	return id .. ":" .. enchant .. ":" .. suffix
end

-- ---------------------------------------------------------------------------
-- Item cache
-- ---------------------------------------------------------------------------

local cache = {}      -- key -> item
local order = {}      -- keys in the order they came, a ring of Store.CACHE places
local oldest, count = 1, 0
local cap             -- Store.CACHE as it was when the first item came
local waiting = {}    -- item ID -> { key = true } that are not loaded yet
local arrived = {}    -- item ID -> true, loaded since the last "InventoryItemsLoaded"
local arriving = false
local unsure = {}     -- item ID -> true for slots read without a quality: read them again on arrival

local function fill(item, link)
	local name, _, quality, level, _, _, _, stack, equip, icon, sell, class, subclass, bind, _, _, reagent = C_Item.GetItemInfo(link)
	if not name then return false end
	item.name, item.quality, item.level, item.stack = name, quality, level, stack
	item.equip, item.icon, item.sell, item.class, item.subclass, item.bind = equip, icon, sell, class, subclass, bind
	-- What the reagent bag takes.
	item.reagent = reagent or false
	item.loaded = true
	return true
end

local function wait(item)
	local list = waiting[item.id]
	if not list then
		list = {}
		waiting[item.id] = list
	end
	list[item.key] = true
end

local function remember(key)
	cap = cap or Store.CACHE
	if count >= cap then
		local old = order[oldest]
		local item = old and cache[old]
		if item then
			cache[old] = nil
			local list = waiting[item.id]
			if list then
				list[old] = nil
				if not next(list) then waiting[item.id] = nil end
			end
		end
		order[oldest] = key
		oldest = oldest % cap + 1
	else
		count = count + 1
		order[count] = key
	end
end

-- What does not change about an item, from its link: { id, link, name, quality, level, stack,
-- equip, icon, sell, class, subclass, bind, reagent, loaded }. While `loaded` is false only id, class,
-- subclass, equip and icon are known; the rest is nil, not zero. nil for anything not an item.
function Store.Item(link)
	local key = Store.Key(link)
	if not key then return nil end
	local item = cache[key]
	if item then
		if not item.loaded and not fill(item, item.link) then wait(item) end
		return item
	end
	local id, _, _, equip, icon, class, subclass = C_Item.GetItemInfoInstant(link)
	if not id then return nil end
	item = { id = id, key = key, link = link, equip = equip, icon = icon, class = class, subclass = subclass, loaded = false }
	remember(key)
	cache[key] = item
	if not fill(item, link) then wait(item) end
	return item
end

-- The same for a record, without reading its link again: what search uses for every slot.
function Store.ItemFor(record)
	local key = record.key
	if not key then return nil end
	local item = cache[key]
	if item and item.loaded then return item end
	return Store.Item(record.link)
end

local announce -- below the records, which it marks dirty

local function received(id, success)
	if not success then return end
	local filled = false
	-- A slot read before the item was loaded: read it again once the game really has it.
	if unsure[id] and C_Item.GetItemInfo(id) then
		unsure[id] = nil
		filled = true
	end
	local list = waiting[id]
	if list then
		for key in pairs(list) do
			local item = cache[key]
			if not item or fill(item, item.link) then
				list[key] = nil
				filled = filled or item ~= nil
			end
		end
		if not next(list) then waiting[id] = nil end
	end
	if not filled then return end
	arrived[id] = true
	if not arriving then
		arriving = true
		C_Timer.After(0, announce)
	end
end

-- ---------------------------------------------------------------------------
-- Records
-- ---------------------------------------------------------------------------

local function isNew(bag, slot)
	return C_NewItems and C_NewItems.IsNewItem and C_NewItems.IsNewItem(bag, slot) or false
end

-- Reads one slot into its record. True when anything that is shown changed.
local function read(record)
	local bag, slot = record.bag, record.slot
	local info = C_Container.GetContainerItemInfo(bag, slot)
	if not info then
		if record.key == nil and record.link == nil then return false end
		record.key, record.link, record.id, record.icon, record.count, record.quality = nil, nil, nil, nil, nil, nil
		record.locked, record.bound, record.readable, record.loot, record.worthless, record.new = false, false, false, false, false, false
		record.quest, record.starts, record.filtered = false, false, false
		return true
	end
	local link = info.hyperlink
	local locked, new = info.isLocked or false, link ~= nil and isNew(bag, slot)
	-- A quest item, and one that starts a quest not taken yet.
	local q = C_Container.GetContainerItemQuestInfo(bag, slot)
	local quest, starts = q and q.isQuestItem or false, q and q.questID ~= nil and not q.isActive or false
	local same = record.link == link and record.count == info.stackCount and record.locked == locked
		and record.quality == info.quality and record.icon == info.iconFileID and record.new == new
		and record.bound == (info.isBound or false) and record.readable == (info.isReadable or false)
		and record.loot == (info.hasLoot or false) and record.worthless == (info.hasNoValue or false)
		and record.quest == quest and record.starts == starts and record.filtered == (info.isFiltered or false)
	if same then return false end
	record.key, record.link, record.id = Store.Key(link), link, info.itemID
	record.icon, record.count, record.quality = info.iconFileID, info.stackCount, info.quality
	record.locked, record.bound, record.new = locked, info.isBound or false, new
	if info.quality == nil and info.itemID then unsure[info.itemID] = true end
	record.readable, record.loot, record.worthless = info.isReadable or false, info.hasLoot or false, info.hasNoValue or false
	record.quest, record.starts = quest, starts
	-- Left out by the game's search (C_Container.SetItemSearch).
	record.filtered = info.isFiltered or false
	return true
end

local function readBag(bag)
	local size = C_Container.GetContainerNumSlots(bag) or 0
	local family
	if size > 0 then
		local _, kind = C_Container.GetContainerNumFreeSlots(bag)
		family = kind
	end
	local held = bags[bag]
	if not held then
		held = { size = 0 }
		bags[bag] = held
	end
	if held.size ~= size or held.family ~= family or not held.read then
		held.read = true
		for slot = size + 1, held.size do held[slot] = nil end
		held.size, held.family = size, family
		resized[#resized + 1] = bag
	end
	for slot = 1, size do
		local record = held[slot]
		if not record then
			record = { bag = bag, slot = slot, locked = false, bound = false, readable = false, loot = false, worthless = false,
				new = false, quest = false, starts = false, filtered = false }
			held[slot] = record
			read(record)
			changed[#changed + 1] = record
		elseif read(record) then
			changed[#changed + 1] = record
		end
	end
end

-- Reads every dirty bag and hands on what changed. Does nothing while no view wants records.
-- The lists handed on are the store's own and change with the next flush: read them, never keep
-- them. A flush asked for while listeners run waits until they are done.
function Store.Flush()
	if flushing then
		pending = true
		return
	end
	pending = false
	if not wanted or not next(dirty) then return end
	wipe(changed)
	wipe(resized)
	for _, bag in ipairs(Store.BAGS) do
		if dirty[bag] then
			dirty[bag] = nil
			readBag(bag)
		end
	end
	wipe(dirty)
	if #changed > 0 or #resized > 0 then
		flushing = true
		T.Fire("InventoryChanged", changed, resized)
		flushing = false
		if pending then Store.Flush() end
	end
end

-- Items that came in: the slots holding them are read again (the game may now give their
-- quality), and views hear which items they were.
function announce()
	arriving = false
	if not next(arrived) then return end
	local list = arrived
	arrived = {}
	for bag, held in pairs(bags) do
		for slot = 1, held.size do
			local record = held[slot]
			if record.id and list[record.id] then
				Store.Dirty(bag)
				break
			end
		end
	end
	T.Fire("InventoryItemsLoaded", list)
end

local function tick()
	if pending then Store.Flush() end
end

local function later()
	if pending then return end
	pending = true
	C_Timer.After(0, tick)
end

-- Marks a bag to be read again with the next flush. Every bag when bag is nil.
function Store.Dirty(bag)
	if bag == nil then
		for _, b in ipairs(Store.BAGS) do dirty[b] = true end
	elseif bags[bag] or Store.Watched(bag) then
		dirty[bag] = true
	end
	if wanted then later() end
end

function Store.Watched(bag)
	for _, b in ipairs(Store.BAGS) do
		if b == bag then return true end
	end
	return false
end

-- A view says whether it needs the records. While none does, events only mark bags dirty,
-- and the records are brought up to date once one does again.
function Store.Want(on)
	wanted = on and true or false
	if wanted and next(dirty) then Store.Flush() end
end

function Store.Record(bag, slot)
	local held = bags[bag]
	return held and held[slot]
end

-- Number of slots of a bag and its family, as GetContainerNumFreeSlots gives it: 0 for any
-- item, a bit field for special bags (ammo is 1). Nothing for a bag not read yet, and no family
-- when the game gave none. The keyring says 0 on Forever, so it is known by its ID only.
function Store.Size(bag)
	local held = bags[bag]
	if not held then return nil end
	return held.size, held.family
end

-- What a bag is for (Inventory/Kinds.lua), nil for one that takes anything.
function Store.Kind(bag)
	local held = bags[bag]
	return held and held.size > 0 and (T.BagKinds.Of(bag, held.family)) or nil
end

-- What the free slots of a bag have in common with those of others.
function Store.Group(bag)
	local held = bags[bag]
	return T.BagKinds.Group(bag, held and held.family)
end

-- Free and all slots of the bags for any item, as Shell.FreeSlots counts them: bags for one kind
-- of thing (ammunition, reagents) do not count, nor does the keyring.
function Store.Free()
	local free, all = 0, 0
	for _, bag in ipairs(Store.BAGS) do
		local held = bags[bag]
		if bag ~= Store.KEYRING and held and held.size > 0 and Store.Group(bag) == 0 then
			all = all + held.size
			for slot = 1, held.size do
				if not held[slot].link then free = free + 1 end
			end
		end
	end
	return free, all
end

-- The cooldown of what lies in a slot, for CooldownFrame_Set: start, duration, enable.
function Store.Cooldown(bag, slot)
	return C_Container.GetContainerItemCooldown(bag, slot)
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------

local function locked(bag, slot)
	-- Without a slot, the first number is an equipment slot, not a bag. While no view wants
	-- records, the bag is marked, so the next flush reads the lock with the rest.
	-- A bag that is to be read again may hold another item by now; the flush sees the lock.
	if slot == nil or dirty[bag] then return end
	if not wanted then
		Store.Dirty(bag)
		return
	end
	local record = Store.Record(bag, slot)
	if not record or not record.link then return end
	local info = C_Container.GetContainerItemInfo(bag, slot)
	local now = info and info.isLocked or false
	if now == record.locked then return end
	record.locked = now
	T.Fire("InventorySlot", record)
end

local handlers = {
	BAG_UPDATE = function(bag) Store.Dirty(bag) end,
	BAG_UPDATE_DELAYED = function() if wanted then Store.Flush() end end,
	BAG_CONTAINER_UPDATE = function() Store.Dirty() end,
	BAG_NEW_ITEMS_UPDATED = function() Store.Dirty() end,
	INVENTORY_SEARCH_UPDATE = function() Store.Dirty() end,
	ITEM_LOCK_CHANGED = locked,
	GET_ITEM_INFO_RECEIVED = received,
}

-- Starts keeping records. Called once, by whatever shows the inventory.
-- The server answers a clean-up over several events, one bag at a time.
local SORT = 3
local sorting = 0

-- Whether the player just had the bags cleaned up, with our button or one of the game's.
function Store.Sorting() return GetTime() < sorting end

function Store.Start()
	if started then return end
	started = true
	hooksecurefunc(C_Container, "SortBags", function() sorting = GetTime() + SORT end)
	local events = CreateFrame("Frame")
	for event in pairs(handlers) do events:RegisterEvent(event) end
	events:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)
	Store.Dirty()
end

-- For tests: what the cache holds.
function Store.Cached(key) return cache[key] end
function Store.CacheSize() return count end
