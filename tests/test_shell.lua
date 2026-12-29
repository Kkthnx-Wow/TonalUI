local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	if options.before then options.before(client) end
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	return T, client, client.env
end

-- The status bar looks every half second.
local function wait(client, seconds)
	for _ = 1, seconds * 2 do client:update(0.5) end
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function has(text, part) assert(text:find(part, 1, true), "no \"" .. part .. "\" in: " .. text) end

-- ---------------------------------------------------------------------------
-- Experience
-- ---------------------------------------------------------------------------

local function bottom(T) return select(2, T.Bars.List[1]:rect()) end

test("the experience bar shows experience and what is rested, under bar 1", function()
	local T, client, env = start()
	local card = env.TonalUIExperience
	equal(card:IsVisible(), true)
	equal(card:GetHeight(), 16)
	equal(card:GetWidth(), T.Bars.List[1]:GetWidth())
	equal(select(2, card:rect()), 4)
	equal(bottom(T), 24, "nothing above it moved")
	local bar = card.lines[1].bar
	equal(bar.value, 4200)
	equal(bar.most, 10000)
	equal(bar.HealingAll.value, 3000)
	equal(env.MainStatusTrackingBarContainer:IsVisible(), false)
	env.SecondaryStatusTrackingBarContainer:UpdateShownState()
	card.scripts.OnEnter(card)
	has(client:tip(), "4,200 / 10,000 (42%)")
	has(client:tip(), "3,000 (30%)")
	noErrors(client)
end)

test("rested experience never reaches past the end of the bar", function()
	local _, client, env = start({ shell = { xp = { 9000, 10000, 15000 } } })
	equal(env.TonalUIExperience.lines[1].bar.HealingAll.value, 1000)
	noErrors(client)
end)

test("a second row lifts the bars, in combat only afterwards", function()
	local T, client, env = start()
	local faction = { name = "Stormwind", factionID = 72, reaction = 6, currentReactionThreshold = 9000, nextReactionThreshold = 21000, currentStanding = 12000 }
	client.combat = true
	client.shell.faction = faction
	client:event("UPDATE_FACTION")
	equal(bottom(T), 24)
	equal(env.TonalUIExperience:GetHeight(), 16)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(env.TonalUIExperience:GetHeight(), 28)
	equal(bottom(T), 36)
	local line = env.TonalUIExperience.lines[2]
	equal(line:IsVisible(), true)
	equal(line.bar.value, 3000)
	equal(line.bar.most, 12000)
	client.shell.faction = nil
	client:event("UPDATE_FACTION")
	equal(bottom(T), 24)
	noErrors(client)
end)

test("at most two rows, honor before reputation before experience", function()
	local _, client, env = start({ shell = { honorShown = true, faction = { name = "Stormwind", factionID = 72, reaction = 8, currentReactionThreshold = 42000, nextReactionThreshold = 42000, currentStanding = 42000 } } })
	local card = env.TonalUIExperience
	card.scripts.OnEnter(card)
	has(client:tip(), "Stormwind")
	has(client:tip(), "Honor")
	equal(client:tip():find("Experience"), nil)
	equal(card.lines[1].bar.value, 1, "exalted is full")
	noErrors(client)
end)

test("special reputations have their own sums", function()
	local base = { name = "X", factionID = 5, reaction = 5, currentReactionThreshold = 0, nextReactionThreshold = 10, currentStanding = 5 }
	for _, case in ipairs({
		{ { faction = base, paragon = { 23000, 10000 } }, 3000, 10000 },
		{ { faction = base, major = { renownLevel = 4, renownReputationEarned = 600, renownLevelThreshold = 2500 } }, 600, 2500 },
		{ { faction = base, friend = { friendshipFactionID = 5, standing = 700, reactionThreshold = 500, nextThreshold = 1500, reaction = "Friend" } }, 200, 1000 },
		{ { faction = base, friend = { friendshipFactionID = 5, standing = 700, reactionThreshold = 500, reaction = "Friend" } }, 200, 200 },
	}) do
		case[1].canLevel = false
		local _, client, env = start({ shell = case[1] })
		equal(env.TonalUIExperience.lines[1].bar.value, case[2])
		equal(env.TonalUIExperience.lines[1].bar.most, case[3])
		noErrors(client)
	end
end)

test("with nothing to show the card is gone and comes back", function()
	local T, client, env = start({ shell = { canLevel = false } })
	equal(env.TonalUIExperience:IsVisible(), false)
	equal(bottom(T), 24)
	client.shell.canLevel = true
	client:event("PLAYER_LEVEL_CHANGED")
	equal(env.TonalUIExperience:IsVisible(), true)
	client.shell.honorShown = true
	client:event("CVAR_UPDATE", "showHonorAsExperience")
	equal(env.TonalUIExperience:GetHeight(), 28)
	noErrors(client)
end)

test("a click opens the reputation, but not in combat", function()
	local _, client, env = start()
	client.combat = true
	client:click(env.TonalUIExperience)
	equal(client.opened, nil)
	client.combat = false
	client:click(env.TonalUIExperience)
	equal(client.opened, "ReputationFrame")
	noErrors(client)
end)

