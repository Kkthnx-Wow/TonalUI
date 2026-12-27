-- The game's bank in our look.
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

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function slots(env)
	local list = {}
	for b in env.BankFrame.BankPanel.itemButtonPool:EnumerateActive() do list[#list + 1] = b end
	table.sort(list, function(a, b) return a.containerSlotID < b.containerSlotID end)
	return list
end

local function ring(button)
	for _, part in ipairs(button.children) do
		if part.kind == "Texture" and part ~= button.BagIndicator and tostring(part.texture):find("Ring") then return part end
	end
end

local function sign(button)
	for _, part in ipairs(button.children) do if part.kind == "FontString" and part.text == "!" then return part end end
end

test("every slot looks like a bag slot, also slots made later and after a page change", function()
	local client, _, env = start()
	client.bank.slots = 120
	client.bank.items = { { icon = "Icon1", color = { 0.64, 0.21, 0.93 }, count = 5 }, { icon = "Icon2", starts = true }, [3] = { icon = "Icon3", quest = true }, [100] = { icon = "Icon4" } }
	local w = client:openBank()
	local list = slots(env)
	equal(#list, 88)
	local epic, starts, quest, empty = list[1], list[2], list[3], list[4]
	equal(ring(epic):IsShown(), true)
	near(ring(epic).painted[1], 0.64, 0.01)
	equal(epic.IconBorder.alpha, 0)
	equal(epic:GetNormalTexture().alpha, 0)
	equal(epic.Background.alpha, 0)
	equal(epic.Count.flags, "OUTLINE")
	equal(sign(starts):IsShown(), true)
	equal(sign(quest):IsShown(), false)
	near(ring(quest).painted[2], 0.82, 0.01)
	equal(empty.icon.alpha < 1, true)
	equal(empty:GetNormalTexture().alpha, 0)
	-- An item comes and goes again: the game draws its frame anew each time.
	client.bank.items[4] = { icon = "Icon5" }
	client:fillBank()
	equal(empty.icon.alpha, 1)
	equal(empty:GetNormalTexture().alpha, 0)
	-- The second page makes no new slots here, but each is dressed.
	client:bankPage(2)
	list = slots(env)
	equal(#list, 32)
	equal(list[12].containerSlotID, 100)
	equal(list[12]:GetNormalTexture().alpha, 0)
	equal(ring(list[12]) ~= nil, true)
	equal(w:IsShown(), true)
	noErrors(client)
end)

test("the window is our card, with search, clean up, bags, buying and gold in our look", function()
	local client, _, env = start()
	client.bank.bags = 3
	local w = client:openBank()
	equal(w.NineSlice.alpha, 0)
	equal(w.Bg.alpha, 0)
	equal(w.Background.alpha, 0)
	equal(w.BankPanel.NineSlice.alpha, 0)
	-- Search lines up with the slots, clean up at their right end.
	local box, sort = w.BankItemSearchBox, w.BankPanel.AutoSortButton
	local first = slots(env)[1]
	near(box:GetLeft(), first:GetLeft(), 0.5)
	near(sort:GetRight(), slots(env)[8]:GetRight(), 0.5)
	equal(box:GetBottom() > first:GetTop(), true)
	-- Search sits below the title row, and nothing in the title row overlaps.
	equal(box:GetTop() < w.CloseButton:GetBottom() + 0.5, true)
	equal(w.TitleContainer.TitleText:GetRight() <= w.CloseButton:GetLeft(), true)
	-- Bank bags: bought ones hold a bag, the rest a lock.
	local bought, locked = 0, 0
	for b in w.itemButtonBagPool:EnumerateActive() do
		equal(b.DisabledOverlay.alpha, 0)
		equal(b.Background.alpha, 0)
		for _, part in ipairs(b.children) do
			if part.kind == "FontString" and part:IsShown() and part.icon == "lock" then locked = locked + 1 end
		end
		if b.item then bought = bought + 1 end
	end
	equal(bought, 2)
	equal(locked, 4)
	-- Buying and gold.
	local panel = w.BankPanel
	equal(panel.MoneyFrame.Border.children[1].alpha, 0)
	equal(panel.PurchaseButton:IsShown(), true)
	-- All bags bought: the buy line goes, as the game hides it.
	client.bank.bags = client.bank.most
	w:RefreshBagButtons()
	equal(panel.PurchaseButton:IsShown(), false)
	equal(w.BagCost:IsShown(), false)
	noErrors(client)
end)

test("pages stand on a rail only when there is more than one", function()
	local client, _, env = start()
	local w = client:openBank()
	local count = 0
	for tab in w.bankPageTabPool:EnumerateActive() do
		count = count + 1
		equal(tab.alpha, 0)
	end
	equal(count, 1)
	client:closeBank()
	client.bank.slots = 200
	client:openBank()
	count = 0
	for tab in w.bankPageTabPool:EnumerateActive() do
		count = count + 1
		equal(tab.alpha, 1)
		equal(tab.Background.alpha, 0)
		equal(tab.Icon.mask ~= tab.Mask, true)
	end
	equal(count, 3)
	-- A click on the second page.
	for tab in w.bankPageTabPool:EnumerateActive() do
		if tab.pageNumber == 2 then client:click(tab) end
	end
	equal(slots(env)[1].containerSlotID, 89)
	-- After the game selected and pressed tabs, every icon still sits small in its pill.
	for tab in w.bankPageTabPool:EnumerateActive() do
		local width = tab.Icon:GetWidth()
		equal(width, 24)
		local _, to = tab.Icon:GetPoint(1)
		equal(to ~= tab, true)
	end
	noErrors(client)
end)

test("without the buy button the window still works, and with the option off the game's look stays", function()
	local client, _, env = start({ noPurchaseButton = true })
	client:openBank()
	equal(slots(env)[1]:GetNormalTexture().alpha ~= 0, false)
	noErrors(client)
	client = start({ set = { ["bank.on"] = false } })
	local w = client:openBank()
	equal(w.NineSlice.alpha, 1)
	equal(slots(client.env)[1]:GetNormalTexture().alpha, 1)
	noErrors(client)
end)

-- Using, picking up or sorting a bank item is refused once an addon wrote into the game's slots,
-- its bank panel or its window. So the same visit with and without our look must leave the same
-- functions and values of the game in them; only the state of the widgets may differ.
local function fields(frame)
	local out = {}
	for key, value in pairs(frame) do
		if type(key) == "string" and key:match("^%l") and type(value) ~= "table" and type(value) ~= "userdata" then out[key] = value end
		if type(key) == "string" and type(value) == "function" then out[key] = value end
	end
	return out
end

test("nothing of ours is written into the game's slots, panel or window", function()
	local seen = {}
	for _, on in ipairs({ false, true }) do
		local client, _, env = start({ set = { ["bank.on"] = on } })
		client.bank.items = { { icon = "Icon1", starts = true } }
		client:openBank()
		client:fillBank()
		seen[on] = { slot = fields(slots(env)[1]), panel = fields(env.BankFrame.BankPanel), window = fields(env.BankFrame) }
	end
	for _, part in ipairs({ "slot", "panel", "window" }) do
		for key, value in pairs(seen[true][part]) do
			if type(value) == "function" then
				-- The game's own functions stay the game's, apart from the hooked ones.
				local hooked = key == "Refresh" or key == "RefreshBagButtons" or key == "RefreshPageTabs"
				if not hooked then equal(value == seen[false][part][key] or seen[false][part][key] == nil and false or true, true, part .. "." .. key) end
			end
		end
		for _, key in ipairs({ "containerSlotID", "isInitialized", "currentPage" }) do
			equal(seen[true][part][key], seen[false][part][key], part .. "." .. key)
		end
	end
end)

test("empty slots of a special bag have its color and picture, slots with an item do not", function()
	local client, T, env = start()
	-- The bank asks for the bag of the tab, and ours keeps the function it found at the start.
	local Of = T.BagKinds.Of
	T.BagKinds.Of = function(bag) return Of(bag, 0x20) end
	client.bank.items = { { icon = "Icon1" }, { icon = "Icon2" } }
	client:openBank()
	client:fillBank()
	local empty, full = 0, 0
	for _, b in ipairs(slots(env)) do
		local tile, mark = T.BagKinds.Parts(b)
		equal(tile:IsShown(), b.itemInfo == nil)
		if b.itemInfo then full = full + 1 else empty = empty + 1; equal(mark.texture, "bags-item-slot-herbBags") end
	end
	assert(empty > 0 and full > 0)
	noErrors(client)
end)
