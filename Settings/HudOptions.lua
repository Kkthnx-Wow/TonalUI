--[[-----------------------------------------------------------------------------
	Options of the pages for the HUD, its cards and castbars, and of move mode.
	hud: the HUD draws itself again when it changes. reload: it needs a reload.
-----------------------------------------------------------------------------]]

local _, T = ...
local L = T.L
local add = T.Options.Register

add({
	key = "hud.opacity",
	type = "range",
	min = 0.6,
	max = 1,
	step = 0.02,
	default = 0.94,
	page = "hud",
	name = L["Card opacity"],
	desc = L["How solid the background of the cards is"],
})
add({ key = "move.grid", type = "toggle", default = true })
add({ key = "move.snap", type = "toggle", default = true })

-- ---------------------------------------------------------------------------
-- Player and target
-- ---------------------------------------------------------------------------

local OWN = L["Turn off to use the game's own frame"]
local HEALTH = { "number", "percent", "both", "none" }
local HEALTH_LABELS = { L["Number"], L["Percent"], L["Both"], L["None"] }

local CLASS = { "badge", "face", "none" }
local CLASS_LABELS = { L["At the portrait"], L["Instead of it"], L["Off"] }

local function toggle(page, key, name, desc, how, default)
	add({ key = key, type = "toggle", default = default ~= false, page = page, name = name, desc = desc, [how] = true })
end

local function choice(page, key, values, labels, name, desc, how, default)
	add({ key = key, type = "choice", values = values, labels = labels, default = default or values[1], page = page, name = name, desc = desc, [how] = true })
end

local function whole(value)
	return ("%d"):format(value)
end

local function slider(page, key, least, most, step, default, name, desc)
	add({ key = key, type = "range", min = least, max = most, step = step, default = default, page = page, name = name, desc = desc, show = whole, late = true, hud = true })
end

toggle("frames", "frame.player", L["Player"], OWN, "reload")
toggle("frames", "frame.target", L["Target"], OWN, "reload")
toggle("frames", "frame.targettarget", L["Target of target"], L["Needs the target card. The game's own only shows when Target is off"], "reload")
toggle("frames", "frame.pet", L["Pet"], L["The game's own only shows when Player is off too"], "reload")
toggle("frames", "frame.focus", L["Focus"], OWN, "reload")
toggle("frames", "frame.portrait", L["Portrait"], L["Shows the face"], "hud")
choice("frames", "frame.class", CLASS, CLASS_LABELS, L["Class icon"], L["Shown for players, next to the portrait or in its place"], "hud")
toggle("frames", "frame.auras", L["Buffs and debuffs"], L["Shown below target and focus"], "hud")
toggle("frames", "frame.totems", L["Totems"], L["For shamans: which ones stand and for how long, above your card"], "hud")
toggle("frames", "frame.mana", L["Mana in a form"], L["For druids: a third bar on your card"], "hud")
toggle("frames", "frame.manaRule", L["Five-second rule"], L["For classes with mana: a mark on your mana bar runs until mana comes back at its full rate"], "hud")
toggle("frames", "frame.threat", L["Threat"], L["In a group: how near you are to drawing the target's attention, or how far ahead of the next when you have it"], "hud")
toggle("frames", "frame.power", L["Power as a number"], L["Adds mana, rage or energy next to its bar"], "hud", false)
choice("frames", "frame.health", HEALTH, HEALTH_LABELS, L["Your health"], L["What the text on your card shows"], "hud")
choice("frames", "frame.healthTarget", HEALTH, HEALTH_LABELS, L["Health of target and focus"], L["What the text on their cards shows"], "hud", "percent")

-- ---------------------------------------------------------------------------
-- Party and raid
-- ---------------------------------------------------------------------------