test("a moved card keeps its width and the bars sink", function()
	local T, client, env = start({ set = { ["bar1.count"] = 6 }, shell = { honorShown = true } })
	equal(env.TonalUIExperience:GetWidth(), T.Bars.List[1]:GetWidth())
	equal(bottom(T), 36)
	client:update(0.2)
	T.HUD.MoveTo(env.TonalUIExperience.mover, 100, 500)
	client:update(0.2)
	equal(env.TonalUIExperience:GetWidth(), 484)
	equal(bottom(T), 24)
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- Status bar
-- ---------------------------------------------------------------------------

-- id -> the item on the bar.
local function items(env)
	local found = {}
	for _, child in ipairs(env.TonalUIStatusBar.children) do if child.def then found[child.def.id] = child end end
	return found
end

-- What the card of people says, row by row.
local function people(client, env, id)
	local button = items(env)[id].button
	button.scripts.OnEnter(button)
	local card, lines = env.TonalUIPeople, {}
	equal(card:IsShown(), true)
	lines[1] = card.title:GetText() .. " | " .. card.count:GetText() .. (card.note:IsShown() and "\n" .. card.note:GetText() or "")
	for _, row in ipairs(card.list.content.children) do
		if row.person and row:IsShown() then lines[#lines + 1] = row.name:GetText() .. " | " .. row.place:GetText() end
	end
	return table.concat(lines, "\n") .. "\n" .. card.hint:GetText(), card
end

local function point(client, env, id)
	local button = items(env)[id].button
	button.scripts.OnEnter(button)
	return client:tip()
end

test("the status bar shows time, place and numbers", function()
	local _, client, env = start({ shell = { guild = 8, friends = { { "Kess", "Westfall" } }, battle = { { "Away#1", "Gone", offline = true }, { "Friend#1", "Ilo" } } } })
	local at = items(env)
	equal(at.clock.label.text, "14:32")
	equal(at.date.label.text, "Thursday, 18 June")
	equal(at.zone.label.text, "Stormwind City")
	equal(at.coords.label.text, "62.4, 71.8")
	equal(at.friends.label.text, "2")
	equal(at.guild.label.text, "7")
	equal(at.fps.label.text, "144 fps")
	equal(at.money.label.text, "312g 45s")
	equal(at.bags.label.text, "23")
	equal(at.armor.label.text, "88%")
	equal(at.latency.label.text, "50 ms")
	equal(at.mail:IsVisible(), false)
	has(people(client, env, "friends"), "Kess | Westfall")
	has(people(client, env, "friends"), "Ilo | ")
	equal(client:tip():find("Away#1"), nil)
	has(point(client, env, "armor"), "[Item 1] | 88%")
	has(point(client, env, "bags"), "23 / 34")
	has(point(client, env, "latency"), "144")
	has(point(client, env, "clock"), "15:32")
	has(point(client, env, "zone"), "Stormwind City")
	noErrors(client)
end)

test("items of the status bar can stand on any side and in any order", function()
	local T, client, env = start()
	local at, Shell = items(env), T.Shell
	local function ids(zone) return table.concat(Shell.Order()[zone], ",") end
	equal(ids("middle"), "")
	assert(at.clock.x < at.date.x and at.date.x < at.zone.x)
	Shell.MoveItem("date", -1)
	equal(ids("left"), "date,clock,zone,coords,experience")
	assert(at.date.x < at.clock.x)
	Shell.MoveItem("date", -1)
	equal(ids("left"), "date,clock,zone,coords,experience", "the first stays first")
	Shell.MoveItem("clock", "middle")
	equal(ids("middle"), "clock")
	near(at.clock.x + at.clock.width / 2, T.HUD.Root:GetWidth() / 2, 1, "middle of the screen")
	equal(select(2, at.clock.button:GetPoint()), env.TonalUIStatusBar)
	Shell.MoveItem("fps", "left")
	assert(at.fps.x > at.zone.x and at.fps.x < at.clock.x)
	-- What a later version adds stands at the end of its own side, and nonsense does no harm.
	T.Settings.Set("status.order", "zone,nothing,zone;clock;fps")
	equal(ids("left"), "zone,date,coords,experience")
	assert(ids("right"):find("^fps,mail"))
	T.Settings.Set("status.order", "")
	equal(ids("middle"), "")
	noErrors(client)
end)

test("nothing on the status bar covers another item, wherever they stand", function()
	local T, client, env = start({ shell = { ammo = 150 } })
	for _, id in ipairs({ "experience", "itemlevel", "ammo" }) do T.Settings.Set("status." .. id, true) end
	local at = items(env)
	equal(at.itemlevel.label.text, "60.3"); equal(at.ammo.label.text, "150"); equal(at.ammo.label.role, "danger")
	for _, order in ipairs({ "", "clock;date,zone,money,bags;", ";clock,date,zone,coords,mail,friends,guild,money,messages,bags,armor,latency,fps;", "clock,date,zone,coords,mail,friends,guild,money,bags,armor;latency;fps" }) do
		T.Settings.Set("status.order", order)
		client:settle()
		local shown = {}
		for _, item in pairs(at) do if item.x then shown[#shown + 1] = item end end
		table.sort(shown, function(a, b) return a.x < b.x end)
		for i = 2, #shown do assert(shown[i - 1].x + shown[i - 1].width <= shown[i].x, order .. ": " .. shown[i - 1].def.id .. " covers " .. shown[i].def.id) end
	end
	noErrors(client)
end)

test("ammunition is counted for changes of your own gear only", function()
	local T, client, env = start({ shell = { ammo = 250 } })
	T.Settings.Set("status.ammo", true)
	client:settle()
	local def, asked = items(env).ammo.def, 0
	local read = def.read
	def.read = function() asked = asked + 1; return read() end
	client:event("UNIT_INVENTORY_CHANGED", "party1")
	client:event("UNIT_INVENTORY_CHANGED", "raid12")
	equal(asked, 0)
	client.shell.ammo = 150
	client:event("UNIT_INVENTORY_CHANGED", "player")
	equal(asked, 1)
	equal(items(env).ammo.label.text, "150")
	noErrors(client)
end)

test("the page moves items between its cards", function()
	local T, client, env = start()
	T.Window.Open("status")
	client:settle()
	local row
	for _, w in ipairs(client.widgets) do if w.kind == "FontString" and w.text == "Coordinates" and w:IsVisible() then row = w.parent end end
	local before = row.parent
	T.Shell.MoveItem("coords", "middle")
	client:settle()
	assert(row.parent ~= before and row:IsVisible())
	noErrors(client)
end)

test("texts that were measured before the fonts were there are measured again", function()
	local T, client, env = start({ before = function(client) client.coldFonts = true end })
	local at = items(env)
	equal(at.money.wide, 0)
	assert(at.clock:GetWidth() >= 1, "a frame without width never measures its text")
	client:update(0.2)
	equal(at.money.wide, 0)
	client.coldFonts = false
	client:update(0.2)
	client:update(0.2)
	for _, id in ipairs({ "clock", "date", "money", "bags", "armor" }) do
		assert(at[id].wide >= at[id].label:GetStringWidth(), id .. " has room for its text")
	end
	assert(at.money.x + at.money.width <= at.bags.x, "the money ends before the bags begin")
	noErrors(client)
end)

test("money has our coins, and letters for players who asked for them", function()
	local T, client = start()
	local function plain(copper) return (T.Coins.Text(copper):gsub("|T.-Coin%-(%a)%a+%.tga.-|t", "%1")) end
	equal(plain(0), "0C"); equal(plain(7), "7C"); equal(plain(100), "1S")
	equal(plain(10000), "1G"); equal(plain(10203), "1G 2S 3C"); equal(plain(10003), "1G 3C")
	client.cvars.colorblindMode = true
	equal(T.Coins.Text(10203):find("Coin", 1, true), nil)
end)

test("items change with the game's events", function()
	local T, client, env = start()
	local at, s = items(env), client.shell
	s.mail, s.senders = true, { "Torvald" }
	client:event("UPDATE_PENDING_MAIL")
	equal(at.mail:IsVisible(), true)
	has(point(client, env, "mail"), "Torvald")
	s.bags = { [0] = { 2, 16 }, [1] = { 14, 14, 1 }, [5] = { 6, 6, 0 } }
	client:event("BAG_UPDATE_DELAYED")
	equal(at.bags.label.text, "2", "a quiver and a bag for reagents do not count")
	equal(at.bags.label.role, "danger")
	s.worn[5] = { 5, 60 }
	client:event("UPDATE_INVENTORY_DURABILITY")
	equal(at.armor.label.text, "8%")
	equal(at.armor.label.role, "danger")
	s.x = nil
	client:update(0.5)
	equal(at.coords:IsVisible(), false)
	s.money = s.money - 10000
	client:event("PLAYER_MONEY")
	has(point(client, env, "money"), "-1" .. T.Coins.Text(10000):sub(2))
	has(point(client, env, "money"), "Tester Realm | " .. T.Coins.Text(3114500))
	s.minute = 33
	wait(client, 3)
	equal(at.clock.label.text, "14:33")
	T.Settings.Set("status.money", false)
	equal(at.money:IsVisible(), false)
	equal(at.money.button:IsVisible(), false)
	noErrors(client)
end)

test("friends and guild show who, with class, level and where, in this game first", function()
	local _, client, env = start({ shell = { guild = 3, motd = "Raid at eight",
		battle = { { "Zed#1", "Torvald", class = "WARRIOR", level = 58, zone = "Duskwood", afk = true }, { "Amy#2", app = true }, { "Bo#3", game = "In a rift" }, { "Cy#4", "Ilo", class = "MAGE", level = 60, zone = "Ironforge" } },
		members = { { "Me", 8, 60, "Stormwind", 1, 1, self = true }, { "Wren", 1, 42, "Elwynn", 1, 3 }, { "Ash", 8, 60, "Orgrimmar", 4, 1 }, { "Gone", 8, 60, "", 3, 1 }, { "Phone", 1, 60, "", 2, 2 } } } })
	client.units.player.guild = "Wolves of the North"
	local at = items(env)
	equal(at.friends.label.text, "4")
	local tip = people(client, env, "friends")
	has(tip, "|cff3fc7ebIlo|r |cff99999960|r | Ironforge")
	has(tip, "Torvald|r |cff99999958|r |cff999999Away|r | Duskwood")
	has(tip, "Amy#2 | Battle.net app")
	has(tip, "Bo#3 | In a rift")
	assert(tip:find("Ilo", 1, true) < tip:find("Torvald", 1, true), "sorted by name")
	assert(tip:find("Torvald", 1, true) < tip:find("Amy#2", 1, true), "this game first")
	tip = people(client, env, "guild")
	has(tip, "Wolves of the North | 3")
	has(tip, "Raid at eight")
	has(tip, "Ash|r |cff99999960|r |cff999999Away|r | Orgrimmar")
	has(tip, "Phone|r |cff99999960|r | Battle.net app")
	equal(tip:find("Gone", 1, true), nil)
	equal(tip:find("Me|r", 1, true), nil)
	assert(tip:find("Ash", 1, true) < tip:find("Phone", 1, true) and tip:find("Phone", 1, true) < tip:find("Wren", 1, true), "by rank")
	noErrors(client)
end)

test("the card of people has icons, whose character it is, notes and who is near", function()
	local T, client, env = start({ shell = { zone = "Durotar", guild = 3, faction = "Horde",
		battle = { { "Amy#2", app = true }, { "Cy#4", "Ilo", class = "MAGE", level = 60, zone = "Ironforge", faction = "Alliance", note = "Tank" }, { "Zed#1", "Torvald", class = "WARRIOR", level = 58, zone = "Durotar", favorite = true, faction = "Horde" } },
		members = { { "Me", 8, 60, "Durotar", 1, 1, self = true }, { "Wren", 1, 42, "Durotar", 1, 3, rank = "Raider", note = "alt of Ash" } } } })
	env.GetRealZoneText = function() return "Durotar" end
	local function find(card, name) for _, r in ipairs(card.list.content.children) do if r.person and r:IsShown() and r.person.name == name then return r end end end
	local _, card = people(client, env, "friends")
	local ilo, zed, amy = find(card, "Ilo"), find(card, "Torvald"), find(card, "Amy#2")
	assert(zed:GetTop() > ilo:GetTop(), "favorites first"); equal(zed.star:IsShown(), true); equal(ilo.star:IsShown(), false)
	has(ilo.class.texture, "MAGE"); has(ilo.faction.texture, "Alliance"); has(zed.faction.texture, "Horde")
	equal(ilo.more:GetText(), "Cy#4 \194\183 Tank")
	equal(amy.face:IsShown(), true); equal(amy.face.icon, "chat"); equal(ilo.face:IsShown(), false); equal(amy.class:IsShown(), false); equal(amy.faction:IsShown(), false); equal(amy.more:IsShown(), false)
	assert(amy:GetHeight() < ilo:GetHeight())
	local r = T.Theme.Color("nightPrimary")
	near(zed.place.painted[1], r, 0.01, "in our zone")
	equal(ilo.place.role == zed.place.role, false)
	equal(ilo.tip, nil)
	client.shell.battle[2].note = ("A long note about this friend "):rep(8)
	wait(client, 10)
	_, card = people(client, env, "friends")
	assert(find(card, "Ilo").tip:find("A long note", 1, true), "a note that is cut shows whole")
	T.People.Group = function() return { { name = "Someone Else", guid = "Player-7", here = true } } end
	local list = { { name = "Ilo", guid = "Player-7", here = true }, { name = "Someone Else", guid = "Player-8", here = true }, { name = "Someone Else", here = true } }
	T.People.MarkGrouped(list)
	equal(list[1].grouped, true); equal(list[2].grouped, false, "a namesake"); equal(list[3].grouped, true, "by name without a guid")
	_, card = people(client, env, "guild")
	equal(find(card, "Wren").more:GetText(), "Raider \194\183 alt of Ash")
	equal(card.faction:IsShown(), true); has(card.faction.texture, "Horde")
	assert(card.title:GetLeft() >= card.faction:GetRight(), "title on the emblem")
	noErrors(client)
end)

test("a click on someone in the card whispers, a right click invites, and it goes with the pointer", function()
	local _, client, env = start({ shell = { friends = { { "Kess Vale", "Westfall" } }, battle = { { "Friend#1", "Ilo", class = "MAGE", level = 60, tag = "Friend#1" }, { "App#2", app = true }, { "Busy#3", "Torvald", class = "MAGE", level = 60, guid = "Player-GROUPED", dnd = true } } } })
	has(people(client, env, "friends"), "|cff999999Busy|r")
	local function row(name)
		local _, card = people(client, env, "friends")
		for _, r in ipairs(card.list.content.children) do
			if r.person and r:IsShown() and r.person.name == name then return r end
		end
	end
	row("Kess Vale"):Click()
	equal(client.tell, "Kess Vale")
	equal(env.TonalUIPeople:IsShown(), false)
	row("App#2"):Click()
	equal(client.tell, "bn:App#2")
	row("Kess Vale"):Click("RightButton")
	row("Ilo"):Click("RightButton")
	row("Torvald"):Click("RightButton")
	row("App#2"):Click("RightButton")
	equal(env.TonalUIPeople:IsShown(), true, "nothing to do, so it stays")
	equal(table.concat(client.invited, " "), "Kess Vale 101 join 103")
	-- The pointer is somewhere else, so the card closes and stops looking.
	row("Ilo")
	client.cursorX, client.cursorY = 5, 5
	wait(client, 1)
	equal(env.TonalUIPeople:IsShown(), false)
	-- On the item it stays and hears who came.
	client.cursorX, client.cursorY = items(env).friends.button:GetCenter()
	row("Ilo")
	client.shell.friends[2] = { "Wren Holt", "Elwynn" }
	wait(client, 10)
	equal(env.TonalUIPeople:IsShown(), true)
	local seen
	for _, r in ipairs(env.TonalUIPeople.list.content.children) do seen = seen or r.person and r:IsShown() and r.person.name == "Wren Holt" end
	equal(seen, true, "the new one shows")
	noErrors(client)
end)

test("a large guild scrolls in the card", function()
	local members = {}
	for i = 1, 40 do members[i] = { ("Member%02d"):format(i), 8, 60, "Ironforge", 1, 1 } end
	local _, client, env = start({ shell = { guild = 41, members = members } })
	local _, card = people(client, env, "guild")
	assert(card:GetHeight() < 520, "fits the screen: " .. card:GetHeight())
	equal(card.list.bar:IsShown(), true)
	noErrors(client)
end)

test("without a guild there is no guild item, and low frames turn red", function()
	local _, client, env = start()
	client.shell.fps = 14.2
	local at = items(env)
	equal(at.guild:IsVisible(), false)
	wait(client, 3)
	equal(at.fps.label.text, "14 fps")
	equal(at.fps.label.role, "danger")
	noErrors(client)
end)

test("friends that the game hides are not counted and break nothing", function()
	local _, client, env = start({ before = function(client)
		client.env.BNGetNumFriends = function() return Fake.hide(5), Fake.hide(2) end
		client.env.GetNumGuildMembers = function() return 5, Fake.hide(3) end
		client.env.C_FriendList.GetNumOnlineFriends = function() return Fake.hide(3) end
	end })
	equal(items(env).friends.label.text, "0")
	people(client, env, "friends")
	noErrors(client)
end)

test("a click presses the game's own button, in combat too", function()
	local _, client, env = start({ shell = { guild = 3 } })
	client.combat = true
	local at = items(env)
	for _, id in ipairs({ "clock", "zone", "friends", "guild", "money", "armor" }) do client:click(at[id].button) end
	equal(table.concat(client.pressed, " "), "GameTimeFrame ZoneTextButton QuickJoinToastButton GuildMicroButton MainMenuBarBackpackButton CharacterMicroButton")
	noErrors(client)
end)

test("in combat nothing on the bar moves, so no click lands on a neighbour", function()
	local _, client, env = start()
	local at = items(env)
	local before = at.friends:rect()
	client.combat = true
	client.shell.mail, client.shell.money = true, 98765432100
	client:event("UPDATE_PENDING_MAIL")
	client:event("PLAYER_MONEY")
	equal(at.friends:rect(), before)
	equal(at.mail:IsVisible(), false)
	has(at.money.label.text, "9,876,543g")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(at.mail:IsVisible(), true)
	equal(at.mail.button:IsVisible(), true)
	local l, _, right = at.mail:rect()
	local bl, _, br = at.mail.button:rect()
	equal(bl < l and br > right, true)
	equal(at.friends:rect() < before, true)
	noErrors(client)
end)

test("the items fit in every language on a small screen, and give way in order", function()
	for _, locale in ipairs({ "enUS", "deDE", "frFR", "koKR", "ruRU", "zhCN", "zhTW" }) do
		for _, scale in ipairs({ 1, 1.4 }) do
			local _, client, env = start({ locale = locale, width = 1280, height = 1024, set = { ["size.scale"] = scale }, shell = { zone = "The Temple of Atal'Hakkar", guild = 120, mail = true, money = 98765432100 } })
			local last, left = 0, 0
			local shown = {}
			for _, item in pairs(items(env)) do if item:IsVisible() then shown[#shown + 1] = { item:rect() } end end
			table.sort(shown, function(a, b) return a[1] < b[1] end)
			for _, box in ipairs(shown) do
				assert(box[1] >= last, locale .. ": items overlap")
				last = box[3]
			end
			assert(last < client.width and left == 0)
			assert(items(env).clock:IsVisible())
			noErrors(client)
		end
	end
	local _, _, env = start({ width = 1000, height = 1024, set = { ["size.scale"] = 1.4 }, shell = { guild = 120, mail = true } })
	equal(items(env).coords:IsVisible(), false)
	equal(items(env).zone:IsVisible(), true)
end)

test("nothing asks for the time while the interface is hidden", function()
	local _, client, env = start()
	local asked = 0
	env.GameTime_GetTime = function() asked = asked + 1 return "1" end
	env.TonalUIHUD:Hide()
	wait(client, 10)
	equal(asked, 0)
	env.TonalUIHUD:Show()
	wait(client, 3)
	equal(asked > 0, true)
	noErrors(client)
end)

test("the status bar can be off, and the game keeps its menu", function()
	local _, client, env = start({ set = { ["status.on"] = false } })
	equal(env.TonalUIStatusBar, nil)
	equal(env.TonalUIQuick, nil)
	equal(env.MicroMenuContainer:IsVisible(), true)
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- Minimap
-- ---------------------------------------------------------------------------

test("the map sits on its card, and what the game draws around it is gone", function()
	local T, client, env = start()
	local card = env.TonalUIMinimap
	equal(card:GetWidth(), 208)
	local l, b, r, t = card:rect()
	equal(client.width - r, 8)
	equal(client.height - t, 36)
	equal(env.Minimap:GetWidth(), 200)
	equal(env.Minimap:IsVisible(), true)
	has(env.Minimap.masked, "MapShape")
	equal(env.Minimap.rings.Quest, 0)
	equal(env.GetMinimapShape(), "SQUARE")
	for _, name in ipairs({ "MinimapCluster", "MinimapBackdrop", "GameTimeFrame", "AddonCompartmentFrame" }) do equal(env[name]:IsVisible(), false, name) end
	env.MinimapCluster:UpdateMinimapConfig()
	has(env.Minimap.masked, "MapShape")
	-- Tracking is the game's own button on ours.
	client:click(env.MinimapCluster.Tracking.Button)
	equal(client.pressed[1], "TrackingButton")
	equal(select(3, env.RightManagedFrameContainer:rect()) <= l or select(4, env.RightManagedFrameContainer:rect()) <= b, true)
	T.Settings.Set("map.shape", "circle")
	has(env.Minimap.masked, "Circle")
	equal(env.GetMinimapShape(), "ROUND")
	T.Settings.Set("map.size", 260)
	equal(env.Minimap:GetWidth(), 260)
	equal(env.Minimap.zoom, 0)
	T.Settings.Set("map.coords", true)
	equal(card.coords.label.text, "62.4, 71.8")
	noErrors(client)
end)

test("the map inside a building follows the shape", function()
	local _, client, env = start()
	local mask = { SetTexture = function(self, path) self.path = path end, SetAllPoints = function() end }
	env.HybridMinimap = { CircleMask = mask }
	client:event("ADDON_LOADED", "Blizzard_HybridMinimap")
	has(mask.path, "MapShape")
	noErrors(client)
end)

test("a click in a corner of the square map pings, and one in the middle once", function()
	local T, client, env = start()
	local l, b, right, t = env.Minimap:rect()
	client.cursorX, client.cursorY = l + 3, b + 3
	env.GetCursorPosition = function() return client.cursorX, client.cursorY end
	env.Minimap.scripts.OnMouseUp(env.Minimap, "LeftButton")
	equal(#env.Minimap.pings, 1)
	client.cursorX, client.cursorY = (l + right) / 2 + 10, (b + t) / 2
	env.Minimap.scripts.OnMouseUp(env.Minimap, "LeftButton")
	equal(#env.Minimap.pings, 2)
	T.Settings.Set("map.shape", "circle")
	client.cursorX, client.cursorY = l + 3, b + 3
	env.Minimap.scripts.OnMouseUp(env.Minimap, "LeftButton")
	equal(#env.Minimap.pings, 2)
	noErrors(client)
end)

test("what the game hides in its menu is not offered", function()
	local _, client, env = start({ before = function(client) client.env.HelpMicroButton:Hide() end })
	local function cell(game)
		for _, w in ipairs(client.widgets) do if w.game == game then return w end end
	end
	client:click(env.TonalUIQuickToggle)
	client:settle()
	equal(cell(env.HelpMicroButton):IsVisible(), false)
	equal(cell(env.HelpMicroButton).button:IsVisible(), false)
	env.HelpMicroButton:Show()
	env.UpdateMicroButtons()
	equal(cell(env.HelpMicroButton):IsVisible(), true)
	equal(cell(env.HelpMicroButton).button:IsVisible(), true)
	noErrors(client)
end)

test("the ticket button and the frame rate do not go away with the game's menu", function()
	local _, client, env = start()
	env.MicroMenu:UpdateHelpTicketButtonAnchor()
	env.FramerateFrame:UpdatePosition()
	for _, name in ipairs({ "HelpOpenWebTicketButton", "FramerateFrame" }) do
		equal(env[name]:IsVisible(), true, name)
		near(env[name]:rect(), 8, 0.01, name)
		equal(client.height - select(4, env[name]:rect()) > 28, true, name)
	end
	noErrors(client)
end)

test("the key that hides the map hides its card", function()
	local T, client, env = start()
	local card = env.TonalUIMinimap
	T.Settings.Set("map.coords", true)
	env.Minimap:Hide()
	equal(card.square.alpha, 0)
	equal(card.coords:IsShown(), false)
	equal(card.tracking:IsShown(), false, "nothing invisible takes clicks")
	T.Settings.Set("map.shape", "circle")
	equal(card.coords:IsShown(), false, "also after a change of the look")
	env.Minimap:Show()
	equal(card.square.alpha, 1)
	equal(card.coords:IsShown(), true); equal(card.tracking:IsShown(), true)
	noErrors(client)
end)

test("the eye of the group finder sits in the corner of the map", function()
	local _, client, env = start()
	local eye, card = env.QueueStatusButton, env.TonalUIMinimap
	local function inCorner()
		local l, _, r, t = eye:rect()
		local cl, _, _, ct = card:rect()
		near((l + r) / 2, cl + 24, 1)
		equal(t < ct + 10, true)
	end
	inCorner()
	eye:ClearAllPoints()
	eye:SetPoint("BOTTOMRIGHT", env.MicroMenu, "BOTTOMLEFT", -15, 12)
	inCorner()
	client:edit(true)
	eye:ClearAllPoints()
	eye:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
	equal(eye:GetLeft(), 100, "Edit Mode moves it")
	client:edit(false)
	inCorner()
	eye.default = false
	eye:ClearAllPoints()
	eye:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
	equal(eye:GetLeft(), 100)
	noErrors(client)
end)

test("buttons of other addons open from the corner", function()
	local button
	local T, client, env = start({ before = function(client)
		local e = client.env
		button = e.CreateFrame("Button", "LibDBIcon10_Foo2", e.Minimap)
		button:SetSize(31, 31)
		local pin = e.CreateFrame("Button", "SomePin12", e.Minimap)
		pin:SetSize(20, 20)
		e.CreateFrame("Button", nil, e.Minimap):SetSize(20, 20)
	end })
	client:update(0.01)
	local tray = env.TonalUITray
	equal(button:GetParent(), tray)
	equal(env.SomePin12:GetParent(), env.Minimap)
	local corner
	for _, child in ipairs(env.TonalUIMinimap.children) do if child.tip == "Buttons of addons" then corner = child end end
	equal(corner:IsVisible(), true)
	client:click(corner)
	equal(button:IsVisible(), true)
	-- The addon puts it back on the map.
	button:SetParent(env.Minimap)
	client:update(0.01)
	equal(button:GetParent(), tray)
	-- Or makes it something to drag again.
	button:SetScript("OnDragStart", function() end)
	button:Show()
	client:update(0.01)
	equal(button:GetScript("OnDragStart"), nil)
	-- It closes a while after the pointer left.
	client.cursorX, client.cursorY = 5, 5
	for _ = 1, 8 do client:update(0.25) end
	equal(tray:IsVisible(), false)
	button:Hide()
	client:update(0.01)
	equal(corner:IsVisible(), false)
	T.Settings.Set("size.scale", 1.2)
	noErrors(client)
end)

test("without the status bar the map tells of mail", function()
	local _, client, env = start({ set = { ["status.on"] = false }, shell = { mail = true } })
	local found
	for _, child in ipairs(env.TonalUIMinimap.children) do if child.glyph and child.glyph.icon == "mail" then found = child end end
	equal(found:IsVisible(), true)
	equal(client.height - select(4, env.TonalUIMinimap:rect()), 8)
	noErrors(client)
end)

test("the map can stay the game's, below the status bar", function()
	local _, client, env = start({ set = { ["map.on"] = false } })
	equal(env.Minimap:GetParent(), env.MinimapCluster)
	equal(client.height - select(4, env.MinimapCluster:rect()), 28)
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- The edges
-- ---------------------------------------------------------------------------

test("the game's buffs keep clear of the bar and the map, unless they were moved", function()
	local T, client, env = start({ set = { ["buffs.on"] = false } })
	equal(client.height - select(4, env.BuffFrame:rect()), 38)
	equal(client.width - select(3, env.BuffFrame:rect()), 255)
	T.Settings.Set("map.size", 280)
	equal(client.width - select(3, env.BuffFrame:rect()), 304)
	-- The game puts it back, as after a change of layout.
	env.BuffFrame:ClearAllPoints()
	env.BuffFrame:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", -255, -40)
	equal(client.height - select(4, env.BuffFrame:rect()), 68)
	equal(client.height - select(4, env.UIWidgetTopCenterContainerFrame:rect()), 43)
	local _, moved, other = start({ moved = { BuffFrame = true }, set = { ["buffs.on"] = false } })
	equal(moved.height - select(4, other.BuffFrame:rect()), 10)
	noErrors(client)
	noErrors(moved)
end)

test("the upright bars stand beside or below the map at every size", function()
	for _, height in ipairs({ 1080, 1440 }) do
		for _, scale in ipairs({ 0.8, 1, 1.2, 1.4 }) do
			for _, size in ipairs({ 140, 200, 280 }) do
				local T, client, env = start({ height = height, set = { ["size.scale"] = scale, ["map.size"] = size } })
				local ml, mb, mr, mt = env.TonalUIMinimap:rect()
				for row = 4, 5 do
					local l, b, r, t = T.Bars.List[row]:rect()
					local what = height .. " at " .. scale .. " map " .. size .. " bar " .. row
					assert(r <= ml or t <= mb, what .. " lies on the map")
					assert(l >= 0 and b >= 0 and t <= client.height, what .. " leaves the screen")
				end
				assert(mr <= client.width and mt <= client.height)
				noErrors(client)
			end
		end
	end
end)

-- ---------------------------------------------------------------------------
-- Quick settings
-- ---------------------------------------------------------------------------

local function inside(env) return env.TonalUIQuick.children[1] end

local function tile(client, words)
	return client:button(words)
end

test("a warning on the pill behind the open panel is read in its own color, and only its icon is red", function()
	local _, client, env = start()
	local armor = items(env).armor
	client.shell.worn[5] = { 5, 60 }
	client:event("UPDATE_INVENTORY_DURABILITY")
	equal(armor.label.role, "danger")
	client:click(env.TonalUIQuickToggle)
	equal(armor.label.role, "onSecondaryContainer")
	equal(armor.atEnd, true)
	equal(armor.glyph.role, "errorOnPill")
	equal(items(env).money.label.role, "onSecondaryContainer")
	client:event("UPDATE_INVENTORY_DURABILITY")
	equal(armor.label.role, "onSecondaryContainer")
	client:click(env.TonalUIQuickToggle)
	equal(armor.label.role, "danger")
	equal(armor.glyph.role, "danger")
	equal(client.errors[1], nil)
end)

test("quick settings open while parts of the status bar are off", function()
	local _, client, env = start({ set = { ["status.armor"] = false } })
	client:click(env.TonalUIQuickToggle)
	equal(env.TonalUIQuick:IsVisible(), true)
	client:settle()
	equal(client.errors[1], nil)
end)

test("quick settings open and close with a click, in combat too", function()
	for _, combat in ipairs({ false, true }) do
		local _, client, env = start()
		client.combat = combat
		local panel, toggle = env.TonalUIQuick, env.TonalUIQuickToggle
		equal(panel:IsVisible(), false)
		client:click(toggle)
		equal(panel:IsVisible(), true)
		client:settle()
		equal(client.overrides.ESCAPE.name, "TonalUIQuickToggle")
		equal(panel.autoHide, 1.5)
		equal(panel.autoHideWith[1], toggle)
		local _, _, r, t = panel:rect()
		equal(client.width - r, 8)
		equal(client.height - t, 36)
		toggle:Click()
		equal(panel:IsVisible(), false)
		equal(client.overrides.ESCAPE, nil)
		noErrors(client)
	end
end)

test("the card of the map does not look out behind the quick settings", function()
	local T, client, env = start()
	local card
	for _, w in ipairs(client.widgets) do if w.square and w.round then card = w end end
	client:click(env.TonalUIQuickToggle)
	equal(card.square:GetAlpha(), 0)
	client:click(env.TonalUIQuickToggle)
	equal(card.square:GetAlpha(), 1)
	noErrors(client)
end)

test("quick settings that close do not bring back the card of a hidden map", function()
	local _, client, env = start()
	local card = env.TonalUIMinimap
	env.Minimap:Hide()
	client:click(env.TonalUIQuickToggle)
	client:click(env.TonalUIQuickToggle)
	equal(card.square:GetAlpha(), 0); equal(card.round:GetAlpha(), 0)
	-- Shown again while they lie over it.
	client:click(env.TonalUIQuickToggle)
	env.Minimap:Show()
	equal(card.square:GetAlpha(), 0)
	client:click(env.TonalUIQuickToggle)
	equal(card.square:GetAlpha(), 1)
	noErrors(client)
end)

test("the menu presses the game's buttons in the game's order and closes", function()
	local _, client, env = start()
	client.combat = true
	for i, short in ipairs({ "Character", "Profession", "Spellbook", "Talent", "Legacy", "QuestLog", "Guild", "LFD", "Help", "Store", "MainMenu" }) do
		local game = env[short .. "MicroButton"]
		client:click(env.TonalUIQuickToggle)
		client:settle()
		local found
		for _, child in ipairs(env.TonalUIQuick.children) do if child:GetAttribute("clickbutton1") == game then found = child end end
		-- The game's menu button lies in the panel itself. In combat the panel then closes by the pointer.
		if game == env.MainMenuMicroButton then
			found, client.combat = game, false
		end
		client:click(found)
		equal(client.pressed[i], game:GetName())
		equal(env.TonalUIQuick:IsVisible(), false)
	end
	equal(#client.pressed, 11)
	equal(env.MicroMenuContainer:IsVisible(), false)
	noErrors(client)
end)

test("a locked menu button is dimmed and tells why, and a hint shows a dot", function()
	local _, client, env = start()
	env.TalentMicroButton.enabled, env.TalentMicroButton.minLevel = false, 10
	env.GuildMicroButton.NotificationOverlay:Show()
	client:click(env.TonalUIQuickToggle)
	client:settle()
	local cells = {}
	for _, w in ipairs(client.widgets) do if w.game and w.game.GetName then cells[w.game:GetName()] = w end end
	equal(cells.TalentMicroButton.alpha < 1, true)
	equal(cells.SpellbookMicroButton.alpha, 1)
	equal(cells.GuildMicroButton.dot:IsVisible(), true)
	equal(cells.TalentMicroButton.dot:IsVisible(), false)
	cells.TalentMicroButton.button.scripts.OnEnter(cells.TalentMicroButton.button)
	has(client:tip(), "From level 10")
	noErrors(client)
end)

test("the game's notes about its hidden menu are not seen, others are", function()
	local _, client, env = start()
	local note = client:note("MicroButtons")
	equal(note.alpha, 0)
	note:Hide()
	equal(note.alpha, 1)
	equal(note.scale, 1)
	equal(client:note("Other").alpha, 1)
	env.TalentMicroButton.FlashBorder = env.TalentMicroButton:CreateTexture()
	client:click(env.TonalUIQuickToggle)
	for _, w in ipairs(client.widgets) do
		if w.game == env.TalentMicroButton then equal(w.dot:IsVisible(), true) end
	end
	noErrors(client)
end)

test("the tiles show and change the game's switches", function()
	local T, client, env = start()
	client:click(env.TonalUIQuickToggle)
	client:settle()
	equal(tile(client, "Sound").word.text, "On")
	client:click(tile(client, "Sound"))
	equal(client.cvars.Sound_EnableAllSound, false)
	equal(tile(client, "Sound").word.text, "Off")
	client:click(tile(client, "Dark theme"))
	equal(T.Settings.Get("theme.dark"), false)
	client:click(tile(client, "Auto loot"))
	equal(client.cvars.autoLootDefault, false)
	client:click(tile(client, "Do not disturb").press)
	equal(client.macros[1], "/dnd")
	client.shell.quiet = true
	client:event("PLAYER_FLAGS_CHANGED", "player")
	equal(tile(client, "Do not disturb").word.text, "On")
	client.shell.quiet = Fake.hide(false)
	client:event("PLAYER_FLAGS_CHANGED", "player")
	equal(tile(client, "Do not disturb").word.text, "On")
	noErrors(client)
end)

test("in combat the tiles that the game refuses are dimmed and do nothing", function()
	local _, client, env = start()
	client:click(env.TonalUIQuickToggle)
	client:settle()
	client.combat = true
	client:event("PLAYER_REGEN_DISABLED")
	equal(tile(client, "Lock the bars").alpha < 1, true)
	client:click(tile(client, "Lock the bars"))
	equal(client.cvars.lockActionBars, true)
	client:click(tile(client, "Music"))
	equal(client.cvars.Sound_EnableMusic, true)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(tile(client, "Lock the bars").alpha, 1)
	noErrors(client)
end)

test("the buttons at the bottom close the panel and start their mode", function()
	local T, client, env = start()
	client:click(env.TonalUIQuickToggle)
	client:settle()
	client:click(client:button("Move frames"))
	equal(env.TonalUIQuick:IsVisible(), false)
	equal(client.printed[1], nil)
	T.HUD.StopMoving()
	client:settle()
	client:click(env.TonalUIQuickToggle)
	client:settle()
	client:click(inside(env).gear)
	equal(T.Window.IsOpen(), true)
	noErrors(client)
end)

test("quick settings fit their card in every language and size", function()
	for _, locale in ipairs({ "enUS", "deDE", "frFR", "koKR", "ruRU", "zhCN", "zhTW" }) do
		for _, scale in ipairs({ 0.8, 1, 1.4 }) do
			local _, client, env = start({ locale = locale, set = { ["size.scale"] = scale } })
			client:click(env.TonalUIQuickToggle)
			client:settle()
			local pl, pb, pr, pt = env.TonalUIQuick:rect()
			assert(pb >= 0, locale .. " leaves the screen")
			for _, w in ipairs(client.widgets) do
				if w.kind == "FontString" and w:IsVisible() then
					local at = w.parent
					while at and at ~= env.TonalUIQuick do at = at.parent end
					if at then
						local l, b, r, t = w:rect()
						assert(l >= pl and r <= pr and b >= pb and t <= pt, locale .. " at " .. scale .. ": leaves the card: " .. tostring(w.text))
						if w.parent.game or w.parent.def or w.parent.look then
							local ol, _, oright = w.parent:rect()
							local _, ob, _, ot = w.parent:rect()
							local wraps = (w.width or 0) > 0 and not w.noWrap
							assert((wraps or l + w:GetStringWidth() <= oright + 1) and l >= ol - 1 and b >= ob and t <= ot, locale .. " at " .. scale .. ": too long: " .. w.text)
						end
					end
				end
			end
			noErrors(client)
		end
	end
end)

test("with another interface nothing of this runs", function()
	local _, client, env = start({ addons = { KkthnxUI = true } })
	equal(env.TonalUIStatusBar, nil)
	equal(env.TonalUIMinimap, nil)
	equal(env.TonalUIExperience, nil)
	equal(env.Minimap:IsVisible(), true)
	equal(env.MicroMenuContainer:IsVisible(), true)
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- Buffs and debuffs
-- ---------------------------------------------------------------------------

local function icons(count, harmful)
	local list = {}
	for i = 1, count do list[i] = { harmful = harmful, icon = { 1, i / count, 0 }, time = i .. " m" } end
	return list
end

local function shown(group)
	local list = {}
	for _, b in ipairs(group.buttons) do if b:IsShown() then list[#list + 1] = b end end
	return list
end

local function carry(client, ...)
	local all = {}
	for _, list in ipairs({ ... }) do for _, aura in ipairs(list) do all[#all + 1] = aura end end
	client.units.player.auras = all
	client.env.TonalUIBuffs.auras:draw()
	client.env.TonalUIDebuffs.auras:draw()
end

test("buffs stand left of the map, enchants first, and a right click removes them", function()
	local _, client, env = start()
	client.enchants = { { icon = { 0, 0, 1 }, time = "28 m" } }
	carry(client, icons(10), icons(2, true))
	local map, buffs = env.TonalUIMinimap, env.TonalUIBuffs.auras
	local first = shown(buffs.enchants)[1]
	local _, _, right, top = first:rect()
	equal(right, (map:rect()) - 8)
	equal(top, select(4, map:rect()))
	equal(first.cancel, "RightButtonUp")
	local list = shown(buffs.groups[1])
	equal(#list, 10)
	equal(list[1].cancel, "RightButtonUp")
	equal((first:rect()) - select(3, list[1]:rect()), 4)
	local bad = shown(env.TonalUIDebuffs.auras.groups[1])
	equal(#bad, 2)
	equal(bad[1].cancel, nil)
	assert(bad[1].school, "no ring")
	equal(env.BuffFrame:IsShown(), false)
	equal(env.DebuffFrame:IsShown(), false)
	-- Edit Mode shows them again.
	env.BuffFrame:SetShown(true)
	env.DebuffFrame:Show()
	equal(env.BuffFrame:IsShown() or env.DebuffFrame:IsShown(), false)
	noErrors(client)
end)

test("buffs, debuffs and hidden debuffs never lie on each other, the map or the bars", function()
	for _, height in ipairs({ 1080, 1440, 2160 }) do
		for _, scale in ipairs({ 0.8, 1, 1.4 }) do
			for _, set in ipairs({ {}, { ["buffs.size"] = 48, ["buffs.row"] = 8 }, { ["map.size"] = 140, ["buffs.row"] = 6 } }) do
				set["size.scale"] = scale
				local T, client, env = start({ height = height, set = set })
				local what = height .. " at " .. scale
				carry(client, icons(10), icons(10, true))
				local boxes = { { env.TonalUIMinimap:rect() }, { env.TonalUIBuffs:rect() }, { env.TonalUIDebuffs:rect() }, { T.Bars.List[4]:rect() }, { T.Bars.List[5]:rect() } }
				for i = 1, #boxes do
					for k = i + 1, #boxes do
						local a, b = boxes[i], boxes[k]
						assert(a[3] <= b[1] or b[3] <= a[1] or a[4] <= b[2] or b[4] <= a[2], what .. ": " .. i .. " on " .. k)
					end
				end
				for _, name in ipairs({ "TonalUIBuffs", "TonalUIDebuffs" }) do
					local l, bottom, r, t = env[name]:rect()
					for _, b in ipairs(shown(env[name].auras.groups[1])) do
						local bl, bb, br, bt = b:rect()
						assert(bl >= l and br <= r and bt <= t and bb >= bottom, what .. ": an icon outside " .. name)
					end
				end
				noErrors(client)
			end
		end
	end
end)

test("hidden debuffs get six places, made again for a new size and only out of combat", function()
	local T, client, env = start()
	local function places()
		local n, size = 0, nil
		for _, args in pairs(client.private) do n, size = n + 1, args.iconInfo.iconWidth end
		return n, size
	end
	equal((places()), 6)
	equal(select(2, places()), 32)
	client.combat, client.secretAuras = true, true
	T.Settings.Set("buffs.size", 40)
	equal(select(2, places()), 32)
	client.combat, client.secretAuras = false, false
	client:event("PLAYER_REGEN_ENABLED")
	client:update(0.1)
	equal((places()), 6)
	equal(select(2, places()), 40)
	carry(client, icons(3))
	equal(shown(env.TonalUIBuffs.auras.groups[1])[1]:GetWidth(), 40)
	noErrors(client)
end)

test("without the game's aura container its own buffs stay", function()
	local _, client, env = start({ before = function(client) client.special.AuraContainer = function() error("refused") end end })
	equal(env.BuffFrame:IsShown(), true)
	equal(env.DebuffFrame:IsShown(), true)
	equal(env.TonalUIBuffs:IsVisible(), false)
	equal(next(client.private), nil)
end)

test("the names of the guild are asked for once and show without the guild window", function()
	local _, client, env = start({ shell = { guild = 2, members = { { "Wren Holt", 1, 42, "Elwynn", 1, 1 } } } })
	local _, card = people(client, env, "guild")
	equal(client.clubAsks, 1)
	client:event("CLUB_MEMBERS_UPDATED", 7)
	has((people(client, env, "guild")), "Wren Holt")
	equal(client.clubAsks, 1)
	noErrors(client)
end)

test("guild members that the game hides are left out and break nothing", function()
	for part = 1, 3 do
		local T, client, env = start({ shell = { guild = 3, members = { { "Wren Holt", 1, 42, "Elwynn", 1, 1 } } } })
		local C, ask = env.C_Club, env.C_Club.GetMemberInfo
		if part == 1 then
			C.GetClubMembers = function() return { Fake.hide(1) } end
		elseif part == 2 then
			C.GetMemberInfo = function() return Fake.hide(1) end
		else
			C.GetMemberInfo = function(...) local info = ask(...); info.isSelf = Fake.hide(false); return info end
		end
		equal(#T.People.Guild(true), 0)
		C.GetMemberInfo = ask
		C.GetClubMembers = function() return { 1 } end
		equal(#T.People.Guild(true), 1)
		noErrors(client)
	end
end)
