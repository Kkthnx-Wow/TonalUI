-- How fast you level (Shell/Pace.lua), what the clock tells beside the time, and the sun or moon on the map.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return T, client, client.env
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function has(text, part) assert(text:find(part, 1, true), 'no "' .. part .. '" in:\n' .. text) end
local function lacks(text, part) assert(not text:find(part, 1, true), '"' .. part .. '" in:\n' .. text) end

local function wait(client, seconds)
	client:update(seconds)
	client:update(0.01)
end

-- Adds experience, as the game does it, and lets the next frame come.
local function gain(client, amount, level)
	local s = client.shell
	s.xp[1] = s.xp[1] + amount
	if s.xp[1] >= s.xp[2] then
		s.xp[1] = s.xp[1] - s.xp[2]
		s.xp[2] = level or s.xp[2]
		local unit = client.units.player
		unit.level = unit.level + 1
		client:event("PLAYER_XP_UPDATE", "player")
		client:event("PLAYER_LEVEL_CHANGED", unit.level - 1, unit.level, true)
	else
		client:event("PLAYER_XP_UPDATE", "player")
	end
	client:update(0.01)
end

local function onCard(client, env)
	env.TonalUIExperience.scripts.OnEnter(env.TonalUIExperience)
	return client:tip()
end

local function item(env, id)
	for _, child in ipairs(env.TonalUIStatusBar.children) do if child.def and child.def.id == id then return child end end
end

local function onClock(client, env)
	local button = item(env, "clock").button
	button.scripts.OnEnter(button)
	return client:tip()
end

-- ---------------------------------------------------------------------------
-- Experience
-- ---------------------------------------------------------------------------

test("the experience card tells how much comes in an hour and when the next level is there", function()
	local T, client, env = start({ shell = { xp = { 1000, 10000, 0 } } })
	lacks(onCard(client, env), "Experience per hour")
	-- The first gain only starts the clock.
	gain(client, 500)
	lacks(onCard(client, env), "Experience per hour")
	for _ = 1, 3 do
		wait(client, 60)
		gain(client, 100)
	end
	-- 300 in three minutes. 8200 are missing: 82 minutes.
	local text = onCard(client, env)
	near(T.Shell.Pace.Rate(), 6000, 10)
	has(text, "Experience per hour | 6,000")
	has(text, "Experience per hour")
	has(text, "Next level in")
	has(text, "1 Hr 2")
	noErrors(client)
end)

test("the pace is told in as many digits as it is good for", function()
	for _, case in ipairs({ { 37, "2,200" }, { 11, "660" }, { 205, "12,300" }, { 2057, "123,000" } }) do
		local _, client, env = start({ shell = { xp = { 0, 1000000, 0 } } })
		gain(client, 5)
		for _ = 1, 3 do wait(client, 60); gain(client, case[1]) end
		has(onCard(client, env), "Experience per hour | " .. case[2])
	end
end)

test("words and values have one look in every tooltip of ours", function()
	local T, client, env = start({ shell = { xp = { 1000, 10000, 500 } } })
	onCard(client, env)
	local gray = { T.Theme.Color("onNightVariant") }
	for i, words in ipairs(env.GameTooltip.lines) do
		if i > 1 and words:find(" | ", 1, true) then
			near(env.GameTooltip:GetLeftLine(i).painted[1], gray[1], 0.001, words)
			equal(env.GameTooltip.values[i][1], 1, words)
			equal(env.GameTooltip.values[i][3], 1, words)
		end
	end
end)

