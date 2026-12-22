-- The game's window of collections: appearances, sets, mounts, pets, toys and heirlooms.
local Fake = require("fake")

local PAGES = { "items", "sets", "mounts", "pets", "toys", "heirlooms" }
local MOUNTS = { { "Brown Horse", "Icon1", selected = true, active = true }, { "Tiger", "Icon2", missing = true }, { "Saber", "Icon3", unusable = true, new = true } }
local TOYS = { { "Orb", "Icon1", level = 60 }, { "Ray", "Icon2", missing = true }, { "Bag", "Icon3", new = true, level = 58 } }
local SETS = { { "Valor", "Spire", "Icon1", 5, 8, selected = true, items = { { 3, true, "Icon1" }, { 2, true, "Icon2" }, { 3, false, "Icon3" } } }, { "Beast", "Set", "Icon2", 8, 8 }, { "Viper", "Caverns", "Icon3", 0, 5 } }
local LOOKS = { { isCollected = true, isUsable = true }, { isCollected = true, isUsable = false }, { isCollected = false, isUsable = true, new = true } }
local DATA = { items = LOOKS, sets = SETS, mounts = MOUNTS, pets = MOUNTS, toys = TOYS, heirlooms = TOYS }

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	-- What another window does at login is the matter of its own tests.
	for i = #client.errors, 1, -1 do
		if not client.errors[i]:find("Windows/Collections", 1, true) then table.remove(client.errors, i) end
	end
	return client, T
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function glyph(frame)
	for _, part in ipairs(frame.children) do
		if part.kind == "FontString" and part.icon then return part.icon end
	end
end

local function shape(frame, role)
	for _, part in ipairs(frame.children) do
		if part.role == role then return part end
	end
end

-- The panel of ours in one of the game's boxes.
local function panel(frame)
	for _, part in ipairs(frame.children) do
		if part.kind == "Frame" and shape(part, "nightRaised") then return part end
	end
end

local function is(T, part, role)
	local r, g, b = T.Theme.Color(role)
	near(part.painted[1], r, 0.01, role); near(part.painted[2], g, 0.01, role); near(part.painted[3], b, 0.01, role)
end

local function inside(part, frame, what)
	local l, b, r, t = part:rect()
	local fl, fb, fr, ft = frame:rect()
	equal(l >= fl and b >= fb and r <= fr and t <= ft, true, what .. " inside")
end

local function apart(a, b, what)
	local al, ab, ar, at = a:rect()
	local bl, bb, br, bt = b:rect()
	equal(ar <= bl or br <= al or at <= bb or bt <= ab, true, what .. " apart")
end

test("collections: the window, the rail and its open page", function()
	local client, T = start()
	local _, w = client:collections("items", LOOKS)
	equal(w.NineSlice.alpha, 0)
	equal(glyph(w.CloseButton), "close")
	local tabs = w.TabContainer.Tabs
	for i, tab in ipairs(tabs) do
		equal(tab.Background.alpha, 0)
		equal(tab.SelectedTexture.shown, i == 5)
		near(tab.Icon:GetWidth(), 24, 0.01)
		equal(next(tab.scripts), nil, "scripts of a tab")
	end
	is(T, tabs[5].SelectedTexture, "nightContainer")
	-- Only the pages this client has: the rail is as long as its tabs.
	local rail
	for _, part in ipairs(w.children) do
		if part.kind == "Frame" and shape(part, "night") and part ~= w.TabContainer and part:GetLeft() > w:GetRight() then rail = part end
	end
	near(rail:GetTop(), tabs[1]:GetTop() + 4, 0.01)
	client.onlyAppearances = true
	client:collections("items", LOOKS)
	near(rail:GetTop(), tabs[5]:GetTop() + 4, 0.01)
	near(rail:GetBottom(), tabs[5]:GetBottom() - 4, 0.01)
	noErrors(client)
end)

