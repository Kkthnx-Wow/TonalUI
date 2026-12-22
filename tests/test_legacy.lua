-- The game's window of the Legacy and the two dressing rooms in our look.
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

local function glyph(frame) for _, part in ipairs(frame.children) do if part.kind == "FontString" and part.icon then return part end end end

local function same(role, T, part, what)
	local r, g, b = T.Theme.Color(role)
	near(part.painted[1], r, 0.01, what); near(part.painted[2], g, 0.01, what); near(part.painted[3], b, 0.01, what)
end

local KINDS = { { "Dungeons", folder = true }, { "The Deadmines", chosen = true }, { "A very long name that does not fit into the list at the side", news = true } }
local OPEN = { "Defias", "No one dies.", open = true, shared = true, steps = { { "Sneed", done = true }, { "Gilnid" }, { "Pillagers", count = { 3, 9 } } } }
local DONE = { "Smelter", "Smelt 100 bars.", done = true }
local TODO = { "Miner", "Mine 100 veins.", steps = {} }

test("the dressing room is dressed at login, before the game has laid it out", function()
	local client, _, env = start()
	noErrors(client)
	equal(env.DressUpFrame.MaximizeMinimizeFrame.MaximizeButton:GetHeight(), 0)
	equal(glyph(env.DressUpFrame.MaximizeMinimizeFrame.MaximizeButton).icon, "add")
	equal(glyph(env.DressUpFrame.MaximizeMinimizeFrame.MinimizeButton).icon, "remove")
	equal(env.DressUpFrame.Inset.NineSlice.alpha, 0)
end)

test("the window of the Legacy opens on every page without an error", function()
	local client = start()
	for _, page in ipairs({ "track", "challenges", "tree" }) do client:legacy(page); noErrors(client) end
	local w = client:legacy("track")
	equal(w.NineSlice.alpha, 0)
	local icons = {}
	for i, tab in ipairs(w.Tabs) do icons[i] = glyph(tab).icon; equal(tab.Background.alpha, 0) end
	equal(table.concat(icons, " "), "star flag extension")
end)

