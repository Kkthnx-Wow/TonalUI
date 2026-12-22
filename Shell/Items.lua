--[[-----------------------------------------------------------------------------
	What the status bar can show. An item has:
	id, side (unless the player moved it), icon, events, and every (seconds) when no event tells of a change
	read() -> text and a color role, or nothing while there is nothing to show
	tell(tooltip), or people(): what the card of PeopleCard.lua shows, and refresh() before it opens
	press (names of the game's buttons that a click presses)
-----------------------------------------------------------------------------]]

local _, T = ...

local L, Shell = T.L, T.Shell
local ipairs, pairs, floor, min, max, sort = ipairs, pairs, math.floor, math.min, math.max, table.sort
local issecretvalue, GetMoney, GetNetStats, GetFramerate = issecretvalue, GetMoney, GetNetStats, GetFramerate
local UnitXP, UnitXPMax, GetXPExhaustion, GetAverageItemLevel = UnitXP, UnitXPMax, GetXPExhaustion, GetAverageItemLevel
local GetInventoryItemID, GetInventoryItemCount = GetInventoryItemID, GetInventoryItemCount
local C_Map, C_Container = C_Map, C_Container

-- In the tooltips.
local MOST = 12
local GRAY = 0.6

local Items = {}
Shell.Items = Items

local function add(item)
	Items[#Items + 1] = item
end

-- What a line is about, in gray, and what it says, in white.
local function pair(tip, words, value)
	local r, g, b = T.Theme.Color("onNightVariant")
	tip:AddDoubleLine(words, value, r, g, b, 1, 1, 1)
end

local function hint(tip, words)
	tip:AddLine(words, GRAY, GRAY, GRAY)
end

-- ---------------------------------------------------------------------------
-- Time and date
-- ---------------------------------------------------------------------------

-- The words come from the game, so they are in its language.
function Shell.Date()
	local now
	if GetCVarBool("timeMgrUseLocalTime") then
		local here = date("*t")
		now = { weekday = here.wday, month = here.month, monthDay = here.day }
	else
		now = C_DateAndTime.GetCurrentCalendarTime()
	end
	return (L["{weekday}, {day} {month}"]:gsub("{(%a+)}", {
		weekday = CALENDAR_WEEKDAY_NAMES[now.weekday],
		day = now.monthDay,
		month = CALENDAR_FULLDATE_MONTH_NAMES[now.month],
	}))
end

local function tellTime(tip)
	tip:AddLine(Shell.Date(), 1, 1, 1)
	pair(tip, L["Local time"], (GameTime_GetLocalTime(true)))
	pair(tip, L["Server time"], (GameTime_GetGameTime(true)))
	hint(tip, L["Click for the calendar"])
end

add({
	id = "clock",
	side = "left",
	strong = true,
	every = 2,
	-- Follows the game's own options for 24 hours and local time.
	read = function()
		return (GameTime_GetTime(true))
	end,
	tell = tellTime,
	press = "GameTimeFrame",
})

add({
	id = "date",
	side = "left",
	every = 30,
	read = Shell.Date,
	tell = tellTime,
	press = "GameTimeFrame",
})

-- ---------------------------------------------------------------------------
-- Place
-- ---------------------------------------------------------------------------

add({
	id = "zone",
	side = "left",
	strong = true,
	icon = "location_on",
	events = { "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" },
	read = function()
		local zone = GetMinimapZoneText()
		return zone ~= "" and zone or nil
	end,
	tell = function(tip)
		local zone, part = GetZoneText(), GetSubZoneText()
		tip:AddLine(zone, 1, 1, 1)
		if part ~= "" and part ~= zone then
			tip:AddLine(part)
		end
		local kind, _, faction = C_PvP.GetZonePVPInfo()
		if kind == "sanctuary" then
			tip:AddLine(SANCTUARY_TERRITORY, 0.41, 0.8, 0.94)
		elseif kind == "arena" then
			tip:AddLine(FREE_FOR_ALL_TERRITORY, 1, 0.1, 0.1)
		elseif (kind == "friendly" or kind == "hostile") and faction and faction ~= "" then
			local friendly = kind == "friendly"
			tip:AddLine(FACTION_CONTROLLED_TERRITORY:format(faction), friendly and 0.1 or 1, friendly and 1 or 0.1, 0.1)
		elseif kind == "contested" then
			tip:AddLine(CONTESTED_TERRITORY, 1, 0.7, 0)
		elseif kind == "combat" then
			tip:AddLine(COMBAT_ZONE, 1, 0.1, 0.1)
		end
		hint(tip, L["Click for the world map"])
	end,
	press = function()
		return _G.MinimapCluster.ZoneTextButton
	end,
})

-- The game gives none in dungeons.
function Shell.Coordinates()
	local map = C_Map.GetBestMapForUnit("player")
	local place = map and C_Map.GetPlayerMapPosition(map, "player")
	if place then
		local x, y = place:GetXY()
		if not issecretvalue(x) and x > 0 and y > 0 then
			return ("%.1f, %.1f"):format(x * 100, y * 100)
		end
	end
end

add({
	id = "coords",
	side = "left",
	every = 0.5,
	-- As wide as it can get, so that nothing moves while walking.
	widest = "88.8, 88.8",
	read = Shell.Coordinates,
})

-- ---------------------------------------------------------------------------
-- Mail, friends and guild
-- ---------------------------------------------------------------------------

add({
	id = "mail",
	side = "right",
	icon = "mail",
	filled = true,
	role = "primary",
	events = { "UPDATE_PENDING_MAIL", "PLAYER_ENTERING_WORLD" },
	read = function()
		return HasNewMail() and "" or nil
	end,
	tell = function(tip)
		local senders = { GetLatestThreeSenders() }
		tip:AddLine(#senders > 0 and L["Unread mail from"] or L["You have unread mail"], 1, 1, 1)
		for _, name in ipairs(senders) do
			tip:AddLine(name)
		end
	end,
})

local function more(tip, count)
	if count > MOST then
		hint(tip, L["and %s more"]:format(count - MOST))
	end
end

-- What the card below the item shows: friends in this game first, then the others.
local function friends()
	local here, away = { title = L["In this game"] }, { title = L["Elsewhere"] }
	for _, person in ipairs(T.People.Friends()) do
		local list = person.here and here or away
		list[#list + 1] = person
	end
	if #here == 0 or #away == 0 then
		here.title, away.title = nil, nil
	end
	return { title = L["Friends online"], count = #here + #away, groups = { here, away } }
end

add({
	id = "friends",
	side = "right",
	icon = "group",
	filled = true,
	events = { "FRIENDLIST_UPDATE", "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE", "BN_FRIEND_INFO_CHANGED", "PLAYER_ENTERING_WORLD" },
	read = function()
		return ("%d"):format(T.People.CountFriends())
	end,
	people = friends,
	press = "QuickJoinToastButton",
})

local function guild()
	local name, motd = GetGuildInfo("player"), C_GuildInfo.GetMOTD and C_GuildInfo.GetMOTD()
	local list = T.People.Guild()
	return {
		title = name and not issecretvalue(name) and name or L["Guild"],
		count = max(#list, T.People.CountGuild()),
		note = motd and not issecretvalue(motd) and motd ~= "" and motd or nil,
		groups = { list },
	}
end

add({
	id = "guild",
	side = "right",
	icon = "groups",
	filled = true,
	events = { "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "CLUB_MEMBER_PRESENCE_UPDATED", "CLUB_MEMBERS_UPDATED", "PLAYER_ENTERING_WORLD" },
	read = function()
		if IsInGuild() then
			return ("%d"):format(T.People.CountGuild())
		end
	end,
	-- The game asks the server at most every few seconds.
	refresh = function()
		C_GuildInfo.GuildRoster()
	end,
	people = guild,
	press = "GuildMicroButton",
})

-- ---------------------------------------------------------------------------
-- Money and bags
-- ---------------------------------------------------------------------------

local function short(copper)
	local gold, silver = floor(copper / 10000), floor(copper / 100) % 100
	if gold >= 1000 then
		return BreakUpLargeNumbers(gold) .. GOLD_AMOUNT_SYMBOL
	elseif gold > 0 then
		return gold .. GOLD_AMOUNT_SYMBOL .. " " .. silver .. SILVER_AMOUNT_SYMBOL
	elseif silver > 0 then
		return silver .. SILVER_AMOUNT_SYMBOL .. " " .. copper % 100 .. COPPER_AMOUNT_SYMBOL
	end
	return copper .. COPPER_AMOUNT_SYMBOL
end

local started

add({
	id = "money",
	side = "right",
	icon = "paid",
	filled = true,
	events = { "PLAYER_MONEY", "PLAYER_ENTERING_WORLD" },
	read = function()
		local now = GetMoney()
		started = started or now
		local purse, me = T.Settings.Purse()
		purse[me] = now
		return short(now)
	end,
	tell = function(tip)
		local now = GetMoney()
		local change = now - (started or now)
		tip:AddLine(L["Money"], 1, 1, 1)
		pair(tip, L["This session"], (change < 0 and "-" or "+") .. T.Coins.Text(change < 0 and -change or change))
		tip:AddLine(" ")
		local purse = T.Settings.Purse()
		local names, total = {}, 0
		for name, copper in pairs(purse) do
			names[#names + 1] = name
			total = total + copper
		end
		sort(names, function(a, b)
			if purse[a] ~= purse[b] then
				return purse[a] > purse[b]
			end
			return a < b
		end)
		for i = 1, min(MOST, #names) do
			pair(tip, names[i], T.Coins.Text(purse[names[i]]))
		end
		more(tip, #names)
		if #names > 1 then
			tip:AddDoubleLine(L["Together"], T.Coins.Text(total), 1, 1, 1, 1, 1, 1)
		end
		hint(tip, L["Click for your bags"])
	end,
	press = "MainMenuBarBackpackButton",
})

-- Free and all slots. Bags for one kind of thing, such as ammunition, do not count.
local function slots()
	local free, all = 0, 0
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		local empty, kind = C_Container.GetContainerNumFreeSlots(bag)
		if empty and (not kind or kind == 0) then
			free, all = free + empty, all + C_Container.GetContainerNumSlots(bag)
		end
	end
	return free, all
end
Shell.FreeSlots = slots

-- Unread whispers in Messages. Only the picture while there are none.
add({
	id = "messages",
	side = "right",
	icon = "chat",
	filled = true,
	every = 1,
	read = function()
		local M = T.Messages
		if not (M and M.IsOn()) then
			return nil
		end
		local unread = M.Window.Unread()
		if unread == 0 then
			return ""
		end
		return ("%d"):format(unread), "primary"
	end,
	tell = function(tip)
		local unread = T.Messages.Window.Unread()
		tip:AddDoubleLine(L["Unread whispers"], ("%d"):format(unread), 1, 1, 1, 1, 1, 1)
		hint(tip, L["Click for your conversations"])
	end,
	press = "TonalUIMessagesButton",
})

add({
	id = "bags",
	side = "right",
	icon = "backpack",
	filled = true,
	events = { "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD" },
	read = function()
		local free = slots()
		return ("%d"):format(free), free < 3 and "danger" or nil
	end,
	tell = function(tip)
		local free, all = slots()
		tip:AddDoubleLine(L["Free bag slots"], ("%d / %d"):format(free, all), 1, 1, 1, 1, 1, 1)
		hint(tip, L["Click for your bags"])
	end,
	press = "MainMenuBarBackpackButton",
})

-- ---------------------------------------------------------------------------
-- Durability
-- ---------------------------------------------------------------------------

local LAST_SLOT = 18

-- Calls fn(slot, share) for everything worn that can break.
local function worn(fn)
	for slot = 1, LAST_SLOT do
		local now, most = GetInventoryItemDurability(slot)
		if now and most and most > 0 then
			fn(slot, now / most)
		end
	end
end

local lowest
local function keepLowest(_, share)
	if not lowest or share < lowest then
		lowest = share
	end
end

-- The share of the most damaged worn item, or nil when nothing can break.
function Shell.Worst()
	lowest = nil
	if GetInventoryItemDurability then
		worn(keepLowest)
	end
	return lowest
end

-- Blizzard's code on this client does not use the function, so it may go.
if GetInventoryItemDurability then
	add({
		id = "armor",
		side = "right",
		icon = "shield",
		filled = true,
		events = { "UPDATE_INVENTORY_DURABILITY", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD" },
		read = function()
			lowest = nil
			worn(keepLowest)
			if lowest then
				return floor(lowest * 100 + 0.5) .. "%", lowest < 0.3 and "danger" or nil
			end
		end,
		tell = function(tip)
			tip:AddLine(L["Durability"], 1, 1, 1)
			local whole = true
			worn(function(slot, share)
				if share < 1 then
					whole = false
					tip:AddDoubleLine(GetInventoryItemLink("player", slot) or "?", floor(share * 100 + 0.5) .. "%", nil, nil, nil, 1, share < 0.3 and 0.3 or 1, share < 0.3 and 0.3 or 1)
				end
			end)
			if whole then
				tip:AddLine(L["Nothing is damaged"])
			end
			hint(tip, L["Click for your character"])
		end,
		press = "CharacterMicroButton",
	})
end

-- ---------------------------------------------------------------------------
-- The character. These are off until someone wants them.
-- ---------------------------------------------------------------------------

add({
	id = "experience",
	side = "left",
	icon = "star",
	filled = true,
	events = { "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION", "PLAYER_ENTERING_WORLD" },
	read = function()
		if GameRulesUtil.CanShowExperienceBar() then
			local now, most = UnitXP("player"), UnitXPMax("player")
			if not issecretvalue(now) and most > 0 then
				return ("%.1f%%"):format(floor(now / most * 1000) / 10)
			end
		end
	end,
	tell = function(tip)
		local now, most, rested = UnitXP("player"), UnitXPMax("player"), GetXPExhaustion() or 0
		tip:AddLine(L["Experience"], 1, 1, 1)
		pair(tip, L["Level %s"]:format(UnitLevel("player")), ("%s / %s"):format(BreakUpLargeNumbers(now), BreakUpLargeNumbers(most)))
		pair(tip, L["To the next level"], BreakUpLargeNumbers(most - now))
		if rested > 0 then
			pair(tip, L["Rested"], BreakUpLargeNumbers(rested))
		end
	end,
})

add({
	id = "itemlevel",
	side = "right",
	icon = "checkroom",
	filled = true,
	events = { "PLAYER_EQUIPMENT_CHANGED", "PLAYER_AVG_ITEM_LEVEL_UPDATE", "PLAYER_ENTERING_WORLD" },
	read = function()
		local _, worn = GetAverageItemLevel()
		if worn and not issecretvalue(worn) and worn > 0 then
			return ("%.1f"):format(worn)
		end
	end,
	tell = function(tip)
		local all, worn = GetAverageItemLevel()
		tip:AddLine(L["Item level"], 1, 1, 1)
		pair(tip, L["Worn"], ("%.1f"):format(worn))
		pair(tip, L["With the best from your bags"], ("%.1f"):format(all))
		hint(tip, L["Click for your character"])
	end,
	press = "CharacterMicroButton",
})

add({
	id = "ammo",
	side = "right",
	icon = "location_searching",
	events = { "UNIT_INVENTORY_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD" },
	read = function()
		if GetInventoryItemID("player", INVSLOT_AMMO) then
			local count = GetInventoryItemCount("player", INVSLOT_AMMO)
			return ("%d"):format(count), count < 200 and "danger" or nil
		end
	end,
	tell = function(tip)
		tip:AddDoubleLine(GetInventoryItemLink("player", INVSLOT_AMMO) or L["Ammunition"], ("%d"):format(GetInventoryItemCount("player", INVSLOT_AMMO)), 1, 1, 1, 1, 1, 1)
		hint(tip, L["Click for your character"])
	end,
	press = "CharacterMicroButton",
})

-- ---------------------------------------------------------------------------
-- Connection
-- ---------------------------------------------------------------------------

add({
	id = "latency",
	side = "right",
	icon = "wifi",
	every = 10,
	read = function()
		local _, _, _, world = GetNetStats()
		return L["%s ms"]:format(world), world > 300 and "danger" or nil
	end,
	tell = function(tip)
		local _, _, home, world = GetNetStats()
		tip:AddLine(L["Connection"], 1, 1, 1)
		pair(tip, L["Home"], L["%s ms"]:format(home))
		pair(tip, L["World"], L["%s ms"]:format(world))
		pair(tip, L["Frames per second"], floor(GetFramerate() + 0.5))
	end,
})

add({
	id = "fps",
	side = "right",
	icon = "monitoring",
	every = 1,
	read = function()
		local rate = floor(GetFramerate() + 0.5)
		return L["%s fps"]:format(rate), rate < 20 and "danger" or nil
	end,
	tell = function(tip)
		tip:AddLine(L["Frames per second"], 1, 1, 1)
		hint(tip, L["Turns red below 20"])
	end,
})
