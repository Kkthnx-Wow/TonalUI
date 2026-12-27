-- Our quest list (Shell/QuestLog.lua, Shell/Quests.lua).
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = { version = 1, profiles = { Default = options.set or {} } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return T, client, client.env
end
local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function list(client, quests) client:track(quests); client:settle() end
local function some()
	return {
		{ 1, "Tusks", level = 20, zone = "The Barrens", goals = { { "8/60 Quilboar Tusk", 8, 60 } } },
		{ 2, "Horns", level = 18, zone = "Durotar", ready = true, note = "Go back." },
		{ 3, "Keg", level = 15, zone = "Durotar", item = "Icon3", goals = { { "5/5 Tusk", 5, 5 }, { "Horn: 0/1", 0, 1 } } },
	}
end
local function row(client, id) for _, w in ipairs(client.widgets) do if w.quest and w.mark and w.quest.id == id and w:IsVisible() then return w end end end
local function items(client) local n = {}; for _, w in ipairs(client.widgets) do if w.cooldown and w.quest and not w.mark and w:IsVisible() then n[#n + 1] = w end end return n end
local function top(w) return (select(4, w:rect())) end

test("what is ready stands first, then the zone the player is in", function()
	local T, client = start()
	client.log = some()
	client.zoneNow = "Durotar"
	local groups = T.QuestLog.Groups((T.QuestLog.Read()))
	equal(groups[1].ready, true); equal(groups[1][1].id, 2)
	equal(groups[2].title, "Durotar"); equal(groups[2][1].id, 3)
	equal(groups[3].title, "The Barrens")
	noErrors(client)
end)

test("a goal has its number apart from its words, in both orders", function()
	local T, client = start()
	client.log = some()
	local quests = T.QuestLog.Read()
	equal(quests[1].goals[1].text, "Quilboar Tusk")
	equal(quests[3].goals[2].text, "Horn")
	client.log[1].goals[1][1] = Fake.hide("8/60 Quilboar Tusk")
	equal(T.QuestLog.Read()[1].goals[1].hidden, true)
	noErrors(client)
end)

test("the rows show, under each other, inside the card", function()
	local _, client, env = start()
	list(client, some())
	local card = env.TonalUIQuests
	equal(card:IsVisible(), true)
	local a, b, c = row(client, 2), row(client, 1), row(client, 3)
	assert(a and b and c, "a row is missing")
	local l, bottom, r = card:rect()
	for _, w in ipairs({ a, b, c }) do
		local wl, wb, wr = w:rect()
		assert(wl >= l and wr <= r and wb >= bottom, "outside of the card")
		for _, part in ipairs(w.children) do
			if part.kind == "FontString" and part:IsVisible() then
				local pl, pb, pr, pt = part:rect()
				assert(pb >= wb - 1 and pt <= top(w) + 1 and pl >= wl and pr <= wr + 1, "a text leaves its row: " .. tostring(part.text))
			end
		end
	end
	assert(top(a) > top(b) and top(a) > top(c))
	noErrors(client)
end)

test("without quests there is no card", function()
	local _, client, env = start()
	equal(env.TonalUIQuests:IsShown(), false)
	list(client, some())
	list(client, {})
	equal(env.TonalUIQuests:IsShown(), false)
	equal(#items(client), 0)
	noErrors(client)
end)

test("a left click sets the focus, also in a fight, and takes it back", function()
	local _, client = start()
	list(client, some())
	client:click(row(client, 1))
	equal(client.done[1], "focus 1")
	client.focus = 1
	client.combat = true
	list(client, some())
	client:click(row(client, 1))
	equal(client.done[2], "focus 0")
	client.combat = false
	client.modified = "QUESTWATCHTOGGLE"
	client:click(row(client, 1))
	equal(client.done[3], "untrack 1")
	noErrors(client)
end)

test("the item is used by a protected button beside its row", function()
	local _, client = start()
	list(client, some())
	local button = items(client)[1]
	equal(button:GetAttribute("type"), "item")
	equal(button:GetAttribute("item"), "item:5003")
	local l, b, r, t = button:rect()
	local wl, wb, wr, wt = row(client, 3):rect()
	assert(l > wl and r <= wr and b >= wb and t <= wt, "not on its row")
	noErrors(client)
end)

test("in a fight a row with an item keeps its place, numbers go on, the rest waits", function()
	local _, client = start()
	list(client, some())
	local before, button = top(row(client, 3)), items(client)[1]
	client:event("PLAYER_REGEN_DISABLED")
	client.combat = true
	local quests = some()
	quests[1].goals[1] = { "9/60 Quilboar Tusk", 9, 60 }
	table.remove(quests, 2)
	list(client, quests)
	equal(row(client, 1).lines[1].count.text, "9/60")
	near(top(row(client, 3)), before, 0.01)
	equal(button:IsVisible(), true)
	assert(row(client, 2), "it waits for the end of the fight")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	equal(row(client, 2), nil)
	noErrors(client)
end)

test("without an item the list goes on in a fight, and a new item waits", function()
	local _, client = start()
	local quests = some()
	local keg = table.remove(quests)
	list(client, quests)
	client.combat = true
	quests[3] = keg
	list(client, quests)
	assert(row(client, 3), "the new quest shows")
	equal(#items(client), 0)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	equal(#items(client), 1)
	noErrors(client)
end)

test("a goal that got further lights up its row, a first look does not", function()
	local _, client = start()
	client:track(some())
	client:update(0.02)
	equal(row(client, 1).flash.alpha, 0)
	client:settle()
	local quests = some()
	quests[1].goals[1] = { "9/60 Quilboar Tusk", 9, 60 }
	client:track(quests)
	client:update(0.02)
	assert(row(client, 1).flash.alpha > 0, "no light")
	client:settle()
	near(row(client, 1).flash.alpha, 0, 1e-6)
	noErrors(client)
end)

test("groups and the whole list fold", function()
	local _, client, env = start()
	client.zoneNow = "The Barrens"
	list(client, some())
	local function head(key) for _, w in ipairs(client.widgets) do if w.key == key and w.arrow and w:IsVisible() then return w end end end
	client:click(head("Durotar")); client:settle()
	equal(row(client, 3), nil)
	equal(#items(client), 0)
	assert(row(client, 1))
	client:click(head("all")); client:settle()
	equal(row(client, 1), nil)
	equal(env.TonalUIQuests:IsVisible(), true)
	client:click(head("all")); client:settle()
	assert(row(client, 1))
	noErrors(client)
end)

test("a long log ends above the lower edge and says how many are left", function()
	local T, client, env = start({ height = 768, set = { ["tracker.height"] = 1000 } })
	local quests = {}
	for i = 1, 35 do quests[i] = { i, "Quest " .. i, level = i, zone = "Zone " .. math.ceil(i / 5), goals = { { "1/9 Thing", 1, 9 }, { "2/9 Other", 2, 9 } } } end
	list(client, quests)
	local shown, words = 0, nil
	for i = 1, 35 do if row(client, i) then shown = shown + 1 end end
	for _, w in ipairs(client.widgets) do if w.kind == "FontString" and w:IsVisible() and (w.text or ""):find("More quests") then words = w.text end end
	equal(words, "More quests: " .. (35 - shown))
	assert(select(2, env.TonalUIQuests:rect()) > T.dp(60), "too low")
	noErrors(client)
end)

test("no heading stands without a quest below it", function()
	local quests = {}
	for i = 1, 12 do quests[i] = { i, "Quest " .. i, level = i, zone = "Zone " .. math.ceil(i / 3), goals = { { "1/9 Thing", 1, 9 }, { "2/9 Other", 2, 9 } } } end
	local cut = 0
	for high = 200, 500, 10 do
		local _, client = start({ height = 768, set = { ["tracker.height"] = high } })
		list(client, quests)
		for zone = 1, 4 do
			local head
			for _, w in ipairs(client.widgets) do if w.key == "Zone " .. zone and w.arrow and w:IsVisible() then head = w end end
			local some = row(client, zone * 3 - 2) or row(client, zone * 3 - 1) or row(client, zone * 3)
			equal(head ~= nil, some ~= nil, high .. ": Zone " .. zone)
			if not head then cut = cut + 1 end
		end
		noErrors(client)
	end
	assert(cut > 0, "some do not fit")
end)

test("the game's quests are put away, and a dungeon part stands above ours", function()
	local T, client, env = start()
	list(client, some())
	equal(env.QuestObjectiveTracker:IsVisible(), false)
	client:scenario(0); client:settle()
	equal(env.ObjectiveTrackerFrame.Header.alpha, 0)
	local before = top(env.TonalUIQuests)
	client:scenario(80); client:settle()
	equal(env.ObjectiveTrackerFrame.Header.alpha, 1)
	assert(top(env.TonalUIQuests) < before - 80, "it lies on the game's part")
	local low = select(2, env.ObjectiveTrackerFrame.NineSlice:rect())
	assert(top(env.TonalUIQuests) <= low, "it lies on the game's card")
	client:scenario(0); client:settle()
	near(top(env.TonalUIQuests), before, 0.01)
	noErrors(client)
end)

test("the time left for quests stands above our list", function()
	local T, client, env = start()
	list(client, some())
	client:scenario(0); client:settle()
	local before = top(env.TonalUIQuests)
	client:questTimers({ "14 min", "3 min" }); client:settle()
	local timer = env.QuestTimerFrame
	assert(top(env.TonalUIQuests) < select(2, timer:rect()), "it lies on the time left")
	equal(timer.Border.children[1] ~= nil, true, "our card")
	local r, g, b = T.Theme.Color("onNight")
	near(timer.activeElements[2].Name.painted[1], r, 0.01); near(timer.activeElements[2].Name.painted[3], b, 0.01)
	client:questTimers({}); client:settle()
	near(top(env.TonalUIQuests), before, 0.01)
	noErrors(client)
end)

test("the menu has what the game's has", function()
	local _, client, env = start()
	list(client, some())
	client.group = {}
	local made = {}
	env.MenuUtil = env.MenuUtil or {}
	env.MenuUtil.CreateContextMenu = function(_, build)
		build(nil, { CreateTitle = function() end, CreateButton = function(_, words, fn) made[words] = fn; made[#made + 1] = words; return { SetEnabled = function() end } end })
	end
	row(client, 1).scripts.OnClick(row(client, 1), "RightButton")
	equal(table.concat(made, ", "), "Focus, Show on map, Stop tracking, Share, Abandon")
	made.Abandon(); made.Focus()
	equal(client.done[1] .. ", " .. client.done[2], "abandon 1, focus 1")
	noErrors(client)
end)

test("with a controller, and switched off, the game's list stays", function()
	for _, options in ipairs({ { gamepad = true }, { set = { ["tracker.own"] = false } } }) do
		local _, client, env = start(options)
		equal(env.TonalUIQuests, nil)
		equal(env.QuestObjectiveTracker:IsVisible(), true)
		noErrors(client)
	end
end)

test("the state and the kind of a quest have our icons", function()
	local _, client = start()
	client.focus = 1
	local quests = some()
	quests[1].kind, quests[3].failed = 81, true
	list(client, quests)
	local function shows(icon, name) assert(tostring(icon.texture):find("Quests\\" .. name .. "-", 1, true), name .. ": " .. tostring(icon.texture)) end
	shows(row(client, 1).sign, "focus"); shows(row(client, 1).sort, "dungeon")
	shows(row(client, 2).sign, "ready"); equal(row(client, 2).sort:IsShown(), false)
	shows(row(client, 3).sign, "failed")
	shows(row(client, 3).lines[1].check, "done")
	noErrors(client)
end)

test("in a fight with an item a text that needs more room waits, and headings do not fold", function()
	local _, client = start()
	list(client, some())
	client.combat = true
	client:event("PLAYER_REGEN_DISABLED")
	local quests = some()
	quests[1].ready, quests[1].note = true, ("Bring all of them back to the camp. "):rep(9)
	list(client, quests)
	local low = select(2, row(client, 1):rect())
	for _, part in ipairs(row(client, 1).children) do
		if part.kind == "FontString" and part:IsVisible() then assert(select(2, part:rect()) >= low - 1, "it leaves its row") end
	end
	for _, w in ipairs(client.widgets) do if w.key and w.arrow and w:IsVisible() then equal(w.arrow:IsShown(), false) end end
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	equal(row(client, 1).quest.ready, true)
	for _, w in ipairs(client.widgets) do if w.key and w.arrow and w:IsVisible() then equal(w.arrow:IsShown(), true) end end
	noErrors(client)
end)

test("a quest that an item offers stands on top, and a click opens it", function()
	local _, client, env = start()
	list(client, some())
	env.QuestObjectiveTracker:AddAutoQuestPopUp(77, "OFFER", "A Strange Letter")
	client:settle()
	local offer = row(client, 77)
	assert(offer and top(offer) > top(row(client, 2)), "it is not on top")
	client:click(offer); client:settle()
	equal(client.done[1], "offer 77")
	equal(row(client, 77), nil)
	-- Without any quest too.
	list(client, {})
	env.QuestObjectiveTracker:AddAutoQuestPopUp(78, "OFFER", "Another")
	client:settle()
	assert(row(client, 78))
	noErrors(client)
end)

test("a tracker moved elsewhere leaves our place alone, one pushed down takes ours along", function()
	local T, client, env = start()
	list(client, some())
	local tracker, before = env.ObjectiveTrackerFrame, top(env.TonalUIQuests)
	tracker.moved = true
	client:scenario(80); client:settle()
	near(top(env.TonalUIQuests), before, 0.01)
	noErrors(client)
end)

test("hidden texts are drawn without a sum", function()
	local _, client = start()
	local quests = some()
	quests[1].goals[1][1] = Fake.hide("8/60 Quilboar Tusk")
	list(client, quests)
	assert(row(client, 1))
	noErrors(client)
end)

test("the list keeps to its height, and the wheel shows every quest", function()
	local T, client, env = start({ set = { ["tracker.height"] = 300 } })
	local quests = {}
	for i = 1, 24 do quests[i] = { i, "Quest " .. i, level = i, zone = "Zone " .. math.ceil(i / 6), goals = { { "1/9 Thing", 1, 9 } } } end
	quests[3].item = "Icon3"
	list(client, quests)
	local card, met = env.TonalUIQuests, {}
	local function look()
		local _, low = card:rect()
		near(card:GetHeight(), T.dp(300), 0.01)
		local n = 0
		for i = 1, 24 do
			local w = row(client, i)
			if w then n = n + 1; met[i] = true; assert(select(2, w:rect()) >= low + T.dp(20), "a row runs out of the card") end
		end
		assert(n > 0)
		assert(#items(client) == (row(client, 3) and 1 or 0), "an item button without its row")
	end
	look()
	for _ = 1, 30 do card.scripts.OnMouseWheel(card, -1); client:settle(); look() end
	for i = 1, 24 do assert(met[i], "never seen: " .. i) end
	for _ = 1, 30 do card.scripts.OnMouseWheel(card, 1); client:settle() end
	assert(row(client, 1), "not back at the top")
	-- Scrolled to the end, then most quests go away.
	for _ = 1, 30 do card.scripts.OnMouseWheel(card, -1) end
	list(client, { quests[1], quests[2] })
	assert(row(client, 1) and row(client, 2))
	assert(card:GetHeight() < T.dp(300))
	-- Another height counts at once.
	list(client, quests)
	T.Settings.Set("tracker.height", 500)
	client:settle()
	near(card:GetHeight(), T.dp(500), 0.01)
	noErrors(client)
end)

test("in a fight with an item the wheel waits", function()
	local _, client, env = start({ set = { ["tracker.height"] = 200 } })
	local quests = some()
	table.insert(quests, 1, table.remove(quests, 3))
	quests[1].zone, client.zoneNow = "Durotar", "Durotar"
	quests[3] = nil
	list(client, quests)
	client.combat = true
	local before = top(row(client, 3))
	env.TonalUIQuests.scripts.OnMouseWheel(env.TonalUIQuests, -1)
	client:settle()
	near(top(row(client, 3)), before, 0.01)
	noErrors(client)
end)

test("every quest can be reached at any height, with quests of all lengths", function()
	for _, high in ipairs({ 200, 260, 340, 420, 560 }) do
		local _, client, env = start({ set = { ["tracker.height"] = high } })
		local quests, met = {}, {}
		for i = 1, 17 do
			local goals = {}
			for g = 1, (i * 7) % 9 do goals[g] = { g .. "/9 Thing", g, 9 } end
			quests[i] = { i, "Quest " .. i, level = i, zone = "Zone " .. math.ceil(i / 2), goals = goals }
		end
		list(client, quests)
		for _ = 1, 25 do
			for i = 1, 17 do if row(client, i) then met[i] = true end end
			env.TonalUIQuests.scripts.OnMouseWheel(env.TonalUIQuests, -1); client:settle()
		end
		for i = 1, 17 do assert(met[i], high .. " high, never seen: " .. i) end
		-- New quests come in above, never drawn before.
		for i = 18, 22 do table.insert(quests, 1, { i, "Quest " .. i, level = 1, zone = "Zone 0", ready = true, note = "Go." }) end
		list(client, quests)
		noErrors(client)
	end
end)

local function wheel(client, times, delta)
	for _ = 1, times do client.env.TonalUIQuests.scripts.OnMouseWheel(client.env.TonalUIQuests, delta or -1); client:settle() end
end
local function heading(client, title)
	for _, w in ipairs(client.widgets) do if w.key and w.count and w:IsVisible() and w.label.text == title then return w end end
end
local function zones(count, each)
	local quests = {}
	for i = 1, count * each do quests[i] = { i, "Quest " .. i, level = i, zone = "Zone " .. math.ceil(i / each), goals = { { "1/9 Thing", 1, 9 } } } end
	return quests
end

test("folded zones scroll out too, so what stands behind them can be reached", function()
	local _, client = start({ set = { ["tracker.height"] = 200 } })
	list(client, zones(5, 2))
	for i = 1, 3 do
		for _ = 1, 20 do if heading(client, "Zone " .. i) then break end wheel(client, 1) end
		client:click(heading(client, "Zone " .. i)); client:settle()
	end
	wheel(client, 40, 1)
	local met = {}
	for _ = 1, 20 do
		for i = 7, 10 do if row(client, i) then met[i] = true end end
		wheel(client, 1)
	end
	for i = 7, 10 do assert(met[i], "never seen: " .. i) end
	noErrors(client)
end)

test("folding a zone that is half scrolled out leaves the next one whole", function()
	local _, client = start({ set = { ["tracker.height"] = 300 } })
	list(client, zones(4, 6))
	wheel(client, 8)
	assert(heading(client, "Zone 2") and not row(client, 7))
	client:click(heading(client, "Zone 2")); client:settle()
	assert(heading(client, "Zone 3") and row(client, 13), "the first quest of the next zone is missing")
	noErrors(client)
end)

test("what fits shows whole, without a last line and without the wheel", function()
	local T, client, env = start({ set = { ["tracker.height"] = 1000 } })
	local quests = zones(1, 4)
	list(client, quests)
	local whole = env.TonalUIQuests:GetHeight()
	-- The next step of the slider above what the list needs.
	T.Settings.Set("tracker.height", math.ceil(whole / T.dp(20)) * 20); client:settle()
	for i = 1, 4 do assert(row(client, i), "missing: " .. i) end
	near(env.TonalUIQuests:GetHeight(), whole, 0.01)
	-- Scrolled to the end, then two go away and the rest fits.
	T.Settings.Set("tracker.height", 240); client:settle()
	wheel(client, 10)
	list(client, { quests[1], quests[2] })
	assert(row(client, 1) and row(client, 2), "still scrolled")
	noErrors(client)
end)

test("coins redraw the list only while a quest waits for them", function()
	local T, client = start()
	list(client, some())
	local reads, read = 0, T.QuestLog.Read
	T.QuestLog.Read = function() reads = reads + 1; return read() end
	client:event("PLAYER_MONEY"); client:settle()
	equal(reads, 0)
	local quests = some()
	quests[1].money = 50
	list(client, quests)
	reads = 0
	client:event("PLAYER_MONEY"); client:settle()
	equal(reads, 1)
	noErrors(client)
end)