test("a reward says whether the player has it, also after the track moves", function()
	local client, T = start()
	client:legacy("track")
	local cards = client:rewards(2)
	same("onNight", T, cards[2].RewardName, "earned"); same("onNightVariant", T, cards[3].RewardName, "to come")
	local parts = #cards[3].children
	client:rewards(3)
	same("onNight", T, cards[3].RewardName, "now earned")
	client:rewards(1)
	same("onNightVariant", T, cards[3].RewardName, "to come again")
	equal(#cards[3].children, parts)
	for _, key in ipairs({ "RewardCardBG", "Highlight", "LevelSquare", "IconBorder" }) do equal(cards[1][key].alpha, 0) end
	noErrors(client)
end)

test("categories and challenges are dressed once and keep up with the game", function()
	local client, T = start()
	client:legacy("challenges")
	local left, right = client:challengeLists(KINDS, { OPEN, DONE, TODO })
	same("onNight", T, left[2].ButtonText, "chosen"); same("onNightVariant", T, left[1].ButtonText, "not chosen")
	equal(left[3].NotificationIcon.alpha, 1)
	equal(glyph(left[1].CollapseButton).icon, "keyboard_arrow_up")
	left[1].CollapseButton:UpdateCollapsedState(true)
	equal(glyph(left[1].CollapseButton).icon, "keyboard_arrow_down")
	same("nightContainer", T, right[1].SelectedOverlay, "open card")
	same("onNight", T, right[1].Label, "open"); same("onNight", T, right[2].Label, "done"); same("onNightVariant", T, right[3].Label, "to do")
	equal(right[1].TitleBar.alpha, 0)
	local parts = { #left[1].children, #right[2].children }
	-- The same rows with other contents.
	client:challengeLists({ KINDS[2], KINDS[1], KINDS[3] }, { DONE, TODO, OPEN })
	same("onNight", T, left[1].ButtonText, "chosen"); same("onNightVariant", T, left[2].ButtonText, "not chosen")
	same("onNightVariant", T, right[2].Label, "to do")
	equal(#left[1].children, parts[1]); equal(#right[2].children, parts[2])
	noErrors(client)
end)

test("the steps of a challenge are readable, and a long name ends before the shield", function()
	local client, T, env = start()
	client:legacy("challenges")
	local _, rows = client:challengeLists(KINDS, { OPEN, DONE })
	for step in env.LegacyChallengeObjectives.criteriaPool:EnumerateActive() do
		same(step.Check:IsShown() and "onNight" or "onNightVariant", T, step.Name, "step")
		same("night", T, step.Background, "paper"); equal(step.ProgressBarBackground.alpha, 0)
	end
	equal(rows[2].Label:GetRight() < rows[2].Shield.Icon:GetLeft(), true)
	noErrors(client)
end)

test("the page of the tree has its search beside the close button", function()
	local client, T = start()
	local w = client:legacy("tree")
	local tree = w.TreePage.LegacyTreeTraitPanel
	equal(tree.SearchBox:GetRight() < w.CloseButton:GetLeft(), true)
	equal(w.TitleContainer.TitleText:GetRight() <= w.TreePage.LegacyTreePointSummary.Shield:GetLeft(), true)
	same("nightContainer", T, w.TreePage.LegacyTreeSelectionPanel.treeButtons[1].SelectedGlow, "chosen tree")
	equal(glyph(tree.ResetButton).icon, "restart_alt"); equal(glyph(tree.UndoButton).icon, "undo")
	-- The talents themselves stay the game's.
	equal(tree.node1.Icon.alpha, 1)
	noErrors(client)
end)

test("the dressing room holds together at both sizes", function()
	local client = start()
	for _, small in ipairs({ false, true }) do
		local w = client:dressUp(small)
		equal(w.LinkButton:GetRight() < w.ResetButton:GetLeft(), true, "foot")
		equal(w.ResetButton:GetTop() < w.ModelScene:GetBottom(), true, "scene")
		equal(w.CustomSetDropdown.SaveButton:GetRight() < w.ToggleCustomSetDetailsButton:GetLeft(), true, "head")
		equal(w.ModelScene.BGTopLeft.alpha, 0)
	end
	noErrors(client)
end)

test("names in the dressing room keep the color of their quality, and empty places are readable", function()
	local client, T = start()
	local w = client:dressUp(false)
	local named = {}
	for slot in w.CustomSetDetailsPanel.slotPool:EnumerateActive() do named[slot.Name.text] = slot end
	near(named["Helm of Might"].Name.painted[1], 0.64, 0.01); near(named["Helm of Might"].Name.painted[3], 0.93, 0.01)
	local empty = named["(Shoulder)"]
	same("onNightVariant", T, empty.Name, "empty"); equal(empty.Name.alpha, 1)
	-- The item arrives later, in the same row.
	empty:SetDetails({ "Pauldrons", "Icon2", { 0, 0.44, 0.87 } })
	near(empty.Name.painted[3], 0.87, 0.01)
	noErrors(client)
end)

test("the pieces of a set are dressed once", function()
	local client, T = start()
	local rows = client:dressUp(false, true).SetSelectionPanel.ScrollBox.rows
	same("nightContainer", T, rows[1].SelectedTexture, "chosen"); equal(rows[1].BackgroundTexture.alpha, 0)
	local parts = #rows[1].children
	client:dressUp(true, true)
	equal(#rows[1].children, parts)
	noErrors(client)
end)

test("the small dressing room is a card of ours", function()
	local client = start()
	local s = client:dressUpBeside()
	equal(s.BGTopLeft.alpha, 0)
	equal(glyph(client.env.SideDressUpFrameCloseButton).icon, "close")
	equal(s.ResetButton:GetTop() < s.ModelScene:GetBottom(), true)
	noErrors(client)
end)

test("with the option off the game keeps its look", function()
	local client = start({ set = { ["legacy.on"] = false } })
	local w = client:legacy("challenges")
	local left = client:challengeLists(KINDS, { OPEN })
	equal(w.NineSlice.alpha, 1); equal(left[1].CollapseButton.Icon.alpha, 1)
	equal(client:dressUp(false).Inset.NineSlice.alpha, 1); equal(client:dressUpBeside().BGTopLeft.alpha, 1)
	noErrors(client)
end)

test("nothing is written into the frames of these windows", function()
	local on, off = start(), start({ set = { ["legacy.on"] = false } })
	local kept = {}
	for i, client in ipairs({ on, off }) do
		local w = client:legacy("challenges")
		local left, right = client:challengeLists(KINDS, { OPEN, DONE })
		client:legacy("track")
		local cards = client:rewards(2)
		client:legacy("tree")
		local room = client:dressUp(false)
		kept[i] = { w, w.TreePage, w.ChallengesPage, w.RewardTrackPage, w.TreePage.LegacyTreeTraitPanel, w.TreePage.LegacyTreeSelectionPanel, left[1], right[1], cards[1], room, room.CustomSetDetailsPanel, room.ModelScene, client:dressUpBeside() }
	end
	for i, frame in ipairs(kept[1]) do equal(table.concat(Fake.written(frame, kept[2][i]), " "), "", "frame " .. i) end
end)