toggle("groups", "group.party", L["Party"], OWN, "reload")
toggle("groups", "group.raid", L["Raid"], OWN, "reload")
toggle("groups", "boss.on", L["Bosses"], OWN, "reload")
toggle("groups", "group.self", L["Show yourself"], L["Adds your own card to the party"], "hud", false)
toggle("groups", "group.portrait", L["Portrait"], L["Shows the face"], "hud")
choice("groups", "group.class", CLASS, CLASS_LABELS, L["Class icon"], L["On the cards of the party"], "hud")
toggle("groups", "group.role", L["Role icon"], L["Before the name of tanks and healers"], "hud")
toggle("groups", "group.fade", L["Fade when out of range"], L["Dims the cards of members who are too far away"], "hud")
toggle("groups", "group.dispel", L["Color of removable debuffs"], L["Outlines the card in the color of a debuff you can remove"], "hud")
toggle("groups", "group.hots", L["Your heals over time"], L["Shown on the lower edge of the card, for classes that have them"], "hud")
toggle("groups", "group.defensive", L["Big defensives"], L["Shows on the card when a member is strongly protected"], "hud")
toggle("groups", "group.watch", L["Important buffs"], L["Shields, protection from fear and mana regeneration from anyone, for classes that heal"], "hud")
toggle("groups", "group.missing", L["Missing buffs"], L["Outside of fights: who lacks a buff you can cast. For priests, druids and mages"], "hud")
choice("groups", "group.stack", { "down", "side" }, { L["Stacked"], L["Side by side"] }, L["Party layout"], L["How the party cards are lined up"], "hud")
choice("groups", "group.health", HEALTH, HEALTH_LABELS, L["Health in the party"], L["What the text on party cards shows"], "hud")
choice("groups", "group.sort", { "group", "role" }, { L["Group"], L["Role"] }, L["Raid order"], L["What the raid cards are sorted by"], "reload")

toggle("groups", "group.target", L["Outline your target"], L["A light line on the edge of the card of the member you have targeted"], "hud")
toggle("groups", "raid.fit", L["Fit cards to the raid"], L["Larger cards while the raid is small, and no gaps for empty groups"], "hud")
slider("groups", "raid.width", 80, 200, 4, 92, L["Width"], L["Of a raid card"])
slider("groups", "raid.height", 40, 64, 4, 40, L["Height"], L["Of a raid card"])
choice("groups", "raid.flow", { "columns", "rows" }, { L["Columns"], L["Rows"] }, L["Raid layout"], L["How the members of a group are lined up"], "hud")
toggle("groups", "raid.numbers", L["Group numbers"], L["Next to each group, while the raid is sorted by group"], "hud", false)
choice("groups", "raid.power", { "none", "healers", "mana" }, { L["Off"], L["Healers"], L["All with mana"] }, L["Mana in the raid"], L["A line on the card. Anyone without a role counts as a healer if the class can heal"], "hud", "healers")

-- ---------------------------------------------------------------------------
-- Combo points
-- ---------------------------------------------------------------------------

choice("frames", "combo.shape", { "dots", "bars" }, { L["Dots"], L["Long bars"] }, L["Shape"], L["For rogues and druids, also on nameplates"], "hud")
slider("frames", "combo.height", 8, 28, 2, 16, L["Height"], L["Of dots also the width"])
slider("frames", "combo.gap", 2, 12, 1, 6, L["Gap"], L["Between two points"])
toggle("frames", "combo.colors", L["A color for each point"], L["From red to green. Otherwise all have the same"], "hud")
toggle("frames", "combo.shine", L["Glow at five points"], L["Tells you that a finishing move is at its strongest"], "hud")
toggle("frames", "combo.own", L["Separate combo points"], L["Takes them off your card, so you can move them in move mode"], "hud", false)
slider("frames", "combo.width", 120, 480, 4, 216, L["Width"], L["Of all five long bars together"])
-- These need not wait for the end of a fight.
for _, key in ipairs({ "combo.shape", "combo.gap", "combo.colors", "combo.shine" }) do
	T.Options.Get(key).live = true
end

-- ---------------------------------------------------------------------------
-- Castbars
-- ---------------------------------------------------------------------------

toggle("castbars", "cast.player", L["Your castbar"], L["Needs TonalUI's player card. The game's own only shows if it is not locked to the player frame in Edit Mode"], "reload")
toggle("castbars", "cast.target", L["Castbar of the target"], L["Sits above the card"], "reload")
toggle("castbars", "cast.focus", L["Castbar of the focus"], L["Sits above the card"], "reload")
toggle("castbars", "cast.icon", L["Spell icon"], L["Shows the icon of the spell"], "hud")
toggle("castbars", "cast.time", L["Time left"], L["Counts down to the end of the cast"], "hud")
toggle("castbars", "cast.latency", L["Latency"], L["Marks the end of your cast, where you can already start the next one"], "hud")
toggle("castbars", "cast.alert", L["Dangerous casts"], L["A line around the castbar of target and focus: red when it is meant for you while you are in a group or have a pet out, another color when the game calls the spell important"], "hud")

