local Fake, Q = require("fake"), require("fake_questie")

if not Q.there then
	print("questie: skipped, Questie is not in the folder beside ours")
	return
end

local ZONES = {
	{ "Durotar", { "Lazy Peons", { "2/5 Peons Awoken" }, focused = true, item = true }, { "Vile Familiars", done = true } },
	{ "The Barrens", { "Raptor Thieves", { "0/12 Raptor Head" } } },
}

local function start(set, profile, gamepad)
	local client = Fake.new({ gamepad = gamepad, saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	Q.add(client, profile)
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	Q.start(client, ZONES)
	return T, client, Q.modules.TrackerBaseFrame.baseFrame, Q.modules.TrackerHeaderFrame.headerFrame
end
local function row(i) return Q.modules.TrackerLinePool.GetLine(i) end
local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function role(T, w) return ("%.2f %.2f %.2f"):format(unpack(w.painted)) end
local function is(T, w, name) equal(role(T, w), ("%.2f %.2f %.2f"):format(T.Theme.Color(name)), name) end

test("Questie's tracker gets our font and colors, and its difficulty colors stay", function()
	local T, client, base = start()
	equal(row(1).label:GetText(), "Durotar")
	equal(row(1).label:GetFont(), T.Media.Regular)
	is(T, row(1).label, "nightPrimary")
	assert(row(2).label:GetText():find("^|cFF40C040"), "the title keeps its color")
	is(T, row(3).label, "onNight")
	equal(row(5).label:GetText(), "Quest Complete!")
	is(T, row(5).label, "nightPrimary")
	equal(base.backdropInfo, nil, "our card in place of its background")
	T.Settings.Set("theme.dark", false)
	client:settle()
	is(T, row(1).label, "nightPrimary")
	noErrors(client)
end)

test("with a controller Questie's tracker looks the same", function()
	local T, client, base = start(nil, nil, true)
	equal(T.Pad.On(), true)
	equal(row(1).label:GetFont(), T.Media.Regular)
	is(T, row(1).label, "nightPrimary")
	is(T, row(3).label, "onNight")
	equal(base.backdropInfo, nil, "our card in place of its background")
	noErrors(client)
end)

test("progress in combat keeps our color", function()
	local T, client = start()
	client.combat = true
	row(3).label:SetText("|cFFEEEEEE3/5 Peons Awoken")
	equal(row(3).label:GetText(), "3/5 Peons Awoken")
	is(T, row(3).label, "onNight")
	client.combat = false
	noErrors(client)
end)

test("rows of Questie do not run into each other, and the card holds them all", function()
	for _, profile in ipairs({ {}, { trackerFontSizeQuest = 16, trackerFontSizeObjective = 16, trackerFontSizeZone = 18 }, { moveHeaderToBottom = true }, { trackerHeaderEnabled = false } }) do
		local _, client, base, head = start(nil, profile)
		local last
		for i = 1, 7 do
			local label = row(i).label
			assert(label:GetStringHeight() <= label:GetHeight() + 1, "text " .. i .. " fits its row")
			if last then assert(label:GetTop() <= last:GetTop() - last:GetStringHeight() + 1, "row " .. i .. " is below the one before") end
			last = label
		end
		assert(last:GetTop() - last:GetStringHeight() >= base:GetBottom(), "the last row is on the card")
		if head:IsShown() then
			assert(head.pill == nil or head.pill:GetRight() <= base:GetRight() * base:GetEffectiveScale() / head.pill:GetEffectiveScale(), "the pill is on the card")
		end
		noErrors(client)
	end
end)

test("the pills of Questie fold and open the list and its zones", function()
	local T, client, base, head = start()
	local high = base:GetHeight()
	client:click(head.trackedQuests)
	client:update(0.3)
	equal(head.trackedQuests.label:GetText(), "Questie Tracker")
	assert(base:GetHeight() < 40, "only the heading is left")
	client:click(head.trackedQuests)
	client:update(0.3)
	equal(base:GetHeight(), high)
	Q.draw(client, { { "Durotar", folded = true }, { "The Barrens", folded = true } })
	equal(row(1).label:GetText(), "Durotar", "our arrow stands for the plus")
	-- The last heading keeps the room for its pill.
	assert(row(2):GetBottom() >= base:GetBottom() + 5, "room below")
	noErrors(client)
end)

test("Questie keeps its look without our option, or when it changed too much", function()
	local T, client, base = start({ ["tracker.on"] = false })
	equal(row(1).label:GetFont(), "Fonts\\FRIZQT__.TTF")
	assert(base.backdropInfo)
	noErrors(client)
	client = Fake.new({})
	T = client:loadAll()
	Q.add(client)
	Q.modules.LineBuilder.AddHeader = nil
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	noErrors(client)
end)

test("our settings leave those of Questie alone", function()
	local _, client = start()
	local profile = client.env.Questie.db.profile
	equal(profile.trackerFontSizeQuest, 10)
	equal(profile.trackerBackdropEnabled, nil)
	equal(profile.trackerFontQuest, nil)
end)

local function middle(w) local s = w:GetEffectiveScale() return (w:GetLeft() + w:GetRight()) / 2 * s, (w:GetTop() + w:GetBottom()) / 2 * s end
local function left(w) return w:GetLeft() * w:GetEffectiveScale() end

test("signs, arrows and pills of Questie stand in the middle of their texts, in shared columns", function()
	for _, profile in ipairs({ {}, { trackerFontSizeQuest = 16 }, { moveHeaderToBottom = true } }) do
		local T, client, base, head = start(nil, profile)
		local scale = base:GetEffectiveScale()
		-- The middle of the capitals, as measured in the game.
		local function line(label) local _, size = label:GetFont() return (label:GetTop() - 0.46 * size) * scale end
		local _, y = middle(head.pill)
		near(y, line(head.trackedQuests.label), 1, "heading")
		near(left(row(1).label), left(head.trackedQuests.label), 1, "headings begin together")
		local x, high = middle(head.glyph)
		near(high, y, 1, "icon of the heading")
		local badge
		for _, child in ipairs({ row(2).questFocus:GetChildren() }) do badge = child.glyph and child or badge end
		local column, sign = middle(badge)
		near(column, x, 1, "signs below the icon")
		near(sign, line(row(2).label), 1, "sign beside its quest")
		noErrors(client)
	end
end)

test("yellow and gray quests keep the color of their difficulty", function()
	local T, client = start()
	Q.draw(client, { { "Durotar", { "Fair", color = "FFFF00" }, { "Trivial", color = "C0C0C0" } } })
	equal(role(T, row(2).label), "1.00 1.00 0.00")
	equal(role(T, row(3).label), "0.75 0.75 0.75")
	is(T, row(1).label, "nightPrimary")
	noErrors(client)
end)

test("Questie's tracker does not grow while its size is dragged", function()
	local _, client, base = start()
	Q.draw(client, { { "Durotar", folded = true } })
	local tracker, frame, profile = Q.modules.QuestieTracker, Q.modules.TrackerBaseFrame, client.env.Questie.db.profile
	frame.isSizing, profile.TrackerHeight = true, 400
	for _ = 1, 3 do
		tracker:UpdateHeight()
		profile.TrackerHeight = base:GetHeight()
	end
	near(base:GetHeight(), 400, 0.5)
	noErrors(client)
end)

test("the folded pill is as far from the card on all sides", function()
	for _, size in ipairs({ 8, 12, 20 }) do
		local _, client, base, head = start(nil, { trackerFontSizeHeader = size })
		client:click(head.trackedQuests)
		client:update(0.3)
		local scale, pill = base:GetEffectiveScale(), head.pill
		local own = pill:GetEffectiveScale()
		near(base:GetTop() * scale - pill:GetTop() * own, pill:GetBottom() * own - base:GetBottom() * scale, 1.5, "above and below")
		noErrors(client)
	end
end)

test("without its heading Questie's icon still shows, and no empty card stays", function()
	local _, client, base, head = start(nil, { trackerHeaderEnabled = false })
	assert(head.glyph:GetLeft(), "the icon has a place")
	head.trackedQuests:SetMode(0)
	Q.modules.QuestieTracker:UpdateFormatting()
	for _, child in ipairs({ base:GetChildren() }) do
		assert(not child.fit or child == head.pill or not child:IsShown() or child:GetWidth() < base:GetWidth(), "no card")
	end
	noErrors(client)
end)

test("a long zone name has room, also when all are folded", function()
	local _, client, base = start()
	Q.draw(client, { { "The Temple of Atal'Hakkar and more", folded = true } })
	local label = row(1).label
	assert(label:GetUnboundedStringWidth() <= label:GetWidth() + 0.5, "not cut")
	assert(label:GetLeft() + label:GetUnboundedStringWidth() <= base:GetRight() - 24, "clear of the arrow")
	noErrors(client)
end)

test("the card lies below the pill of Questie's heading, and its text above", function()
	local _, client, base, head = start()
	local card
	for _, child in ipairs({ base:GetChildren() }) do
		if child.fit == nil and child ~= head and child ~= head.pill and child:GetWidth() == base:GetWidth() * base:GetEffectiveScale() / child:GetEffectiveScale() and child:GetHeight() * child:GetEffectiveScale() == base:GetHeight() * base:GetEffectiveScale() then card = card or child end
	end
	assert(base:GetFrameLevel() < head.pill:GetFrameLevel(), "above the tracker, where the card lies")
	if card then assert(card:GetFrameLevel() < head.pill:GetFrameLevel(), "above the card") end
	assert(head.pill:GetFrameLevel() < head:GetFrameLevel(), "text above the pill")
	noErrors(client)
end)
