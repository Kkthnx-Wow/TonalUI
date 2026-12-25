-- The game's world map and its quest log in our look.
local Fake = require("fake")

-- set: other options. before: runs when the game's windows stand and the addon does not.
-- loaded: runs before login, when the addon has not dressed anything yet.
local function start(set, before, loaded)
	set = set or {}
	-- Other windows of the game have tests of their own, and only stand in there.
	for _, name in ipairs({ "talk", "merchant", "mail", "friends", "guild", "spells", "professions" }) do set[name .. ".on"] = false end
	local client = Fake.new({ saved = { version = 1, profiles = { Default = set } } })
	client:worldMap()
	if before then before(client, client.env) end
	local T = client:loadAll()
	if loaded then loaded(client, client.env, T) end
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function glyph(frame)
	for _, part in ipairs(frame.children) do
		if part.kind == "FontString" and part.icon then return part end
	end
end

local function shape(frame, role)
	for _, part in ipairs(frame.children) do
		if part.role == role then return part end
		if part.isFrame then
			for _, inner in ipairs(part.children) do if inner.role == role then return inner end end
		end
	end
end

local function painted(T, text, role, what)
	local r, g, b = text:GetTextColor()
	local r2, g2, b2 = T.Theme.Color(role)
	near(r, r2, 0.01, what); near(g, g2, 0.01, what); near(b, b2, 0.01, what)
end

test("the frame around the map is a card with title and buttons in a line, small and large", function()
	local client, T, env = start()
	local w = env.WorldMapFrame
	local border = w.BorderFrame
	equal(border.NineSlice.alpha, 0)
	equal(border.Bg.alpha, 0)
	equal(border.InsetBorderTop.alpha, 0)
	equal(border.Underlay.alpha, 1)
	-- The card is behind the map and reaches past its square corners.
	local card
	for _, part in ipairs(w.children) do
		if part.isFrame and shape(part, "night") and part ~= w.WorldMapTrackingPinButton and part ~= w.SidePanelToggle then card = card or part end
	end
	equal(card.level < w.ScrollContainer.level, true)
	near(w:GetLeft() - card:GetLeft(), 8, 0.5)
	near(w:GetBottom() - card:GetBottom(), 8, 0.5)
	equal(card:GetTop(), w:GetTop())
	local title, sizes = border.TitleContainer.TitleText, border.MaximizeMinimizeFrame
	near(title:GetLeft(), w.NavBar:GetLeft(), 0.5)
	equal(title:GetRight() < border.Tutorial:GetLeft(), true)
	equal(title:GetBottom() >= w.NavBar:GetTop(), true)
	equal(border.Tutorial:GetRight() <= sizes:GetLeft() and sizes:GetRight() <= border.CloseButton:GetLeft(), true)
	near(select(2, border.CloseButton:GetCenter()), select(2, border.Tutorial:GetCenter()), 0.5)
	equal(glyph(border.CloseButton).icon, "close")
	equal(glyph(sizes.MaximizeButton).icon, "open_with")
	equal(glyph(sizes.MinimizeButton).icon, "remove")
	equal(border.Tutorial.BigIPulse.texture, nil)
	equal(title.justify, "LEFT")
	painted(T, title, "onNight")
	for _, key in ipairs({ "MaximizeButton", "MinimizeButton" }) do equal(sizes[key]:GetNormalTexture().alpha, 0) end
	client.combat = true
	w:Maximize()
	near(title:GetLeft() - w:GetLeft(), 10, 0.5)
	w:Minimize()
	near(title:GetLeft() - w:GetLeft(), 66, 0.5)
	noErrors(client)
end)

