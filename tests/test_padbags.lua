-- The game's bag window with a controller: our look on it (Windows/Bags.lua), and our sections in it (Inventory/Pad.lua).
local Fake = require("fake")
local data = require("fake_inventory")
local stand = require("fake_padbags")

-- Potions, a weapon, cloth, a grey tooth and a key ring, with holes in the bags.
local KNOWN = {
	[858] = { name = "Lesser Healing Potion", quality = 1, class = 0 }, [30] = { name = "Axe", quality = 3, class = 2, subclass = 1 }, [31] = { name = "Boots", quality = 2, class = 4, subclass = 2 },
	[4306] = { name = "Silk Cloth", quality = 1, class = 7 }, [32] = { name = "Tooth", quality = 0, class = 15 }, [33] = { name = "Recipe", quality = 1, class = 9 }, [40] = { name = "Arrow", quality = 1, class = 6 },
}

local function tick(client)
	client:update(1 / 60)
	client:update(1 / 60)
end

local function start(set, options)
	options = options or {}
	local client = Fake.new({ gamepad = true, locale = options.locale, height = options.height, pad = options.pad, saved = { version = 1, profiles = { Default = set or {} } } })
	data(client)
	client.known = KNOWN
	for id, item in pairs(KNOWN) do client.classes[id] = item.class end
	client.held[0] = { size = 16, family = 0, { id = 4306, count = 20 }, { id = 858, count = 5 }, [4] = { id = 30 }, [7] = { id = 32, count = 3 }, [9] = { id = 31 } }
	client.held[1] = { size = 6, family = 1, { id = 40, count = 200 }, { id = 40, count = 120 } }
	client.held[2] = { size = 14, family = 0, { id = 858, count = 2 }, [3] = { id = 33 }, [12] = { id = 4306, count = 7 } }
	if options.fill then options.fill(client) end
	stand(client, options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env, client.env.ContainerFrameCombinedBags
end

local LOOK, OURS, OFF = { ["bags.on"] = true }, { ["bags.on"] = true, ["inventory.on"] = true }, { ["bags.on"] = false }

-- Nothing the game would refuse, and no field of the game changed.
local function clean(client)
	equal(client.errors[1], nil, "error")
	equal(client.refused[1], nil, "refused")
	equal(client.padWritten[1], nil, "written")
	equal(client.padFrames, 0, "frames on the buttons")
	-- What a press reads (ContainerFrame.lua:1503-1622): no value may come from a call of ours.
	local bar = client.env.GamepadBagBar.BagButtonArray
	for _, list in ipairs({ client.env.ContainerFrameCombinedBags.Items, bar, { client.env.ContainerFrameCombinedBags } }) do
		for _, b in ipairs(list) do equal(client.padStained(b), "", "not trusted") end
	end
end

local function opened(client)
	local window = client:padBags(true)
	client:update(1 / 60)
	client:update(1 / 60)
	return window
end

-- Bag and slot of every button that has a place, with that place from the lower right corner of the items.
local function places(client)
	local list, window = {}, client.env.ContainerFrameCombinedBags
	local _, _, right, _ = window.MoneyFrame:rect()
	local _, _, _, low = window.MoneyFrame:rect()
	for _, b in ipairs(window.Items) do
		if next(b.points) then
			local _, bottom, r = b:rect()
			list[#list + 1] = ("%d:%d %.1f %.1f"):format(b.bagID, b.slotID, right - r, bottom - low)
		end
	end
	return table.concat(list, "\n")
end

local function inside(window, w, what)
	local l, b, r, t = w:rect()
	local wl, wb, wr, wt = window:rect()
	assert(l >= wl and r <= wr and b >= wb and t <= wt, (what or "it") .. " is outside of the window")
end

-- ---------------------------------------------------------------------------
-- Look and window (Windows/Bags.lua)
-- ---------------------------------------------------------------------------

test("with a controller the bags get our look, and the game's pictures are gone", function()
	local client, _, _, window = start(LOOK)
	opened(client)
	local art = {}
	for _, name in ipairs(client:hintArt(window)) do
		-- Pictures of items, coins and bags, and the sign of the button that opens the search.
		if not name:find("^Icon%d") and name ~= "coin" and not name:find("^gamepad%-") and not name:find("^Interface\\Icons") and name ~= "IconShape" and not name:find("^bags%-item%-slot%-") then art[#art + 1] = name end
	end
	equal(table.concat(art, ", "), "")
	equal(window.NineSlice.alpha, 0)
	assert(window.TitleContainer.TitleText.font:find("Roboto"))
	assert(window.CountContainer.Count.font:find("Roboto"))
	clean(client)
end)

test("both switches off leave the window of the controller as it is", function()
	local client, _, _, window = start(OFF)
	opened(client)
	equal(window.NineSlice.alpha, 1)
	equal(window:GetHeight(), math.ceil((16 + 6 + 14 + 7) / 10) * 42 - 5 + 91)
	equal(client.padSlot(client, 0, 1).Highlight.alpha, 1)
	clean(client)
end)

test("our look moves no button", function()
	local plain, ours = start(OFF), start(LOOK)
	opened(plain)
	opened(ours)
	equal(places(ours), places(plain))
	equal(ours:padGrid(), true)
	clean(ours)
end)

test("title, free slots, search and its button share the head without touching", function()
	local client, _, env, window = start(LOOK)
	opened(client)
	local title, count, sign, box = window.TitleContainer.TitleText, window.CountContainer.Count, window.SearchBoxIcon, env.BagItemSearchBox
	for _, w in ipairs({ title, count, sign, box }) do inside(window, w) end
	assert(title:GetRight() < count:GetLeft(), "title and count")
	assert(sign:GetRight() < box:GetLeft(), "sign and field")
	local _, low = title:rect()
	assert(box:GetTop() < low, "field and title")
	local highest = 0
	for _, b in ipairs(window.Items) do if next(b.points) then highest = math.max(highest, b:GetTop()) end end
	assert(box:GetBottom() >= highest + 4, "field and items")
	-- The window grows for currencies, and the head keeps its room.
	client:watchTokens({ "420", "15" })
	client:padBags(false)
	opened(client)
	highest = 0
	for _, b in ipairs(window.Items) do if next(b.points) then highest = math.max(highest, b:GetTop()) end end
	assert(box:GetBottom() >= highest + 4, "field and items with currencies")
	clean(client)
end)

-- The line of ours that shows while the game lights a button.
local function focusRing(b)
	for _, part in ipairs(b.children) do
		if part.kind == "Texture" and part.layer == "HIGHLIGHT" and tostring(part.texture):find("Ring") then return part end
	end
end

test("the chosen button has our ring in place of the game's frame", function()
	local client, T, env, window = start(LOOK)
	opened(client)
	for _, b in ipairs({ client:padSlot(0, 1), client:padSlot(2, 5), env.GamepadBagBar:GetBagButton(0), env.GamepadBagBar:GetBagButton(3) }) do
		local ring = assert(focusRing(b), "no ring")
		local r, g, bl = T.Theme.Color("nightPrimary")
		near(ring.painted[1], r, 0.01); near(ring.painted[2], g, 0.01); near(ring.painted[3], bl, 0.01)
		assert(ring:GetWidth() > b:GetWidth(), "it hides the ring of the quality")
		assert(ring:GetWidth() < b:GetWidth() + 10, "it reaches the next button")
		equal(b.GetHighlightTexture(b).alpha < 0.2, true)
	end
	equal(client:padSlot(0, 1).Highlight.alpha, 0)
	equal(window.NineSlice.alpha, 0)
end)

test("bag buttons show an open bag, a closed one and an empty place, and LB and RB walk them", function()
	local client, _, env, window = start(LOOK)
	opened(client)
	local bar = env.GamepadBagBar
	local pack, second, none = bar:GetBagButton(0), bar:GetBagButton(2), bar:GetBagButton(4)
	equal(env.SmartNavigation:GetCurrentButton(), pack)
	equal(client:padStep(1), bar:GetBagButton(1))
	equal(client:padStep(-1), pack)
	equal(pack.icon.alpha, 1)
	equal(none.icon.alpha, 0)
	client:padCollapse(2)
	client:update(1 / 60)
	assert(second.icon.alpha < 1, "a closed bag looks open")
	equal(second:GetNormalTexture().alpha, 0)
	equal(second.SlotHighlightTexture.alpha, 0)
	assert(second:GetHighlightTexture().texture:find("TonalUI"), "the game's light came back")
	client:padCollapse(2)
	equal(second.icon.alpha, 1)
	-- A bag is put into the empty place.
	client:swapBag(4, 8)
	client:update(1 / 60)
	equal(none.icon.alpha, 1)
	equal(window:IsShown(), true)
	clean(client)
end)

test("opened for the first time in a fight, the buttons are dressed and nothing is refused", function()
	for _, set in ipairs({ LOOK, OURS }) do
		for _, late in ipairs({ false, true }) do
			local client, _, _, window = start(set, { late = late })
			client:padFight(true)
			opened(client)
			client:update(1 / 60)
			equal(client.madeInCombat, 0)
			equal(client:padSlot(0, 1):GetNormalTexture().alpha, 0)
			equal(client:padSlot(0, 1).Highlight.alpha, 0)
			client:loot(0, 3, 858, 1)
			client:update(1 / 60)
			client:update(1 / 60)
			equal(client:padSlot(0, 3).icon.alpha, 1)
			client:padBags(false)
			opened(client)
			client:padFight(false)
			client:update(1 / 60)
			equal(window:IsShown(), true)
			clean(client)
		end
	end
end)

test("using an item stays the game's, in a fight too", function()
	for _, set in ipairs({ LOOK, OURS }) do
		local client = start(set)
		client:padFight(true)
		opened(client)
		client:padChoose(client:padSlot(0, 2))
		local used = client:padUse()
		equal(used[1] .. ":" .. used[2], "0:2")
		clean(client)
	end
end)

test("the window stands clear of the controller buttons, and its hints of the edge of the screen", function()
	for _, set in ipairs({ LOOK, OURS }) do
		for _, height in ipairs({ 1080, 1440 }) do
			for _, scale in ipairs({ 1, 1.4 }) do
				local saved = { ["size.scale"] = scale }
				for key, value in pairs(set) do saved[key] = value end
				local client, T, env, window = start(saved, { height = height })
				opened(client)
				local l, b, r, t = window:rect()
				assert(l > env.GamepadMainActionBarFrame:GetRight(), "over the controller buttons")
				local _, low, right = window.footer.legend:rect()
				assert(low >= T.Bars.Floor() and right <= client.width, "the hints leave the screen or lie on the experience")
				assert(r <= client.width - 20 and t <= client.height, "the window leaves the screen")
				clean(client)
			end
		end
	end
end)

test("where the game protects the window, nothing is moved in a fight", function()
	for _, set in ipairs({ LOOK, OURS }) do
		local client, _, _, window = start(set, { protected = true })
		opened(client)
		client:padFight(true)
		client:loot(0, 3, 858, 1)
		client:update(1 / 60)
		client:update(1 / 60)
		client:padBags(false)
		opened(client)
		client:padFight(false)
		client:update(1 / 60)
		equal(window:IsShown(), true)
		clean(client)
	end
end)

-- ---------------------------------------------------------------------------
-- Sections (Inventory/Pad.lua)
-- ---------------------------------------------------------------------------

-- The headings that show, from the top and from the left.
local L10N = { "Favorites", "Equipment", "Consumables", "Quest items", "Trade goods", "Recipes", "Ammunition", "Keyring", "Other", "Junk", "Free slots", "Bags" }

local function headings(client)
	local window, found = client.env.ContainerFrameCombinedBags, {}
	local function look(frame)
		for _, child in ipairs(frame.children or {}) do
			if child.kind == "FontString" and child:IsVisible() then
				for _, name in ipairs(L10N) do if child.text == name then found[#found + 1] = child end end
			end
			look(child)
		end
	end
	look(window)
	table.sort(found, function(a, b)
		if math.abs(a:GetTop() - b:GetTop()) > 1 then return a:GetTop() > b:GetTop() end
		return a:GetLeft() < b:GetLeft()
	end)
	return found
end

-- Each heading with the buttons below it, up to the next heading in its line and the next line.
local function outline(client)
	local window, list, out = client.env.ContainerFrameCombinedBags, headings(client), {}
	for i, head in ipairs(list) do
		local right, low = math.huge, -math.huge
		for _, other in ipairs(list) do
			if math.abs(other:GetTop() - head:GetTop()) < 1 and other:GetLeft() > head:GetLeft() then right = math.min(right, other:GetLeft()) end
			if other:GetTop() < head:GetTop() - 1 then low = math.max(low, other:GetTop()) end
		end
		local under = {}
		for _, b in ipairs(window.Items) do
			if next(b.points) and b:GetTop() < head:GetTop() and b:GetTop() > low and b:GetLeft() >= head:GetLeft() - 1 and b:GetLeft() < right - 1 then under[#under + 1] = b end
		end
		table.sort(under, function(a, b)
			if math.abs(a:GetTop() - b:GetTop()) > 1 then return a:GetTop() > b:GetTop() end
			return a:GetLeft() < b:GetLeft()
		end)
		for n, b in ipairs(under) do under[n] = b.bagID .. ":" .. b.slotID end
		out[i] = head.text .. " = " .. table.concat(under, " ")
	end
	return table.concat(out, "\n")
end

-- Everything with a place lies in the window, below the field, and nothing covers anything.
local function tidy(client)
	local env, all = client.env, {}
	local window = env.ContainerFrameCombinedBags
	for _, b in ipairs(window.Items) do if next(b.points) then all[#all + 1] = b end end
	for _, b in ipairs(env.GamepadBagBar.BagButtonArray) do if next(b.points) then all[#all + 1] = b end end
	for _, head in ipairs(headings(client)) do all[#all + 1] = head end
	local field, money = env.BagItemSearchBox:GetBottom(), window.MoneyFrame:GetTop()
	for i, a in ipairs(all) do
		local al, ab, ar, at = a:rect()
		inside(window, a, "part " .. i)
		assert(at <= field - 4 + 0.01, "over the field")
		assert(ab >= money + 11.9, "over the money")
		near(math.max(12, al - window:GetLeft()), al - window:GetLeft(), 0.01); assert(ar <= window:GetRight() - 12 + 0.01, "beyond the margin")
		for j = i + 1, #all do
			local bl, bb, br, bt = all[j]:rect()
			assert(ar <= bl + 0.01 or br <= al + 0.01 or at <= bb + 0.01 or bt <= ab + 0.01, ("parts %d and %d lie on each other"):format(i, j))
		end
	end
	return all
end

local ALL = [[Equipment = 0:4 0:9
Consumables = 0:2 2:1
Trade goods = 0:1 2:12
Recipes = 2:3
Ammunition = 1:1 1:2
Junk = 0:7
Free slots = 0:3 1:3
Bags = ]]

test("the items stand in our sections, with one slot for all free ones", function()
	local client, _, env, window = start(OURS)
	opened(client)
	equal(outline(client), ALL)
	tidy(client)
	equal(client:padGrid(), false)
	-- The bags stand below all sections, the backpack first.
	local lowest = math.huge
	for _, b in ipairs(window.Items) do if next(b.points) then lowest = math.min(lowest, b:GetBottom()) end end
	local before
	for bag = 0, 5 do
		local b = env.GamepadBagBar:GetBagButton(bag)
		assert(b:GetTop() < lowest, "bag " .. bag)
		assert(not before or b:GetLeft() > before, "order of the bags")
		before = b:GetLeft()
	end
	clean(client)
end)

test("the d-pad reaches every item, every bag and the portrait", function()
	for _, view in ipairs({ "categories", "unified" }) do
		for _, fight in ipairs({ false, true }) do
			local client, _, env, window = start({ ["inventory.on"] = true, ["inventory.view"] = view })
			client:padFight(fight)
			opened(client)
			local seen = client:padReach(env.GamepadBagBar:GetBagButton(0))
			for _, b in ipairs(window.Items) do
				if next(b.points) then assert(seen[b], ("%s %s: %d:%d"):format(view, tostring(fight), b.bagID, b.slotID)) end
			end
			for bag = 0, 5 do assert(seen[env.GamepadBagBar:GetBagButton(bag)], view .. " bag " .. bag) end
			assert(seen[window.PortraitButton], view .. " portrait")
			clean(client)
		end
	end
end)

test("up from the backpack goes to the items, and down from the portrait to the first one", function()
	local client, _, env, window = start(OURS)
	opened(client)
	local up = client:padWalk("up")
	equal(up.isBag, nil)
	assert(up ~= window.PortraitButton)
	client:padChoose(window.PortraitButton)
	equal(client:padWalk("down"), client:padSlot(0, 4))
	equal(client:padWalk("up"), window.PortraitButton)
	equal(client:padWalk("down", "right"), client:padSlot(0, 9))
end)

test("a used up item leaves a gap until the bags open again, and new ones stand at the end", function()
	local client = start(OURS)
	opened(client)
	local b = client:padChoose(client:padSlot(0, 2))
	local l, low = b:rect()
	client.held[0][2] = nil
	client:event("BAG_UPDATE", 0)
	client:event("BAG_UPDATE_DELAYED")
	tick(client)
	local l2, low2 = b:rect()
	near(l2, l, 0.01); near(low2, low, 0.01)
	equal(client.env.SmartNavigation:GetCurrentButton(), b)
	-- The slot that stood for the free ones takes a new potion. Another one stands for them then.
	client:loot(0, 3, 858, 1)
	tick(client)
	equal(outline(client), (ALL:gsub("0:2 2:1", "0:2 2:1 0:3"):gsub("Free slots = 0:3", "Free slots = 0:5")))
	tidy(client)
	client:padBags(false)
	opened(client)
	equal(outline(client), (ALL:gsub("0:2 2:1", "2:1 0:3"):gsub("Free slots = 0:3", "Free slots = 0:2")))
	clean(client)
end)

test("a kind that was not there gets its section after the others", function()
	local client = start(OURS)
	client.known[50] = { name = "Orders", quality = 1, class = 12 }
	client.classes[50] = 12
	opened(client)
	client:loot(0, 3, 50, 1)
	tick(client)
	equal(outline(client), (ALL:gsub("Free slots = 0:3", "Quest items = 0:3\nFree slots = 0:5")))
	tidy(client)
	client:padBags(false)
	opened(client)
	equal(outline(client):match("Consumables[^\n]*\nQuest items = 0:3") ~= nil, true)
end)

-- Every place of the grid from its lower right corner, without a hole.
local function strict(client)
	local env = client.env
	local window, taken, n = env.ContainerFrameCombinedBags, {}, 0
	local right, low = window:GetRight() - 12, window.MoneyFrame:GetTop() + 12
	local function add(b)
		if not next(b.points) then return end
		local x, y = (right - b:GetRight()) / 42, (b:GetBottom() - low) / 42
		near(x, math.floor(x + 0.5), 0.001); near(y, math.floor(y + 0.5), 0.001)
		taken[math.floor(y + 0.5) * 100 + math.floor(x + 0.5)] = true
		n = n + 1
	end
	for _, b in ipairs(window.Items) do add(b) end
	for _, b in ipairs(env.GamepadBagBar.BagButtonArray) do add(b) end
	local across = math.floor((window:GetWidth() - 24 + 5) / 42 + 0.5)
	for i = 0, n - 1 do assert(taken[math.floor(i / across) * 100 + i % across], "a hole at " .. i) end
	return n
end

test("opened in a fight there is one grid in our order, and the sections come after the fight", function()
	local client, _, env = start(OURS)
	client:padFight(true)
	opened(client)
	equal(#headings(client), 0)
	equal(client:padGrid(), true)
	equal(strict(client), 10 + 2 + 6)
	tidy(client)
	client:padChoose(client:padSlot(0, 4))
	equal(client:padWalk("right"), client:padSlot(0, 9))
	equal(client:padWalk("right"), client:padSlot(0, 2))
	-- What comes in goes in front, so nothing moves under the hand.
	local l, low = client:padSlot(2, 3):rect()
	client:loot(0, 3, 858, 1)
	tick(client)
	local l2, low2 = client:padSlot(2, 3):rect()
	near(l2, l, 0.01); near(low2, low, 0.01)
	equal(strict(client), 10 + 2 + 6 + 1)
	client:padFight(false)
	tick(client)
	equal(client:padGrid(), false)
	equal(outline(client), (ALL:gsub("0:2 2:1", "0:2 2:1 0:3"):gsub("Free slots = 0:3", "Free slots = 0:5")))
	tidy(client)
	equal(env.SmartNavigation:GetCurrentButton(), client:padSlot(0, 2))
	clean(client)
end)

test("a fight that begins while the bags are open changes nothing in them", function()
	local client = start(OURS)
	opened(client)
	client:padFight(true)
	client:loot(0, 3, 858, 1)
	tick(client)
	equal(outline(client), (ALL:gsub("0:2 2:1", "0:2 2:1 0:3"):gsub("Free slots = 0:3", "Free slots = 0:5")))
	client:padFight(false)
	tick(client)
	tidy(client)
	clean(client)
end)

test("a fight that begins in the frame the bags open refuses nothing", function()
	local client = start(OURS)
	client:padBags(true)
	client:padFight(true)
	tick(client)
	-- The game still walks its grid, so there is one to walk.
	equal(#headings(client), 0)
	equal(strict(client), 10 + 2 + 6)
	client:padChoose(client.env.GamepadBagBar:GetBagButton(0))
	equal(client:padWalk("right"), client.env.GamepadBagBar:GetBagButton(1))
	client:padChoose(client:padSlot(0, 4))
	equal(client:padWalk("right"), client:padSlot(0, 9))
	tidy(client)
	clean(client)
	client:padFight(false)
	tick(client)
	equal(client:padGrid(), false)
	equal(outline(client), ALL)
	clean(client)
end)

-- SmartNavigation.lua:255-265 hooks CreateFrame: a frame of an addon below a window that the d-pad walks is refused in a fight.
test("larger bags in a fight bring new buttons, and no frame of ours is made for them", function()
	for _, set in ipairs({ LOOK, OURS }) do
		for _, before in ipairs({ false, true }) do
			for _, open in ipairs({ false, true }) do
				local client, _, env, window = start(set)
				if before then opened(client); if not open then client:padBags(false) end end
				client:padFight(true)
				if open and not before then opened(client) end
				local buttons = #window.Items
				for bag = 3, 5 do
					client:swapBag(bag, 20)
					for slot = 1, 18 do client:loot(bag, slot, 30, 1, { new = slot == 1 }) end
				end
				opened(client)
				tick(client)
				assert(#window.Items >= buttons + 60, "no new buttons")
				equal(client.madeInCombat, 0)
				-- They are dressed all the same, with pictures and texts.
				for _, b in ipairs(window.Items) do
					equal(b:GetNormalTexture().alpha, 0)
					equal(b.Highlight.alpha, 0)
					assert(focusRing(b), "no ring")
				end
				assert(client:padSlot(4, 1).NewItemTexture.texture:find("Dot%-"))
				clean(client)
				client:padFight(false)
				tick(client)
				if set == OURS then assert(#headings(client) > 0); tidy(client) end
				clean(client)
			end
		end
	end
end)

test("shown again in a fight, after a film or the map, there is one grid", function()
	local client, _, env, window = start(OURS)
	opened(client)
	local home = window:GetParent()
	home:Hide()
	client:padFight(true)
	-- The game may show it in a fight, only an addon may not.
	local guarded = home.protected
	home.protected = false
	home:Show()
	home.protected = guarded
	tick(client)
	equal(client:padGrid(), true)
	equal(#headings(client), 0)
	strict(client)
	client:padFight(false)
	tick(client)
	equal(client:padGrid(), false)
	equal(outline(client), ALL)
	clean(client)
end)

test("the items of a closed bag are gone, and come back with it", function()
	local client = start(OURS)
	opened(client)
	client:padCollapse(2)
	tick(client)
	equal(outline(client), (ALL:gsub("0:2 2:1", "0:2"):gsub("0:1 2:12", "0:1"):gsub("Recipes[^\n]*\n", "")))
	tidy(client)
	client:padCollapse(2)
	tick(client)
	equal(outline(client), ALL)
	clean(client)
end)

-- What of ours a button shows: the words on it.
local function wordsOn(b)
	local list = {}
	for _, part in ipairs(b.children) do
		if part.kind == "FontString" and part:IsVisible() and part.text and part.text ~= "" and part.alpha ~= 0 then list[#list + 1] = tostring(part.text) end
	end
	return table.concat(list, " ")
end

test("a slot of the game takes the color and picture of each new bag", function()
	local client, T = start(LOOK)
	opened(client)
	local tile, picture = T.BagKinds.Parts(client:padSlot(1, 3))
	equal(tile:IsShown(), true)
	equal(picture.texture, "bags-item-slot-quivers")
	client:swapBag(1, 6, 0x20)
	opened(client)
	tick(client)
	local _, now = T.BagKinds.Parts(client:padSlot(1, 3))
	equal(now, picture)
	equal(picture.texture, "bags-item-slot-herbBags")
	client:swapBag(1, 6, 0)
	opened(client)
	tick(client)
	equal(tile:IsShown(), false)
	equal(picture:IsShown(), false)
	clean(client)
end)

test("the free slots carry their number, and marks made with the mouse show", function()
	local client, T = start(OURS)
	local Rules, Store = T.Inventory.Rules, T.Inventory.Store
	opened(client)
	equal(wordsOn(client:padSlot(0, 3)), "22")
	equal(wordsOn(client:padSlot(1, 3)), "4")
	equal(wordsOn(client:padSlot(0, 4)), "")
	Rules.NextMark(Store.Record(0, 4))
	Rules.NextMark(Store.Record(2, 3)); Rules.NextMark(Store.Record(2, 3))
	client:padBags(false)
	opened(client)
	equal(outline(client):match("^Favorites = 0:4\nEquipment = 0:9") ~= nil, true)
	equal(wordsOn(client:padSlot(0, 4)), T.IconData.star)
	equal(wordsOn(client:padSlot(2, 3)), T.IconData.paid)
	-- The pool gives the buttons to other slots. Nothing stays on them.
	client:swapBag(4, 8)
	tick(client)
	local free = 0
	for _, b in ipairs(client.env.ContainerFrameCombinedBags.Items) do
		if wordsOn(b) == "30" then free = free + 1 end
		if wordsOn(b) == T.IconData.star then equal(b.bagID .. ":" .. b.slotID, "0:4") end
	end
	equal(free, 1)
	clean(client)
end)

test("one grid keeps the order of the bags", function()
	local client = start({ ["inventory.on"] = true, ["inventory.view"] = "unified" })
	opened(client)
	equal(#headings(client), 0)
	equal(client:padGrid(), true)
	equal(strict(client), 16 + 6 + 14 + 6)
	client:padChoose(client:padSlot(0, 1))
	equal(client:padWalk("right"), client:padSlot(0, 2))
	client:padBags(false)
	equal(client.errors[1], nil)
	clean(client)
end)

test("four slots for an authenticator have a row of their own, and stay out of the free ones", function()
	for _, fight in ipairs({ false, true }) do
		local client = start(OURS, { extended = true })
		client:padFight(fight)
		opened(client)
		tidy(client)
		for slot = 17, 20 do assert(next(client:padSlot(0, slot).points), "slot " .. slot) end
		if not fight then assert(client:padSlot(0, 17):GetLeft() < client:padSlot(0, 20):GetLeft()) end
		clean(client)
	end
end)

test("full bags stay on the screen, with more slots in a row", function()
	for _, height in ipairs({ 1080, 1440 }) do
		for _, fight in ipairs({ false, true }) do
			local client, _, env, window = start(OURS, { height = height, fill = function(client)
				local ids = { 858, 30, 31, 4306, 32, 33 }
				for bag = 0, 5 do
					client.held[bag] = { size = 36, family = 0 }
					for slot = 1, 34 do client.held[bag][slot] = { id = ids[(bag + slot) % 6 + 1], count = 1 } end
				end
			end })
			client:padFight(fight)
			opened(client)
			tidy(client)
			-- The stand-in measures a window in its own units from the corner of the screen.
			local scale = window:GetScale()
			assert(window:GetTop() * scale <= client.height and window:GetBottom() * scale >= 48 * scale, "it leaves the screen")
			assert(window:GetLeft() > env.GamepadMainActionBarFrame:GetRight(), "over the controller buttons")
			assert(height > 1080 or window:GetWidth() > 439, "it stayed narrow")
			clean(client)
		end
	end
end)

test("while the bags are closed nothing reads them", function()
	local client, _, env = start(OURS)
	opened(client)
	client:padBags(false)
	local reads, real = 0, env.C_Container.GetContainerItemInfo
	env.C_Container.GetContainerItemInfo = function(...) reads = reads + 1 return real(...) end
	client:loot(0, 3, 858, 1)
	tick(client)
	equal(reads, 0)
	opened(client)
	equal(outline(client):match("Consumables = 0:2 2:1 0:3") ~= nil, true)
end)

test("a new number of slots in a row counts at once", function()
	local client, T, _, window = start(OURS)
	opened(client)
	T.Settings.Set("inventory.columns", 12)
	equal(window:GetWidth(), 12 * 42 - 5 + 24)
	tidy(client)
	T.Settings.Set("inventory.view", "unified")
	strict(client)
	-- The menu of the portrait stays within reach, and so does everything else.
	local seen, wanted = client:padReach(client:padSlot(0, 1)), 0
	assert(seen[window.PortraitButton], "no way to the portrait")
	for _, b in ipairs(window.Items) do if next(b.points) then wanted = wanted + 1; assert(seen[b], b.bagID .. ":" .. b.slotID) end end
	equal(wanted, 16 + 6 + 14)
	T.Settings.Set("inventory.view", "categories")
	equal(client:padGrid(), false)
	tidy(client)
	clean(client)
end)

test("what an update of the game took away is left out, noted, and breaks nothing", function()
	local NEEDED = { UpdateItemSlots = true, UpdateFrameSize = true, UpdateItemLayout = true, UpdateFilterIcon = true, UpdateItems = true, CalculateExtraHeight = true }
	for _, name in ipairs({ "UpdateItemSlots", "UpdateFrameSize", "UpdateItemLayout", "UpdateFilterIcon", "UpdateItems", "CalculateExtraHeight", "UpdateSearchBox", "UpdateCurrencyFrames", "UpdateContainerFrameAnchors", "UpdateBorderAtlases" }) do
		local client, _, env, window = start(OURS, { lacks = name })
		opened(client)
		equal(client.errors[1], nil, name)
		equal(#headings(client) > 0, not NEEDED[name], name .. ": sections")
		equal(client:padGrid(), NEEDED[name] or false, name .. ": grid")
		equal(window.NineSlice.alpha, 0, name .. ": look")
		if name ~= "UpdateItems" and name ~= "UpdateItemSlots" then equal(client:padSlot(0, 1):GetNormalTexture().alpha, 0, name .. ": slots") end
		client:padCollapse(2)
		tick(client)
		assert(env.GamepadBagBar:GetBagButton(2).icon.alpha < 1, name .. ": closed bag")
		client:padFight(true)
		client:loot(0, 3, 858, 1)
		tick(client)
		client:padBags(false)
		opened(client)
		client:padFight(false)
		tick(client)
		local noted = false
		for key, when in pairs(env.TonalUIDB.gameLacks or {}) do noted = noted or key:find(name, 1, true) and when ~= "" end
		assert(noted, name .. " is not noted")
		clean(client)
	end
	local client, _, env = start(OURS)
	opened(client)
	equal(env.TonalUIDB.gameLacks, nil)
end)

-- ---------------------------------------------------------------------------
-- Another way to play, settings and late answers
-- ---------------------------------------------------------------------------

test("from the controller to the mouse and back without a reload", function()
	for _, set in ipairs({ OURS, LOOK }) do
		for _, open in ipairs({ false, true }) do
			local client, _, env, window = start(set)
			opened(client)
			if not open then client:padBags(false) end
			client:padSwitch(false)
			if open then tick(client); client:padBags(false) end
			opened(client)
			-- The game's order, as if our part was not there, in our look.
			local plain = start(OFF, { mouse = true })
			opened(plain)
			equal(places(client), places(plain))
			equal(#headings(client), 0)
			equal(window:GetHeight(), plain.env.ContainerFrameCombinedBags:GetHeight())
			equal(window:GetWidth(), plain.env.ContainerFrameCombinedBags:GetWidth())
			equal(wordsOn(client:padSlot(0, 3)), "")
			if set == OURS then for _, b in ipairs(env.GamepadBagBar.BagButtonArray) do equal(next(b.points), nil, "a bag lies on the items") end end
			local box, sort, close, title = env.BagItemSearchBox, env.BagItemAutoSortButton, window.CloseButton, window.TitleContainer.TitleText
			for _, w in ipairs({ box, sort, close, title, window.PortraitContainer.portrait }) do inside(window, w) end
			assert(box:GetRight() < sort:GetLeft(), "field and button")
			assert(title:GetRight() < close:GetLeft(), "title and button")
			assert(box:GetTop() < close:GetBottom(), "field and close")
			local highest = 0
			for _, b in ipairs(window.Items) do highest = math.max(highest, b:GetTop()) end
			assert(box:GetBottom() > highest, "field and items")
			near(window.PortraitContainer.portrait:GetLeft() - window:GetLeft(), 8, 0.01)
			client:loot(0, 3, 858, 1)
			client:padFight(true); tick(client); client:padFight(false); tick(client)
			client:padBags(false)
			clean(client)
			client:padSwitch(true)
			opened(client)
			equal(client:padGrid(), set == LOOK)
			if set == OURS then
				equal(outline(client), (ALL:gsub("0:2 2:1", "0:2 2:1 0:3"):gsub("Free slots = 0:3", "Free slots = 0:5")))
				tidy(client)
			end
			clean(client)
		end
	end
end)

test("from the mouse to the controller and back without a reload", function()
	for _, set in ipairs({ OURS, LOOK }) do
		local client, T, env, window = start(set, { mouse = true })
		local function toggle() env.ToggleBackpack(); tick(client) end
		toggle()
		equal(T.Inventory.Takeover.IsOpen(), set == OURS)
		toggle()
		client:padSwitch(true)
		toggle()
		-- The game's window is back, in the game's order, until the player reloads.
		equal(T.Inventory.Takeover.IsOpen(), false)
		equal(window:IsVisible(), true)
		equal(#headings(client), 0)
		equal(client:padGrid(), true)
		inside(window, env.BagItemSearchBox)
		inside(window, window.SearchBoxIcon)
		assert(window.SearchBoxIcon:GetRight() <= env.BagItemSearchBox:GetLeft(), "sign and field")
		toggle()
		client:padSwitch(false)
		toggle()
		equal(T.Inventory.Takeover.IsOpen(), set == OURS)
		equal(client.errors[1], nil)
		equal(client.refused[1], nil)
	end
end)

test("a switch to the controller while the bags are open shows the game's window only when the player opens it", function()
	for _, fight in ipairs({ false, true }) do
		local client, T, env, window = start(OURS, { mouse = true })
		local function toggle() env.ToggleBackpack(); tick(client) end
		toggle()
		equal(T.Inventory.Takeover.IsOpen(), true)
		client:padFight(fight)
		client:padSwitch(true)
		tick(client)
		equal(T.Inventory.Takeover.IsOpen(), false)
		equal(window:IsVisible(), false)
		if fight then
			-- Nothing of the game's moves in a fight, also not when the player opens and closes.
			toggle(); toggle(); toggle()
			equal(window:IsVisible(), false)
			equal(window:GetParent() ~= env.UIParent, true)
			client:padFight(false)
			tick(client)
			equal(window:IsVisible(), false)
		end
		equal(window:GetParent(), env.UIParent)
		equal(env.IsAnyBagOpen(), false)
		equal(#client.padShown, 0, "shown without the player")
		toggle()
		equal(window:IsVisible(), true)
		equal(table.concat(client.padShown, " "), "game")
		equal(client:padGrid(), true)
		equal(client.errors[1], nil)
		equal(client.refused[1], nil)
	end
end)

test("a setting changed in a fight comes when it ends, and so does a new size", function()
	local client, T, _, window = start(OURS)
	opened(client)
	local before = window:GetWidth()
	assert(before ~= 13 * 42 - 5 + 24)
	client:padFight(true)
	T.Settings.Set("inventory.columns", 13)
	tick(client)
	equal(window:GetWidth(), before)
	client:padFight(false)
	tick(client)
	equal(window:GetWidth(), 13 * 42 - 5 + 24)
	tidy(client)
	client:padFight(true)
	T.Settings.Set("inventory.view", "unified")
	client:padFight(false)
	tick(client)
	equal(#headings(client), 0)
	strict(client)
	clean(client)
	-- A larger interface leaves less room beside the controller buttons.
	T.Settings.Set("inventory.view", "categories")
	T.Settings.Set("inventory.columns", 20)
	T.Settings.Set("size.scale", 1.4)
	tick(client)
	assert(window:GetLeft() > client.env.GamepadMainActionBarFrame:GetRight(), "over the controller buttons")
	assert(window:GetRight() <= client.width - 20 + 0.01)
	tidy(client)
	-- The same place as at the next opening.
	local l, b, r, t = window:rect()
	client:padBags(false)
	opened(client)
	local l2, b2, r2, t2 = window:rect()
	equal(("%.1f %.1f %.1f %.1f"):format(l, b, r, t), ("%.1f %.1f %.1f %.1f"):format(l2, b2, r2, t2))
	clean(client)
end)

test("the chosen item used up in a fight keeps a place for the pointer after it", function()
	local client, _, env = start(OURS)
	client:padFight(true)
	opened(client)
	local b = client:padChoose(client:padSlot(2, 1))
	client.held[2][1] = nil
	client:event("BAG_UPDATE", 2)
	client:event("BAG_UPDATE_DELAYED")
	tick(client)
	client:padFight(false)
	tick(client)
	equal(env.SmartNavigation:GetCurrentButton(), b)
	assert(next(b.points), "the pointer stands on nothing")
	equal(outline(client):match("Free slots = 2:1 1:3") ~= nil, true)
	tidy(client)
	clean(client)
end)

test("when the game gives its navigation back later than the fight ends, the sections still come", function()
	local client = start(OURS)
	client:padFight(true)
	opened(client)
	client.restricted = true
	client:padFight(false)
	tick(client)
	equal(#headings(client), 0)
	clean(client)
	client:event("ADDON_RESTRICTION_STATE_CHANGED", 0, 0)
	client.restricted = false
	tick(client)
	equal(outline(client), ALL)
	equal(client:padGrid(), false)
	clean(client)
end)

test("a place the game does not tell leaves the number of slots the player chose", function()
	local client, _, env, window = start({ ["inventory.on"] = true, ["inventory.columns"] = 14 })
	local cluster = env.GamepadMainActionBarFrame
	env.GamepadMainActionBarFrame = setmetatable({}, { __index = function(_, key)
		return key == "GetRight" and function() return Fake.hide(cluster:GetRight()) end or cluster[key]
	end })
	opened(client)
	equal(window:GetWidth(), 14 * 42 - 5 + 24)
	tidy(client)
	clean(client)
end)

test("an item that is known late goes to its section, but not in a fight", function()
	for _, fight in ipairs({ false, true }) do
		local client = start(OURS)
		-- The game knows the kind of an item at once and its quality later, so junk comes late.
		local tooth = client.known[32]
		client.known[32] = nil
		opened(client)
		local early = outline(client)
		client:padFight(fight)
		client:arrive(32, tooth)
		for _ = 1, 60 do client:update(1 / 60) end
		assert(early:find("Other = 0:7", 1, true) and not early:find("Junk", 1, true), early)
		if fight then
			equal(outline(client), early)
			client:padFight(false)
			tick(client)
		end
		equal(outline(client), ALL)
		clean(client)
	end
end)

test("notes on missing functions of another build go away", function()
	local client, T, env = start(OURS, { lacks = "UpdateSearchBox" })
	local version, build = env.GetBuildInfo()
	local notes = env.TonalUIDB.gameLacks
	notes.Old, notes.Now = "2026-12-01 10:00:00, 1.60.0.1", ("2026-12-01 10:00:00, %s.%s"):format(version, build)
	T.Fire("Ready")
	equal(notes.Old, nil)
	assert(notes.Now)
	assert(notes["ContainerFrameCombinedBags.UpdateSearchBox"])
end)

-- ---------------------------------------------------------------------------
-- After the look was judged
-- ---------------------------------------------------------------------------

test("a new item has a dot in its corner, and only the chosen one and those of a bag have a ring", function()
	local client, T, env, window = start(OURS)
	client.held[0][4].new = true
	opened(client)
	local b = client:padSlot(0, 4)
	local dot = b.NewItemTexture
	equal(dot:IsShown(), true)
	assert(dot.texture:find("Dot%-16"), "no dot with an edge: " .. tostring(dot.texture))
	near(dot:GetWidth(), 10, 0.01); near(dot:GetHeight(), 10, 0.01)
	near(b:GetRight() - dot:GetRight(), 2, 0.01); near(b:GetTop() - dot:GetTop(), 2, 0.01)
	local r, g, bl = T.Theme.Color("nightRed")
	near(dot.painted[1], r, 0.01); near(dot.painted[2], g, 0.01); near(dot.painted[3], bl, 0.01)
	T.Settings.Set("theme.dark", false)
	r = T.Theme.Color("nightRed")
	near(dot.painted[1], r, 0.01)
	assert(b.BagIndicator.texture:find("Ring"))
	clean(client)
	-- With the mouse the ring stays.
	local mouse = Fake.new({})
	mouse:loadAll(); mouse:event("PLAYER_LOGIN"); mouse:event("PLAYER_ENTERING_WORLD"); mouse:settle()
	mouse.items[0] = { { icon = "Icon1", new = true } }
	mouse:openBags(true)
	for _, item in ipairs(mouse.env.ContainerFrameCombinedBags.Items) do
		if item.bag == 0 and item.slot == 1 then assert(item.NewItemTexture.texture:find("Ring")) end
	end
end)

test("the bags stand below a heading of their own and keep the size the game gave them", function()
	local client, _, env = start(OURS)
	opened(client)
	local list = headings(client)
	local last = list[#list]
	equal(last.text, "Bags")
	for bag = 0, 5 do
		local b = env.GamepadBagBar:GetBagButton(bag)
		near(last:GetBottom() + last:GetHeight() / 2 - b:GetTop(), 10 + 4, 0.01)
		-- The game's grid takes its step from the first button in its list, which can be a bag (AnchorUtil.lua:127).
		equal(b:GetWidth(), 37)
	end
end)

test("everything in the head keeps the same margin as the items", function()
	for _, case in ipairs({ { OURS, 12 }, { LOOK, 8 } }) do
		local client, _, env, window = start(case[1])
		opened(client)
		local portrait, count, sign, box, title = window.PortraitContainer.portrait, window.CountContainer.Count, window.SearchBoxIcon, env.BagItemSearchBox, window.TitleContainer.TitleText
		near(portrait:GetLeft() - window:GetLeft(), case[2], 0.01)
		near(sign:GetLeft() - window:GetLeft(), case[2], 0.01)
		near(window:GetRight() - box:GetRight(), case[2], 0.01)
		near(window:GetRight() - count:GetRight(), case[2], 0.01)
		equal(title.fontSize, 22)
		assert(title.font:find("Regular"))
		equal(box:GetHeight(), 32)
		equal(box.fontSize, 14)
		local first = client:padSlot(0, 4)
		if case[1] == OURS then
			near(first:GetLeft() - window:GetLeft(), 12, 0.01)
			near(headings(client)[1]:GetLeft() - window:GetLeft(), 12, 0.01)
		end
		clean(client)
	end
end)

test("long German hints stay on the screen, and the window holds still while the d-pad walks", function()
	local ITEM = { { "PAD1", "Auswählen" }, { "PAD3", "Benutzen" }, { "PAD4", "Weitere Aktionen" }, { "PAD2", "Schließen" } }
	local BAG = { { "PAD1", "Auswählen" }, { "PAD3", "Zusammenklappen" }, { "PAD4", "Weitere Aktionen" }, { "PAD2", "Schließen" } }
	for _, set in ipairs({ LOOK, OURS }) do
		local client, _, env, window = start(set, { locale = "deDE", prompts = ITEM })
		opened(client)
		local legend = window.footer.legend
		assert(legend:GetWidth() > 430, "the words are not long enough to prove anything")
		assert(legend:GetRight() <= client.width - 8 + 0.01, "the hints leave the screen")
		-- A bag has longer words. The window does not follow each step.
		local right = window:GetRight()
		window.footer.prompts = BAG
		window.footer:Refresh()
		local widest = legend:GetWidth()
		client:event("BAG_UPDATE", 0)
		tick(client)
		equal(window:GetRight(), right)
		client:padBags(false)
		window.footer.prompts = ITEM
		opened(client)
		-- Our own layout is wider here, so there the hints fit anyway.
		near(client.width - window:GetRight(), math.max(20, widest + 8 - window:GetWidth()), 0.01)
		if set == LOOK then assert(window:GetRight() < right - 1, "it learned nothing") end
		window.footer.prompts = BAG
		window.footer:Refresh()
		assert(legend:GetRight() <= client.width - 8 + 0.01, "the longer hints leave the screen")
		assert(window:GetLeft() > env.GamepadMainActionBarFrame:GetRight(), "over the controller buttons")
		clean(client)
	end
	-- Short ones leave it where the game wants it.
	local client, _, _, window = start(OURS)
	opened(client)
	equal(window:GetRight(), client.width - 20)
end)

test("after the game's clean-up each item stands under its own heading", function()
	local client, T, env = start(OURS)
	client.sortLate = true
	opened(client)
	local before = outline(client)
	env.C_Container.SortBags()
	client:update(0.2)
	tick(client)
	assert(outline(client) ~= before)
	local after = outline(client)
	client:padBags(false)
	opened(client)
	equal(outline(client), after)
	clean(client)
end)
