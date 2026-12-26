-- The scores of a battleground and the map of the battlefield in our look.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function glyph(frame) for _, part in ipairs(frame.children) do if part.kind == "FontString" and part.icon then return part end end end

local function team(count)
	local players = {}
	for i = 1, count do players[i] = { "Player " .. i, i % 2, 3, 12, 1, "120K", "8K", 0, 1, 300 } end
	return players
end

test("both windows are dressed at login, before the game has made a column", function()
	local client, _, env = start()
	equal(env.PVPMatchScoreboard.NineSlice.alpha, 0); equal(env.PVPMatchResults.NineSlice.alpha, 0)
	equal(glyph(env.PVPMatchScoreboard.ClosePanelButton).icon, "close"); equal(glyph(env.PVPMatchResults.CloseButton).icon, "close")
	noErrors(client)
end)

test("a match with hidden values is shown, and the color of the team stays", function()
	local client = start()
	local w = client:scores(team(20), true)
	noErrors(client)
	local row = w.Content.ScrollBox.rows[1]
	equal(row.backgroundLeft.texture, nil); equal(row.backgroundRight.texture, nil)
	near(row.backgroundCenter.painted[3], 0.51, 0.001, "Alliance")
	equal(row.cells[3].text.text, "Player 1")
	near(row.cells[3].text.painted[3], 1, 0.001, "name")
	equal(row.cells[3].text.shadow[1], 0)
end)

test("a refill makes nothing new and keeps the rows faint", function()
	local client = start()
	local w = client:scores(team(12), true)
	client:scores(team(12), true)
	local widgets, cells = #client.widgets, client.scoreCells
	for _ = 1, 5 do client:scores(team(12), true) end
	equal(#client.widgets, widgets); equal(client.scoreCells, cells)
	near(w.Content.ScrollBox.rows[12].backgroundCenter.alpha, 0.4, 0.001, "strength")
	noErrors(client)
end)

test("new columns for the next match are dressed once", function()
	local client = start()
	local w = client:scores(team(2))
	local header = w.tableBuilder.headers[4]
	equal(header.text.fontSize, 11)
	local parts = #header.children
	w.tableBuilder:Arrange()
	equal(#header.children, parts)
	noErrors(client)
end)

test("the table stays inside the window and twenty players fit", function()
	local client = start()
	local w = client:scores(team(20))
	local box, content = w.Content.ScrollBox, w.Content
	equal(box:GetHeight() >= 320, true, "room")
	equal(box:GetBottom() >= w:GetBottom() + 8, true, "bottom")
	equal(content.ScrollCategories:GetTop() <= w.HeaderContainer:GetBottom(), true, "below the title")
	near(content.ScrollCategories:GetWidth(), 983, 0.1, "width of the table")
	equal(content.ScrollBar:GetRight() <= w:GetRight() - 8, true, "scroll bar")
end)

test("the classes have our icons, after every fill", function()
	local client = start()
	local cells = client:scores(team(1)).Content.ScrollBox.rows[1].cells
	equal(cells[1].icon.mask, nil)
	assert(cells[2].icon.texture:find("Classes\\MAGE-", 1, true), cells[2].icon.texture)
	cells[2]:Populate({ classToken = "ROGUE" })
	assert(cells[2].icon.texture:find("Classes\\ROGUE-", 1, true), cells[2].icon.texture)
	noErrors(client)
end)

test("the open tab has a pill, also after another was chosen", function()
	local client = start()
	local w = client:scores(team(2))
	local function pill(tab) for _, part in ipairs(tab.children) do if part.role == "nightContainer" then return part:IsShown() end end end
	equal(pill(w.Tabs[1]), true); equal(pill(w.Tabs[3]), false)
	w:open(3)
	equal(pill(w.Tabs[1]), false); equal(pill(w.Tabs[3]), true)
	noErrors(client)
end)

test("the end shares its cells with the match, and the way out is a filled button", function()
	local client = start()
	client:scores(team(4), true)
	local w = client:results(team(4))
	local leave = w.buttonContainer.leaveButton
	equal(leave.Left.alpha, 0); equal(leave.Center.alpha, 0)
	equal(leave:GetTop() <= w.content:GetBottom(), true); equal(leave:GetBottom() >= w:GetBottom() + 8, true)
	client:results(team(4))
	noErrors(client)
end)

test("the map of the battlefield is dressed when it loads, as strong as the player set it", function()
	local client = start()
	local map = client:battlefieldMap(0.3)
	equal(map.BorderFrame.TopLeft.alpha, 0)
	equal(glyph(map.BorderFrame.CloseButton).icon, "close")
	local card
	for _, part in ipairs(map.children) do if part.isFrame and part ~= map.BorderFrame and part.alpha == 0.3 then card = part end end
	equal(card ~= nil, true, "card")
	client:battlefieldMap(0.8)
	near(card.alpha, 0.8, 0.001, "strength")
	noErrors(client)
end)

test("switched off, the windows stay the game's", function()
	local client, _, env = start({ ["scoreboard.on"] = false })
	client:scores(team(2)); client:results(team(2)); client:battlefieldMap(1)
	equal(env.PVPMatchScoreboard.NineSlice.alpha, 1); equal(env.BattlefieldMapFrame.BorderFrame.TopLeft.alpha, 1)
	equal(env.PVPMatchScoreboard.Content.ScrollBox.rows[1].backgroundLeft.atlas, "WorldStateFinalScore-Highlight")
	noErrors(client)
end)