-- ---------------------------------------------------------------------------
-- Action bars
-- ---------------------------------------------------------------------------

toggle("bars", "bars.on", L["TonalUI's action bars"], L["Turn off to use the game's own bars"], "reload")
toggle("bars", "pad.on", L["Controller buttons"], L["Gives the game's controller buttons TonalUI's look"], "reload")
toggle("bars", "pad.colors", L["Colored button signs"], L["Colors the letters or shapes like the buttons of your controller"], "hud", false)

toggle("bars", "bars.keys", L["Key texts"], L["Shows the key in the corner of a button"], "hud")
toggle("bars", "bars.names", L["Macro names"], L["Shows the name of a macro at the bottom"], "hud", false)
toggle("bars", "bars.counts", L["Counts"], L["Shows how many items or charges are left"], "hud")
toggle("bars", "bars.empty", L["Empty slots"], L["Shows places without a spell"], "hud")
toggle("bars", "bars.ranks", L["Old ranks"], L["An arrow on a spell when you know a higher rank that is on none of your bars"], "hud")
toggle("bars", "bars.seconds", L["Seconds on cooldowns"], L["Counts down in the middle of the icon"], "hud")

-- The game keeps these itself, so they are not part of a profile.
-- For an option that is more than on or off, isOn(value) reads it and write(on) gives its new value.
local function gameToggle(page, cvar, name, desc, isOn, write)
	add({ key = "game." .. cvar, type = "toggle", cvar = cvar, default = false, page = page, name = name, desc = desc, isOn = isOn, write = write })
end

gameToggle("bars", "ActionButtonUseKeyDown", L["Cast on key press"], L["Turn off to cast when you let go of the key. An option of the game, for all profiles"])
gameToggle("bars", "lockActionBars", L["Lock the bars"], L["Spells only move while you hold the game's key for it. An option of the game, for all profiles"])

-- ---------------------------------------------------------------------------
-- Nameplates
-- ---------------------------------------------------------------------------

toggle("plates", "plate.on", L["Nameplates"], L["Cards over the units around you. Turn off to use the game's own"], "reload")
gameToggle("plates", "nameplateShowEnemies", L["Enemies"], L["Shows plates over enemies. An option of the game, for all profiles"])
gameToggle("plates", "nameplateShowFriendlyPlayers", L["Friendly players"], L["Shows plates over players on your side. An option of the game, for all profiles"])
gameToggle("plates", "nameplateShowFriendlyNpcs", L["Friendly characters of the game"], L["Shows plates over guards, traders and the like. An option of the game, for all profiles"])
gameToggle("plates", "nameplateShowAll", L["Also outside combat"], L["Shows plates while you are not fighting, too. An option of the game, for all profiles"])
-- One of several switches the game keeps in one value.
add({
	key = "game.nameplateStackingTypes",
	type = "toggle",
	cvar = "nameplateStackingTypes",
	bit = Enum.NamePlateStackType.Enemy,
	default = false,
	page = "plates",
	name = L["Keep enemies apart"],
	desc = L["Moves cards up so that none covers another. An option of the game, for all profiles"],
})
toggle("plates", "plate.names", L["Friends as a name only"], L["Without a card, in the color of their class"], "hud")
choice("plates", "plate.health", HEALTH, HEALTH_LABELS, L["Health"], L["What the text on nameplates shows"], "hud", "percent")
toggle("plates", "plate.guild", L["Guild under the name"], L["For players shown as a name only"], "hud", false)
toggle("plates", "plate.auras", L["Your debuffs"], L["Shown above the card"], "hud")
toggle("plates", "plate.cast", L["Castbar"], L["Shown below the card"], "hud")
toggle("plates", "plate.class", L["Class icon"], L["Beside players"], "hud")
toggle("plates", "plate.quest", L["Quest sign"], L["Beside enemies that one of your quests is about"], "hud")
toggle("plates", "plate.threat", L["Threat outline"], L["In a group: red when an enemy attacks you, or for a tank, when it attacks someone else"], "hud")
toggle("plates", "plate.combo", L["Combo points"], L["For rogues and druids: on the card of your target"], "hud")
slider("plates", "plate.comboHeight", 6, 16, 2, 10, L["Height of combo points"], L["Their look is on the page Player and target"])
toggle("plates", "plate.control", L["Crowd control"], L["Stuns, fears and the like from anyone, left of the card"], "hud")
toggle("plates", "plate.purge", L["Buffs to remove"], L["What you or your group can take off an enemy, above the card"], "hud")
toggle("plates", "plate.castTarget", L["Target of a cast"], L["Shown below the castbar"], "hud")
toggle("plates", "plate.castAlert", L["Dangerous casts"], L["A line around the castbar: red when it is meant for you, another color when the game calls the spell important. Also on bosses"], "hud")
toggle("plates", "plate.threatBar", L["Threat colors"], L["In a group: the health bar is blue when all is well, then yellow, orange and red"], "hud")
toggle("plates", "plate.dim", L["Dim the others"], L["While you have a target"], "hud")
add({
	key = "plate.width",
	type = "range",
	min = 110,
	max = 200,
	step = 10,
	default = 170,
	page = "plates",
	name = L["Width"],
	desc = L["Of the cards over units"],
	show = function(value)
		return ("%d"):format(value)
	end,
	late = true,
	hud = true,
})

