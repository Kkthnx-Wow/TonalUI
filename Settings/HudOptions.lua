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

toggle("frames", "frame.player", L["Player"], OWN, "reload")
toggle("frames", "frame.target", L["Target"], OWN, "reload")
toggle("frames", "frame.targettarget", L["Target of target"], L["Needs the target card. The game's own only shows when Target is off"], "reload")
toggle("frames", "frame.pet", L["Pet"], L["The game's own only shows when Player is off too"], "reload")
toggle("frames", "frame.focus", L["Focus"], OWN, "reload")
toggle("frames", "frame.portrait", L["Portrait"], L["Shows the face"], "hud")
choice("frames", "frame.class", CLASS, CLASS_LABELS, L["Class icon"], L["Shown for players, next to the portrait or in its place"], "hud")
choice("frames", "class.style", { "color", "white" }, { L["Colorful"], L["In the class color"] }, L["Look of class icons"], L["For your cards, the party and nameplates"], "hud")
toggle("frames", "frame.auras", L["Buffs and debuffs"], L["Shown below target and focus"], "hud")
toggle("frames", "frame.power", L["Power as a number"], L["Adds mana, rage or energy next to its bar"], "hud", false)
choice("frames", "frame.health", HEALTH, HEALTH_LABELS, L["Your health"], L["What the text on your card shows"], "hud")
choice("frames", "frame.healthTarget", HEALTH, HEALTH_LABELS, L["Health of target and focus"], L["What the text on their cards shows"], "hud", "percent")

-- ---------------------------------------------------------------------------
-- Party and raid
-- ---------------------------------------------------------------------------

toggle("groups", "group.party", L["Party"], OWN, "reload")
toggle("groups", "group.raid", L["Raid"], OWN, "reload")
toggle("groups", "group.self", L["Show yourself"], L["Adds your own card to the party"], "hud", false)
toggle("groups", "group.portrait", L["Portrait"], L["Shows the face"], "hud")
choice("groups", "group.class", CLASS, CLASS_LABELS, L["Class icon"], L["On the cards of the party"], "hud")
toggle("groups", "group.fade", L["Fade when out of range"], L["Dims the cards of members who are too far away"], "hud")
choice("groups", "group.stack", { "down", "side" }, { L["Stacked"], L["Side by side"] }, L["Party layout"], L["How the party cards are lined up"], "hud")
choice("groups", "group.health", HEALTH, HEALTH_LABELS, L["Health in the party"], L["What the text on party cards shows"], "hud")
choice("groups", "group.sort", { "group", "role" }, { L["Group"], L["Role"] }, L["Raid order"], L["What the raid cards are sorted by"], "reload")

-- ---------------------------------------------------------------------------
-- Castbars
-- ---------------------------------------------------------------------------

toggle("castbars", "cast.player", L["Your castbar"], L["Needs TonalUI's player card. The game's own only shows if it is not locked to the player frame in Edit Mode"], "reload")
toggle("castbars", "cast.target", L["Castbar of the target"], L["Sits above the card"], "reload")
toggle("castbars", "cast.focus", L["Castbar of the focus"], L["Sits above the card"], "reload")
toggle("castbars", "cast.icon", L["Spell icon"], L["Shows the icon of the spell"], "hud")
toggle("castbars", "cast.time", L["Time left"], L["Counts down to the end of the cast"], "hud")
toggle("castbars", "cast.latency", L["Latency"], L["Marks the end of your cast, where you can already start the next one"], "hud")

-- ---------------------------------------------------------------------------
-- Action bars
-- ---------------------------------------------------------------------------

toggle("bars", "bars.on", L["TonalUI's action bars"], L["Turn off to use the game's own bars"], "reload")