test("the map itself and its spell button stay as they are", function()
	local client, _, env = start()
	local w = env.WorldMapFrame
	equal(#w.ScrollContainer.children, 1)
	equal(w.ScrollContainer.tile.alpha, 1)
	equal(#w.overlayFrames[4].children, 1)
	equal(w.overlayFrames[4].children[1].alpha, 1)
	noErrors(client)
end)

test("the path of zones: each step once, also those made later", function()
	local client, _, env = start()
	local bar = env.WorldMapFrame.NavBar
	equal(bar.children[1].alpha, 0)
	equal(bar.overlay.children[1].alpha, 0)
	env.NavBar_AddButton(bar, { name = "Khaz Modan" })
	env.NavBar_AddButton(bar, { name = "Loch Modan" })
	local first, last = bar.navList[2], bar.navList[3]
	for _, key in ipairs({ "arrowUp", "arrowDown", "selected" }) do equal(last[key].alpha, 0) end
	equal(glyph(last).icon, "chevron_right")
	equal(glyph(bar.home), nil)
	-- The step where the map is stands out from those that can be clicked.
	equal(first.NormalFont ~= last.DisabledFont, true)
	client:click(first.MenuArrowButton)
	equal(first.MenuArrowButton.NormalTexture.texture, nil)
	-- The game keeps the buttons and fills them again.
	local parts = #last.children
	bar.freeButtons[1] = table.remove(bar.navList)
	env.NavBar_AddButton(bar, { name = "Dun Morogh" })
	equal(#last.children, parts)
	-- Another window of the game has such a path too.
	local other = { navList = {}, freeButtons = {} }
	other.navList[1] = bar.home
	other.freeButtons[1] = client.windowButton(env.UIParent, nil, 80, 30)
	other.freeButtons[1].text = other.freeButtons[1].words
	local plain = other.freeButtons[1]
	env.NavBar_AddButton(other, { name = "Elsewhere" })
	equal(plain:GetNormalTexture().alpha, 1)
	noErrors(client)
end)

test("the buttons over the map", function()
	local client, T, env = start()
	local w = env.WorldMapFrame
	equal(w.overlayFrames[1].Arrow.alpha, 0)
	equal(glyph(w.overlayFrames[1]).icon, "arrow_drop_down")
	equal(glyph(w.WorldMapTrackingOptionsButton).icon, "tune")
	client:click(w.WorldMapTrackingOptionsButton)
	equal(w.WorldMapTrackingOptionsButton.Icon.alpha, 0)
	local pin = w.WorldMapTrackingPinButton
	painted(T, glyph(pin), "onNightVariant")
	client:click(pin)
	painted(T, glyph(pin), "nightPrimary")
	equal(pin.ActiveTexture.alpha, 0)
	client:click(pin)
	painted(T, glyph(pin), "onNightVariant")
	equal(glyph(w.SidePanelToggle.OpenButton).icon, "chevron_right")
	equal(glyph(w.SidePanelToggle.CloseButton).icon, "chevron_left")
	noErrors(client)
end)

test("the list of quests: headings, rows and steps, after every fill", function()
	local client, T, env = start()
	local lines = client:quests({ { head = "Loch Modan" }, { "Thelsamar", tracked = true, steps = { "0/8", "0/3" } }, { head = "Westfall", collapsed = true } })
	local list, head, row = env.QuestScrollFrame, lines[1], lines[2]
	equal(list.Background.alpha, 0)
	equal(list.BorderFrame.Border.alpha, 0)
	equal(list.BorderFrame.Shadow.texture, nil)
	equal(glyph(list.SearchBox).icon, "search")
	equal(list.SettingsDropdown.Icon.alpha, 0)
	-- Search, count and options lie in a line with the path, also after the game sized the box.
	list.SearchBox:SetSize(200, 20)
	local _, path = env.WorldMapFrame.NavBar:GetCenter()
	for _, part in ipairs({ list.SearchBox, list.SettingsDropdown }) do near(select(2, part:GetCenter()), path, 0.5) end
	local count = env.QuestLogQuestCount
	near((count:GetTop() + count:GetBottom()) / 2, path, 0.5)
	equal(count:GetLeft() > list.SearchBox:GetRight() and count:GetRight() < list.SettingsDropdown:GetLeft(), true)
	for _, text in ipairs({ row.Text, row.TagText, count, head.ButtonText }) do equal((text.shadow or { 0 })[1], 0, "shadow") end
	equal(env.QuestLogCount.Left.alpha, 0)
	equal(glyph(head).icon, "keyboard_arrow_up")
	equal(glyph(lines[3]).icon, "keyboard_arrow_down")
	equal(head.CollapseButton.Icon.alpha, 0)
	equal(head.CollapseButton:GetHighlightTexture().alpha, 0)
	painted(T, head.ButtonText, "onNight")
	client:click(head)
	painted(T, head.ButtonText, "onNight")
	-- The color of the title is how hard the quest is.
	near(row.Text.painted[2], 0.75, 0.01)
	equal(row.Text.font:find("Regular") ~= nil, true)
	equal(row.Checkbox.CheckMark:IsShown(), true)
	equal(row.Checkbox.CheckMark.texture, T.Media.MenuTicked)
	equal(row.Checkbox.children[1].alpha, 0)
	near(row.HighlightTexture:GetHeight(), row:GetHeight(), 0.5)
	for step in list.objectiveFramePool:EnumerateActive() do equal(step.Text.font:find("Regular") ~= nil, true) end
	-- Filled again, nothing is made twice.
	local widgets = #client.widgets
	client:quests({ { head = "Loch Modan", collapsed = true }, { "Another", steps = { "1/2" } }, { head = "Westfall" } })
	equal(#client.widgets, widgets)
	for h in list.headerFramePool:EnumerateActive() do
		equal(glyph(h).icon, h.CollapseButton.collapsed and "keyboard_arrow_down" or "keyboard_arrow_up")
	end
	noErrors(client)
end)

test("the panels of list and quest lie clear of the map, inside the card", function()
	local client, _, env = start()
	local w = env.WorldMapFrame
	local d = client:showQuest({})
	local function panelOf(host)
		for _, part in ipairs(host.children) do
			if part.kind == "Frame" and shape(part, "nightRaised") then return part end
		end
	end
	for _, host in ipairs({ env.QuestScrollFrame, d }) do
		local panel = panelOf(host)
		near(panel:GetLeft() - w.ScrollContainer:GetRight(), 8, 1)
		near(w:GetRight() + 8 - panel:GetRight(), 8, 0.5)
		near(panel:GetTop(), w.ScrollContainer:GetTop(), 0.5)
		equal(host.ScrollBar == nil or host.ScrollBar:GetRight() < panel:GetRight(), true)
	end
	local panel = panelOf(d)
	near(d.AbandonButton:GetLeft(), panel:GetLeft(), 0.5)
	near(d.TrackButton:GetRight(), panel:GetRight(), 0.5)
	near(d.TrackButton:GetLeft() - d.ShareButton:GetRight(), 6, 0.5)
	equal(d.TrackButton:GetTop() <= panel:GetBottom(), true)
	noErrors(client)
end)

test("one quest: light texts on the panel, finished objectives apart, rewards with rings", function()
	local client, T, env = start()
	local d = client:showQuest({ objectives = { "Slay", { "Find", done = true } }, rewards = { { "Icon1", 0.12, 1, 0 }, { "Icon2" } } })
	equal(d.Bg.alpha, 0)
	equal(d.BackFrame.children[1].alpha, 0)
	equal(d.RewardsFrameContainer.RewardsFrame.Background.alpha, 0)
	equal(d.AbandonButton.Left.alpha, 0)
	painted(T, env.QuestInfoTitleHeader, "onNight")
	painted(T, env.QuestInfoDescriptionText, "onNightVariant")
	local lines = env.QuestInfoObjectivesFrame.Objectives
	painted(T, lines[1], "onNight")
	near(lines[2].painted[1], 0.6, 0.01)
	local items = env.MapQuestInfoRewardsFrame.RewardButtons
	equal(items[1].NameFrame.alpha, 0)
	equal(items[1].IconBorder.alpha, 0)
	equal(shape(items[1], "nightLine") ~= nil, true)
	-- An item that arrives later brings the game's pictures back for a moment.
	env.SetItemButtonQuality(items[2], 0.64, 0.21, 0.93)
	env.SetItemButtonNameFrameVertexColor(items[2], 1, 1, 1)
	equal(items[2].IconBorder.alpha, 0)
	equal(items[2].NameFrame.alpha, 0)
	-- The next quest: what was finished is not any more.
	client:showQuest({ objectives = { { "Slay", done = true }, "Find" } })
	near(lines[1].painted[1], 0.6, 0.01)
	painted(T, lines[2], "onNight")
	-- Other colors while it is open.
	T.Fire("ThemeChanged")
	near(lines[1].painted[1], 0.6, 0.01)
	painted(T, lines[2], "onNight")
	noErrors(client)
end)

test("the texts of a quest are given back when someone offers one", function()
	local client, T, env = start()
	local title = env.QuestInfoTitleHeader
	local font = title:GetFontObject()
	client:showQuest({ objectives = { { "Slay", done = true } } })
	equal(title:GetFontObject(), nil)
	equal(title.shadow[1], 0)
	client:offerQuest({ objectives = { "Slay" } })
	equal(title:GetFontObject(), font)
	equal(title.shadow[1], 1)
	near(title.painted[1], 0.18, 0.01)
	near(env.QuestInfoObjectivesFrame.Objectives[1].painted[1], 0.18, 0.01)
	-- The game chose other paper meanwhile: that color is kept.
	client:showQuest({})
	title:SetTextColor(0.9, 0.8, 0.7)
	client:offerQuest({})
	near(title.painted[1], 0.9, 0.01)
	client:showQuest({})
	painted(T, title, "onNight")
	noErrors(client)
end)

test("the quest log takes the texts from another window, which cannot take them back", function()
	local client, T, env = start()
	T.QuestTexts.Take("other", "onNightVariant")
	client:showQuest({})
	T.QuestTexts.Give("other")
	painted(T, env.QuestInfoTitleHeader, "onNight")
	noErrors(client)
end)

test("the window with a single quest", function()
	local client, T, env = start()
	client:popupQuest({ objectives = { "Slay" }, rewards = { { "Icon1" } } })
	local w = env.QuestLogPopupDetailFrame
	equal(w.NineSlice.alpha, 0)
	equal(w.Bg.alpha, 0)
	equal(w.book.alpha, 0)
	equal(w.PortraitContainer.portrait.alpha, 0)
	equal(w.Inset.Bg.alpha, 0)
	equal(glyph(w.ShowMapButton).icon, "map")
	equal(w.ShareButton:GetLeft() - w.AbandonButton:GetRight() >= 5.5, true)
	painted(T, env.QuestInfoTitleHeader, "onNight")
	painted(T, env.QuestInfoRewardsFrame.Header, "onNight")
	noErrors(client)
end)

test("off, the map stays the game's", function()
	local client, _, env = start({ ["worldmap.on"] = false })
	client:quests({ { head = "Loch Modan" }, { "Thelsamar" } })
	client:showQuest({})
	equal(env.WorldMapFrame.BorderFrame.NineSlice.alpha, 1)
	equal(env.QuestScrollFrame.Background.alpha, 1)
	equal(glyph(client.lines[1]), nil)
	near(env.QuestInfoTitleHeader.painted[1], 0.18, 0.01)
	noErrors(client)
end)

test("a part the game no longer has leaves the others alone", function()
	local client, _, env = start(nil, function(_, env) env.WorldMapFrame.NavBar.overflow = nil end)
	equal(client.errors[1] ~= nil, true)
	equal(env.WorldMapFrame.overlayFrames[1].Arrow.alpha, 0)
	equal(env.QuestScrollFrame.Background.alpha, 0)
end)

test("nothing of ours is written into the game's frames", function()
	local seen = {}
	for _, on in ipairs({ true, false }) do
		local client, _, env = start({ ["worldmap.on"] = on })
		client:quests({ { head = "Loch Modan" }, { "Thelsamar", steps = { "0/8" } } })
		client:showQuest({ rewards = { { "Icon1", 0, 1, 0 } } })
		env.NavBar_AddButton(env.WorldMapFrame.NavBar, { name = "Loch Modan" })
		local w = env.WorldMapFrame
		seen[on] = {}
		for i, frame in ipairs({ w, w.BorderFrame, w.NavBar, w.NavBar.navList[2], w.WorldMapTrackingPinButton, env.QuestMapFrame, env.QuestScrollFrame,
			env.QuestScrollFrame.Contents, client.lines[1], client.lines[2], env.QuestMapFrame.DetailsFrame, env.MapQuestInfoRewardsFrame.RewardButtons[1] }) do
			seen[on][i] = {}
			for key in pairs(frame) do seen[on][i][key] = true end
		end
	end
	-- Fields the stand-in itself keeps, such as the place it worked out.
	local OWN = { l = true, b = true, r = true, t = true, version = true, measuring = true, HighlightFont = true, NormalFont = true, DisabledFont = true }
	for i, frame in ipairs(seen[true]) do
		for key in pairs(frame) do
			assert(seen[false][i][key] or OWN[key], "written into frame " .. i .. ": " .. tostring(key))
		end
	end
end)

test("the map tells where the player and the pointer are, only while it is open", function()
	local theirs
	local client, T, env = start(nil, function(client, env)
		env.WorldMapFrame.GetMapID = function() return 1 end
		env.C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.423, 0.652 end } end
		env.WorldMapFrame.ScrollContainer = env.WorldMapFrame.ScrollContainer or env.CreateFrame("Frame", nil, env.WorldMapFrame)
		env.WorldMapFrame.ScrollContainer.GetNormalizedCursorPosition = function() return 0.5, 0.25 end
		env.WorldMapFrame.ScrollContainer.IsMouseOver = function() return true end
		-- The game's own coordinates, Blizzard_WorldMapTemplates.xml:129.
		theirs = env.CreateFrame("Frame", nil, env.WorldMapFrame)
		theirs.PlayerCoords, theirs.CursorCoords = env.CreateFrame("Frame", nil, theirs), env.CreateFrame("Frame", nil, theirs)
		table.insert(env.WorldMapFrame.overlayFrames, theirs)
	end)
	equal(theirs:GetAlpha(), 0, "only one shows")
	env.WorldMapFrame:Show()
	client:update(0.2)
	local words
	for _, w in ipairs(client.widgets) do if w.kind == "FontString" and tostring(w.text):find("^You: ") then words = w end end
	equal(words and words.text, "You: 42.3, 65.2    Pointer: 50.0, 25.0")
	T.Settings.Set("worldmap.coords", false)
	client:settle()
	equal(words:IsVisible(), false)
	equal(theirs:GetAlpha(), 1, "the game's come back")
	T.Settings.Set("worldmap.coords", true)
	env.WorldMapFrame.IsCanvasGamepadFocus = function() return true end
	env.WorldMapFrame.GetNormalizedGamepadCursorPosition = function() return 0.1, 0.2 end
	client:update(0.2)
	equal(words.text, "You: 42.3, 65.2    Pointer: 10.0, 20.0")
	noErrors(client)
end)

-- The large map as a window --------------------------------------------------

-- In the units of the screen.
local function middle(map) local x, y = map:GetCenter(); return x * map:GetScale(), y * map:GetScale() end
local function grip(map) for _, w in ipairs(map.BorderFrame.children) do if w.scripts and w.scripts.OnDoubleClick then return w end end end

test("the large map is smaller than the screen, in the middle, without a shade", function()
	local client, T, env = start()
	local map, screen = env.WorldMapFrame, env.UIParent
	map:Maximize()
	near(map:GetScale(), 0.8, 0.001)
	local x, y = middle(map)
	local sx, sy = screen:GetCenter()
	near(x, sx, 0.5); near(y, sy, 0.5)
	equal(map.BlackoutFrame.alpha, 0); equal(map.BlackoutFrame.mouse, false)
	client:reopenMap()
	near((middle(map)), sx, 0.5)
	T.Settings.Set("worldmap.size", 60); client:settle()
	near(map:GetScale(), 0.6, 0.001)
	near((middle(map)), sx, 0.5)
	noErrors(client)
end)

test("the small map and a full large one stay as the game has them", function()
	local client, T, env = start()
	local map = env.WorldMapFrame
	map:Maximize()
	equal(grip(map):IsShown(), true)
	map:Minimize()
	equal(map:GetScale(), 1)
	near(map:GetLeft(), 16, 0.01)
	equal(grip(map):IsShown(), false)
	map:Maximize()
	T.Settings.Set("worldmap.size", 100); client:settle()
	equal(map:GetScale(), 1)
	equal(map.BlackoutFrame.alpha, 1); equal(map.BlackoutFrame.mouse, true)
	near(map:GetTop(), env.UIParent:GetTop(), 0.01)
	noErrors(client)
end)

test("the large map stays where it was dragged, and a double click brings it back", function()
	local client, T, env = start()
	local map, sx, sy = env.WorldMapFrame, env.UIParent:GetCenter()
	map:Maximize()
	local handle = grip(map)
	handle.scripts.OnDragStart(handle)
	map:ClearAllPoints(); map:SetPoint("CENTER", env.UIParent, "CENTER", 50, -25)
	-- The game places its windows while it hangs on the pointer.
	T.Fire("HudChanged"); client:settle()
	handle.scripts.OnDragStop(handle)
	local x, y = middle(map)
	near(x, sx + 40, 0.5); near(y, sy - 20, 0.5)
	map:Minimize(); map:Maximize()
	near((middle(map)), sx + 40, 0.5)
	-- Another size keeps the middle.
	T.Settings.Set("worldmap.size", 60); client:settle()
	near((middle(map)), sx + 40, 0.5)
	-- A key makes the map small while it hangs on the pointer: the large one keeps its place.
	handle.scripts.OnDragStart(handle)
	map:ClearAllPoints(); map:SetPoint("CENTER", env.UIParent, "CENTER", 300, 100)
	map:Minimize()
	equal(map:GetScale(), 1); equal(handle:IsShown(), false)
	map:Maximize()
	near((middle(map)), sx + 40, 0.5)
	handle.scripts.OnDoubleClick(handle)
	near((middle(map)), sx, 0.5)
	noErrors(client)
end)
