-- The inventory's store (Inventory/Store.lua): records, dirty bags, diffs and the item cache.
local Fake = require("fake")
local bags = require("fake_inventory")

local function start(cacheSize)
	local client = Fake.new()
	bags(client)
	local T = client:loadAll()
	local Store = T.Inventory.Store
	if cacheSize then Store.CACHE = cacheSize end
	local heard = { changed = {}, resized = {}, slots = {}, loaded = {}, flushes = 0 }
	T.Listen("InventoryChanged", function(changed, resized)
		heard.flushes = heard.flushes + 1
		heard.changed, heard.resized = {}, {}
		for i, r in ipairs(changed) do heard.changed[i] = r end
		for i, b in ipairs(resized) do heard.resized[i] = b end
	end)
	T.Listen("InventorySlot", function(record) heard.slots[#heard.slots + 1] = record end)
	T.Listen("InventoryItemsLoaded", function(list) heard.loaded[#heard.loaded + 1] = list end)
	Store.Start()
	Store.Want(true)
	return client, Store, heard
end

local function places(list)
	local out = {}
	for i, r in ipairs(list) do out[i] = r.bag .. ":" .. r.slot end
	table.sort(out)
	return table.concat(out, " ")
end

test("the store reads every bag of the player once it is wanted", function()
	local client, Store = start()
	local size, family = Store.Size(0)
	equal(size, 16, "backpack")
	equal(family, 0)
	size, family = Store.Size(1)
	equal(size, 6, "ammo bag")
	equal(family, 1, "ammo family")
	equal(Store.Size(-1), 32, "keyring")
	equal(Store.Size(5), 0, "no reagent bag")
	local empty = Store.Record(0, 3)
	equal(empty.key, nil)
	equal(empty.count, nil, "an empty slot has no count, not zero")
	equal(client.errors[1], nil)
end)

test("one loot reads one bag and hands on one slot", function()
	local client, _, heard = start()
	client.reads = 0
	client:loot(0, 4, 2589, 3)
	equal(client.reads, 16, "only the backpack was read")
	equal(places(heard.changed), "0:4")
	equal(heard.changed[1].count, 3)
	equal(heard.changed[1].id, 2589)
	equal(heard.changed[1].key, "2589::")
end)

test("events in one batch are read once", function()
	local client, Store, heard = start()
	local before = heard.flushes
	client:event("BAG_UPDATE", 0)
	client:event("BAG_UPDATE", 0)
	client.held[0][1] = { id = 4306, count = 2 }
	client:event("BAG_UPDATE_DELAYED")
	client:settle()
	equal(heard.flushes, before + 1)
	equal(Store.Record(0, 1).count, 2)
end)

test("a move and a split hand on both slots", function()
	local client, Store, heard = start()
	client:loot(0, 1, 4306, 10)
	client:move(0, 1, -1, 2)
	equal(places(heard.changed), "-1:2 0:1")
	equal(Store.Record(0, 1).key, nil)
	equal(Store.Record(-1, 2).count, 10)
	client:split(-1, 2, 0, 5, 4)
	equal(places(heard.changed), "-1:2 0:5")
	equal(Store.Record(-1, 2).count, 6)
	equal(Store.Record(0, 5).count, 4)
end)

test("a new bag of another size is read again from its first slot", function()
	local client, Store, heard = start()
	client:swapBag(2, 10, 0)
	equal(heard.resized[1], 2)
	equal(Store.Size(2), 10)
	equal(#heard.changed, 10, "every new slot is handed on")
	client:swapBag(2, 4, 0)
	equal(Store.Size(2), 4)
	equal(Store.Record(2, 5), nil, "slots past the end are gone")
end)

test("a lock changes one slot without a flush", function()
	local client, Store, heard = start()
	client:loot(0, 2, 2589, 1)
	local flushes = heard.flushes
	client:lock(0, 2, true)
	equal(#heard.slots, 1)
	equal(heard.slots[1], Store.Record(0, 2))
	equal(Store.Record(0, 2).locked, true)
	equal(heard.flushes, flushes)
	client:event("ITEM_LOCK_CHANGED", 16, nil)
	equal(#heard.slots, 1, "an equipment slot is not a bag")
end)

test("while nothing wants the records, bags only wait", function()
	local client, Store, heard = start()
	Store.Want(false)
	local flushes = heard.flushes
	client.reads = 0
	client:loot(0, 6, 2589, 1)
	client:settle()
	equal(client.reads, 0, "nothing read")
	equal(heard.flushes, flushes)
	Store.Want(true)
	equal(heard.flushes, flushes + 1)
	equal(Store.Record(0, 6).id, 2589)
end)

test("two copies of one item share a key, a suffix or enchant makes another", function()
	local client, Store = start()
	client:loot(0, 1, 7000, 1, { unique = 11 })
	client:loot(0, 2, 7000, 1, { unique = 12 })
	client:loot(0, 3, 7000, 1, { suffix = "1201" })
	client:loot(0, 4, 7000, 1, { enchant = "1887" })
	local a, b, c, d = Store.Record(0, 1).key, Store.Record(0, 2).key, Store.Record(0, 3).key, Store.Record(0, 4).key
	equal(a, b, "the unique number is not part of the identity")
	equal(c, "7000::1201")
	equal(d, "7000:1887:")
	equal(Store.Key("not a link"), nil)
end)

test("an item not loaded yet stays unknown, never zero, until it arrives", function()
	local client, Store, heard = start()
	client:loot(0, 1, 9100, 1)
	local item = Store.Item(Store.Record(0, 1).link)
	equal(item.loaded, false)
	equal(item.class, 7, "the class is known at once")
	equal(item.sell, nil, "no sell price is made up")
	equal(item.quality, nil)
	equal(Store.Record(0, 1).quality, nil)
	client:arrive(9100, { name = "Bolt", quality = 2, level = 20, sell = 40 })
	client:arrive(9100, { name = "Bolt", quality = 2, level = 20, sell = 40 })
	client:settle()
	equal(item.loaded, true)
	equal(item.sell, 40)
	equal(#heard.loaded, 1, "one message for the batch")
	equal(heard.loaded[1][9100], true)
end)

test("the item cache keeps its size", function()
	local client, Store = start(3)
	for id = 1, 5 do
		client.known[id] = { name = "I" .. id, quality = 1, level = 1, sell = 1 }
		client:loot(0, id, id, 1)
		Store.Item(Store.Record(0, id).link)
	end
	equal(Store.CacheSize(), 3)
	equal(Store.Cached("1::"), nil, "the oldest went")
	equal(Store.Cached("5::").name, "I5")
	equal(Store.Item(Store.Record(0, 1).link).name, "I1", "a dropped item is read again")
	equal(Store.CacheSize(), 3)
end)

test("lock events wait while nothing wants the records", function()
	local client, Store, heard = start()
	client:loot(0, 2, 2589, 1)
	Store.Want(false)
	client.reads = 0
	client:lock(0, 2, true)
	equal(client.reads, 0)
	equal(#heard.slots, 0)
	client:event("BAG_UPDATE", 0)
	Store.Want(true)
	equal(Store.Record(0, 2).locked, true)
end)

test("an item is found from its record", function()
	local client, Store = start()
	client.known[42] = { name = "Bread", quality = 1, level = 5, sell = 1 }
	client:loot(0, 1, 42, 5)
	local record = Store.Record(0, 1)
	equal(Store.ItemFor(record).name, "Bread")
	equal(Store.ItemFor(record), Store.Item(record.link))
	equal(Store.ItemFor(Store.Record(0, 2)), nil, "an empty slot has no item")
end)

test("slots are read again when their item's data arrives", function()
	local client, Store, heard = start()
	client:loot(0, 1, 9300, 1)
	equal(Store.Record(0, 1).quality, nil)
	local flushes = heard.flushes
	client:arrive(9300, { name = "Ring", quality = 2, level = 30, sell = 90 })
	client:settle()
	equal(Store.Record(0, 1).quality, 2)
	equal(heard.flushes, flushes + 1)
	equal(places(heard.changed), "0:1")
end)

test("an item whose data is still missing keeps waiting", function()
	local client, Store, heard = start()
	client:loot(0, 1, 9200, 1)
	local item = Store.Item(Store.Record(0, 1).link)
	client:event("GET_ITEM_INFO_RECEIVED", 9200, true)
	client:settle()
	equal(item.loaded, false)
	equal(#heard.loaded, 0, "nothing came, so nothing is announced")
	client:arrive(9200)
	client:settle()
	equal(item.loaded, true)
	equal(#heard.loaded, 1)
end)

test("a lock on a bag about to be read again waits for the flush", function()
	local client, Store, heard = start()
	client:loot(0, 1, 2589, 1)
	client.held[0][1] = nil
	client:event("BAG_UPDATE", 0)
	client:event("ITEM_LOCK_CHANGED", 0, 1)
	equal(#heard.slots, 0, "the old item is not handed on")
	client:event("BAG_UPDATE_DELAYED")
	equal(Store.Record(0, 1).key, nil)
end)

test("a flush asked for by a listener waits until every listener heard the first", function()
	local client, Store = start()
	local T = client.ns
	local seen, again = {}, true
	T.Listen("InventoryChanged", function()
		if again then
			again = false
			client.held[0][2] = { id = 5, count = 1 }
			Store.Dirty(0)
			Store.Flush()
		end
	end)
	T.Listen("InventoryChanged", function(changed) seen[#seen + 1] = #changed end)
	client:loot(0, 1, 4, 1)
	equal(seen[1], 1, "the second listener heard the first flush whole")
	equal(seen[2], 1, "then the second flush")
	equal(Store.Record(0, 2).id, 5)
end)

test("a bag never read has no size", function()
	local _, Store = start()
	equal(Store.Size(9), nil)
end)

-- ---------------------------------------------------------------------------
-- The window, its slots, and following the game's bags
-- ---------------------------------------------------------------------------

local BLIZZARD_FIELDS = { bagID = true, hasItem = true, count = true, isExtended = true, containerFrame = true }

local function login(options)
	options = options or {}
	local set = { ["inventory.on"] = options.on ~= false, ["inventory.view"] = options.view or "unified" }
	local client = Fake.new({ saved = { version = 1, profiles = { Default = set } }, gamepad = options.gamepad })
	bags(client)
	if options.setup then options.setup(client) end
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function slots(env)
	local list = {}
	for _, w in ipairs(env.TonalUIInventory and { env.TonalUIInventory } or {}) do
		local function walk(f)
			for _, c in ipairs(f.children or {}) do
				if c.template == "ContainerFrameItemButtonTemplate" and c:IsVisible() then list[#list + 1] = c end
				walk(c)
			end
		end
		walk(w)
	end
	return list
end

local function button(env, bag, slot)
	for _, b in ipairs(slots(env)) do
		if b:GetBagID() == bag and b:GetID() == slot then return b end
	end
end

test("the inventory is off until it is turned on, and leaves the game's bags alone", function()
	local client, _, env = login({ on = false })
	equal(env.TonalUIInventory, nil)
	equal(env.ContainerFrameCombinedBags:GetParent(), env.UIParent)
	equal(client.errors[1], nil)
end)

test("the game's bag windows are put away and ours opens and closes with them", function()
	local client, _, env = login()
	equal(env.ContainerFrameCombinedBags:GetParent():IsShown(), false, "under a hidden frame")
	equal(env.TonalUIInventory:IsShown(), false)
	env.ToggleBackpack()
	equal(env.IsAnyBagOpen(), true, "still open in the game's eyes")
	equal(env.TonalUIInventory:IsShown(), true)
	equal(env.ContainerFrameCombinedBags:IsVisible(), false, "but not to be seen")
	env.ToggleBackpack()
	equal(env.TonalUIInventory:IsShown(), false)
	equal(client.errors[1], nil)
end)

test("a merchant opens the bags and Escape closes them", function()
	local _, _, env = login()
	env.OpenAllBags(env.UIParent)
	equal(env.TonalUIInventory:IsShown(), true)
	equal(env.CloseAllBags(), true, "Escape does not open the game menu as well")
	equal(env.TonalUIInventory:IsShown(), false)
end)

test("every slot is the game's button with nothing written into it", function()
	local client, _, env = login()
	env.ToggleBackpack()
	local list = slots(env)
	equal(#list, 16 + 6, "backpack and the ammo bag; the keyring is hidden while the game hides it")
	for _, b in ipairs(list) do
		equal(b.bagID, nil)
		equal(b.hasItem, nil)
	end
	for _, field in ipairs(client.written) do
		assert(not BLIZZARD_FIELDS[field] and field ~= "UpdateCooldown", "written into the game's button: " .. field)
	end
	equal(button(env, 1, 3):GetBagID(), 1, "the bag comes from the holder")
end)

test("the keyring shows when the game shows it", function()
	local client, _, env = login({ setup = function(c) c.cvars.showKeyring = true end })
	env.ToggleBackpack()
	equal(#slots(env), 16 + 6 + 32)
	equal(client.errors[1], nil)
end)

test("a slot shows its item, and changes while the window is open", function()
	local client, _, env = login()
	client.known[2589] = { name = "Linen", quality = 3, level = 5, sell = 1 }
	client:loot(0, 1, 2589, 7)
	env.ToggleBackpack()
	local b = button(env, 0, 1)
	equal(b.icon.texture, 1000 + 2589)
	equal(b.Count.text, "7")
	client:loot(0, 1, 2589, 9)
	client:settle()
	equal(b.Count.text, "9")
	client:lock(0, 1, true)
	near(b.alpha, 0.38, 0.001, "a locked item fades as a whole")
	client:loot(0, 2, 999, 1, { cooldown = 30, starts = true })
	client:settle()
	local second = button(env, 0, 2)
	equal(client.cooldowns[second.Cooldown], 30)
	equal(client.errors[1], nil)
end)

test("while closed nothing is read; opening shows what came meanwhile", function()
	local client, T, env = login()
	-- What is kept for the other characters is read on its own.
	T.Settings.Set("records.on", false)
	env.ToggleBackpack()
	env.ToggleBackpack()
	client.reads = 0
	client:loot(0, 3, 4306, 4)
	client:settle()
	equal(client.reads, 0)
	env.ToggleBackpack()
	equal(button(env, 0, 3).Count.text, "4")
end)

test("new items are cleared when the window closes", function()
	local client, _, env = login()
	client:loot(0, 5, 4306, 1, { new = true })
	env.ToggleBackpack()
	env.ToggleBackpack()
	equal(client.removed[1], "0:5")
	env.ToggleBackpack()
	equal(client.errors[1], nil)
end)

test("a new bag gets its slots, in combat once combat ends", function()
	local client, _, env = login()
	env.ToggleBackpack()
	client.combat = true
	client:swapBag(2, 8, 0)
	equal(#slots(env), 16 + 6, "no button is made in combat")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(#slots(env), 16 + 6 + 8)
	equal(client.errors[1], nil)
end)

test("the world map takes the game's bags and they are put away again", function()
	local _, _, env = login()
	local map = env.CreateFrame("Frame", nil, env.UIParent)
	env.ContainerFrame_SetFullScreenFrame(map)
	env.ToggleBackpack()
	equal(env.ContainerFrameCombinedBags:IsVisible(), false)
	equal(env.TonalUIInventory:IsShown(), true)
	env.ContainerFrame_ClearFullScreenFrame()
	equal(env.ContainerFrameCombinedBags:IsVisible(), false)
end)

test("with the controller interface the game keeps its bags", function()
	local _, _, env = login({ gamepad = true })
	equal(env.TonalUIInventory, nil)
	equal(env.ContainerFrameCombinedBags:GetParent(), env.UIParent)
end)

test("an item let go over the window goes to the backpack", function()
	local client, _, env = login()
	env.ToggleBackpack()
	client.cursor = "item"
	env.TonalUIInventory.scripts.OnMouseUp(env.TonalUIInventory, "LeftButton")
	equal(client.backpacked, "item")
end)

test("the template's store glow stays hidden and a new item's dot goes on hover", function()
	local client, _, env = login()
	client:loot(0, 5, 4306, 1, { new = true })
	env.ToggleBackpack()
	local b = button(env, 0, 5)
	equal(b.BattlepayItemTexture.alpha, 0)
	local dot
	for _, c in ipairs(b.children) do
		if c.kind == "Frame" and c:IsShown() and c ~= b.Cooldown then dot = c end
	end
	assert(dot, "the new item has its dot")
	b.scripts.OnEnter(b)
	equal(dot:IsShown(), false)
end)

test("the probe stays off while the inventory is on", function()
	local client = Fake.new({ saved = { version = 1, profiles = { Default = { ["inventory.on"] = true, ["dev.probeBags"] = true } } } })
	bags(client)
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	equal(client.env.TonalUIProbe, nil)
end)

test("the top row sorts the bags and closes the window", function()
	local client, T, env = login()
	env.ToggleBackpack()
	local parts = T.Inventory.Window.Parts()
	equal(parts.sort.tip, "Clean Up Bags")
	parts.sort.scripts.OnClick(parts.sort)
	equal(client.sorted, true)
	equal(client.sounds[#client.sounds], 43937)
	parts.close.scripts.OnClick(parts.close)
	equal(env.TonalUIInventory:IsShown(), false)
	equal(client.errors[1], nil)
end)

test("the search uses the game's and dims what it leaves out, and is cleared on close", function()
	local client, T, env = login({ setup = function(c)
		c.known[4306] = { name = "Silk Cloth", quality = 1 }
		c.known[858] = { name = "Lesser Healing Potion", quality = 1 }
	end })
	client:loot(0, 1, 4306, 5)
	client:loot(0, 2, 858, 2)
	env.ToggleBackpack()
	client:settle()
	local box = T.Inventory.Window.Parts().search.box
	box:SetText("silk")
	client:settle()
	equal(client.searching, "silk")
	equal(button(env, 0, 1).alpha or 1, 1)
	equal(button(env, 0, 2).alpha, 0.38)
	env.ToggleBackpack()
	equal(client.searching, "")
	equal(client.errors[1], nil)
end)

test("the footer counts the slots in use and shows the money", function()
	local client, T, env = login()
	client:loot(0, 3, 4306, 1)
	env.ToggleBackpack()
	client:settle()
	local parts = T.Inventory.Window.Parts()
	-- The ammunition bag does not count, the keyring neither.
	equal(parts.count:GetText(), "1 / 16")
	assert(parts.money:GetText() ~= "", "money")
	local before = parts.money:GetText()
	client.shell.money = 10
	client:event("PLAYER_MONEY")
	assert(parts.money:GetText() ~= before, "money changes")
	equal(client.errors[1], nil)
end)

test("the bag row: other bags step back on hover, items go into a bag, bags can be picked up", function()
	local client, T, env = login()
	env.ToggleBackpack()
	local bagButtons = T.Inventory.Window.Parts().bags
	equal(#bagButtons, 6)
	local last = bagButtons[6]
	local title
	env.GameTooltip_SetTitle = function(_, words) title = words end
	last.scripts.OnEnter(last)
	equal(title, "Equip Reagent Bag")
	last.scripts.OnLeave(last)
	local first = bagButtons[2]
	equal(first.picture.texture, 133639)
	first.scripts.OnEnter(first)
	equal(T.Inventory.Slot.Holder(0).alpha, 0.38)
	equal(T.Inventory.Slot.Holder(1).alpha, 1)
	first.scripts.OnLeave(first)
	equal(T.Inventory.Slot.Holder(0).alpha, 1)
	client.cursor = "item"
	first.scripts.OnClick(first)
	equal(client.bagged, 31)
	first.scripts.OnDragStart(first)
	equal(client.cursor, "bag31")
	client.cursor = "item"
	bagButtons[1].scripts.OnReceiveDrag(bagButtons[1])
	equal(client.backpacked, "item")
	equal(client.errors[1], nil)
end)

test("the search bar shows the game's word for search", function()
	local _, T, env = login()
	env.ToggleBackpack()
	equal(T.Inventory.Window.Parts().search.words:GetText(), "Search")
end)

test("the window can be dragged by its top row, and a right click puts it back", function()
	local client, T, env = login()
	env.ToggleBackpack()
	local frame = env.TonalUIInventory
	local handle
	for _, c in ipairs(frame.children) do
		if c.scripts and c.scripts.OnDragStop then handle = c end
	end
	assert(handle, "a handle")
	handle.scripts.OnDragStart(handle)
	handle.scripts.OnDragStop(handle)
	local saved = T.Settings.Place("inventory")
	assert(saved.x and saved.y, "saved")
	equal(select(1, frame:GetPoint()), "TOPRIGHT")
	handle.scripts.OnMouseUp(handle, "RightButton")
	equal(saved.x, nil)
	equal(select(1, frame:GetPoint()), "BOTTOMRIGHT")
	equal(client.errors[1], nil)
end)

test("empty slots of an ammunition bag are tinted, others are not", function()
	local client, T, env = login()
	client:loot(1, 2, 2512, 200)
	env.ToggleBackpack()
	client:settle()
	local tile, picture = T.BagKinds.Parts(button(env, 1, 1))
	equal(tile:IsShown(), true)
	equal(picture:IsShown(), true)
	equal(picture.texture, "bags-item-slot-quivers")
	equal(T.BagKinds.Parts(button(env, 1, 2)):IsShown(), false)
	equal(T.BagKinds.Parts(button(env, 0, 1)):IsShown(), false)
	-- A full one has no picture left on it either.
	client:loot(1, 1, 2512, 200)
	client:settle()
	equal(tile:IsShown(), false)
	equal(picture:IsShown(), false)
	equal(client.errors[1], nil)
end)

test("a build of the game without the pictures keeps the colors", function()
	local client, T, env = login()
	env.C_Texture.GetAtlasInfo = function() return nil end
	env.ToggleBackpack()
	client:settle()
	local tile, picture = T.BagKinds.Parts(button(env, 1, 1))
	equal(tile:IsShown(), true)
	equal(picture, nil)
	equal(client.errors[1], nil)
end)

test("each kind of bag has its own color, whatever bits it has", function()
	local _, T = login()
	local Of = T.BagKinds.Of
	equal(Of(1, 0), nil)
	equal(Of(1, nil), nil)
	for family, kind in pairs({ [0x1] = "Ammo", [0x2] = "Ammo", [0x4] = "Soul", [0x8] = "Leather", [0x2000000] = "Leather", [0x2000008] = "Leather",
		[0x20] = "Herb", [0x40] = "Enchant", [0x400] = "Ore", [0x80] = "Other", [0x10000] = "Other" }) do
		equal((Of(1, family)), kind, ("%x"):format(family))
	end
	-- The reagent bag is known by its place.
	equal((Of(5, 0)), "Reagent")
	equal((Of(5, nil)), "Reagent")
	-- So are the keys.
	equal(select(2, Of(-1, 0)), "keychain")
end)

test("a slot changes its color and picture with the bag", function()
	local client, T, env = login()
	env.ToggleBackpack()
	client:settle()
	client:swapBag(1, 6, 0x20)
	client:settle()
	local tile, picture = T.BagKinds.Parts(button(env, 1, 1))
	equal(tile:IsShown(), true)
	equal(picture.texture, "bags-item-slot-herbBags")
	local r, g, b = tile:GetVertexColor()
	local want = { T.Theme.Color("bagHerb") }
	near(r, want[1], 0.001) near(g, want[2], 0.001) near(b, want[3], 0.001)
	-- A kind that no one knows, and then a bag for anything.
	client:swapBag(1, 6, 0x4000)
	client:settle()
	equal(tile:IsShown(), true)
	equal(picture:IsShown(), false)
	client:swapBag(1, 6, 0)
	client:settle()
	equal(tile:IsShown(), false)
	equal(client.errors[1], nil)
end)

-- What lies under the slots of a bag, by row.
local function lanes(client, T, env, bag)
	local list = {}
	local holder = T.Inventory.Slot.Holder(bag, env.TonalUIInventory)
	for _, region in ipairs(client.widgets) do
		if region.parent == holder and region.role and region:IsShown() then list[#list + 1] = region end
	end
	return list
end

test("in one grid the slots of a special bag have a strip in its color, which steps back in a search", function()
	local client, T, env = login({ view = "unified", setup = function(c) c.known[4306] = { name = "Silk Cloth", quality = 1 } end })
	client:loot(0, 1, 4306, 5)
	env.ToggleBackpack()
	client:settle()
	-- 10 in a row: the backpack has 16 slots, so 4 of these 6 end the second row and 2 begin the third.
	equal(#lanes(client, T, env, 1), 2)
	local first = lanes(client, T, env, 1)[1]
	near(first:GetLeft(), button(env, 1, 1):GetLeft(), 0.1)
	near(first:GetRight(), button(env, 1, 4):GetRight(), 0.1)
	assert(first:GetTop() < button(env, 1, 1):GetBottom(), "not on the slot")
	assert(first:GetBottom() > button(env, 1, 5):GetTop(), "not on the next row")
	local search = T.Inventory.Window.Parts().search.box
	search:SetText("silk")
	client:settle()
	near(first:GetAlpha(), 0.38, 0.001)
	near(button(env, 1, 1):GetAlpha(), 0.38, 0.001)
	search:SetText("")
	client:settle()
	equal(first:GetAlpha(), 1)
	equal(button(env, 1, 1):GetAlpha(), 1)
	equal(#lanes(client, T, env, 0), 0)
	equal(lanes(client, T, env, 1)[1].role, "bagAmmoEdge")
	client:swapBag(1, 6, 0)
	client:settle()
	equal(#lanes(client, T, env, 1), 0)
	-- The sections mix the bags, so nothing lies under them.
	client:swapBag(1, 6, 1)
	T.Settings.Set("inventory.view", "categories")
	client:settle()
	equal(#lanes(client, T, env, 1), 0)
	equal(client.errors[1], nil)
end)

test("the free slots of the reagent bag count apart, whatever the game says of it", function()
	local client, T, env = login()
	env.ToggleBackpack()
	client:swapBag(5, 6, 0)
	client:settle()
	local _, free = T.Inventory.Rules.Sections({ 0, 1, 5 })
	equal(#free, 3)
	equal(free[3].count, 6)
end)

test("the number of slots per row is a setting and changes at once", function()
	local client, T, env = login()
	env.ToggleBackpack()
	local wide, high = env.TonalUIInventory:GetWidth(), env.TonalUIInventory:GetHeight()
	equal(button(env, 0, 10):GetTop(), button(env, 0, 1):GetTop())
	assert(button(env, 0, 11):GetTop() < button(env, 0, 1):GetTop(), "the eleventh starts a row")
	T.Settings.Set("inventory.columns", 20)
	equal(button(env, 0, 16):GetTop(), button(env, 0, 1):GetTop())
	assert(env.TonalUIInventory:GetWidth() > wide and env.TonalUIInventory:GetHeight() < high)
	equal(client.errors[1], nil)
end)

test("a search that finds nothing says so in place of the slots, and can be cleared there", function()
	local client, T, env = login({ setup = function(c) c.known[4306] = { name = "Silk Cloth", quality = 1 } end })
	client:loot(0, 1, 4306, 5)
	env.ToggleBackpack()
	client:settle()
	local parts = T.Inventory.Window.Parts()
	local high = env.TonalUIInventory:GetHeight()
	equal(parts.nothing:IsShown(), false)
	parts.search.box:SetText("silk")
	client:settle()
	equal(parts.nothing:IsShown(), false)
	parts.search.box:SetText("zzz")
	client:settle()
	equal(parts.nothing:IsVisible(), true)
	equal(#slots(env), 0)
	equal(env.TonalUIInventory:GetHeight(), high, "nothing jumps")
	-- A cooldown that starts while the slots are out of sight.
	client.held[0][1].cooldown = 45
	client:event("BAG_UPDATE_COOLDOWN")
	parts.nothing.button.scripts.OnClick(parts.nothing.button)
	equal(button(env, 0, 1).alpha or 1, 1, "not dimmed for a frame")
	client:settle()
	equal(parts.nothing:IsShown(), false)
	equal(#slots(env), 16 + 6)
	equal(client.cooldowns[button(env, 0, 1).Cooldown], 45)
	equal(button(env, 0, 1).alpha or 1, 1)
	-- Something that matches comes in while nothing did.
	parts.search.box:SetText("wool")
	client:settle()
	equal(parts.nothing:IsShown(), true)
	client.known[2592] = { name = "Wool Cloth", quality = 1 }
	client:loot(0, 2, 2592, 1)
	client:settle()
	equal(parts.nothing:IsShown(), false)
	-- Closed with a search open, it starts clean again.
	parts.search.box:SetText("zzz")
	client:settle()
	env.ToggleBackpack()
	env.ToggleBackpack()
	client:settle()
	equal(parts.nothing:IsShown(), false)
	equal(#slots(env), 16 + 6)
	equal(client.errors[1], nil)
end)

test("closed while the interface is hidden, the search and new items are cleared as well", function()
	local client, T, env = login()
	client:loot(0, 5, 4306, 1, { new = true })
	env.ToggleBackpack()
	local parts = T.Inventory.Window.Parts()
	parts.search.box:SetText("zzz")
	client:settle()
	env.UIParent:Hide()
	T.HUD.Root:Hide()
	equal(client.searching, "zzz", "kept while the bags are open")
	env.ToggleBackpack()
	equal(client.searching, "")
	equal(client.removed[1], "0:5")
	env.UIParent:Show()
	T.HUD.Root:Show()
	env.ToggleBackpack()
	client:settle()
	equal(parts.search.box:GetText(), "")
	equal(parts.nothing:IsShown(), false)
	equal(#slots(env), 16 + 6)
	equal(client.errors[1], nil)
end)

test("an empty search result shows with empty bags too", function()
	local client, T, env = login()
	env.ToggleBackpack()
	T.Inventory.Window.Parts().search.box:SetText("silk")
	client:settle()
	equal(T.Inventory.Window.Parts().nothing:IsShown(), true)
	equal(client.errors[1], nil)
end)

test("watched currencies stand under the money, and only take room when there are any", function()
	local client, T, env = login()
	env.ToggleBackpack()
	local window, tokens = env.TonalUIInventory, T.Inventory.Window.Parts().tokens
	local high = window:GetHeight()
	equal(#tokens, 0)
	client.watching = { { id = 1, quantity = 420 }, { id = 2, quantity = 1234567 } }
	client:event("CURRENCY_DISPLAY_UPDATE")
	equal(tokens[1].label:GetText(), "420")
	equal(tokens[1].icon.texture, 5001)
	equal(tokens[2].label:GetText(), env.AbbreviateNumbers(1234567))
	assert(window:GetHeight() > high)
	assert(tokens[2]:GetRight() < tokens[1]:GetLeft(), "from the right")
	tokens[2].scripts.OnEnter(tokens[2])
	equal(client.tokenTip, 2)
	tokens[2].scripts.OnClick(tokens[2])
	equal(client.linked, nil)
	client.modified = "CHATLINK"
	tokens[2].scripts.OnClick(tokens[2])
	equal(client.linked, "currency:2")
	-- Taken off the list in the character window: the game sends no event for it.
	env.C_CurrencyInfo.SetCurrencyBackpackByID(2, false)
	equal(tokens[2]:IsShown(), false)
	env.C_CurrencyInfo.SetCurrencyBackpackByID(1, false)
	equal(window:GetHeight(), high)
	-- More than fit in one row go on in the next, inside the window.
	for i = 1, 14 do client.watching[i] = { id = i, quantity = 99999 } end
	client:event("CURRENCY_DISPLAY_UPDATE")
	for i = 1, 14 do assert(tokens[i]:GetLeft() >= window:GetLeft() + T.dp(16) - 0.01, "token " .. i) end
	assert(tokens[14]:GetTop() < tokens[1]:GetTop())
	equal(client.errors[1], nil)
end)

test("while closed, currencies are not read", function()
	local client, T, env = login()
	env.ToggleBackpack()
	env.ToggleBackpack()
	client.watching = { { id = 1, quantity = 5 } }
	client:event("CURRENCY_DISPLAY_UPDATE")
	equal(#T.Inventory.Window.Parts().tokens, 0)
	env.ToggleBackpack()
	equal(T.Inventory.Window.Parts().tokens[1].label:GetText(), "5")
end)

test("the settings page turns the inventory on, after a reload", function()
	local client, T = login({ on = false })
	T.Window.Open("inventory")
	client:settle()
	T.Settings.Set("inventory.on", true)
	assert(client:button("Reload to apply"))
	equal(client.errors[1], nil)
end)

-- ---------------------------------------------------------------------------
-- Categories
-- ---------------------------------------------------------------------------

local function names(T)
	local list = {}
	for _, line in ipairs(T.Inventory.Window.Parts().headings) do
		if line.name:IsShown() then list[#list + 1] = line.name:GetText() .. " " .. line.count:GetText() end
	end
	return table.concat(list, ", ")
end

-- A sword (2), a potion (0), cloth (7), a gray tusk (15) and a letter (15).
local function stocked(options)
	options = options or {}
	options.view = "categories"
	options.setup = function(c)
		c.classes = { [10] = 2, [11] = 0, [12] = 7, [13] = 15, [14] = 15 }
		c.known[10], c.known[11] = { name = "Sword", quality = 2, level = 10 }, { name = "Potion", quality = 1, level = 5 }
		c.known[12], c.known[13] = { name = "Cloth", quality = 1, level = 1 }, { name = "Tusk", quality = 0, level = 1 }
		c.known[14] = { name = "Letter", quality = 1, level = 1 }
		for slot, id in ipairs({ 13, 12, 11, 10, 14 }) do c.held[0][slot] = { id = id, count = 1 } end
	end
	local client, T, env = login(options)
	client.cursorX, client.cursorY = 0, 0
	env.ToggleBackpack()
	client:settle()
	return client, T, env
end

local function over(client, w)
	local l, b, r, t = w:rect()
	client.cursorX, client.cursorY = (l + r) / 2, (b + t) / 2
end

local function pass(client)
	for _ = 1, 6 do client:update(0.1) end
	client:settle()
end

local function altClick(client, b)
	client.alt = true
	b.scripts.OnClick(b, "LeftButton")
	client.alt = false
end

test("categories are the default view", function()
	local client = Fake.new()
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	equal(T.Settings.Get("inventory.view"), "categories")
end)

test("items stand in sections by kind, and one slot stands for all free ones of a kind", function()
	local client, T, env = stocked()
	equal(names(T), "Equipment 1, Consumables 1, Trade goods 1, Other 1, Junk 1, Free slots 17")
	-- 11 free in the backpack, 6 for ammunition: two slots.
	equal(#slots(env), 5 + 2)
	equal(button(env, 0, 6).Count:GetText(), "11")
	equal(button(env, 0, 6).Count:IsShown(), true)
	equal(button(env, 1, 1).Count:GetText(), "6")
	equal(button(env, 0, 7), nil)
	equal(client.errors[1], nil)
end)

test("no two slots lie on each other, and all lie inside the window", function()
	local client, T, env = stocked()
	for id = 100, 110 do
		client.classes[id], client.known[id] = id % 3 * 2, { name = "Item " .. id, quality = 1, level = id }
		client.held[0][id - 94] = { id = id, count = 1 }
	end
	client:event("BAG_UPDATE", 0)
	client:event("BAG_UPDATE_DELAYED")
	client:settle()
	local w, taken = env.TonalUIInventory, {}
	for _, b in ipairs(slots(env)) do
		local place = b:GetLeft() .. " " .. b:GetTop()
		equal(taken[place], nil, place)
		taken[place] = true
		assert(b:GetLeft() >= w:GetLeft() + T.dp(16) - 0.01 and b:GetLeft() + b:GetWidth() <= w:GetLeft() + w:GetWidth() - T.dp(16) + 0.01, "inside")
	end
	equal(client.errors[1], nil)
end)

test("quest items come before junk and class, and the keyring has its own section", function()
	local client, T, env = stocked()
	client:loot(0, 1, 13, 1, { quest = true })
	client:settle()
	equal(names(T), "Equipment 1, Consumables 1, Quest items 1, Trade goods 1, Other 1, Free slots 17")
	client.cvars.showKeyring = true
	client.classes[20] = 13
	client:loot(-1, 1, 20, 1)
	env.ToggleBackpack()
	env.ToggleBackpack()
	client:settle()
	equal(names(T), "Equipment 1, Consumables 1, Quest items 1, Trade goods 1, Keyring 1, Other 1, Free slots 17")
	equal(client.errors[1], nil)
end)

test("an item not loaded yet is filed by its class and again once it is known", function()
	local client, T = stocked()
	client.classes[30] = 7
	client:loot(0, 6, 30, 1)
	client:settle()
	equal(names(T), "Equipment 1, Consumables 1, Trade goods 2, Other 1, Junk 1, Free slots 16")
	client:arrive(30, { name = "Scrap", quality = 0, level = 1 })
	client:settle()
	equal(names(T), "Equipment 1, Consumables 1, Trade goods 1, Other 1, Junk 2, Free slots 16")
end)

test("nothing slips under the pointer when an item is used up", function()
	local client, T, env = stocked()
	local sword, potion = button(env, 0, 4), button(env, 0, 3)
	local x = potion:GetLeft()
	over(client, sword)
	client.held[0][4] = nil
	client:event("BAG_UPDATE", 0)
	client:event("BAG_UPDATE_DELAYED")
	client:settle()
	equal(sword:IsShown(), true, "an empty slot in its place")
	equal(sword.icon.alpha, 0)
	pass(client)
	equal(potion:GetLeft(), x)
	client.cursorX, client.cursorY = 0, 0
	pass(client)
	equal(names(T), "Consumables 1, Trade goods 1, Other 1, Junk 1, Free slots 18")
	assert(potion:GetLeft() < x or potion:GetTop() > 0)
	equal(sword:IsShown(), true, "now the first free slot")
	equal(sword.Count:GetText(), "12")
	equal(client.errors[1], nil)
end)

test("a changed count alone moves nothing and lays nothing out", function()
	local client, T = stocked()
	local count, layout = 0, T.Inventory.Window.Layout
	T.Inventory.Window.Layout = function(...) count = count + 1 return layout(...) end
	client:loot(0, 2, 12, 9)
	client:settle()
	equal(count, 0)
	client:loot(0, 7, 12, 1)
	client:settle()
	equal(count, 1)
end)

test("Alt and a click mark an item as favorite, as junk, and clear it", function()
	local client, T, env = stocked()
	local cloth = button(env, 0, 2)
	altClick(client, cloth)
	equal(names(T), "Favorites 1, Equipment 1, Consumables 1, Other 1, Junk 1, Free slots 17")
	equal(client.env.TonalUIDB.inventory.marks["12::"], "favorite")
	altClick(client, cloth)
	equal(names(T), "Equipment 1, Consumables 1, Other 1, Junk 2, Free slots 17")
	altClick(client, cloth)
	equal(names(T), "Equipment 1, Consumables 1, Trade goods 1, Other 1, Junk 1, Free slots 17")
	equal(next(client.env.TonalUIDB.inventory.marks), nil)
	-- Not with an item on the cursor, another modifier, the right button or on a free slot.
	client.cursor = "item"
	altClick(client, cloth)
	client.cursor, client.shift = nil, true
	altClick(client, cloth)
	client.shift = false
	cloth.scripts.OnClick(cloth, "LeftButton")
	client.alt = true
	cloth.scripts.OnClick(cloth, "RightButton")
	client.alt = false
	altClick(client, button(env, 0, 6))
	equal(next(client.env.TonalUIDB.inventory.marks), nil)
	equal(client.errors[1], nil)
end)

test("a mark shows at once on every stack, while the item stays under the pointer", function()
	local client, T, env = stocked()
	client:loot(0, 8, 12, 3)
	client:settle()
	local cloth = button(env, 0, 2)
	local x, y = cloth:GetLeft(), cloth:GetTop()
	over(client, cloth)
	altClick(client, cloth)
	local function starred(b)
		for _, c in ipairs(b.children) do if c.glyph and c:IsShown() then return true end end
		return false
	end
	equal(starred(cloth), true)
	equal(starred(button(env, 0, 8)), true)
	equal(cloth:GetLeft() == x and cloth:GetTop() == y, true)
	env.ToggleBackpack()
	env.ToggleBackpack()
	assert(names(T):find("Favorites 2"))
	equal(client.errors[1], nil)
end)

test("the button in the top row switches the view", function()
	local client, T, env = stocked()
	local view = T.Inventory.Window.Parts().view
	equal(view.tip, "Show one grid")
	view.scripts.OnClick(view)
	equal(#slots(env), 16 + 6)
	equal(names(T), "")
	equal(button(env, 0, 6).Count:IsShown(), false, "a free slot stands for itself again")
	equal(view.tip, "Show categories")
	view.scripts.OnClick(view)
	equal(#slots(env), 7)
	equal(client.errors[1], nil)
end)

test("a search that finds nothing hides the headings too", function()
	local client, T, env = stocked()
	T.Inventory.Window.Parts().search.box:SetText("zzz")
	client:settle()
	equal(T.Inventory.Window.Parts().grid:IsShown(), false)
	equal(#slots(env), 0)
	T.Inventory.Window.Parts().search.box:SetText("")
	client:settle()
	equal(#slots(env), 7)
end)

test("a currency and the end of a fight do not move the slots under the pointer either", function()
	for _, view in ipairs({ "categories", "unified" }) do
		local client, T, env = stocked()
		T.Settings.Set("inventory.view", view)
		local potion = button(env, 0, 3)
		local x, y = potion:GetLeft(), potion:GetTop()
		over(client, button(env, 0, 4))
		client.held[0][4] = nil
		client:event("BAG_UPDATE", 0)
		client:event("BAG_UPDATE_DELAYED")
		client.watching = { { id = 1, quantity = 5 } }
		client:event("CURRENCY_DISPLAY_UPDATE")
		env.TonalUIInventory:RegisterEvent("PLAYER_REGEN_ENABLED")
		client:event("PLAYER_REGEN_ENABLED")
		pass(client)
		equal(potion:GetLeft() == x and potion:GetTop() == y, true, view)
		client.cursorX, client.cursorY = 0, 0
		pass(client)
		equal(T.Inventory.Window.Parts().tokens[1]:IsShown(), true)
		equal(client.errors[1], nil)
	end
end)

test("an item that loads late gets its place by quality", function()
	local client, _, env = stocked()
	client.classes[40] = 7
	client:loot(0, 6, 40, 1)
	client:settle()
	assert(button(env, 0, 6):GetLeft() > button(env, 0, 2):GetLeft())
	client:arrive(40, { name = "Zeal", quality = 4, level = 1 })
	pass(client)
	assert(button(env, 0, 6):GetLeft() < button(env, 0, 2):GetLeft(), "the epic one stands first")
end)

test("many items at the largest size still fit on the screen", function()
	local client, T, env = stocked()
	for bag = 1, 4 do client.held[bag] = { size = 16, family = 0 } end
	local classes = { 2, 0, 12, 7, 9, 6, 15, 13 }
	for i = 0, 79 do
		client.classes[200 + i], client.known[200 + i] = classes[i % 8 + 1], { name = "Item " .. i, quality = 1, level = 1 }
		if i < 66 then client.held[math.floor(i / 16)][i % 16 + 1] = { id = 200 + i, count = 1 } end
	end
	client:event("BAG_CONTAINER_UPDATE")
	client:event("BAG_UPDATE_DELAYED")
	T.Settings.Set("size.scale", 1.4)
	client:settle()
	assert(env.TonalUIInventory:GetHeight() <= T.HUD.Root:GetHeight(), env.TonalUIInventory:GetHeight())
	equal(T.Settings.Get("inventory.columns"), 10, "the setting stays")
	equal(client.errors[1], nil)
end)

test("nothing runs once the window is closed, also when the interface was hidden", function()
	local client, T, env = stocked()
	over(client, T.Inventory.Window.Parts().grid)
	client.held[0][4] = nil
	client:event("BAG_UPDATE", 0)
	client:event("BAG_UPDATE_DELAYED")
	client:settle()
	client.classes[50] = 7
	client:loot(0, 9, 50, 1)
	T.HUD.Root:Hide()
	client:arrive(50)
	client:settle()
	env.ToggleBackpack()
	local count, layout = 0, T.Inventory.Window.Layout
	T.Inventory.Window.Layout = function(...) count = count + 1 return layout(...) end
	for _ = 1, 5 do pass(client) end
	equal(count, 0)
	T.HUD.Root:Show()
end)

test("items that load one by one cause one new layout", function()
	local client, T = stocked()
	for id = 60, 64 do client.classes[id] = 7 client.held[0][id - 54] = { id = id, count = 1 } end
	client:event("BAG_UPDATE", 0)
	client:event("BAG_UPDATE_DELAYED")
	client:settle()
	local count, layout = 0, T.Inventory.Window.Layout
	T.Inventory.Window.Layout = function(...) count = count + 1 return layout(...) end
	for id = 60, 64 do client:arrive(id) client:update(0.01) end
	pass(client)
	equal(count, 1)
end)

test("the dot of a new item stays gone once the pointer was on it", function()
	local client, T, env = stocked()
	client:loot(0, 5, 14, 1, { new = true })
	client:settle()
	local letter = button(env, 0, 5)
	letter.scripts.OnEnter(letter)
	T.Inventory.Window.Layout()
	equal(T.Inventory.Slot.Record(letter).new, false)
end)

test("Alt marks nothing when the player gave it one of the game's jobs", function()
	local client, _, env = stocked()
	for _, action in ipairs({ "CHATLINK", "DRESSUP", "SPLITSTACK" }) do
		client.modified = action
		altClick(client, button(env, 0, 2))
	end
	equal(next(client.env.TonalUIDB.inventory.marks), nil)
end)

test("a damaged place of the window keeps the marks", function()
	local client, T, env = stocked()
	altClick(client, button(env, 0, 2))
	client.env.TonalUIDB.inventory.x = "broken"
	equal(T.Settings.Place("inventory").marks["12::"], "favorite")
	equal(T.Settings.Place("inventory").x, nil)
end)

test("pointing at a bag lights the slot for free ones when it is of that kind", function()
	local client, T, env = stocked()
	client.bagIcons[32] = 133640
	client:swapBag(2, 8, 0)
	client:settle()
	local tile, ammo = button(env, 0, 6), button(env, 1, 1)
	local row = T.Inventory.Window.Parts().bags
	row[3].scripts.OnEnter(row[3])
	equal(tile.ownAlpha, true)
	equal(ammo.ownAlpha, false)
	row[3].scripts.OnLeave(row[3])
	equal(tile.ownAlpha, false)
end)

test("cleaning up in the view by kind says where its order shows", function()
	local client, T, env = stocked()
	local parts = T.Inventory.Window.Parts()
	parts.sort.scripts.OnClick(parts.sort)
	client:update(1 / 60)
	equal(client.sorts, 1)
	client:button("Show one grid")
	local words
	for _, w in ipairs(client.widgets) do
		if w.kind == "FontString" and w:IsVisible() and w.text == "The bags are cleaned up. Here items always stand by kind." then words = w end
	end
	equal(words ~= nil, true)
	client:click(client:button("Show one grid"))
	client:settle()
	equal(T.Settings.Get("inventory.view"), "unified")
	-- In one grid the new order is seen, so nothing has to be said.
	parts.sort.scripts.OnClick(parts.sort)
	client:update(1 / 60)
	equal(client.sorts, 2)
	equal(pcall(client.button, client, "Show one grid"), false)
	equal(client.errors[1], nil)
end)

test("after a clean-up everything is shown, also with the pointer on the slots", function()
	local client, T, env = stocked()
	-- Holes between the items, so the sort fills slots that have no button on the screen.
	for slot = 1, 5 do client.held[0][slot + 10], client.held[0][slot] = client.held[0][slot], nil end
	client:event("BAG_UPDATE", 0)
	client:event("BAG_UPDATE_DELAYED")
	client:settle()
	client.sortLate = true
	local function shown()
		local n = 0
		for slot = 1, client.held[0].size do
			local b = button(env, 0, slot)
			if client.held[0][slot] and b and b:IsShown() then n = n + 1 end
		end
		return n
	end
	local before = shown()
	assert(before > 0)
	local grid = button(env, 0, 1):GetParent():GetParent()
	for _, w in ipairs(client.widgets) do if w.IsMouseOver then w.IsMouseOver = function() return true end end end
	assert(grid)
	local parts = T.Inventory.Window.Parts()
	parts.sort.scripts.OnClick(parts.sort)
	client:update(0.2)
	client:update(1 / 60)
	equal(shown(), before)
end)

test("a right click on a bag sets what the clean-up and the merchant leave out", function()
	local client, T, env = stocked()
	local boxes = {}
	env.MenuUtil = { CreateContextMenu = function(_, build)
		build(nil, { CreateTitle = function() end, CreateCheckbox = function(_, words, get, set) boxes[words] = { get = get, set = set } end })
	end }
	local parts = T.Inventory.Window.Parts()
	for index, bag in ipairs({ 0, 1 }) do
		local b = parts.bags[index]
		equal(b.bag, bag)
		b.scripts.OnClick(b, "LeftButton")
		equal(next(boxes), nil, "a left click opens nothing")
		b.scripts.OnClick(b, "RightButton")
		for _, words in ipairs({ "Cleanup", "Sell Junk" }) do
			equal(boxes[words].get(), false)
			boxes[words].set()
			equal(boxes[words].get(), true)
		end
		boxes = {}
	end
	equal(client.bagFlags["1:1"], true)
	equal(client.bagFlags["1:64"], true)
	equal(client.bagFlags.sort, true)
	equal(client.errors[1], nil)
end)

test("the free slots of a bag for reagents do not count, whatever kind the game calls it", function()
	local client, T = stocked()
	local free, all = T.Inventory.Store.Free()
	client:swapBag(5, 14, 0)
	client:settle()
	equal(T.Inventory.Store.Size(5), 14)
	local after, total = T.Inventory.Store.Free()
	equal(after, free)
	equal(total, all)
end)

test("a bag for reagents that is cleaned up counts for the message", function()
	local client, T = stocked()
	client:swapBag(5, 14, 0)
	client.bagFlags.sort = true
	for bag = 1, 4 do client.bagFlags[bag .. ":1"] = true end
	local parts = T.Inventory.Window.Parts()
	parts.sort.scripts.OnClick(parts.sort)
	client:update(1 / 60)
	for _, w in ipairs(client.widgets) do
		assert(not (w.kind == "FontString" and w:IsVisible() and tostring(w.text):find("^Every bag is left out")), "not every bag")
	end
end)

test("with every bag left out, the clean-up says so", function()
	local client, T = stocked()
	client.bagFlags.sort = true
	for bag = 1, 4 do client.bagFlags[bag .. ":1"] = true end
	local parts = T.Inventory.Window.Parts()
	parts.sort.scripts.OnClick(parts.sort)
	client:update(1 / 60)
	local found = false
	for _, w in ipairs(client.widgets) do
		if w.kind == "FontString" and w:IsVisible() and tostring(w.text):find("^Every bag is left out") then found = true end
	end
	equal(found, true)
end)

test("a lock that ends while the bags are closed is not kept", function()
	local client, T = stocked()
	local Store = T.Inventory.Store
	client:lock(0, 1, true)
	equal(Store.Record(0, 1).locked, true)
	Store.Want(false)
	client:lock(0, 1, false)
	Store.Want(true)
	Store.Flush()
	equal(Store.Record(0, 1).locked, false)
end)