test("a new level counts whole, whichever event comes first", function()
	for n = 1, 3 do
		local late
		if n < 3 then late = n == 1 end
		local T, client, env = start({ shell = { xp = { 9000, 10000, 0 } } })
		gain(client, 100)
		wait(client, 60)
		-- 900 up to the level and 300 after it.
		if late then
			-- The level itself is only told a moment later.
			client.shell.xp = { 300, 12000, 0 }
			client:event("PLAYER_XP_UPDATE", "player")
			wait(client, 0.1)
			client.units.player.level = client.units.player.level + 1
			client:event("PLAYER_LEVEL_CHANGED", 60, 61, true)
			wait(client, 0.1)
		elseif late == nil then
			-- The level first, the experience a moment later.
			client.units.player.level = client.units.player.level + 1
			client:event("PLAYER_LEVEL_CHANGED", 60, 61, true)
			wait(client, 0.1)
			client.shell.xp = { 300, 12000, 0 }
			client:event("PLAYER_XP_UPDATE", "player")
			wait(client, 0.1)
		else
			gain(client, 1200, 12000)
		end
		near(T.Shell.Pace.Rate(), 1200 * 60, 1200, late and "late" or "at once")
		noErrors(client)
	end
end)

test("a new level counts once, also when the two numbers of the game change one after the other", function()
	for _, order in ipairs({ { { 9950, 12000 }, { 100, 12000 } }, { { 100, 10000 }, { 100, 12000 } }, { { 100, 12000 } }, { { 9950, 12000 }, { 9950, 12000 } } }) do
		local T, client = start({ shell = { xp = { 9900, 10000, 0 } } })
		gain(client, 50)
		wait(client, 60)
		for _, now in ipairs(order) do
			client.shell.xp = { now[1], now[2], 0 }
			client:event("PLAYER_XP_UPDATE", "player")
			client:update(0.01)
		end
		-- And what comes after it is a gain like any other.
		local last, all = order[#order][1], order[#order][1] == 9950 and 10000 - 9950 + 9950 or 150
		client.shell.xp = { last + 40, 12000, 0 }
		client:event("PLAYER_XP_UPDATE", "player")
		client:update(0.01)
		near(T.Shell.Pace.Rate(), (all + 40) * 60, (all + 40) * 0.1)
		noErrors(client)
	end
end)

test("the game is only asked for invitations when something happened", function()
	local _, client, env = start()
	local asked, count = 0, env.C_Calendar.GetNumPendingInvites
	env.C_Calendar.GetNumPendingInvites = function() asked = asked + 1; return count() end
	for _ = 1, 60 do client:update(0.5) end
	equal(asked, 0)
	client:event("CALENDAR_UPDATE_PENDING_INVITES")
	equal(asked, 1)
end)

test("a pause does not count, so the pace is the same after it", function()
	local T, client = start({ shell = { xp = { 1000, 100000, 0 } } })
	gain(client, 100)
	for _ = 1, 10 do wait(client, 60); gain(client, 200) end
	near(T.Shell.Pace.Rate(), 12000, 50)
	-- Away for three hours: five minutes of it count.
	wait(client, 3 * 3600)
	near(T.Shell.Pace.Rate(), 2000 / 15 * 60, 50)
	gain(client, 200)
	for _ = 1, 40 do wait(client, 60); gain(client, 200) end
	near(T.Shell.Pace.Rate(), 10200 / 55 * 60, 60)
	noErrors(client)
end)

test("finished quests tell what they will give, and the log is only read for the tooltip", function()
	local _, client, env = start({ shell = { xp = { 1000, 10000, 0 }, log = { { header = "Westfall" }, { "The People's Militia", 850, done = true }, { "Red Leather Bandanas", 600 }, { "A letter", 350, ready = true }, { "Unseen", 999, done = true, hidden = true }, { "A bonus", 999, done = true, task = true } } } })
	local before = client.logRead
	gain(client, 10); gain(client, 10)
	equal(client.logRead, before)
	local text = onCard(client, env)
	has(text, "From finished quests")
	has(text, "1,200 (12%)")
	client.shell.log = { { header = "Westfall" }, { "Red Leather Bandanas", 600 } }
	lacks(onCard(client, env), "From finished quests")
	noErrors(client)
end)

test("the status bar's experience tells the same, also without the card", function()
	local _, client, env = start({ set = { ["xp.on"] = false, ["status.experience"] = true }, shell = { xp = { 1000, 10000, 0 }, log = { { "The People's Militia", 850, done = true } } } })
	gain(client, 100); wait(client, 120); gain(client, 100)
	local button = item(env, "experience").button
	button.scripts.OnEnter(button)
	has(client:tip(), "Experience per hour")
	has(client:tip(), "850 (8%)")
	noErrors(client)
end)

test("without experience to gain there is no pace, and a hidden number stops nothing", function()
	local T, client, env = start({ shell = { canLevel = false, honorShown = true, log = { { "The People's Militia", 850, done = true } } } })
	local text = onCard(client, env)
	has(text, "Honor")
	lacks(text, "From finished quests")
	noErrors(client)
	local T, client, env = start({ shell = { xp = { 1000, 10000, 0 }, log = { { "One", Fake.hide(5), done = true }, { "Two", 100, done = true } } } })
	has(onCard(client, env), "100 (1%)")
	local xp = client.shell.xp
	env.UnitXP = function() return Fake.hide(1200) end
	client:event("PLAYER_XP_UPDATE", "player")
	equal(T.Shell.Pace.Rate(), nil)
end)

-- ---------------------------------------------------------------------------
-- The clock
-- ---------------------------------------------------------------------------

test("the clock tells of saved raids and dungeons once the game answers, and asks once a minute at most", function()
	local _, client, env = start({ shell = { saved = { { "Molten Core", 2 * 86400 + 4 * 3600 + 120, 3, 10 }, { "Onyxia's Lair", 5400, 1, 1 }, { "Zul'Gurub", 3600, 2, 9, open = true }, { "Scholomance", 600 } }, bosses = { { "Azuregos", 86400 } } } })
	local asked = client.savedAsked
	client.savedAsked = 0
	local text = onClock(client, env)
	lacks(text, "Molten Core")
	equal(client.savedAsked, 1)
	client:event("UPDATE_INSTANCE_INFO")
	text = client:tip()
	has(text, "Raids and dungeons")
	has(text, "Molten Core 3/10"); has(text, "2 Days 4 Hr")
	has(text, "Onyxia's Lair 1/1"); has(text, "1 Hr 30 Min")
	-- What runs out next stands first, and the hint apart from the list.
	local at = 0
	for _, name in ipairs({ "Scholomance", "Onyxia's Lair", "Azuregos", "Molten Core", "\n \nClick for the calendar" }) do
		local here = assert(text:find(name, 1, true), name .. " in:\n" .. text)
		assert(here > at, name .. " too early")
		at = here
	end
	has(text, "Scholomance"); lacks(text, "Scholomance 0"); has(text, "Azuregos")
	lacks(text, "Zul'Gurub")
	onClock(client, env)
	equal(client.savedAsked, 1)
	wait(client, 61)
	onClock(client, env)
	equal(client.savedAsked, 2)
	-- With the pointer elsewhere the answer opens nothing.
	local button = item(env, "clock").button
	button.scripts.OnLeave(button)
	client:event("UPDATE_INSTANCE_INFO")
	equal(client:tip(), "")
	noErrors(client)
end)

test("two of the same name say which is which, and empty groups are left out", function()
	local _, client, env = start({ shell = { saved = { { "Hyjal Summit", 86400, 3, 8, "Normal" }, { "Hyjal Summit", 86400, 1, 8, "Heroic" }, { "Onyxia's Lair", 5400, 1, 1, "40 Player" } } } })
	onClock(client, env)
	client:event("UPDATE_INSTANCE_INFO")
	has(client:tip(), "Hyjal Summit (Normal) 3/8"); has(client:tip(), "Hyjal Summit (Heroic) 1/8"); lacks(client:tip(), "(40 Player)")
	client.shell.saved = {}
	local text = onClock(client, env)
	lacks(text, "Raids and dungeons"); lacks(text, "Calendar invitations"); lacks(text, "\n \n")
	noErrors(client)
end)

test("an invitation in the calendar puts a dot on the clock and a line in its tooltip", function()
	local _, client, env = start()
	local clock = item(env, "clock")
	equal(clock.dot:IsVisible(), false)
	client.shell.invites = 2
	client:event("CALENDAR_UPDATE_PENDING_INVITES")
	equal(clock.dot:IsVisible(), true)
	has(onClock(client, env), "Calendar invitations")
	client.shell.invites = 0
	client:event("CALENDAR_UPDATE_PENDING_INVITES")
	equal(clock.dot:IsVisible(), false)
	noErrors(client)
	-- The dot touches no other item.
	client.shell.invites = 1
	client:event("CALENDAR_UPDATE_PENDING_INVITES")
	local _, _, right = clock.dot:rect()
	assert(right <= (item(env, "date"):rect()), "on the date")
end)

test("the dot goes out once the calendar was open, and comes back for one more", function()
	local _, client, env = start({ shell = { invites = 2 } })
	local clock = item(env, "clock")
	equal(clock.dot:IsVisible(), true)
	client:calendar()
	client:update(0.01)
	equal(clock.dot:IsVisible(), false)
	has(onClock(client, env), "Calendar invitations | 2")
	env.CalendarFrame:Hide()
	-- One is answered, another comes.
	for _, case in ipairs({ { 1, false }, { 2, true } }) do
		client.shell.invites = case[1]
		client:event("CALENDAR_UPDATE_PENDING_INVITES")
		equal(clock.dot:IsVisible(), case[2])
	end
	-- One that comes while it is open is seen.
	env.CalendarFrame:Show()
	client.shell.invites = 3
	client:event("CALENDAR_UPDATE_PENDING_INVITES")
	equal(clock.dot:IsVisible(), false)
	noErrors(client)
end)

test("the dot keeps its distance from the time", function()
	local T, client, env = start({ shell = { invites = 1 } })
	local clock = item(env, "clock")
	local _, _, right = clock.label:rect()
	equal((clock.dot:rect()) - right, T.dp(2))
end)

test("without a calendar in the game nobody asks for one", function()
	local _, client, env = start({ shell = { noCalendar = true, invites = 3 } })
	equal(item(env, "clock").dot:IsVisible(), false)
	lacks(onClock(client, env), "Calendar invitations")
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- Day and night
-- ---------------------------------------------------------------------------

local function sign(env)
	for _, child in ipairs(env.TonalUIMinimap.children) do
		if child.glyph and (child.glyph.icon == "light_mode" or child.glyph.icon == "bedtime") then return child end
	end
end

test("the map has a sun by day and a moon by night", function()
	local T, client, env = start()
	local day = sign(env)
	equal(day.glyph.icon, "light_mode"); equal(day.tip, "Day"); equal(day:IsVisible(), true)
	client:event("DIEL_CYCLE_CHANGED", false)
	equal(day.glyph.icon, "bedtime"); equal(day.tip, "Night")
	T.Settings.Set("map.day", false)
	equal(day:IsVisible(), false)
	T.Settings.Set("map.day", true)
	equal(day:IsVisible(), true)
	-- The key that hides the map.
	env.Minimap:Hide()
	equal(day:IsVisible(), false)
	env.Minimap:Show()
	equal(day:IsVisible(), true)
	noErrors(client)
	local _, client, env = start({ shell = { night = true } })
	equal(sign(env).glyph.icon, "bedtime")
	noErrors(client)
end)

test("mail keeps its corner of the map, and the sun makes room", function()
	for _, size in ipairs({ 140, 200 }) do
		local _, client, env = start({ set = { ["status.on"] = false, ["map.size"] = size }, shell = { mail = true } })
		local mail
		for _, child in ipairs(env.TonalUIMinimap.children) do if child.glyph and child.glyph.icon == "mail" then mail = child end end
		local card, day = env.TonalUIMinimap, sign(env)
		local l, b, r, t = mail:rect()
		local dl, db, dr, dt = day:rect()
		local _, _, cr = card:rect()
		equal(cr - r, 10)
		assert(dr < l and db == b, "on the mail")
		-- And of the eye of the group finder in the corner across.
		assert(dl > (card:rect()) + 10 + 28, "on the eye")
		client.shell.mail = false
		client:event("UPDATE_PENDING_MAIL")
		equal(select(3, day:rect()), r)
		noErrors(client)
	end
end)