local SHOW = { "always", "pointer", "combat" }
local SHOW_LABELS = { L["Always"], L["Under the pointer"], L["In combat"] }

local function plain(value)
	return ("%d"):format(value)
end

-- The search finds these once and not eight times, so only those of bar 1 have a page.
for bar = 1, 8 do
	local id, page = "bar" .. bar, bar == 1 and "bars" or nil
	local function range(key, least, most, step, default, name, desc)
		add({ key = id .. key, type = "range", min = least, max = most, step = step, default = default, page = page, name = name, desc = desc, show = plain, late = true, hud = true })
	end
	if bar > 1 then
		toggle(nil, id .. ".on", L["Use this bar"], L["Turn off what you do not need"], "hud", bar <= 5)
	end
	range(".count", 1, 12, 1, 12, L["Buttons"], L["How many the bar has"])
	range(".columns", 1, 12, 1, bar <= 3 and 12 or 1, L["Buttons per row"], L["1 makes the bar upright"])
	range(".size", 24, 48, 2, 36, L["Button size"], L["The bar grows with its buttons"])
	choice(page, id .. ".show", SHOW, SHOW_LABELS, L["When to show"], L["A faded bar still casts, and the pointer always brings it back"], "hud")
end

choice("bars", "bags.show", { "pointer", "always", "never" }, { L["Under the pointer"], L["Always"], L["Never"] }, L["Bag bar"], L["For changing bags. It also shows while you carry an item. Your bags open from the status bar and with their key"], "hud")

toggle("bars", "xp.on", L["Experience bar"], L["Shows experience, reputation and honor. Turn off to use the game's own"], "reload")
toggle("bars", "xp.text", L["Text on the bar"], L["Shows your level and how far you are"], "hud", false)

-- ---------------------------------------------------------------------------
-- Status bar
-- ---------------------------------------------------------------------------

