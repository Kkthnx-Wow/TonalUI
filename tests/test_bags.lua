-- The game's bag windows in our look.
local Fake = require("fake")

local function start(saved, options)
	options = options or {}
	options.saved = saved
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function slotOf(window, bag, slot)
	for _, b in ipairs(window.Items) do if b.bag == bag and b.slot == slot then return b end end
end

-- Our ring in the color of the quality.
local function ring(button)
	for _, part in ipairs(button.children) do
		if part.kind == "Texture" and part ~= button.NewItemTexture and part ~= button.BagIndicator and tostring(part.texture):find("Ring") then return part end
	end
end

local function sign(button)
	for _, part in ipairs(button.children) do if part.kind == "FontString" and part.text == "!" then return part end end
end

test("items have a ring in the color of their quality, empty slots only our tile", function()
	local client = start()
	client.items[0] = { { icon = "Icon1", color = { 0.64, 0.21, 0.93 } }, { icon = "Icon2" } }
	for _, whole in ipairs({ true, false }) do
		local window = client:openBags(whole)[1]
		local epic, plain, empty = slotOf(window, 0, 1), slotOf(window, 0, 2), slotOf(window, 0, 3)
		equal(ring(epic):IsShown(), true)
		near(ring(epic).painted[1], 0.64, 0.01)
		equal(epic.IconBorder.alpha, 0)
		equal(epic.icon.alpha, 1)
		equal(ring(plain):IsShown(), false)
		equal(empty.icon.alpha, 0)
		equal(empty:GetNormalTexture().alpha, 0)
		equal(empty.EmptyBagIcon.alpha, 0)
		equal(epic.Count.flags, "OUTLINE")
		-- An item comes into the empty slot, and goes again.
		client.items[0][3] = { icon = "Icon3" }
		client:fillBags()
		equal(empty.icon.alpha, 1)
		client.items[0][3] = nil
		client:fillBags()
		equal(empty.icon.alpha, 0)
	end
	equal(client.errors[1], nil)
end)

test("items for quests have a golden ring, and a sign when they start one", function()
	local client = start()
	client.items[0] = { { icon = "Icon1", quest = true }, { icon = "Icon2", starts = true }, { icon = "Icon3" } }
	local window = client:openBags(true)[1]
	local for_, starts, plain = slotOf(window, 0, 1), slotOf(window, 0, 2), slotOf(window, 0, 3)
	equal(ring(for_):IsShown(), true)
	near(ring(for_).painted[2], 0.82, 0.01)
	equal(sign(for_):IsShown(), false)
	equal(sign(starts):IsShown(), true)
	equal(sign(plain):IsShown(), false)
	equal(starts.IconQuestTexture.alpha, 0)
	-- The same button for another item.
	client.items[0][2] = { icon = "Icon4" }
	client:fillBags()
	equal(sign(starts):IsShown(), false)
	equal(ring(starts):IsShown(), false)
end)

test("a new item flashes with our ring", function()
	local client = start()
	client.items[0] = { { icon = "Icon1", new = true } }
	local b = slotOf(client:openBags(true)[1], 0, 1)
	assert(b.NewItemTexture.texture:find("Ring"), "the game's picture")
	client:fillBags()
	assert(b.NewItemTexture.texture:find("Ring"), "the game's picture came back")
	equal(client.errors[1], nil)
end)

test("the field and the button to clean up stand in one line above the items, in both kinds", function()
	local client, _, env = start()
	local box, sort = env.BagItemSearchBox, env.BagItemAutoSortButton
	for _, whole in ipairs({ true, false, true }) do
		local window = client:openBags(whole)[1]
		equal(box:GetParent(), window)
		local l, b, r, t = box:rect()
		local sl, sb, sr, st = sort:rect()
		near((b + t) / 2, (sb + st) / 2, 0.1)
		assert(r < sl, "they touch")
		near(l - window:GetLeft(), window:GetRight() - sr, 0.6)
		local highest = 0
		for _, item in ipairs(window.Items) do local _, _, _, top = item:rect(); highest = math.max(highest, top) end
		assert(b > highest + 4, "no room above the items")
		local _, titleBottom = window.TitleContainer.TitleText:rect()
		assert(t < titleBottom, "the field touches the title")
	end
	sort:Click("LeftButton")
	equal(client.sorted, true)
end)

test("the game's signs in the field stay gone while you type", function()
	local client, _, env = start()
	client:openBags(true)
	client:search("lin")
	equal(env.BagItemSearchBox.searchIcon.texture, nil)
	equal(env.BagItemSearchBox.clearButton:IsShown(), true)
	equal(env.BagItemSearchBox.clearButton.Icon.texture, nil)
end)

test("a line around the field shows while you type in it", function()
	local client, _, env = start()
	client:openBags(true)
	local box, ring = env.BagItemSearchBox, nil
	for _, region in ipairs({ box:GetRegions() }) do
		if region.role == "nightPrimary" then
			ring = region
		end
	end
	assert(ring, "no line")
	equal(ring:IsShown(), false)
	box:SetFocus()
	equal(ring:IsShown(), true)
	box:ClearFocus()
	equal(ring:IsShown(), false)
end)

test("clicks on items stay the game's, also in combat", function()
	local client = start()
	client.items[1] = { { icon = "Icon1" } }
	client.combat = true
	client:event("PLAYER_REGEN_DISABLED")
	local windows = client:openBags(false)
	slotOf(windows[2], 1, 1):Click("RightButton")
	equal(client.usedItem[1], 1)
	equal(client.usedItem[3], "RightButton")
	equal(client.errors[1], nil)
end)

test("the first bag keeps clear of our upright bars, the others stand on it", function()
	local client, T, env = start()
	local windows = client:openBags(false)
	assert(windows[1]:GetRight() * T.Bars.Scaled(windows[1]) <= T.HUD.Root:GetWidth() - T.Bars.Side() + 0.5, "under the bars")
	local _, to = windows[2]:GetPoint(1)
	equal(to, windows[1])
	equal(env.ContainerFrameCombinedBags:IsShown(), false)
end)

test("currencies that load later get our look too", function()
	local client, _, env = start()
	client:openBags(true)
	client:watchTokens({ "420", "15" })
	client:openBags(true)
	local tokens = env.BackpackTokenFrame
	equal(tokens.Border.children[1].alpha, 0)
	assert(tokens.Tokens[1].Count.font:find("Roboto"))
	tokens:Update()
	assert(tokens.Tokens[2].Count.font:find("Roboto"))
	equal(client.errors[1], nil)
end)

-- With a controller they have our look too: tests/test_padbags.lua.
test("turned off, the bags stay the game's, with a controller too", function()
	local client, T = start()
	T.Settings.Set("bags.on", false)
	local saved = client.env.TonalUIDB
	for _, case in ipairs({ { saved }, { saved, { gamepad = true } } }) do
		local other, _, env = start(case[1], case[2])
		other:openBags(true)
		equal(env.ContainerFrameCombinedBags.NineSlice.alpha, 1)
	end
end)
