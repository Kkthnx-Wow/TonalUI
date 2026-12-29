-- Draws TonalUI's real layout as a web page, without the game.
--   luajit tests/render.lua <out.html> [page] [key=value ...]
-- setup shows the first-run setup, step=1 to 6. screen is the HUD page of the settings. The page can also be hud, move or conflict. hud takes target=low, dead, offline or boss, and
-- cast=start, channel or failed, and locked=1. class=ROGUE shows combo points, points=5 how many. group=4 shows a party, group=40 a raid, ready=1 a ready check. roles=1 gives a raid roles, signs=1 puts all signs at once on its first cards, the second of them your target. The third and fifth lack a buff of a priest, the sixth is summoned, the seventh feigns death and the eighth is away. fight=1 is in a fight, with a ready check.
-- For the hud too: threat=73 in percent with step=1 to 3 and lead=1, rule=2.5 seconds after a spell, aim=me, grave or both for the cast of the target, stopped=1 for one that was interrupted, pet=0 without your pet.
-- boss=1 shows five bosses, two of them casting and one the target. plates=1 shows nameplates. quests=1 fills the quest tracker and shows speech bubbles, quests=folded folds it, card=0 takes its card away. questie=1, last, bottom or folded shows the tracker of Questie, with size=14 for its texts. typing=1, near=1 and scrolled=1 are for the chat, as are tabs=Whispers,Trade and combat=1 for the combat log.
-- character=gear, reputation, skills, pvp, currency or statistics opens the character window, menu=game the menu.
-- messages=1 opens the conversations window, messages=picker with its emoji picker. bank=1, pages or full opens the bank. inspect=gear, pvp or guild opens the inspect window. bags=one or each opens the bags, with tokens=1, filter=1 and search=linen.
-- window=friends, raid, guild, noguild, book, talents, professions, craft, map, mapquest, gossip, quest, reward, merchant, buyback, trade, mail, letter or send opens that window of the game.
-- padbags=open, fight or look opens the game's bags with a controller, with our sections, during a fight, or with our look only. room=0.711 adds the places of the controller buttons.
-- inventory=1 opens the inventory, with tokens=1, sorted=1, special=1 or more (bags for one kind of thing), find=silk (or anything else to find nothing) and inventory.columns=14.
-- With character=pvp or inspect=pvp also rank=0 for someone without a rank, with inspect=gear also far=1 for a player too far away.
-- With character=gear also pane=sets or titles, and open=flyout or naming, and mood=1 to 3 with or without pane=pet.
-- about egg=1, warp or end shows the surprise behind the version.
-- steer=right,down,a uses the controller in a window of ours after it opened.
-- flyout=1 opens the list of spells of the third button of that bar.
-- remind=1 shows what the player lacks, and old ranks on the bars; with class=ROGUE, HUNTER and so on. fight=1 shows what a hunter without a pet sees in a fight.
-- quick=1 opens quick settings, mail=1, reputation=1 and honor=1 fill the bars.
-- pad draws the controller buttons in every state, see tests/render_pad.lua. chatpad draws the whole screen with a controller, padall the same with buffs, quests and quick settings, see tests/render_chatpad.lua.
-- room=0.71 (the game's UI scale) with hud shows the controller buttons as plain boxes and the room that our parts leave them. world=#EEF2F5 is another ground.
-- Keys: dark, scale, locale, class, height, seed (#RRGGBB), scroll, menu, dialog, profiles.
-- It shows sizes, positions and colors. How the game draws textures needs the game.
package.path = "tests/?.lua;" .. package.path
local Fake = require("fake")

local out, page = arg[1], arg[2] or "appearance"
local set = {}
for i = 3, #arg do
	local key, value = arg[i]:match("^([%w.]+)=(.*)$")
	set[key] = value
end
-- The controller buttons have a sheet of their own.
if page == "pad" then return require("render_pad")(Fake, out, set) end
if page == "hints" then return require("render_hints")(Fake, out, set) end
if page == "chatpad" or page == "padall" then return require("render_chatpad")(Fake, out, set, page == "padall") end
if page == "padwheel" then return require("render_padwheel")(Fake, out, set) end

-- Slots for the action bars, with every state on bar 1.
local actions, keys, tints = {}, {}, { { 0.6, 0.3, 0.15 }, { 0.2, 0.4, 0.75 }, { 0.45, 0.25, 0.65 }, { 0.25, 0.55, 0.3 }, { 0.65, 0.2, 0.25 }, { 0.6, 0.55, 0.2 }, { 0.2, 0.55, 0.55 } }
if page == "hud" or page == "bind" then
	for _, from in ipairs({ 0, 60, 48, 24, 36 }) do
		for i = 1, 12 do
			if not (from == 60 and i > 10) then actions[from + i] = { icon = "Icon" .. (from + i) % 7 + 1, spell = from + i } end
		end
	end
	actions[1].current, actions[2].cooldown, actions[7].range, actions[8].usable, actions[9].usable, actions[9].noMana = true, { start = 995, stop = 1009 }, false, false, false, true
	actions[11].count = 20
	if set.flyout then
		for _, from in ipairs({ 0, 24 }) do actions[from + 3] = { icon = "Icon4", flyout = 1 } end
	end
	actions[3].macro, actions[5].macro = "Nova", "Sheep focus"
	for i = 1, 12 do
		local key = i < 10 and tostring(i) or ({ "0", "-", "=" })[i - 9]
		keys["ACTIONBUTTON" .. i], keys["MULTIACTIONBAR1BUTTON" .. i], keys["MULTIACTIONBAR2BUTTON" .. i] = { key }, { "SHIFT-" .. key }, { "CTRL-" .. key }
		if i <= 10 then keys["BONUSACTIONBUTTON" .. i] = { "ALT-" .. key } end
	end
end

local client = Fake.new({ flyouts = set.flyout and { { 1, 2, 3, 4 } } or nil, actions = actions, keys = keys, locale = set.locale, class = set.class, height = tonumber(set.height), gamepad = (set.room or set.padbags or set.steer) and true, pad = set.room and { scale = (tonumber(set.height) or 1080) * tonumber(set.room) / 768 }, shell = { guild = 8, mail = set.mail ~= nil, friends = { { "Kess", "Westfall" } }, battle = { { "A", "Ilo" } }, honorShown = set.honor ~= nil,
	faction = set.reputation and { name = "Stormwind", factionID = 72, reaction = 6, currentReactionThreshold = 9000, nextReactionThreshold = 21000, currentStanding = 16000 } or nil }, addons = page == "conflict" and { KkthnxUI = true } or nil,
	-- nobar=1: without the status bar.
	-- kept=1: messages from before a reload, together with talk=1.
	savedChat = set.kept and { version = 1, windows = { { name = "General", lines = { { "|Hplayer:Kess|h[|cffc79c6eKess|r]|h whispers: see you at the bridge", 1, 0.5, 1, os.time() }, { "[Guild] |Hplayer:Aelwyn|h[|cffffffffAelwyn|r]|h: well done everyone", 0.25, 1, 0.25, os.time() } } } } } or nil,
	saved = set.kept and { version = 1, profiles = { Default = { ["chat.keep"] = true } } } or set.nobar and { version = 1, profiles = { Default = { ["status.on"] = false } } } or set.padbags and { version = 1, profiles = { Default = { ["inventory.on"] = set.padbags ~= "look" } } } or (set.messages or set.inventory) and { version = 1, profiles = { Default = { ["messages.on"] = set.messages ~= nil, ["inventory.on"] = set.inventory ~= nil } } } or nil })
if set.inventory or set.padbags then
	require("fake_inventory")(client)
	client.known[4306], client.known[858] = { name = "Silk Cloth", quality = 1 }, { name = "Potion", quality = 3 }
	client.classes = { [858] = 0, [30] = 2, [31] = 4, [32] = 15, [33] = 9 }
	for id = 30, 33 do client.known[id] = { name = "Item " .. id, quality = id == 32 and 0 or id - 29 } end
	client.held[2], client.held[3] = { size = 14, family = 0 }, { size = 12, family = 0 }
	-- special=1: bags for one kind of thing. more: the other kinds.
	if set.special then
		for bag, family in ipairs(set.special == "more" and { 0x4, 0x40, 0x80, 0x2000000 } or { 0x1, 0x20, 0x400, 0x40 }) do client.held[bag] = { size = bag == 1 and 14 or 9, family = family } end
		client.held[5] = { size = 6, family = 0 }
	end
	client.bagIcons[32], client.bagIcons[33] = 133640, 133641
	if set.tokens then client.watching = { { id = 1, quantity = 420 }, { id = 2, quantity = 15 }, { id = 3, quantity = 12500 } } end
	client.shell.money = 123456789
end
if set.padbags then
	for bag = 0, 3 do
		for slot = 1, client.held[bag].size - bag * 3 do
			if slot % 5 ~= 0 then client.held[bag][slot] = { id = ({ 4306, 858, 30, 31, 32, 33 })[(slot * 2 + bag) % 6 + 1], count = slot, new = slot == 7, starts = slot == 4 and bag == 0 } end
		end
	end
	require("fake_padbags")(client, { prompts = set.locale == "deDE" and { { "PAD1", "Auswählen" }, { "PAD3", "Benutzen" }, { "PAD4", "Weitere Aktionen" }, { "PAD2", "Schließen" } } or nil })
end
if set.people or set.messages then
	local s = client.shell
	s.guild, s.motd = 18, "Raid at eight on Thursday. Bring flasks and food, and be at the stone in time."
	s.friends = { { "Kess Vale", "Westfall" }, { "Ilo Marsh", "Ironforge" } }
	s.battle = { { "Zed", "Torvald Marr", class = "WARRIOR", level = 58, zone = "Blackrock Mountain", faction = "Horde", favorite = true, note = "raid leader", afk = true, tag = "Zed#1234" }, { "Amy", app = true, tag = "Amy#1" },
		{ "Seriane", "Seriane Vale", class = "PRIEST", level = 60, zone = "Stormwind City", faction = "Alliance", tag = "Seri#1" } }
	s.members = {}
	for i, name in ipairs({ "Wren Holt", "Ash Marlowe", "Bramblefoot Hale", "Corin Vex", "Dara Finch", "Edda Moss", "Finn Aldermarsh", "Gale Orrin", "Hob Tarn", "Isla Reed", "Jory Pell", "Kara Voss", "Lom Harrow", "Mara Quill", "Nils Barrow", "Orla Dane" }) do
		s.members[i] = { name, i % 2 == 0 and 8 or 1, 40 + i, i % 3 == 0 and "Stormwind City" or "The Hinterlands", i == 4 and 4 or 1, math.ceil(i / 4), rank = ({ "Officer", "Raider", "Member", "Recruit" })[math.ceil(i / 4)], note = i % 5 == 0 and "alt of Wren" or nil }
	end
end
if set.window and set.window:find("map") then client:worldMap() end
if set.steer then require("fake_steer")(client, client.env) end
local T = client:loadAll()
if set.questie then require("fake_questie").add(client, { moveHeaderToBottom = set.questie == "bottom", trackerFontSizeQuest = tonumber(set.size), trackerFontSizeObjective = tonumber(set.size) }) end
if set.card == "0" then
	local get = T.Settings.Get
	T.Settings.Get = function(key) if key == "tracker.card" then return false end return get(key) end
end
if set.window and set.window:find("^layerweaver") then client.weaver = require("fake_layerweaver").add(client) end
if set.window and set.window:find("^callboard") then client.board = require("fake_callboard").add(client) end
client:event("PLAYER_LOGIN")
if set.names then T.Settings.Set("bars.names", true) end
client:event("PLAYER_ENTERING_WORLD")
for i = 1, tonumber(set.profiles or 0) do
	T.Settings.Create("Raid " .. i)
	T.Settings.Switch("Raid " .. i)
end
T.Settings.Set("theme.dark", set.dark ~= "false")
T.Settings.Set("size.scale", tonumber(set.scale or 1))
if set.seed then
	T.Settings.Set("theme.color", set.seed)
	T.Settings.Set("theme.seed", "custom")
end
-- A key with a dot is an option, such as frame.portrait=false.
for key, value in pairs(set) do
	if key:find(".", 1, true) then
		if value == "true" or value == "false" then value = value == "true" else value = tonumber(value) or value end
		T.Settings.Set(key, value)
	end
end
if page == "gallery" then
	T.Settings.Set("dev.gallery", true)
end
if page == "screen" then
	page = "hud"
	T.Window.Open(page)
	client:settle()
elseif page == "hud" then
	local targets = {
		full = { name = "Hederine Slayer", level = 59, health = 610, most = 1000, reaction = 2 },
		low = { name = "Hederine Slayer of the Long Name", level = 59, health = 200, most = 1000, reaction = 4 },
		dead = { name = "Seriane", surname = "Vale", level = 60, health = 0, most = 1000, reaction = 5, player = true, class = "PALADIN", dead = true },
		offline = { name = "Seriane", surname = "Vale", level = 60, health = 1000, most = 1000, reaction = 5, player = true, class = "PALADIN", offline = true },
		boss = { name = "Onyxia", level = -1, health = 1000, most = 1000, reaction = 2 },
	}
	local u = targets[set.target or "full"]
	u.power, u.mostPower, u.kind = u.player and 700 or 0, u.player and 1000 or 0, "MANA"
	u.auras = {
		{ harmful = true, icon = { 0.35, 0.55, 0.85 }, time = "12 s", school = { 0.2, 0.6, 1 } },
		{ harmful = true, icon = { 0.5, 0.3, 0.6 }, time = "2 m", count = 5 },
		{ harmful = true, icon = { 0.3, 0.6, 0.3 }, time = "8 s", school = { 0, 0.6, 0 } },
		{ icon = { 0.8, 0.7, 0.4 }, time = "28 m" }, { icon = { 0.75, 0.4, 0.3 } }, { icon = { 0.4, 0.4, 0.5 }, time = "1 h" },
		{ icon = { 0.6, 0.5, 0.3 } }, { icon = { 0.3, 0.5, 0.5 } }, { icon = { 0.5, 0.6, 0.7 } },
	}
	u.rank, u.marker, u.pvp, u.coming = not u.player and "elite" or nil, 1, u.player, 150
	client.units.player.fighting, client.units.player.threat, client.units.player.leader, client.units.player.coming = true, 3, true, 500
	client.combo, client.mood, client.comboSeen = tonumber(set.points) or 3, 3, true
	if set.class == "ROGUE" then client.units.player.kind = "ENERGY" end
	if set.class == "DRUID" then
		local u = client.units.player
		u.kind, u.mana, u.mostMana = "RAGE", 900, 1500
	end
	if set.target == "low" then client.units.player.health = 500 end
	client:target(u)
	if set.class == "SHAMAN" then
		client.totem = { { icon = { 0.8, 0.35, 0.15 }, start = client.time - 20, stop = client.time + 40 }, { icon = { 0.45, 0.35, 0.2 }, start = client.time - 170, stop = client.time + 170 }, nil, { icon = { 0.55, 0.65, 0.75 }, start = client.time - 110, stop = client.time + 110 } }
		client:event("PLAYER_TOTEM_UPDATE", 1)
		client:totems(4, true, true)
		client:stack()
		client.env.MultiCastFlyoutFrame_ToggleFlyout(client.env.MultiCastFlyoutFrame, "slot", client.env.MultiCastSlotButton3)
	end
	client.units.pet = { name = "Ashpaw", class = "WARRIOR", level = 60, health = 80, most = 100, power = 1, mostPower = 100, kind = "FOCUS", reaction = 5 }
	client.units.targettarget, client.units.focus = client.units.player, client.units.pet
	if set.pet == "0" then client.units.pet = nil end
	client:watch()
	client.units.focus.auras = u.auras
	client:event("PLAYER_FOCUS_CHANGED")
	for _, f in pairs(T.HUD.Frames) do f:UpdateAllElements("Test") end
	client:event("UNIT_HEALTH", "player")
	if set.group then
		local classes = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
		local names, list = { "Torvald", "Seriane", "Kess", "Bramblefoot", "Aelwyn", "Ravensworthy", "Ilo" }, {}
		for i = 1, tonumber(set.group) do
			local class = classes[(i * 5) % 9 + 1]
			list[i] = { name = names[i % 7 + 1], surname = "Duskmantle", class = class, level = 60, health = (i * 37) % 90 + 10, most = 100, power = 60, mostPower = 100,
				kind = ({ WARRIOR = "RAGE", ROGUE = "ENERGY" })[class] or "MANA", reaction = 5, player = true, group = math.floor((i - 1) / 5) + 1,
				role = set.roles and ({ PRIEST = "HEALER", DRUID = "HEALER", WARRIOR = "TANK" })[class] or set.roles and "DAMAGER" or nil,
				offline = i == 4, dead = i == 8, far = i == 12 or i == 13, threat = i == 2 and 3 or nil, marker = i == 3 and 1 or nil, leader = i == 1, coming = i == 3 and 20 or 0,
				ready = set.ready and ({ "ready", "waiting", "notready" })[i % 3 + 1], auras = i % 6 == 1 and {
					{ harmful = true, removable = true, icon = { 0.35, 0.55, 0.85 }, time = "12 s", school = { 0.2, 0.6, 1 } }, { harmful = true, icon = { 0.5, 0.3, 0.6 }, time = "2 m", count = 5 }, { hot = true, icon = { 0.3, 0.7, 0.35 } }, { defensive = true, icon = { 0.85, 0.7, 0.3 } } }
					or i % 3 == 0 and { { hot = true, icon = { 0.3, 0.7, 0.35 } }, { hot = true, icon = { 0.5, 0.8, 0.3 } }, { hot = true, icon = { 0.3, 0.6, 0.6 } }, { hot = true, icon = { 0.6, 0.8, 0.5 } } } or nil }
		end
		if set.signs then
			local function icon(what, r, g, b) return { [what] = true, icon = { r, g, b } } end
			local curse = { harmful = true, removable = true, icon = { 0.35, 0.55, 0.85 }, school = { 0.2, 0.6, 1 } }
			local hots = { icon("hot", 0.3, 0.7, 0.35), icon("hot", 0.5, 0.8, 0.3), icon("hot", 0.3, 0.6, 0.6) }
			local wall = icon("defensive", 0.85, 0.7, 0.3)
			local shield, ward, stamina = icon("helps", 0.95, 0.85, 0.5), icon("helps", 0.85, 0.55, 0.85), icon("helps", 0.9, 0.9, 0.8)
			shield.spell, ward.spell, stamina.spell = 17, 6346, 21562
			client.known[1243] = true
			client:event("SPELLS_CHANGED")
			for _, u in ipairs(list) do u.auras = u.auras or {}; u.auras[#u.auras + 1] = stamina end
			local all = { curse, wall, shield, ward, stamina, unpack(hots) }
			for i, one in ipairs({ { threat = 3, marker = 1, auras = all }, { threat = 3, marker = 4, auras = all }, { auras = { curse } }, { marker = 8, auras = { wall, shield, stamina, unpack(hots) } }, {}, { summon = 1, auras = { stamina } }, { dead = true, feigning = true, auras = { stamina, shield } }, { away = true, auras = { stamina } } }) do
				local u = list[i]
				if not u then break end
				u.class, u.kind, u.role, u.power = "PRIEST", "MANA", set.roles and (i % 2 == 1 and "HEALER" or "TANK") or nil, math.max(10, 90 - i * 15)
				u.offline, u.dead, u.ready, u.leader, u.coming, u.health = nil, nil, nil, nil, 0, math.max(24, 100 - i * 14)
				u.threat, u.marker, u.auras = one.threat, one.marker, one.auras
				u.summon, u.dead, u.feigning, u.away = one.summon, one.dead, one.feigning, one.away
				if set.fight then u.ready = "ready" end
			end
		end
		client:join(#list > 5 and "raid" or "party", list)
		if set.signs then client:target(list[2]) end
		client:event("READY_CHECK", "x", 30)
		if set.fight then client:event("PLAYER_REGEN_DISABLED") end
		for _, w in ipairs(client.widgets) do if w.missing then w.missing.icon.painted = { 0.9, 0.9, 0.8 } end; if w.role and w.role.kind == "Texture" then w.role.painted = { 1, 1, 1 } end end
	end
	client:cast("Shadow Bolt Volley", 3, set.cast == "channel", "target", set.locked ~= nil)
	client:cast("Mend Pet", 5, true, "focus")
	client:cast("Frostbolt", 2.5, set.cast == "channel")
	client:update(1)
	T.HUD.Frames.player.Castbar.Icon.painted = { 0.35, 0.55, 0.85 }
	T.HUD.Frames.target.Castbar.Icon.painted, T.HUD.Frames.focus.Castbar.Icon.painted = { 0.45, 0.25, 0.6 }, { 0.4, 0.6, 0.35 }
	client:event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 4)
	-- flight=40: 40 seconds into a flight of 195. flight=new: nobody has flown it before.
	if set.flight then
		client.places = { { "Stormwind, Elwynn", "CURRENT" }, { "Nethergarde Keep, Blasted Lands", "REACHABLE" } }
		if set.flight ~= "new" then T.Settings.Flights()["Stormwind, Elwynn > Nethergarde Keep, Blasted Lands"] = 195 end
		client:event("TAXIMAP_OPENED", 0)
		client.env.TakeTaxiNode(2)
		client.flying = true
		for _ = 1, (tonumber(set.flight) or 40) * 2 do client:update(0.5) end
	end
	-- notify=1: three cards, a loot toast below them, and the list when quick settings opens.
	if set.notify then
		client:event("CHAT_MSG_WHISPER", "Are you coming to the raid tonight? We start at eight and need a healer.", "Aelwyn")
		client.shell.worn[5] = { 10, 60 }
		client:event("UPDATE_INVENTORY_DURABILITY")
		client:event("READY_CHECK", "Torvald", 30)
		client:lootToast("Fang of the Wolf")
		for _ = 1, 10 do client:update(0.1) end
	end
	if set.flyout then
		client:openFlyout(T.Bars.List[tonumber(set.flyout)].buttons[3])
		for i, button in ipairs(T.Bars.Kit.Flyout.buttons) do button.icon:SetTexture("Icon" .. i) end
		client:settle()
	end
	if set.remind then
		-- Every spell is known, so each class shows all that it can lack. Two spells on the bars are old ranks.
		client.env.C_SpellBook.IsSpellKnown = function(id) return id ~= 415370 end
		client.env.C_Spell.GetSpellName = function(id) return "Spell " .. id end
		client.env.C_Item.GetItemIconByID = function(id) return "Icon" .. id % 7 + 1 end
		client.env.C_Spell.GetSpellTexture = client.env.C_Item.GetItemIconByID
		client.weapons, client.carries, client.place = { [16] = { 900, 15 }, [17] = { 901, 15 } }, { [6947] = 5, [2892] = 5, [12404] = 5, [13701] = 1 }, "party"
		client.units.player.auras = {}
		client.knownRanks = { { 4, true }, { 6, true }, { 8, true } }
		client:event("SPELLS_CHANGED")
		for _ = 1, 10 do client:update(0.5) end
		-- fight=1: a hunter without a pet, in a fight.
		if set.fight then
			client.combat, client.units.pet = true, nil
			client:drive()
			client:settle()
		end
	end
	if set.quick then
		client:click(client.env.TonalUIQuickToggle)
		client:settle()
	end
	-- track=1: our own list, with every kind of quest. high=300 is its greatest height, turn=2 turns the wheel twice.
	if set.track then
		client.zoneNow, client.focus = "The Barrens", 3
		client.popups = { { 77, "A Strange Letter", "OFFER" } }
		client:track({
			{ 1, "Raptor Horns", level = 18, zone = "The Barrens", ready = true },
			{ 2, "Stolen Silver", level = 18, zone = "The Barrens", ready = true, note = "Return to Gazrog at the Crossroads." },
			{ 3, "Consumed by Hatred", level = 20, zone = "The Barrens", goals = { { "8/60 Bristleback Quilboar Tusk", 8, 60 } } },
			{ 4, "Chen's Empty Keg", level = 15, zone = "The Barrens", item = "Icon3", goals = { { "5/5 Savannah Lion Tusk", 5, 5 }, { "3/5 Plainstrider Kidney", 3, 5 }, { "0/1 Thunder Lizard Horn", 0, 1 } } },
			{ 5, "Lost in Battle", level = 20, zone = "The Barrens", goals = { { "Find Mankrik's Wife", 0, 1 } } },
			{ 6, "Bandarion Keep", level = 12, plain = true, zone = "Tirisfal Glades", goals = { { "Meet Leonid Barthalomew at Bandarion Keep in Tirisfal Glades", 0, 1 } } },
			{ 8, "Deadmines Down", level = 20, kind = 81, tag = "(Dungeon)", zone = "Tirisfal Glades", failed = true },
			{ 9, "Wanted: Hogger", level = 11, elite = true, zone = "Tirisfal Glades", goals = { { "0/1 Huge Gnoll Claw", 0, 1 } } },
			{ 7, "Battle of Warsong Gulch", level = 19, tag = "(PvP)", kind = 41, zone = "Warsong Gulch", goals = { { "0/3 Warsong Gulch Mark of Honor", 0, 3 } } },
		})
		if set.high then T.Settings.Set("tracker.height", tonumber(set.high)) end
		client:settle()
		for _ = 1, tonumber(set.turn) or 0 do client.env.TonalUIQuests.scripts.OnMouseWheel(client.env.TonalUIQuests, -1); client:settle() end
	end
	if set.quests then
		client:refreshWarning("World refresh in 5 Minutes")
		client:quest({ "The Fargodeep Mine", { "- Scout through the Fargodeep Mine" }, selected = true })
		client:quest({ "Kobold Candles", { "- 5/8 Large Candle", "- 2/4 Kobold Dust" }, item = true })
		client:quest({ "Wanted: Hogger", { "- 0/1 Huge Gnoll Claw" }, hard = true, progress = 40 })
		if set.quests == "folded" then client:click(client.env.ObjectiveTrackerFrame.Header.MinimizeButton) end
		client:speak("The mine is just east of here. Mind the kobolds, friend.", { x = -420, y = 190 })
		client:speak("Hello!", { x = -120, y = 230, width = 40 })
		client:update(0.1)
	end
	if set.questie then
		require("fake_questie").start(client, {
			{ "Durotar", { "Lazy Peons", { "2/5 Peons Awoken" }, focused = true }, { "Vile Familiars", done = true }, { "Sarkoth", { "0/1 Sarkoth's Mangled Claw" }, folded = true } },
			{ "Seasonal", folded = set.questie == "last" or nil, { "Great-father Winter is Here!", done = true, item = true }, { "Metzen the Reindeer", { "0/1 Find Metzen the Reindeer and rescue him from the goblins that took him to the hills", "Notes of the Smokywood Pastures: 1/2" }, color = "FF8040", item = true } },
			{ "The Barrens", folded = true },
			{ "Westfall", folded = set.questie == "last" or nil, { "The People's Militia", { "4/15 Defias Trapper slain", "15/15 Defias Smuggler slain" } } },
		})
		if set.questie == "folded" then client:click(require("fake_questie").modules.TrackerHeaderFrame.headerFrame.trackedQuests) client:update(0.3) end
	end
	if set.boss then
		local list = {}
		for i, name in ipairs({ "Vek'lor", "Emperor Vek'nilash the Long Name", "Majordomo Executus", "Flamewaker Healer", "Sneed" }) do
			list[i] = { name = name, level = -1, health = ({ 800, 190, 550, 0, 1000 })[i], most = 1000, power = 60, mostPower = i % 2 == 1 and 100 or 0, kind = "MANA", reaction = 2, dead = i == 4,
				rank = i < 4 and "worldboss" or "elite", marker = i == 3 and 1 or nil, auras = i < 3 and u.auras or nil }
		end
		list[1] = u
		client:bosses(list)
		client:cast("Shadow Bolt Volley", 3, false, "boss2", true)
		client:cast("Fireball", 3, false, "boss3")
		T.HUD.BossCards.cards[2].Castbar.Icon.painted, T.HUD.BossCards.cards[3].Castbar.Icon.painted = { 0.45, 0.25, 0.6 }, { 0.8, 0.4, 0.2 }
		client:update(1)
		client:target(u)
	end
	if set.plates then
		local u = targets[set.target or "full"]
		client:plate("nameplate1", u, 330, 330)
		local function mob(name, more)
			local m = { name = name, level = 22, health = 700, most = 1000, power = 0, mostPower = 0, kind = "MANA", reaction = 2 }
			for k, v in pairs(more or {}) do m[k] = v end
			return m
		end
		client:plate("nameplate2", mob("Defias Pillager", { health = 350, held = 1, fighting = true, auras = { { purge = true, icon = { 0.3, 0.5, 0.9 }, time = "20 s" }, { control = true, harmful = true, icon = { 0.7, 0.6, 0.2 }, time = "6 s" }, { harmful = true, icon = { 0.5, 0.3, 0.6 }, time = "9 s" }, { harmful = true, icon = { 0.8, 0.4, 0.2 }, time = "3 s", count = 2 } } }), 60, 380)
		client:plate("nameplate3", mob("Riverpaw Overseer of the Long Name", { rank = "elite", marker = 1, reaction = 2, held = 0, fighting = true }), 60, 250)
		client:plate("nameplate4", { name = "Ilo", surname = "Ash", class = "WARLOCK", player = true, level = 60, health = 80, most = 100, power = 1, mostPower = 1, kind = "MANA", reaction = 2 }, 330, 210)
		client:plate("nameplate5", { name = "Seriane", surname = "Vale", class = "PALADIN", player = true, level = 60, health = 80, most = 100, power = 1, mostPower = 1, kind = "MANA", reaction = 5, friend = true }, -200, 330)
		client:plate("nameplate6", mob("Marshal Dughan", { reaction = 5, friend = true }), -200, 270)
		client.grave = true
		client:cast("Fireball", 3, false, "nameplate2", true, { name = "Torvald", class = "WARRIOR" })
		client.grave = false
		client:cast("Shadow Bolt", 3, false, "nameplate1", false, { name = "Seriane", class = "PALADIN", me = true })
		client:update(1)
		client.group = client.group or "party"
		for _ = 1, 6 do client:update(0.01) end
		for i = 1, 5 do client:event("UNIT_THREAT_LIST_UPDATE", "nameplate" .. i) end
		if set.plates == "tank" then client.role = "TANK" end
		client:target(u)
	end
	-- The chat: what the window would draw, from the bottom up.
	local window, at = client.env.ChatFrame1, 0
	local talk = { { "[Trade] Seriane: WTS Copper Bar x20", 1, 0.75, 0.75 }, { "Torvald says: The mine is east of the farm, follow the road and stay left of the river.", 1, 1, 1 }, { "You receive loot: [Linen Cloth]x2.", 0, 0.67, 0 },
		{ "[Party] Kess: ready when you are", 0.67, 0.67, 1 }, { "Aelwyn whispers: are you coming along?", 1, 0.5, 1 } }
	-- talk=1: lines through our own changes, with a name to mark, web address and channels. talk=4 has as many new ones below.
	if set.talk then
		local me = client.env.UnitName("player")
		client:chat("CHANNEL", "WTS |cff1eff00|Hitem:1|h[Linen Belt]|h|r, five silver", "Seriane")
		client:chat("GUILD", me .. ", are you coming? The plan is on www.example.com", "Kess")
		client:chat("PARTY_LEADER", "we need a healer and a tank", "Aelwyn")
		client:chat("OFFICER", "ready when you are, " .. me:lower() .. "!", "Kess")
		talk = {}
		local tint = { { 1, 0.75, 0.75 }, { 0.25, 1, 0.25 }, { 0.67, 0.67, 1 }, { 0.25, 0.75, 0.25 } }
		local first = #window.lines - 4
		for i, line in ipairs(window.lines) do
			local color = i > first and tint[i - first] or { line[2], line[3], line[4] }
			talk[i] = { line[1]:gsub("|H.-|h(.-)|h", "%1"), unpack(color) }
		end
		if tonumber(set.talk) > 1 then
			window:scrollBy(3)
			for i = 1, tonumber(set.talk) do client:say("line " .. i) end
		end
	end
	for i = #talk, 1, -1 do
		local line = window:CreateFontString()
		line:SetFont(window.font, window.fontSize)
		line:SetWidth(window:GetWidth())
		line:SetText(talk[i][1])
		line:SetTextColor(talk[i][2], talk[i][3], talk[i][4])
		line:SetJustifyH("LEFT")
		line:SetPoint("BOTTOMLEFT", 0, at)
		at = at + line:GetStringHeight()
	end
	if set.typing then client:typing(window, "on my way", { 0.67, 0.67, 1 }) end
	if set.near then client.env.FCF_FadeInChatFrame(window) end
	if set.tabs then for name in set.tabs:gmatch("[^,]+") do client.env.FCF_OpenNewWindow(name) end end
	if set.combat then client:combatLog(); client:selectChat(client.env.ChatFrame2); client:settle() end
	if set.scrolled then window:scrollBy(3) end
	-- threat=73 in percent, with lead=1 how far ahead of the next.
	if set.threat then
		client.group = client.group or "party"
		client.units.target.threatBy = { lead = set.lead ~= nil, step = tonumber(set.step or 0), raw = tonumber(set.threat), ahead = tonumber(set.threat) }
		client:event("UNIT_THREAT_LIST_UPDATE", "target")
	end
	-- rule=2.5: so many seconds after a spell that cost mana.
	if set.rule then
		client.units.player.power = client.units.player.kind == "MANA" and 700 or client.units.player.power
		client.costs[116] = { { type = 0, cost = 25, costPerSec = 0 } }
		client:event("UNIT_POWER_UPDATE", "player", "MANA")
		client:spell(116)
		client:update(tonumber(set.rule))
	end
	-- aim=me, grave or both: a cast of the target. stopped=1: Seriane interrupted it.
	if set.aim or set.stopped then
		client.grave = set.aim == "grave" or set.aim == "both"
		client:cast("Shadow Bolt", 3, false, "target", set.locked ~= nil, { name = "Seriane", class = "PALADIN", me = set.aim == "me" or set.aim == "both" })
		client:update(1)
		T.HUD.Frames.target.Castbar.Icon.painted = { 0.45, 0.25, 0.6 }
		if set.stopped then client:endCast("INTERRUPTED", "target") end
	end
	if set.cast == "failed" then client:endCast("INTERRUPTED") end
	if set.bags then
		local colors = { { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 } }
		for bag = 0, 4 do
			client.items[bag] = {}
			for i = 1, client.sizes[bag] - bag * 2 do client.items[bag][i] = { icon = "Icon" .. (i + bag) % 7 + 1, color = colors[(i * 3 + bag) % 7], count = i % 3 == 0 and i * 2 or nil } end
		end
		client.items[0][3].quest, client.items[0][6].starts, client.items[0][9].new, client.items[0][12].out, client.items[1][2].out = true, true, true, true, true
		if set.tokens then client:watchTokens({ "420", "15" }) end
		if set.filter then client.env.ContainerFrame2.FilterIcon:Show() end
		client:openBags(set.bags == "one")
		if set.search then client:search(set.search) end
	end
	if set.inventory then
		client.env.TonalUIDB.inventory = { marks = { ["858::"] = "favorite", ["33::"] = "junk" } }
		client.env.ToggleBackpack()
		for bag = 0, 3 do
			for slot = 1, client.held[bag].size - bag * 3 do
				if slot % 5 ~= 0 then client.held[bag][slot] = { id = ({ 4306, 858, 30, 31, 32, 33 })[(slot * 2 + bag) % 6 + 1], count = slot, new = slot == 7, starts = slot == 4 and bag == 0 } end
			end
		end
		client:event("BAG_CONTAINER_UPDATE")
		client:settle()
		if set.find then T.Inventory.Window.Parts().search.box:SetText(set.find) client:settle() end
		-- The message after cleaning up.
		if set.sorted then local sort = T.Inventory.Window.Parts().sort; sort.scripts.OnClick(sort); for _ = 1, 60 do client:update(1 / 60) end end
	end
	if set.padbags then
		client.env.TonalUIDB.inventory = { marks = { ["858::"] = "favorite", ["33::"] = "junk" } }
		if set.padbags == "fight" then client:padFight(true) end
		client:padBags(true)
		client:update(1 / 60) client:update(1 / 60)
		client:padChoose(client:padSlot(0, set.padbags == "look" and 7 or 2))
	end
	-- tell=clock, experience or any other item of the status bar shows its tooltip, tell=card that of the experience card. With what
	-- fills it: saved raids, an invitation, finished quests and some experience in the last minutes. The game decides how wide it is and
	-- puts values at the right, so that is done here. night=1 is a moon on the map.
	if set.night then client:event("DIEL_CYCLE_CHANGED", false) end
	-- tell=unit is the tooltip of the target, with a guild rank, away and as a healer.
	if set.tell == "unit" then
		local u, tip, wide = client.units.target, client.env.GameTooltip, 0
		u.player, u.name, u.class, u.level, u.guild, u.rank, u.away, u.role, u.hidden = true, "Aelwyn Dawnfield", "PRIEST", 32, "Stormwind Guard", "Veteran", true, "HEALER", nil
		client:showUnit("target")
		for i = 1, #tip.lines do wide = math.max(wide, tip:GetLeftLine(i):GetUnboundedStringWidth()) end
		tip:SetSize(wide + 36, 20 + #tip.lines * 16)
	elseif set.tell then
		local shell, env = client.shell, client.env
		shell.saved = { { "Molten Core", 187000, 3, 10 }, { "Onyxia's Lair", 5400, 1, 1 }, { "Hyjal Summit", 90000, 3, 8, "Normal" }, { "Hyjal Summit", 90000, 1, 8, "Heroic" } }
		shell.bosses, shell.invites, shell.log = { { "Azuregos", 86400 } }, 2, { { "The People's Militia", 850, done = true }, { "A letter", 350, done = true } }
		client:event("CALENDAR_UPDATE_PENDING_INVITES")
		for _ = 1, 5 do
			shell.xp[1] = shell.xp[1] + 120
			client:event("PLAYER_XP_UPDATE", "player")
			client:update(60)
			client:update(0.01)
		end
		local owner = env.TonalUIExperience
		for _, c in ipairs(env.TonalUIStatusBar.children) do if c.def and c.def.id == set.tell then owner = c.button end end
		owner.scripts.OnEnter(owner)
		client:event("UPDATE_INSTANCE_INFO")
		local tip, wide = env.GameTooltip, 0
		for i, words in ipairs(tip.lines) do
			local left, right = words:match("^(.-) | (.*)$")
			local line = tip:GetLeftLine(i)
			line:SetText(left or words)
			local width = line:GetUnboundedStringWidth()
			if right then
				local value = tip:CreateFontString()
				value:SetFont(line:GetFont())
				local r, g, b = unpack(tip.values[i])
				value:SetTextColor(r or 1, g or 0.82, b or 0)
				value:SetText(right)
				value:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -10, -10 - (i - 1) * 16)
				width = width + 24 + value:GetUnboundedStringWidth()
			end
			wide = math.max(wide, width)
		end
		tip:SetSize(wide + 20, 20 + #tip.lines * 16)
	end
	-- people=friends or guild shows the card below that item of the status bar.
	if set.people then
		for _, c in ipairs(client.env.TonalUIStatusBar.children) do
			if c.def and c.def.id == set.people then
				-- The card stays while the pointer is on the item.
				client.cursorX, client.cursorY = c.button:GetCenter()
				c.button.scripts.OnEnter(c.button)
			end
		end
		client:settle()
	end
	-- messages=1 opens the conversations window, messages=picker with the emoji picker.
	if set.messages then
		client.time = 1000
		client:whisper("Bramblefoot Hale", "lfg deadmines?")
		client:whisper("Seriane Vale", "Are you coming to the raid tonight? We start at eight and need a healer :)")
		client:whisper("Seriane Vale", "Sure, I'll be there <3", { sent = true })
		client:whisper("Seriane Vale", "great :D see https://example.com for the plan")
		client:whisper("Seriane Vale", "bring flasks :fire:")
		T.Messages.Window.Open("c:seriane vale")
		-- write=ma types that in the search bar of the conversations.
		if set.write then
			for _, c in ipairs(client.env.TonalUIMessages.children) do
				if c.box and c.clear then c.box:SetText(set.write) end
			end
		end
		-- messages=list, select, archive, trash, ask or undo: the list with more people in it.
		if set.messages:find("^[lsatu]") then
			local H, S = T.Messages.History, T.Messages.Select
			for i, who in ipairs({ "Wren Holt", "Corin Vex", "Dara Finch", "Ilo Marsh", "Kess Vale", "Ash Marlowe" }) do
				client.serverTime = client.serverTime + 60
				client:whisper(who, ({ "Good luck.", "thanks for the group :)", "Well if you feel up to it later you're welcome to join us", "have you seen the drake?", "brb", "lmao that is definitely going to be him" })[i], { guid = i ~= 4 and "Player-" .. ({ "MAGE", "ROGUE", "PRIEST", "x", "DRUID", "PALADIN" })[i] .. "-" .. i or nil })
				if i % 3 == 0 then H:MarkRead("c:" .. who:lower()) end
			end
			client.battleTags[1] = "Seri#1"
			client:bnWhisper(1, "are you on?")
			H:SetPinned("c:dara finch", true)
			if set.messages == "select" or set.messages == "ask" then
				for _, key in ipairs({ "c:dara finch", "c:ash marlowe", "c:kess vale" }) do S.Toggle(key) end
				if set.messages == "ask" then S.bar.actions.trash:Click() end
			elseif set.messages == "archive" or set.messages == "trash" then
				for _, key in ipairs({ "c:ash marlowe", "c:kess vale" }) do H:Move(key, set.messages == "trash" and "trash" or "archived") end
				S.Open(set.messages == "trash" and "trash" or "archived")
			elseif set.messages == "undo" then
				S.Act("archive", { "c:ash marlowe" })
			end
		end
		if set.messages == "menu" then
			for _, c in ipairs(client.env.TonalUIMessages.children) do
				if c.icon == "more_vert" or c.glyph and c.glyph.icon == "more_vert" then c:Click() end
			end
		end
		if set.messages == "picker" then
			for _, c in ipairs(client.env.TonalUIMessages.children) do
				if c.picker then c.picker:Show() end
			end
		end
		client:settle()
	end
	-- bank=1 opens the bank, bank=pages with three pages, bank=full with every bag bought.
	if set.bank then
		local colors = { { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 } }
		local bank = client.bank
		bank.slots, bank.bags = set.bank == "pages" and 200 or 60, set.bank == "full" and bank.most or 3
		for i = 1, 52 do bank.items[i] = { icon = "Icon" .. i % 7 + 1, color = colors[i * 3 % 7], count = i % 4 == 0 and i or nil } end
		bank.items[5].starts, bank.items[9].quest, bank.items[14].out = true, true, true
		client:openBank()
	end
	-- inspect=gear, pvp or guild opens the inspect window on that page, for a player in a guild.
	if set.inspect then
		local colors = { { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 1, 1 } }
		local gear = {}
		for i = 1, 18 do
			if i % 6 ~= 4 then gear[i] = { "Icon" .. i % 7 + 1, unpack(colors[i % 4 + 1]) } end
		end
		client:inspect(({ gear = 1, pvp = 2, guild = 3 })[set.inspect] or 1, { guild = "Ironforge Guard", gear = gear, far = set.far ~= nil })
		if set.rank then client.env.InspectPVPFrame.MainInfoFrame.RankProgressBarDisplay:UpdateFactionBadge(tonumber(set.rank)) end
	end
	if set.window then require("render_windows")(Fake, client, set.window) end
	if set.menu == "game" then client:gameMenu(true) end
	if set.character then
		local pages = { gear = "PaperDollFrame", reputation = "ReputationFrame", skills = "SkillsFrame", currency = "TokenFrame", pvp = "PVPRankFrame", statistics = "StatisticsFrame" }
		local colors = { { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 1, 1 } }
		for i = 1, 18 do
			if i % 5 ~= 2 then client:gear(i, "Icon" .. i % 7 + 1, unpack(colors[i % 4 + 1])) end
		end
		client:room()
		client:stats({ { "General" }, { "Health:", "1,233" }, { "Mana:", "823" }, { "Movement Speed:", "100%" }, { "Primary Attributes" }, { "Strength:", "47" }, { "Agility:", "62" }, { "Stamina:", "88" }, { "Intellect:", "45" },
			{ "Weapons" }, { "Main Hand:", "26 - 39" }, { "Ranged:", "33 - 41" } })
		client:page("ReputationFrame", { { kind = "header", name = "Alliance" }, { kind = "faction", name = "Stormwind", share = 0.6, text = "Honored", color = { 0, 0.6, 0.1 }, selected = true }, { kind = "faction", name = "Darnassus", share = 0.3, text = "Friendly", color = { 0, 0.6, 0.1 }, sub = true },
			{ kind = "header", name = "Steamwheedle Cartel", closed = true }, { kind = "faction", name = "Bloodsail Buccaneers", share = 0.1, text = "Hated", color = { 0.8, 0.2, 0.2 } } })
		client:page("SkillsFrame", { { kind = "header", name = "Professions" }, { kind = "skill", name = "Skinning", share = 0.75, text = "225 / 300" }, { kind = "skill", name = "Cooking", share = 0, text = "0 / 75" } })
		client:page("TokenFrame", { { kind = "header", name = "Player vs. Player" }, { kind = "token", name = "Honor", text = "420" } })
		local side = client.env.ReputationFrame.ReputationDetailFrame
		side.Title:SetText("Stormwind"); side.Subtitle:SetText("Alliance")
		side.StandingBar:SetFillPercent(0.6); side.StandingBar.Text:SetText("7000 / 12000")
		side.Description.ScrollBox.FontStringContainer.FontString:SetText("The humans of the north, and the city they rebuilt.")
		side:AddCategory("Rewards"); side:AddRow("Discount", "10%"); side:LayoutRows()
		local honor = client.env.PVPRankFrame.DetailFrame
		honor.Title:SetText("Knight"); honor.Subtitle:SetText("Rank 7")
		honor.Description.ScrollBox.FontStringContainer.FontString:SetText("Earn 60000 points this season to reach rank 14.")
		honor:AddCategory("Reward at rank 8"); honor:AcquireRow("icon").Label:SetText("Knight's Colors"); honor:LayoutRows()
		client:page("StatisticsFrame", { { kind = "header", name = "Character" }, { kind = "statistic", name = "Total deaths", text = "12" }, { kind = "statistic", name = "Quests completed", text = "184" }, { kind = "header", name = "Combat", closed = true } })
		local token = client.env.TokenFrame.DetailFrame
		token.Title:SetText("Honor"); token.BackpackCheckbox:SetChecked(true)
		side.WatchFactionCheckbox:SetChecked(true)
		client:sets({ { name = "Tank", selected = true, worn = true }, { name = "Healing", over = true }, { name = "Missing one", lost = true } })
		client:titles({ "No Title", "Scout Tester", "Tester the Explorer" })
		client:character(pages[set.character])
		if set.rank then client.env.PVPRankFrame.MainInfoFrame.RankProgressBarDisplay:UpdateFactionBadge(tonumber(set.rank)) end
		if set.mood then client.mood = tonumber(set.mood); client:petPage(set.pane == "pet") end
		if set.pane then client:pane(set.pane == "sets" and 2 or 3) end
		if set.fold then client:collapse(true) end
		if set.open == "naming" then client:naming() end
		if set.open == "flyout" then
			local list = {}
			for i = 1, 8 do list[i] = { icon = "Icon" .. i % 7 + 1, color = colors[i % 4 + 1] } end
			client:flyout(3, list, true)
		end
	end
elseif page == "move" then
	client.env.SlashCmdList.TONALUI("move")
	for _, w in ipairs(client.widgets) do
		if w.mover and w.mover.id == (set.part or "castbar") and w.tag then w.scripts.OnMouseDown(w, "LeftButton") end
	end
elseif page == "bind" then
	T.Bars.BindMode()
	for _, w in ipairs(client.widgets) do
		if w.command == "MULTIACTIONBAR1BUTTON3" then
			w.scripts.OnEnter(w)
			client.env.CreateKeyChordStringUsingMetaKeyState = function() return "SHIFT-1" end
			w.parent.scripts.OnKeyDown(w.parent, "1")
		end
	end
elseif page == "setup" then
	-- step=1 to 6
	T.Setup.Start()
	T.Window.Step(tonumber(set.step) or 1)
elseif page ~= "conflict" then
	T.Window.Open(page)
end
if page ~= "hud" then client:settle() end
for _, w in ipairs(client.widgets) do
	if set.scroll and w.kind == "ScrollFrame" and w.glide and w:GetWidth() > 400 then
		w:ScrollTo(tonumber(set.scroll), true)
	end
end
-- egg=1 opens the surprise on the About page, egg=warp holds its logo, egg=end is what follows.
if set.egg then
	T.Egg.Open()
	client:update(0.5)
	local held
	for _, w in ipairs(client.widgets) do
		if w.kind == "Button" and w:IsVisible() and w.scripts.OnMouseDown and not w.scripts.OnClick and w.parent.parent == client.env.TonalUIEgg then held = w end
	end
	if set.egg ~= "1" then
		held.scripts.OnMouseDown(held, "LeftButton")
		for _ = 1, set.egg == "warp" and 240 or 420 do client:update(1 / 60) end
	end
end
if set.menu and page ~= "hud" then
	client:click(client:button("Open menu"))
elseif set.dialog then
	client:click(client:button(set.dialog))
end
if page ~= "hud" and not set.egg then client:settle() end
if set.steer then for key in set.steer:gmatch("%a+") do client:pad(key) end client:settle() end
for _, err in ipairs(client.errors) do
	io.stderr:write("ERROR " .. tostring(err) .. "\n")
end

local STRATA = { BACKGROUND = 0, LOW = 1, MEDIUM = 2, HIGH = 3, DIALOG = 4, FULLSCREEN = 5, FULLSCREEN_DIALOG = 6, TOOLTIP = 7 }
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3, HIGHLIGHT = 4 }

-- Stand-ins for spell icons, with the tint the game would multiply them with.
for _, w in ipairs(client.widgets) do
	local n = w.kind == "Texture" and type(w.texture) == "string" and w.texture:match("^Icon(%d+)$")
	if n then
		local tint, by = tints[tonumber(n)] or { 0.5, 0.5, 0.5 }, w.painted or { 1, 1, 1 }
		w.painted = { tint[1] * by[1], tint[2] * by[2], tint[3] * by[3] }
	elseif w.kind == "Texture" and type(w.texture) == "string" and (w.texture:find("Classes\\", 1, true) or w.texture:find("Factions\\", 1, true)) then
		w.painted = { 1, 1, 1 }
	elseif w.kind == "Cooldown" and w.running and w.swipe then
		w.drawn = w:CreateTexture()
		w.drawn:SetAllPoints(w)
		w.drawn.painted, w.drawn.swipe = { 0, 0, 0 }, (client.time - w.running.start) / (w.running.stop - w.running.start)
		w.drawn:SetTexture("IconShape")
		w.drawn:SetAlpha(0.65)
	end
end

for _, w in ipairs(client.widgets) do
	if w.kind == "Cooldown" and tostring(w.swipe):find("Track") then
		w.drawn = w:CreateTexture()
		w.drawn:SetAllPoints(w)
		w.drawn.painted, w.drawn.swipe = w.swipeColor, 0.4
		w.drawn:SetTexture("Track")
	end
end

local items = {}
for order, w in ipairs(client.widgets) do
	if (w.kind == "Texture" or w.kind == "Line" and w.to or w.font) and w:IsVisible() and (w.layer ~= "HIGHLIGHT" or set.hover or w.parent.locked) then
		local alpha, at, whole = 1, w, false
		local cl, cb, cr, ct = 0, 0, client.width, client.height
		while at do
			if not whole then alpha = alpha * at.alpha end
			whole = whole or at.ownAlpha
			if at.clips then
				local l, b, r, t = at:rect()
				cl, cb, cr, ct = math.max(cl, l), math.max(cb, b), math.min(cr, r), math.min(ct, t)
			end
			if set.room and at == client.env.GamepadMainActionBarFrame then alpha = 0 end
			at = at.parent
		end
		-- The game draws nothing for a texture without a picture.
		if alpha > 0.002 and w.painted and not w.painted.clear and (w.kind ~= "Texture" or w.texture) then
			local owner = w.isFrame and w or w.parent
			items[#items + 1] = { w = w, alpha = alpha, clip = { cl, cb, cr, ct },
				z = STRATA[owner.strata] * 1e9 + owner.level * 1e6 + (LAYER[w.layer] or 2) * 1e5 + (w.kind == "FontString" and 5e4 or 0) + ((w.sub or 0) + 8) * 1e3, order = order }
		end
	end
end
table.sort(items, function(a, b)
	if a.z ~= b.z then return a.z < b.z end
	return a.order < b.order
end)

local function escape(text)
	-- The icon of a class in a text, from the same folder as the large ones.
	text = text:gsub("|T[^|]*Classes\\([%w%-]+)[^|:]*:(%d+):%d+|t", function(class, size) return ("\1%s\2%s\3"):format(class, size) end)
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub("|H.-|h(.-)|h", "%1"):gsub("|cff(%x%x%x%x%x%x)", '<span style="color:#%1">'):gsub("|r", "</span>")
		-- A disc in place of the icon of a role.
		:gsub("|T[^|]*Roles[^|]*:(%d+):%d+|t", '<span style="display:inline-block;width:%1px;height:%1px;border-radius:50%%;background:#5BC0A0;vertical-align:middle"></span>')
		:gsub("\1(.-)\2(%d+)\3", "<img src='classes/%1.png' style='width:%2px;height:%2px;vertical-align:middle'>"))
end

local html = { ([[<!doctype html><meta charset=utf-8><style>
@font-face{font-family:R;font-weight:400;src:url(FONTS/Roboto-Regular.ttf)}@font-face{font-family:R;font-weight:500;src:url(FONTS/Roboto-Medium.ttf)}
@font-face{font-family:I;src:url(FONTS/Icons-Outlined.ttf)}@font-face{font-family:F;src:url(FONTS/Icons-Filled.ttf)}
body{margin:0;width:%dpx;height:%dpx;background:linear-gradient(160deg,#6b7d5e,#3c4a55);position:relative;overflow:hidden}
:root{--Track:url("data:image/svg+xml,%%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 256 256'%%3E%%3Ccircle cx='128' cy='128' r='113.5' fill='none' stroke='black' stroke-width='25'/%%3E%%3C/svg%%3E");--Ticked:url("data:image/svg+xml,%%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'%%3E%%3Cmask id='m'%%3E%%3Crect width='64' height='64' fill='white'/%%3E%%3Cpath d='M14 33L26.5 45.5L50 20.5' stroke='black' stroke-width='7' fill='none'/%%3E%%3C/mask%%3E%%3Crect width='64' height='64' rx='7' mask='url(%%23m)'/%%3E%%3C/svg%%3E")}
div{position:absolute;box-sizing:border-box;white-space:pre}</style>]]):format(client.width, client.height) }

if set.world then html[1] = html[1]:gsub("background:linear%-gradient%b()", "background:" .. set.world, 1) end
if set.room then
	local scale = (tonumber(set.height) or 1080) * tonumber(set.room) / 768
	local x, y = client.width / 2, 211 * scale
	local function box(left, bottom, size, color, round)
		html[#html + 1] = ("<div style='left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;background:%s;border:1px solid #0b0d11;border-radius:%s'></div>"):format(x + left * scale, client.height - y - (bottom + size) * scale, size * scale, size * scale, color, round)
	end
	for _, cluster in ipairs({ { 0, 58 }, { -195, 0 }, { 195, 0 }, { 0, -58 } }) do
		for side, middle in ipairs({ -72, 72 }) do
			for _, at in ipairs({ { 0, 25 }, { -42, 0 }, { 42, 0 }, { 0, -25 } }) do
				box(cluster[1] + middle + at[1] - 18, cluster[2] + at[2] - 18, 36, "#2a2d35", side == 1 and "15%" or "50%")
			end
		end
	end
	for _, left in ipairs({ -158, 108 }) do box(left + 2, 100, 45, "#2a2d35", "10%") end
	for _, left in ipairs({ -174, 124 }) do box(left, -139, 50, "#2a2d35", "50%") end
	for _, area in ipairs(T.Pad.Areas()) do
		html[#html + 1] = ("<div style='left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;border:1px dashed #ffd54a'></div>"):format(area[1], client.height - area[4], area[3] - area[1], area[4] - area[2])
	end
end

for _, item in ipairs(items) do
	local w = item.w
	local l, b, r, t = w:rect()
	if w.kind == "Line" then
		local fl, fb, fr, ft = w.on:rect()
		local x, y, dx, dy = (fl + fr) / 2 + w.from[1], (fb + ft) / 2 + w.from[2], w.to[1] - w.from[1], w.to[2] - w.from[2]
		html[#html + 1] = ("<div style='left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%dpx;opacity:%.2f;background:rgb(%d,%d,%d);transform-origin:0 50%%;transform:rotate(%.3frad)'></div>"):format(
			x, client.height - y - w.thickness / 2, math.sqrt(dx * dx + dy * dy), w.thickness, item.alpha, w.painted[1] * 255, w.painted[2] * 255, w.painted[3] * 255, -math.atan2(dy, dx))
	else
	local red, green, blue = Fake.reveal(w.painted[1]), Fake.reveal(w.painted[2]), Fake.reveal(w.painted[3])
	local rgb = ("rgb(%d,%d,%d)"):format(red * 255 + 0.5, green * 255 + 0.5, blue * 255 + 0.5)
	local c = item.clip
	local css = ("left:%.2fpx;top:%.2fpx;width:%.2fpx;height:%.2fpx;opacity:%.3f;clip-path:inset(%.1fpx %.1fpx %.1fpx %.1fpx);"):format(
		l, client.height - t, r - l, t - b, item.alpha, t - c[4], r - c[3], c[2] - b, c[1] - l)
	local text = ""
	if w.kind == "Texture" then
		-- A file of two corners is stretched by the two pixels in its middle.
		local radius = w.slice and (w.slice + (tostring(Fake.reveal(w.texture)):find("Shadow") and 0 or 1)) * w.scale
		w.texture = tostring(Fake.reveal(w.texture))
		local class = w.texture:match("Classes\\([%w%-]+%-%d+)")
		if class then
			text = ("<img src='classes/%s.png' style='width:100%%;height:100%%'>"):format(class)
			rgb = "transparent"
		end
		local faction = w.texture:match("Factions\\(%a+%-%d+)")
		if faction then
			text = ("<img src='factions/%s.png' style='display:block;width:100%%;height:100%%'>"):format(faction)
			rgb = "transparent"
		end
		-- As PNG in a folder beside the page, like the classes.
		local role = w.texture:match("Roles\\(%u+%-%d+)")
		if role then
			text = ("<img src='roles/%s.png' style='display:block;width:100%%;height:100%%%s'>"):format(role, w.gray and ";filter:grayscale(1)" or "")
			rgb = "transparent"
		end
		-- Our quest icons from their drawings, in the color they are given.
		local quest = w.texture:match("Quests\\(%a+)%-%d+")
		if quest then
			local drawing = assert(io.open("Tools/quest-icons/" .. quest .. ".svg")):read("*a")
			css = css .. "mask:url(data:image/svg+xml," .. drawing:gsub("[^%w]", function(c) return ("%%%02X"):format(c:byte()) end) .. ") center/100% 100% no-repeat;"
		end
		-- The game's pictures for empty slots, as PNG in the folder slots beside the page. Without them nothing is drawn.
		local slot = w.texture:match("^bags%-item%-slot%-(%w+)")
		if slot then
			local file = io.open((arg[1]:match("^(.*[/\\])") or "") .. "slots/" .. slot .. ".png")
			if file then
				file:close()
				css = css .. ("background:url(slots/%s.png) center/100%% 100%%,%s!important;background-blend-mode:multiply;mix-blend-mode:plus-lighter;border-radius:14%%;"):format(slot, rgb)
			end
			rgb = "transparent"
		end
		if w.texture:find("Tail") then
			css = css:gsub("clip%-path:[^;]*;", "") .. "clip-path:polygon(0 0,100% 0,55% 88%,50% 93%,45% 88%);"
		end
		if w.texture:find("Flyout%-") then css = css .. ("clip-path:polygon(50%% 15%%,72%% 88%%,28%% 88%%);transform:rotate(%.3frad);"):format(-(w.turn or 0)) end
		if w.texture:find("IconShape") then
			radius = (r - l) * 9 / 64
		end
		local sign = w.texture:match("Menu%-(%a+)")
		if sign then
			-- The small signs of a menu, drawn with letters.
			local letter = ({ Ticked = "&#9745;", Box = "&#9744;", Dot = "&#9673;", Ring = "&#9675;", Arrow = "&#9656;", Line = "&#8213;&#8213;&#8213;&#8213;&#8213;&#8213;&#8213;&#8213;&#8213;" })[sign]
			css = css .. ("color:%s;font:%.1fpx/%.1fpx sans-serif;overflow:hidden;"):format(rgb, t - b, t - b)
			text, rgb = letter or "", "transparent"
			css = css .. "background:none;"
		elseif w.texture:find("Ring") then
			local drawn, line = w.texture:match("Ring(%d+)%-(%d+)")
			css = css .. ("border:%.2fpx solid %s;border-radius:%.1fpx;"):format(math.floor(tonumber(line) * radius / tonumber(drawn) + 0.5), rgb, radius)
		elseif w.texture:find("Shadow") then
			local reach = T.dp(24 * (w.parent.size or 1))
			css = css:gsub("clip%-path:[^;]*;", "") .. ("padding:0;background:none;"):format()
			text = ("<div style='inset:%dpx;background:%s;border-radius:%dpx;box-shadow:0 0 %dpx %s'></div>"):format(reach, rgb, reach, reach, rgb)
		elseif w.texture:find("Dot%-") then
			css = css .. ("box-sizing:border-box;background:%s;border:%.2fpx solid #1f1f1f;border-radius:50%%;"):format(rgb, (r - l) / 10)
		elseif w.texture:find("Circle") or w.mask and w.mask.texture and w.mask.texture:find("Circle") then
			css = css .. "background:" .. rgb .. ";border-radius:50%;"
		else
			local fill = rgb
			if w.gradient then
				local g = w.gradient
				fill = ("linear-gradient(90deg,%s,rgb(%d,%d,%d))"):format(rgb, g[1] * 255, g[2] * 255, g[3] * 255)
			end
			if w.swipe then
				fill = ("conic-gradient(transparent %.1f%%,%s 0)"):format(w.swipe * 100, rgb)
			end
			local cut = w.texture:match("Track") or w.texture:match("Ticked")
			if cut then css = css .. "-webkit-mask:var(--" .. cut .. ") 0 0/100% 100%;" end
			css = css .. ("background:%s;border-radius:%.1fpx;"):format(fill, radius or w.mask and (w.mask.slice and (w.mask.slice + 1) * w.mask.scale or (r - l) * 9 / 64) or 0)
		end
	else
		local icons = w.font:find("Icons")
		local family = icons and (w.font:find("Filled") and "F" or "I") or "R"
		local size, high = w.fontSize, w:lineHeight()
		local lines = w.kind == "EditBox" and { w.text } or Fake.wrap(w, (w.width or 0) > 0 and w.width or nil)
		for i, line in ipairs(lines) do lines[i] = escape(line) end
		text = table.concat(lines, "\n")
		css = css .. (w.justify and "text-align:" .. w.justify:lower() .. ";" or "") .. ("color:%s;font:%d %.2fpx/%.2fpx %s,'Segoe UI','Microsoft YaHei','Malgun Gothic';%s"):format(
			rgb, w.font:find("Medium") and 500 or 400, size, w.kind == "EditBox" and t - b or high, family, w.noWrap and "overflow:hidden;text-overflow:ellipsis;" or "")
		css = css:gsub("clip%-path:inset%(([^)]*)%)", function(values)
			return "clip-path:inset(" .. values .. ")"
		end)
	end
	html[#html + 1] = ("<div style=\"%s\">%s</div>"):format(css, text)
	end
end
local here = io.popen("cd"):read("*l"):gsub("\\", "/"):gsub(" ", "%%20")
local file = assert(io.open(out, "wb"))
file:write((table.concat(html, "\n"):gsub("FONTS", function()
	return "file:///" .. here .. "/Media/Fonts"
end)))
file:close()

-- Text that does not fit its frame is the most common layout mistake, so it is reported.
for _, item in ipairs(items) do
	local w = item.w
	if w.kind == "FontString" and w.parent.isFrame and not w.font:find("Icons") and not w.noWrap then
		local l, b, r, t = w:rect()
		local pl, pb, pr, pt = w.parent:rect()
		local wide = w:GetStringWidth()
		if l < pl - 1 or l + wide > pr + 1 or ((b < pb - 1 or t > pt + 1) and w.style ~= "bodySmall") then
			io.stderr:write(("OUTSIDE \"%s\": text %.0f-%.0f in %.0f-%.0f, vertical %.0f-%.0f in %.0f-%.0f\n"):format(w.text, l, l + wide, pl, pr, b, t, pb, pt))
		end
	end
end