toggle("status", "status.on", L["Status bar"], L["A bar along the top, with quick settings at its right end. Turn off to use the game's own menu"], "reload")
toggle("status", "status.clock", L["Time"], L["Opens the calendar"], "hud")
toggle("status", "status.date", L["Date"], L["Opens the calendar"], "hud")
toggle("status", "status.zone", L["Place"], L["Opens the world map"], "hud")
toggle("status", "status.coords", L["Coordinates"], L["Where you are on the map. There are none in dungeons"], "hud")
toggle("status", "status.mail", L["Mail"], L["Shows up when you have unread mail"], "hud")
toggle("status", "status.friends", L["Friends"], L["How many of them are online. Point at it for who and where"], "hud")
toggle("status", "status.guild", L["Guild"], L["Members of your guild who are online"], "hud")
toggle("status", "status.money", L["Money"], L["Opens your bags. Point at it for your other characters"], "hud")
toggle("status", "status.messages", L["Messages"], L["Unread whispers, when the conversations window is on. Click to open it"], "hud")
toggle("status", "status.bags", L["Free bag slots"], L["Turns red when fewer than 3 are left"], "hud")
toggle("status", "status.armor", L["Durability"], L["Of your most damaged item. Turns red below 30%"], "hud")
toggle("status", "status.latency", L["Latency"], L["How fast the server answers"], "hud")
toggle("status", "status.fps", L["Frames per second"], L["Turns red below 20"], "hud")
toggle("status", "status.experience", L["Experience"], L["How much of this level is done. Gone at the highest level"], "hud", false)
toggle("status", "status.itemlevel", L["Item level"], L["The average of what you wear"], "hud", false)
toggle("status", "status.ammo", L["Ammunition"], L["What is left of the kind you use. Turns red below 200"], "hud", false)
-- Three lists of ids, see Shell/Order.lua.
add({ key = "status.order", type = "text", default = "", hud = true })
gameToggle("status", "timeMgrUseMilitaryTime", L["24 hours"], L["An option of the game, for all profiles"])
gameToggle("status", "timeMgrUseLocalTime", L["Local time"], L["Turn off for the time of the server. An option of the game, for all profiles"])

-- ---------------------------------------------------------------------------
-- Minimap
-- ---------------------------------------------------------------------------

toggle("minimap", "map.on", L["Minimap card"], L["Turn off to use the game's own minimap"], "reload")
add({
	key = "map.size",
	type = "range",
	min = 140,
	max = 280,
	step = 10,
	default = 200,
	page = "minimap",
	name = L["Size"],
	desc = L["The quest tracker below moves with it"],
	show = plain,
	late = true,
	hud = true,
})
choice("minimap", "map.shape", { "square", "circle" }, { L["Square"], L["Circle"] }, L["Shape"], L["The square shows more of the map"], "hud")
toggle("minimap", "map.coords", L["Coordinates on the map"], L["At the lower edge"], "hud", false)
toggle("minimap", "map.day", L["Day and night"], L["A small sun or moon in a corner of the map"], "hud")
toggle("minimap", "map.tray", L["Collect buttons of addons"], L["Keeps them on a small card that opens from the corner of the map"], "reload")

-- ---------------------------------------------------------------------------
-- Buffs
-- ---------------------------------------------------------------------------

toggle("buffs", "remind.on", L["Show what you lack"], L["Outside of fights, above the castbar. A click casts or uses it"], "hud")
toggle("buffs", "remind.buffs", L["Your own buffs"], L["Armor, aspect, aura, blessing, shield and the like"], "hud")
toggle("buffs", "remind.weapons", L["Weapons"], L["Poisons, imbues, spellstones and firestones. Oils and weapon stones only in dungeons and raids"], "hud")
toggle("buffs", "remind.pet", L["Pet"], L["When it is dead, and for warlocks when it is gone. Hunters without one see it once a fight begins"], "hud")
toggle("buffs", "buffs.on", L["Buffs and debuffs"], L["Beside the minimap. Turn off to use the game's own"], "reload")
add({ key = "buffs.size", type = "range", min = 24, max = 48, step = 2, default = 32, page = "buffs", name = L["Icon size"], desc = L["Waits until combat ends"], show = plain, late = true, hud = true })
add({ key = "buffs.row", type = "range", min = 6, max = 16, step = 1, default = 12, page = "buffs", name = L["Icons per row"], desc = L["Further ones go on the next row"], show = plain, late = true, hud = true })

-- ---------------------------------------------------------------------------
-- Tooltip
-- ---------------------------------------------------------------------------

toggle("tooltip", "tip.on", L["Tooltip"], L["A card for units, items and spells. Turn off to use the game's own"], "reload")
choice("tooltip", "tip.place", { "corner", "pointer" }, { L["Corner"], L["At the pointer"] }, L["Place"], L["The corner can be moved in move mode"], "hud")
toggle("tooltip", "tip.quality", L["Border of items"], L["In the color of their quality, from uncommon up"], "hud")
toggle("tooltip", "tip.target", L["Target"], L["Whom the unit is targeting"], "hud")
toggle("tooltip", "tip.details", L["Details of players"], L["Guild rank, away or busy, and the role in your group"], "hud")
toggle("tooltip", "tip.calm", L["Hide units in combat"], L["Tooltips of items and spells stay. Hold Shift while you point at a unit to see it anyway"], "hud", false)

