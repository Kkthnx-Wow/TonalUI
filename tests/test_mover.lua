-- Moving items between the bags and the bank (Inventory/Mover.lua) and its button (Windows/Bank.lua).
local Fake = require("fake")
local bags = require("fake_inventory")

-- Items: 1 linen, 2 copper, 3 arcane powder (class reagent), 4 dynamite, 5 rod (does not stack), 6 potion, 7 sword, 8 jade.
local KNOWN = {
	{ name = "Linen Cloth", stack = 20, class = 7, subclass = 5, reagent = true },
	{ name = "Copper Ore", stack = 20, class = 7, subclass = 7, reagent = true },
	{ name = "Arcane Powder", stack = 20, class = 5, subclass = 0 },
	{ name = "Rough Dynamite", stack = 20, class = 7, subclass = 2 },
	{ name = "Runed Copper Rod", stack = 1, class = 7, subclass = 12 },
	{ name = "Healing Potion", stack = 5, class = 0, subclass = 1 },
	{ name = "Copper Sword", stack = 1, class = 2, subclass = 7 },
	{ name = "Jade", stack = 20, class = 3, subclass = 7, reagent = true },
}

-- held: { [bag] = { size = n, family = n, [slot] = { id, count, more } } }
local function start(held, options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	bags(client)
	for id, data in ipairs(KNOWN) do
		data.quality, data.level, data.sell = data.quality or 1, 10, 5
		client.known[id], client.classes[id] = data, data.class
	end
	client.held = {}
	for bag = -1, 14 do client.held[bag] = { size = 0, family = 0 } end
	client.held[0].size, client.held[6].size = 16, 48
	for bag, b in pairs(held) do
		local into = client.held[bag]
		into.size, into.family = b.size or into.size, b.family or 0
		for slot, item in pairs(b) do
			if type(slot) == "number" then
				into[slot] = { id = item[1], count = item[2] or 1 }
				for k, v in pairs(item) do if type(k) == "string" then into[slot][k] = v end end
			end
		end
	end
	client.env.print = function(text) client.said[#client.said + 1] = text end
	client.said = {}
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	client:openBank()
	client.said = {}
	return client, T.Inventory.Mover, T
end

local function run(client, Mover, what)
	Mover.Start(what)
	for _ = 1, 10 do client:settle() end
	equal(Mover.IsMoving(), false, "still moving")
	equal(client.carried, nil, "on the cursor")
	equal(client.errors[1], nil, "errors")
end

-- "slot:id x count" of a bag, in order.
local function inside(client, bag)
	local out = {}
	for slot = 1, client.held[bag].size do
		local item = client.held[bag][slot]
		if item then out[#out + 1] = ("%d:%dx%d"):format(slot, item.id, item.count or 1) end
	end
	return table.concat(out, " ")
end

test("materials go to the bank, what you use stays", function()
	local client, Mover = start({ [0] = { { 1, 20 }, { 3, 20 }, { 4, 10 }, { 5 }, { 6, 5 }, { 7 }, { 8, 2 }, { 2, 5 } } })
	run(client, Mover, "materials")
	equal(inside(client, 6), "1:1x20 2:8x2 3:2x5")
	equal(inside(client, 0), "2:3x20 3:4x10 4:5x1 5:6x5 6:7x1")
	equal(#client.said, 1)
	equal(client.said[1], "TonalUI: Put in the bank: 27")
end)

test("stacks in the bank are filled before a new one begins", function()
	local client, Mover = start({ [0] = { { 1, 20 }, { 1, 3 } }, [6] = { [4] = { 1, 15 }, [9] = { 1, 20 } } })
	run(client, Mover, "materials")
	equal(inside(client, 6), "1:1x18 4:1x20 9:1x20")
	equal(inside(client, 0), "")
	equal(client.said[1], "TonalUI: Put in the bank: 23")
end)

test("favorites, junk and quest items stay", function()
	local client, Mover, T = start({ [0] = { { 1, 5 }, { 2, 5 }, { 8, 5, quest = true } } })
	T.Settings.Place("inventory").marks = { ["1::"] = "favorite", ["2::"] = "junk" }
	run(client, Mover, "materials")
	equal(inside(client, 6), "")
	equal(client.said[1], "TonalUI: Nothing to move")
end)

test("a full bank says so, and what still fits is moved", function()
	local client, Mover = start({ [0] = { { 1, 10 }, { 2, 10 } }, [6] = { size = 1, { 2, 15 } } })
	run(client, Mover, "materials")
	equal(inside(client, 6), "1:2x20")
	equal(inside(client, 0), "1:1x10 2:2x5")
	equal(client.said[1], "TonalUI: Put in the bank: 5. The bank is full.")
end)

test("bags for one kind of thing come first and take nothing else", function()
	local client, Mover = start({ [0] = { { 1, 5 }, { 2, 5 } }, [7] = { size = 4, family = 1024 }, [8] = { size = 4 } })
	client.families = { [2] = 1024 }
	run(client, Mover, "materials")
	equal(inside(client, 7), "1:2x5")
	equal(inside(client, 6), "1:1x5")
end)

test("what the bank already has goes there, whatever it is", function()
	local client, Mover = start({ [0] = { { 6, 3 }, { 7 }, { 1, 5 } }, [6] = { { 6, 1 }, { 1, 2 } } })
	run(client, Mover, "known")
	equal(inside(client, 6), "1:6x4 2:1x7")
	equal(inside(client, 0), "2:7x1")
end)

test("materials come out, into the reagent bag first", function()
	local client, Mover = start({ [0] = { { 2, 18 } }, [5] = { size = 1 }, [6] = { { 1, 5 }, { 2, 5 }, { 3, 5 }, { 6, 2 } } })
	run(client, Mover, "take")
	equal(inside(client, 5), "1:1x5")
	equal(inside(client, 0), "1:2x20 2:2x3")
	equal(inside(client, 6), "3:3x5 4:6x2")
	equal(client.said[1], "TonalUI: Taken out of the bank: 10")
end)

test("what the search shows goes in or comes out, and nothing without a search", function()
	local client, Mover = start({ [0] = { { 1, 5 }, { 7 } }, [6] = { { 1, 2 }, { 7 } } })
	equal(Mover.Searching(), false)
	run(client, Mover, "found")
	equal(inside(client, 6), "1:1x2 2:7x1")
	client.env.C_Container.SetItemSearch("sword")
	equal(Mover.Searching(), true)
	run(client, Mover, "found")
	equal(inside(client, 0), "1:1x5")
	equal(inside(client, 6), "1:1x2 2:7x1 3:7x1")
	run(client, Mover, "takefound")
	equal(inside(client, 0), "1:1x5 2:7x1 3:7x1")
	equal(inside(client, 6), "1:1x2")
end)

test("a bag that refuses an item is passed over", function()
	local client, Mover = start({ [5] = { size = 2 }, [6] = { { 1, 5 } } })
	client.refuse = function(bag) return bag == 5 end
	run(client, Mover, "take")
	equal(inside(client, 0), "1:1x5")
	equal(client.said[1], "TonalUI: Taken out of the bank: 5")
	-- Refused everywhere: it stays, and the cursor is empty.
	client.refuse = function() return true end
	run(client, Mover, "materials")
	equal(inside(client, 0), "1:1x5")
	equal(client.said[2], "TonalUI: The game did not move everything")
end)

test("a server that does not answer ends it", function()
	local client, Mover = start({ [0] = { { 1, 5 }, { 2, 5 }, { 8, 5 }, { 1, 6 }, { 2, 6 } } })
	client.deaf = true
	run(client, Mover, "materials")
	equal(#client.moves, 1)
	equal(client.said[1], "TonalUI: The game did not move everything")
end)

test("after a late answer nothing else is sent to the same slot", function()
	local client, Mover = start({ [0] = { { 1, 5 }, { 2, 5 }, { 8, 5 } } })
	client.latency = 3.5
	run(client, Mover, "materials")
	equal(table.concat(client.moves, " "), "0:1>6:1")
	equal(inside(client, 6), "1:1x5")
	equal(inside(client, 0), "2:2x5 3:8x5")
end)

test("a locked item stays and that is said", function()
	local client, Mover = start({ [0] = { { 1, 5, locked = true }, { 2, 5 } } })
	run(client, Mover, "materials")
	equal(inside(client, 6), "1:2x5")
	equal(client.said[1], "TonalUI: Put in the bank: 5. The game did not move everything.")
end)

test("bound and unbound stacks are not mixed", function()
	local client, Mover = start({ [0] = { { 1, 5, bound = true } }, [6] = { { 1, 5 } } })
	run(client, Mover, "materials")
	equal(inside(client, 6), "1:1x5 2:1x5")
end)

test("items the game has not loaded yet are waited for", function()
	local client, Mover = start({ [6] = { { 2, 5 } } })
	local copper = client.known[2]
	client.known[2] = nil
	client.held[6][2] = { id = 1, count = 5 }
	local linen = client.known[1]
	client.known[1] = nil
	Mover.Start("take")
	for _ = 1, 20 do client:update(1 / 60) end
	equal(#client.moves, 0)
	client.known[1], client.known[2] = linen, copper
	for _ = 1, 10 do client:settle() end
	equal(inside(client, 0), "1:2x5 2:1x5")
	equal(client.said[1], "TonalUI: Taken out of the bank: 10")
end)

test("an error on the way does not block the next click", function()
	local client, Mover = start({ [0] = { { 1, 5 } } })
	local C = client.env.C_Container
	local real = C.GetContainerNumFreeSlots
	C.GetContainerNumFreeSlots = function() error("broken") end
	equal(pcall(Mover.Start, "materials"), false, "the error is not hidden")
	equal(Mover.IsMoving(), false)
	C.GetContainerNumFreeSlots = real
	run(client, Mover, "materials")
	equal(inside(client, 6), "1:1x5")
end)

test("it does not start with a full cursor, in a fight or away from the bank", function()
	local client, Mover = start({ [0] = { { 1, 5 } } })
	client.carried = "spell"
	Mover.Start("materials")
	equal(client.said[1], "TonalUI: Put down what you hold first")
	client.carried, client.combat = nil, true
	Mover.Start("materials")
	equal(client.said[2], "TonalUI: Not during a fight")
	client.combat = false
	client:closeBank()
	Mover.Start("materials")
	client:settle()
	equal(#client.moves, 0)
	equal(#client.said, 2)
end)

test("closing the bank, a fight or taking something up stops it", function()
	for _, stop in ipairs({ "bank", "fight", "cursor" }) do
		local client, Mover = start({ [0] = { { 1, 20 }, { 1, 20 }, { 1, 20 }, { 1, 20 } } })
		Mover.Start("materials")
		for _ = 1, 9 do client:update(1 / 60) end
		if stop == "bank" then client:closeBank() elseif stop == "fight" then client.combat = true else client.carried = "spell" end
		client:settle()
		equal(Mover.IsMoving(), false, stop)
		equal(#client.moves < 4, true, stop)
		equal(client.carried, stop == "cursor" and "spell" or nil, stop)
		equal(client.errors[1], nil, "errors")
		-- What was sent before is counted, for it still arrives.
		for _ = 1, 3 do client:settle() end
		local there = 0
		for slot = 1, 48 do there = there + (client.held[6][slot] and client.held[6][slot].count or 0) end
		equal(client.said[1]:match("%d+"), tostring(there), stop)
		equal(#client.said, 1, stop)
	end
end)

test("a second click while it runs changes nothing", function()
	local client, Mover = start({ [0] = { { 1, 20 }, { 2, 20 } } })
	Mover.Start("materials")
	Mover.Start("take")
	for _ = 1, 4 do client:settle() end
	equal(inside(client, 6), "1:1x20 2:2x20")
	equal(#client.said, 1)
end)

local function button(client)
	for _, b in ipairs(client.env.BankFrame.children) do
		for _, part in ipairs(b.children or {}) do if part.icon == "archive" then return b end end
	end
end

test("the button stands beside clean up, a click deposits and the right button opens the menu", function()
	local client = start({ [0] = { { 1, 20 } }, [6] = { { 6, 1 } } })
	local env, w = client.env, client.env.BankFrame
	local b = button(client)
	local sort, box = w.BankPanel.AutoSortButton, w.BankItemSearchBox
	equal(b:GetRight() <= sort:GetLeft(), true)
	equal(box:GetRight() < b:GetLeft(), true)
	near((b:GetTop() + b:GetBottom()) / 2, (sort:GetTop() + sort:GetBottom()) / 2, 0.5)
	client:click(b)
	client:settle()
	equal(inside(client, 6), "1:6x1 2:1x20")
	local made, on = {}, {}
	env.MenuUtil = { CreateContextMenu = function(_, build)
		build(nil, { CreateTitle = function() end, CreateDivider = function() end, CreateButton = function(_, words, fn)
			made[#made + 1] = words; made[words] = fn
			return { SetEnabled = function(_, value) on[words] = value end }
		end })
	end }
	b.scripts.OnClick(b, "RightButton")
	equal(table.concat(made, ", "), "Deposit materials, Deposit what the bank already has, Take out materials, Deposit what you searched for, Take out what you searched for")
	equal(on["Take out what you searched for"], false)
	made["Take out materials"]()
	client:settle()
	equal(inside(client, 0), "1:1x20")
	equal(client.errors[1], nil, "errors")
end)

test("with a controller the button opens the menu, for it has no right click", function()
	local client = start({ [0] = { { 1, 20 } } }, { gamepad = true })
	local b, opened = button(client), 0
	client.env.MenuUtil = { CreateContextMenu = function() opened = opened + 1 end }
	b.scripts.OnClick(b, "LeftButton")
	client:settle()
	equal(opened, 1)
	equal(#client.moves, 0)
end)

test("without our look of the bank there is no button", function()
	local client = start({}, { set = { ["bank.on"] = false } })
	equal(button(client), nil)
end)