toggle("bars", "bars.keys", L["Key texts"], L["Shows the key in the corner of a button"], "hud")
toggle("bars", "bars.names", L["Macro names"], L["Shows the name of a macro at the bottom"], "hud", false)
toggle("bars", "bars.counts", L["Counts"], L["Shows how many items or charges are left"], "hud")
toggle("bars", "bars.empty", L["Empty slots"], L["Shows places without a spell"], "hud")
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
gameToggle("plates", "nameplateShowEnemies", L["Enemies"], L["An option of the game, for all profiles"])
gameToggle("plates", "nameplateShowFriendlyPlayers", L["Friendly players"], L["An option of the game, for all profiles"])
gameToggle("plates", "nameplateShowFriendlyNpcs", L["Friendly characters of the game"], L["An option of the game, for all profiles"])
gameToggle("plates", "nameplateShowAll", L["Also outside combat"], L["An option of the game, for all profiles"])
toggle("plates", "plate.names", L["Friends as a name only"], L["Without a card, in the color of their class"], "hud")
choice("plates", "plate.health", HEALTH, HEALTH_LABELS, L["Health"], L["What the text on nameplates shows"], "hud", "percent")
toggle("plates", "plate.guild", L["Guild under the name"], L["For players shown as a name only"], "hud", false)
toggle("plates", "plate.auras", L["Your debuffs"], L["Shown above the card"], "hud")
toggle("plates", "plate.cast", L["Castbar"], L["Shown below the card"], "hud")
toggle("plates", "plate.class", L["Class icon"], L["Beside players"], "hud")
toggle("plates", "plate.threat", L["Threat outline"], L["In a group: red when an enemy attacks you, or for a tank, when it attacks someone else"], "hud")
toggle("plates", "plate.dim", L["Dim the others"], L["While you have a target"], "hud")
add({
	key = "plate.width",
	type = "range",
	min = 110,
	max = 200,
	step = 10,
	default = 150,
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

toggle("bars", "xp.on", L["Experience bar"], L["Experience, reputation and honor below bar 1. Turn off to use the game's own"], "reload")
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
toggle("minimap", "map.tray", L["Collect buttons of addons"], L["Keeps them on a small card that opens from the corner of the map"], "reload")

-- ---------------------------------------------------------------------------
-- Buffs
-- ---------------------------------------------------------------------------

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
toggle("tooltip", "tip.calm", L["Hide units in combat"], L["Tooltips of items and spells stay"], "hud", false)

-- ---------------------------------------------------------------------------
-- Chat
-- ---------------------------------------------------------------------------

toggle("chat", "chat.on", L["Chat card"], L["Turn off to use the game's own chat windows"], "reload")
add({ key = "chat.width", type = "range", min = 300, max = 600, step = 2, default = 374, page = "chat", name = L["Width"], desc = L["Of the first window"], show = plain, late = true, hud = true })
add({ key = "chat.height", type = "range", min = 160, max = 480, step = 4, default = 236, page = "chat", name = L["Height"], desc = L["Of the first window"], show = plain, late = true, hud = true })
toggle("chat", "chat.fade", L["Card only under the pointer"], L["Without it only the messages show"], "hud", false)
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
toggle("chat", "bubbles.on", L["Speech bubbles"], L["On a card, with our font. Inside dungeons the game keeps its own"], "reload")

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

toggle("tracker", "tracker.on", L["Quest tracker"], L["Turn off for the look of the game"], "reload")
toggle("tracker", "tracker.card", L["Card behind it"], L["Without it only the texts show"], "reload")

-- ---------------------------------------------------------------------------
-- The game's windows
-- ---------------------------------------------------------------------------

toggle("windows", "character.on", L["Character window"], L["Your gear and values, and the pages beside them"], "reload")
toggle("windows", "bags.on", L["Bags"], L["One window for each bag, or one for all. Click the picture of a bag to choose"], "reload")
toggle("windows", "bank.on", L["Bank"], L["Your bank, in the look of the bags"], "reload")
toggle("windows", "inspect.on", L["Inspect"], L["Other players' gear, PvP and guild"], "reload")
toggle("windows", "gamemenu.on", L["Game menu"], L["What opens with Escape"], "reload")