-- ---------------------------------------------------------------------------
-- Chat
-- ---------------------------------------------------------------------------

toggle("chat", "chat.on", L["Chat card"], L["Turn off to use the game's own chat windows"], "reload")
add({ key = "chat.width", type = "range", min = 300, max = 600, step = 2, default = 374, page = "chat", name = L["Width"], desc = L["Of the first window"], show = plain, late = true, hud = true })
add({ key = "chat.height", type = "range", min = 160, max = 480, step = 4, default = 236, page = "chat", name = L["Height"], desc = L["Of the first window"], show = plain, late = true, hud = true })
toggle("chat", "chat.fade", L["Card only under the pointer"], L["Without it only the messages show"], "hud", false)
local function plainToggle(key, name, desc, default)
	add({ key = key, type = "toggle", default = default, page = "chat", name = name, desc = desc })
end
plainToggle("chat.hover", L["Tooltips on links"], L["Point at an item, spell or quest in chat"], true)
plainToggle("chat.short", L["Short channel names"], L["[2] and [G] in place of the whole name, for new lines"], false)
plainToggle("chat.keep", L["Keep messages"], L["Shows up to 100 earlier lines of each window after a reload or login. They are saved on this computer, whispers too, and anyone who uses it can read them (WTF folder). This counts for all characters with this profile, and each has a file of its own. Lines older than 3 days are deleted when you play the character again, and all of them when you turn this off: at once for this character, for the others when you play them"], false)
plainToggle("chat.arrows", L["Arrow keys bring back what you sent"], L["Without Alt. While you type they no longer turn your character"], false)
plainToggle("chat.mention", L["Mark your name"], L["In color when someone says it in chat"], true)
add({ key = "chat.words", type = "words", default = "", page = "chat", name = L["Your words"], desc = L["Marked like your name. Put spaces or commas between them"] })
plainToggle("chat.mentionSound", L["Sound for your name and words"], L["Also puts a dot on the tab while it is closed"], false)
gameToggle("chat", "showTimestamps", L["Time of messages"], L["An option of the game, for all profiles"], function(value)
	return value ~= nil and value ~= "none"
end, function(on)
	if not on then
		return "none"
	end
	return C_CVar.GetCVarBool("timeMgrUseMilitaryTime") and TIMESTAMP_FORMAT_HHMM_24HR or TIMESTAMP_FORMAT_HHMM_AMPM
end)
-- "0" colors all names, "1" none, and anything else leaves it to each channel.
gameToggle("chat", "chatClassColorOverride", L["Names in class colors"], L["An option of the game, for all profiles"], function(value)
	return value ~= "1"
end, function(on)
	return on and "0" or "1"
end)
toggle("chat", "bubbles.on", L["Speech bubbles"], L["On a card, with our font. In dungeons and raids the game keeps its own"], "reload")

-- ---------------------------------------------------------------------------
-- Notifications
-- ---------------------------------------------------------------------------

toggle("notify", "notify.on", L["Notifications"], L["Cards at the top of the screen, and a list beside quick settings"], "reload")
choice("notify", "notify.place", { "middle", "right" }, { L["Top middle"], L["Top right"] }, L["Where cards show"], L["Below the status bar"], "hud")
add({
	key = "notify.time",
	type = "range",
	min = 3,
	max = 10,
	step = 1,
	default = 5,
	page = "notify",
	name = L["Time on screen"],
	desc = L["Seconds a card stays. It stays longer while the pointer is on it"],
	show = plain,
})
toggle("notify", "notify.toasts", L["The game's toasts"], L["Loot, achievements and the like, in our look and among our cards"], "reload")
local FIGHTS = L["Shows in fights too"]
-- Each kind of notification. They change nothing on the screen.
local function kind(key, name, desc)
	add({ key = key, type = "toggle", default = true, page = "notify", name = name, desc = desc })
