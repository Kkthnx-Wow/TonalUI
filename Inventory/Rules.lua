--[[-----------------------------------------------------------------------------
	Which section of the bags an item belongs to, and in what order things stand there. Views
	only: nothing here moves an item.

	The first rule that fits wins, so every item is in one section. What the player marked comes
	first, then quests and junk, then the game's own class of the item. The class is known at once
	(GetItemInfoInstant); the quality may come later, and then the item is filed again.

	Marks are kept by the item's identity (item ID, enchant and suffix) for all characters, in
	TonalUIDB.inventory.marks. A junk mark only files the item: nothing is ever sold by it.
-----------------------------------------------------------------------------]]

local _, T = ...

local L = T.L
local ipairs, type, sort = ipairs, type, table.sort

local Inventory = T.Inventory
local Store = Inventory.Store
local Rules = {}
Inventory.Rules = Rules

-- As they stand in the window, from the top.
local SECTIONS = {
	{ id = "favorite", name = L["Favorites"] },
	{ id = "equipment", name = L["Equipment"] },
	{ id = "consumable", name = L["Consumables"] },
	{ id = "quest", name = L["Quest items"] },
	{ id = "trade", name = L["Trade goods"] },
	{ id = "recipe", name = L["Recipes"] },
	{ id = "ammo", name = L["Ammunition"] },
	{ id = "key", name = L["Keyring"] },
	{ id = "other", name = L["Other"] },
	{ id = "junk", name = L["Junk"] },
}

-- Enum.ItemClass (ItemConstantsDocumentation.lua:269) -> section. What is missing is "other".
local Class = Enum.ItemClass
local BY_CLASS = {
	[Class.Weapon] = "equipment",
	[Class.Armor] = "equipment",
	[Class.Consumable] = "consumable",
	[Class.ItemEnhancement] = "consumable",
	[Class.Questitem] = "quest",
	[Class.Tradegoods] = "trade",
	[Class.Reagent] = "trade",
	[Class.Gem] = "trade",
	[Class.Recipe] = "recipe",
	[Class.Projectile] = "ammo",
	[Class.Quiver] = "ammo",
	[Class.Key] = "key",
}
local POOR = Enum.ItemQuality.Poor
-- Trade goods that are used and not worked with: explosives, and devices such as a salt shaker. The
-- game has no names for these numbers (thott.bot calls them "Explosives" and "Device").
local EXPLOSIVES, DEVICES = 2, 3

-- ---------------------------------------------------------------------------
-- Marks
-- ---------------------------------------------------------------------------

local function marks()
	local saved = T.Settings.Place("inventory")
	if type(saved.marks) ~= "table" then saved.marks = {} end
	return saved.marks
end

-- "favorite", "junk" or nil.
function Rules.Mark(record)
	local mark = record.key and marks()[record.key]
	return (mark == "favorite" or mark == "junk") and mark or nil
end

-- None, favorite, junk, and none again.
function Rules.NextMark(record)
	if not record.key then return end
	local now = Rules.Mark(record)
	marks()[record.key] = not now and "favorite" or now == "favorite" and "junk" or nil
	T.Fire("InventoryMark", record.key)
end

-- ---------------------------------------------------------------------------
-- Sections
-- ---------------------------------------------------------------------------

-- The section of a record that holds an item.
function Rules.File(record)
	local mark = Rules.Mark(record)
	if mark then return mark end
	local item = Store.ItemFor(record)
	local class = item and item.class
	if record.quest or record.starts or class == Class.Questitem then return "quest" end
	if (record.quality or item and item.quality) == POOR then return "junk" end
	return BY_CLASS[class] or "other"
end

-- What professions work with: trade goods and gems that stack. Not the reagents of spells, tools such as an
-- enchanting rod, explosives, quest items or junk, although some of them stand in the same section. No
-- until the game has loaded the item.
function Rules.IsMaterial(record)
	local item = Store.ItemFor(record)
	if not item or record.quest or (record.quality or item.quality) == POOR or (item.stack or 1) < 2 then
		return false
	end
	return item.class == Class.Gem or item.class == Class.Tradegoods and item.subclass ~= EXPLOSIVES and item.subclass ~= DEVICES
end

-- What is not loaded yet sorts last in its group; it only has no place of its own until then.
local function before(a, b)
	local x, y = Store.ItemFor(a) or a, Store.ItemFor(b) or b
	local p, q = x.class or 99, y.class or 99
	if p ~= q then return p < q end
	p, q = x.subclass or 99, y.subclass or 99
	if p ~= q then return p < q end
	-- The item may know its quality before its slot was read again.
	p, q = a.quality or x.quality or -1, b.quality or y.quality or -1
	if p ~= q then return p > q end
	p, q = x.level or -1, y.level or -1
	if p ~= q then return p > q end
	p, q = x.name or "", y.name or ""
	if p ~= q then return p < q end
	if a.key ~= b.key then return a.key < b.key end
	p, q = a.count or 0, b.count or 0
	if p ~= q then return p > q end
	if a.bag ~= b.bag then return a.bag < b.bag end
	return a.slot < b.slot
end

function Rules.Name(id)
	for _, section in ipairs(SECTIONS) do
		if section.id == id then return section.name end
	end
end

-- The items of these bags by section: { { id, name, records }, ... } without empty sections, and
-- the free slots: { { record, count }, ... }, the first free slot of every kind of bag and how
-- many of that kind are free. The keyring's free slots are not listed: only keys go there.
function Rules.Sections(bags)
	local filed, free, kinds = {}, {}, {}
	for _, bag in ipairs(bags) do
		local size, family = Store.Size(bag)
		family = family or 0
		for slot = 1, size or 0 do
			local record = Store.Record(bag, slot)
			if record.key then
				local id = Rules.File(record)
				filed[id] = filed[id] or {}
				filed[id][#filed[id] + 1] = record
			elseif bag ~= Store.KEYRING and not record.link then
				local kind = kinds[family]
				if kind then
					kind.count = kind.count + 1
				else
					kind = { record = record, count = 1 }
					kinds[family] = kind
					free[#free + 1] = kind
				end
			end
		end
	end
	local list = {}
	for _, section in ipairs(SECTIONS) do
		local records = filed[section.id]
		if records then
			sort(records, before)
			list[#list + 1] = { id = section.id, name = section.name, records = records }
		end
	end
	return list, free
end