test("collections: tabs, slots and models of the appearances, also when they are filled again", function()
	local client, T = start()
	local page = client:collections("items", LOOKS)
	is(T, page.ItemsTab.Text, "onNight")
	is(T, page.SetsTab.Text, "onNightVariant")
	equal(shape(page.ItemsTab, "nightContainer").shown, true)
	equal(shape(page.SetsTab, "nightContainer").shown, false)
	equal(glyph(page.InfoButton), "help")
	local items = page.ItemsCollectionFrame
	local ground = panel(items)
	for _, b in ipairs(items.SlotsFrame.Buttons) do
		inside(b, ground, "slot")
		equal(b.SelectedTexture.shown, b.slot == "HEADSLOT")
	end
	equal(items.SlotsFrame.Buttons[1].NormalTexture.texture, "SlotHEADSLOT")
	is(T, items.SlotsFrame.Buttons[1].SelectedTexture, "nightPrimary")
	apart(page.ClassDropdown, items.SlotsFrame.Buttons[1], "class and slots")
	apart(items.WeaponDropdown, items.Models[6], "weapons and models")
	apart(page.SearchBox, page.FilterButton, "search and filter")
	apart(page.SearchBox, page.SetsTab, "search and tabs")
	equal(page.SearchBox:GetBottom() > ground:GetTop(), true)
	near(page.FilterButton:GetRight(), ground:GetRight(), 0.01)
	local function check(i, card, line, role)
		local m = items.Models[i]
		equal(m.Border.alpha, 0)
		local drawn = {}
		for _, part in ipairs(m.children) do if part.role then drawn[#drawn + 1] = part end end
		equal(#drawn, 2, "shapes on a model")
		equal(drawn[1].shown, card, "card " .. i)
		equal(drawn[2].shown, line, "line " .. i)
		if role then is(T, drawn[2], role) end
	end
	check(1, true, false); check(2, true, true, "nightDanger"); check(3, false, true, "nightLine")
	client:collections("items", { LOOKS[3], LOOKS[1], LOOKS[2] })
	check(1, false, true, "nightLine"); check(2, true, false); check(3, true, true, "nightDanger")
	noErrors(client)
end)

test("collections: sets, their list and the rings of their items", function()
	local client, T = start()
	local page = client:collections("sets", SETS)
	is(T, page.SetsTab.Text, "onNight")
	local sets = page.SetsCollectionFrame
	local left, right = panel(sets.LeftInset), panel(sets.RightInset)
	near(right:GetLeft() - left:GetRight(), 8, 0.01)
	inside(page.SearchBox, left, "search"); inside(page.FilterButton, left, "filter")
	apart(page.SearchBox, page.FilterButton, "search and filter")
	inside(sets.ListContainer.ScrollBar, left, "scroll bar")
	equal(left.level <= page.SearchBox.level, true, "panel below the search box")
	equal(page.ClassDropdown:GetBottom() > right:GetTop(), true)
	near(page.ClassDropdown:GetRight(), right:GetRight(), 0.01)
	local rows = sets.ListContainer.ScrollBox.rows
	is(T, rows[1].SelectedTexture, "nightContainer")
	is(T, rows[1].Name, "onNightVariant"); is(T, rows[2].Name, "onNight")
	apart(rows[1].ProgressBar, rows[1].Label, "progress and words")
	inside(rows[1].IconFrame, left, "icon")
	-- The same rows with other sets in them.
	client:collections("sets", { SETS[2], SETS[1], SETS[3] })
	is(T, rows[1].Name, "onNight"); is(T, rows[2].Name, "onNightVariant")
	local seen = 0
	for item in pairs(sets.DetailsFrame.itemFramesPool.active) do
		local ring
		for _, part in ipairs(item.children) do if tostring(part.texture):find("Ring") and part ~= item.New then equal(ring, nil, "one ring"); ring = part end end
		equal(item.IconBorder.alpha, 0)
		equal(ring.shown, item.collected)
		if item.collected then
			local color = client.env.ITEM_QUALITY_COLORS[item.sourceID]
			equal(ring.painted[2], color.g)
		end
		seen = seen + 1
	end
	equal(seen, 3)
	noErrors(client)
end)

test("collections: mounts and pets keep our look when the game fills their rows again", function()
	for _, name in ipairs({ "mounts", "pets" }) do
		local client, T = start()
		local page = client:collections(name, MOUNTS)
		local left, right = panel(page.LeftInset), panel(page.RightInset)
		near(right:GetLeft() - left:GetRight(), 8, 0.01)
		inside(page.ScrollBar, left, "scroll bar"); inside(page.searchBox, left, "search"); inside(page.FilterDropdown, left, "filter")
		local go = page.MountButton or page.SummonButton
		apart(go, left, "button and list")
		equal(go:GetBottom() > page:GetBottom(), true)
		local rows = page.ScrollBox.rows
		local function check(first, second)
			equal(rows[1].background.texture, nil)
			equal(rows[1].iconBorder.texture, nil)
			is(T, rows[1].name, first); is(T, rows[2].name, second)
			equal(rows[1].name.font, T.Media.Medium)
		end
		check("onNight", "onNightVariant")
		is(T, rows[1].selectedTexture, "nightContainer")
		equal(rows[1].selectedTexture.layer, "BACKGROUND")
		equal(rows[3].new.shown, true); is(T, rows[3].new, "nightPrimary")
		-- The game fills a row by itself when the mount or the pet changes.
		local init = client.env[name == "mounts" and "MountJournal_InitMountButton" or "PetJournal_InitPetButton"]
		init(rows[1], MOUNTS[2]); init(rows[2], MOUNTS[1])
		check("onNightVariant", "onNight")
		local parts = #rows[1].children
		client:collections(name, MOUNTS)
		check("onNight", "onNightVariant")
		equal(#rows[1].children, parts, "nothing made twice")
		noErrors(client)
	end
end)

test("collections: the buttons of toys and heirlooms get no scripts and no frames of ours", function()
	for _, name in ipairs({ "toys", "heirlooms" }) do
		local client, T = start()
		local page = client:collections(name, TOYS)
		local function buttons() if name == "toys" then return { page.iconsFrame.spellButton1, page.iconsFrame.spellButton2, page.iconsFrame.spellButton3 } end return page.heirloomEntryFrames end
		local function check(one, two)
			for _, b in ipairs(buttons()) do
				equal(next(b.scripts), nil, "scripts")
				local frames = 0
				for _, part in ipairs(b.children) do if part.isFrame then frames = frames + 1 end end
				equal(frames, 2, "frames")
				equal(b.slotFrameCollected.texture, nil)
			end
			is(T, buttons()[1].name, one); is(T, buttons()[2].name, two)
		end
		check("onNight", "onNightVariant")
		-- Another page, turned in combat: only pictures and texts change.
		client.combat = true
		client:collections(name, { TOYS[2], TOYS[1], TOYS[3] })
		check("onNightVariant", "onNight")
		client.combat = false
		if name == "heirlooms" then
			local plate = shape(buttons()[1], "night")
			equal(plate.shown, false); equal(shape(buttons()[2], "night").shown, true)
			is(T, page.heirloomHeaderFrames[1].text, "onNight")
			is(T, page.progressBar.fill, "nightFill")
		end
		noErrors(client)
	end
end)

test("collections: loaded in combat, the window waits for its end", function()
	local client = start()
	client.combat = true
	local _, window = client:collections("mounts", MOUNTS)
	equal(window.NineSlice.alpha, 1)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	equal(window.NineSlice.alpha, 0)
	-- Every page again, in the next fight: nothing of the game's is moved.
	client.combat = true
	for _, name in ipairs(PAGES) do client:collections(name, DATA[name]) end
	noErrors(client)
end)

test("collections: words and signs can be read on what they lie on", function()
	local _, T = start()
	local function light(role)
		local sum = 0
		local parts = { T.Theme.Color(role) }
		for i, share in ipairs({ 0.2126, 0.7152, 0.0722 }) do
			local c = parts[i]
			sum = sum + share * (c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4)
		end
		return sum
	end
	local function contrast(a, b) a, b = light(a) + 0.05, light(b) + 0.05; return math.max(a, b) / math.min(a, b) end
	for _, pair in ipairs({ { "onNight", "nightContainer" }, { "onNightVariant", "nightContainer" }, { "onNight", "nightLine" }, { "onNightVariant", "nightLine" }, { "onNightVariant", "nightRaised" }, { "nightPrimary", "nightRaised" }, { "night", "nightPrimary" } }) do
		equal(contrast(unpack(pair)) >= 4.5, true, pair[1] .. " on " .. pair[2] .. " " .. contrast(unpack(pair)))
	end
	equal(contrast("nightDanger", "nightLine") >= 3, true, "line of what cannot be worn")
end)

test("collections: switched off the game keeps its look, switched on nothing is written into its frames", function()
	local on, off = start(), start({ ["collections.on"] = false })
	for _, name in ipairs(PAGES) do
		on:collections(name, DATA[name]); off:collections(name, DATA[name])
	end
	local window = off.env.CollectionsJournal
	equal(window.NineSlice.alpha, 1)
	equal(off.env.WardrobeCollectionFrame.ItemsCollectionFrame.Models[1].Border.alpha, 1)
	equal(off.env.ToyBox.iconsFrame.spellButton1.name.font, "Fonts\\FRIZQT__.TTF")
	local list = Fake.written(on.env.CollectionsJournal, window)
	for _, name in ipairs({ "MountJournal", "PetJournal", "ToyBox", "HeirloomsJournal", "WardrobeCollectionFrame" }) do Fake.written(on.env[name], off.env[name], name, nil, list) end
	equal(list[1], nil, "written")
	noErrors(on); noErrors(off)
end)