end
kind("notify.whisper", L["Whispers"], L["Names and texts that the game hides in fights are left out"])
kind("notify.mail", L["Mail"], L["When new mail arrives"])
kind("notify.ready", L["Ready check"], FIGHTS)
kind("notify.invite", L["Group invite"], FIGHTS)
kind("notify.queue", L["Your group is ready"], FIGHTS)
kind("notify.level", L["Level up"], L["When you reach a new level"])
kind("notify.armor", L["Durability"], L["When an item drops below 30%"])
kind("notify.bags", L["Bag space"], L["When fewer than 3 slots are left, and when the bags are full"])
kind("notify.reload", L["Reload needed"], L["When a change only takes effect after a reload"])
kind("notify.waits", L["Changes after combat"], L["When a change waits for the fight to end"])

-- ---------------------------------------------------------------------------
-- Quest tracker
-- ---------------------------------------------------------------------------

toggle("tracker", "tracker.on", L["Quest tracker"], L["Also for Questie's tracker. Turn off for their own look"], "reload")
toggle("tracker", "tracker.own", L["Our own list"], L["Quests by zone, with bars. With a controller or Questie their list stays"], "reload")
slider("tracker", "tracker.height", 200, 1000, 20, 480, L["Greatest height"], L["Of our own list. What does not fit comes with the mouse wheel"])
toggle("tracker", "tracker.card", L["Card behind it"], L["Without it only the texts show"], "reload")

-- ---------------------------------------------------------------------------
-- The game's windows
-- ---------------------------------------------------------------------------

toggle("windows", "character.on", L["Character window"], L["Your gear and values, and the pages beside them"], "reload")
toggle("windows", "bags.on", L["Bags"], L["One window for each bag, or one for all. Click the picture of a bag to choose"], "reload")
toggle("windows", "bank.on", L["Bank"], L["Your bank, in the look of the bags"], "reload")
toggle("windows", "inspect.on", L["Inspect"], L["Other players' gear, PvP and guild"], "reload")
toggle("windows", "friends.on", L["Friends"], L["Friends, who you ignore, and the raid"], "reload")
toggle("windows", "guild.on", L["Guild and communities"], L["Members, chat and news of your guild"], "reload")
toggle("windows", "spells.on", L["Spells and talents"], L["Your spellbook and your talents"], "reload")
toggle("windows", "professions.on", L["Professions"], L["Your professions and what you can make"], "reload")
toggle("windows", "worldmap.on", L["World map and quest log"], L["The map and the quests beside it"], "reload")
toggle("windows", "talk.on", L["Quests and conversations"], L["When you talk to someone or read something"], "reload")
toggle("windows", "merchant.on", L["Merchant and trade"], L["Buying, selling and trading with players"], "reload")
toggle("windows", "mail.on", L["Mail"], L["Your letters and sending one"], "reload")
toggle("windows", "finder.on", L["Group finder"], L["Looking for a group, listing your own, and who is online"], "reload")
toggle("windows", "gamemenu.on", L["Game menu"], L["What opens with Escape"], "reload")
toggle("windows", "menus.on", L["Menus"], L["What opens with a right-click or drops from a list"], "reload")
toggle("windows", "popups.on", L["Questions"], L["Small windows that ask you something, such as before you destroy an item"], "reload")
toggle("windows", "meter.on", L["Damage meter"], L["The game's own list of damage, healing and interrupts"], "reload")
toggle("windows", "gear.levels", L["Item level on your gear"], L["In the character window, on each piece you wear"], "hud", false)
toggle("windows", "gear.room", L["Home of the race"], L["A faded picture behind the character, also when you inspect others"], "hud")
add({
	key = "worldmap.size",
	type = "range",
	min = 50,
	max = 100,
	step = 5,
	default = 80,
	page = "windows",
	name = L["Size of the large map"],
	desc = L["Drag it by its title. A double click there brings it back to the middle"],
	show = function(value)
		return ("%d%%"):format(value)
	end,
	late = true,
	hud = true,
})
toggle("windows", "worldmap.coords", L["Coordinates on the world map"], L["Where you are, and where the pointer is"], "hud")
toggle("windows", "loot.on", L["Loot and rolls"], L["What you pick up, and rolling for it"], "reload")
toggle("windows", "notices.on", L["Notices on the screen"], L["Errors, names of places, and the bars for breath and fatigue"], "reload")
toggle("windows", "trainer.on", L["Trainers, stable and flights"], L["Learning from a trainer, your pets in the stable, and the flight master"], "reload")
toggle("windows", "auction.on", L["Auction house"], L["Buying, selling and your own auctions"], "reload")
toggle("windows", "tools.on", L["Macros, addons and clock"], L["Also the stopwatch and the window for colors"], "reload")
toggle("windows", "binding.on", L["Binding keys"], L["Pointing at a button to give it a key, and spells on a click"], "reload")
toggle("windows", "dialogs.on", L["Small windows"], L["Splitting a stack, ready checks, roles, petitions, and invitations to battlegrounds, war games and guilds"], "reload")
toggle("windows", "vault.on", L["Guild bank, calendar and channels"], L["Also what an officer sets for the guild"], "reload")
toggle("windows", "legacy.on", L["Legacy and dressing room"], L["Your Legacy, and trying on what you find"], "reload")
toggle("windows", "collections.on", L["Collections"], L["Mounts, pets, toys and appearances you have"], "reload")
toggle("windows", "manager.on", L["Group panel"], L["At the left edge: ready check, roles, countdown and markers"], "reload")
toggle("windows", "chatsettings.on", L["Chat settings"], L["The game's window for tabs, colors and the combat log"], "reload")
toggle("windows", "scoreboard.on", L["Battleground scores"], L["The scores during a battleground and at its end"], "reload")
toggle("windows", "toasts.on", L["Announcements"], L["Large words such as a new level, the bonus roll, and friends who look for a group"], "reload")
toggle("windows", "films.on", L["Films"], L["The question before a film ends"], "reload")
toggle("windows", "recruit.on", L["Recruit a friend"], L["Its rewards, and the link for a friend"], "reload")
toggle("windows", "cooldowns.on", L["Cooldowns and countdowns"], L["The game's own display of cooldowns, its settings and the bar before a match"], "reload")
toggle("windows", "help.on", L["Help window"], L["The game's support window and its notes"], "reload")
toggle("windows", "layerweaver.on", L["LayerWeaver"], L["The window, small bar and minimap button of the addon LayerWeaver"], "reload")
toggle("windows", "callboard.on", L["Callboard"], L["The window of the addon Callboard and its tab at the group finder"], "reload")
toggle("windows", "editmode.on", L["Edit Mode"], L["The game's window for placing its parts, and the boxes over them"], "reload")
toggle("windows", "settings.on", L["Game settings"], L["The game's own window for its options and keys"], "reload")

-- ---------------------------------------------------------------------------
-- What TonalUI does by itself
-- ---------------------------------------------------------------------------

toggle("helpers", "auto.repair", L["Repair your gear"], L["At a merchant who can, with your own money. Hold Shift to skip it once"], "live", false)
toggle("helpers", "auto.junk", L["Sell gray items"], L["At any merchant. The last 12 can be bought back. Hold Shift to skip it once"], "live", false)
toggle("helpers", "auto.invite", L["Accept invitations"], L["From friends and your guild, while you are not in a group or a queue"], "live", false)
toggle("helpers", "auto.revive", L["Accept resurrections"], L["From your group, without resurrection sickness, and once whoever offers it is out of the fight"], "live", false)
toggle("helpers", "auto.summon", L["Accept summons"], L["After 5 seconds, so that you can still say no"], "live", false)
toggle("helpers", "auto.accept", L["Accept quests"], L["Not escorts or quests that start a fight, nor shared, daily or repeatable ones, those far below your level, or those that turn on PvP. Hold Shift to read one first"], "live", false)
toggle("helpers", "auto.finish", L["Hand in quests"], L["When there is no reward to choose and no money to pay. Hold Shift to skip it once"], "live", false)
toggle("helpers", "flight.on", L["Flight time"], L["A card with the time left while you fly, and the time on the flight map. Each route is measured the first time you take it"], "reload")
toggle("helpers", "auto.quiet", L["Hide errors in combat"], L["The red lines about rage, range and the like. Notifications still tell when your bags are full"], "live", false)
