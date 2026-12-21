--[[-----------------------------------------------------------------------------
	What the status bar can show. An item has:
	id, side, icon, events, and every (seconds) when no event tells of a change
	read() -> text and a color role, or nothing while there is nothing to show
	tell(tooltip), press and pressRight (names of the game's buttons that a click presses)
-----------------------------------------------------------------------------]]

local _, T = ...

local L, Shell = T.L, T.Shell
local ipairs, pairs, floor, min, max, sort, select = ipairs, pairs, math.floor, math.min, math.max, table.sort, select
local issecretvalue, GetMoney, GetNetStats, GetFramerate = issecretvalue, GetMoney, GetNetStats, GetFramerate
local C_Map, C_Container = C_Map, C_Container

-- In the tooltips.
local MOST = 12
local GRAY = 0.6

local Items = {}
Shell.Items = Items

local function add(item)
	Items[#Items + 1] = item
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
	tip:AddDoubleLine(L["Local time"], (GameTime_GetLocalTime(true)))
	tip:AddDoubleLine(L["Server time"], (GameTime_GetGameTime(true)))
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
-- Mail and people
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

-- A number the addon may read, or 0. The game hides some while chat is locked.
local function open(value)
	return value and not issecretvalue(value) and value or 0
end

-- A text the addon may show, or nil.
local function word(value)
	if value == nil or issecretvalue(value) or value == "" then
		return nil
	end
	return value
end

local function yes(value)
	return value ~= nil and not issecretvalue(value) and value and true or false
end

-- The game's colors of the classes: they are data of the game, not of our theme.
local function painted(name, class)
	local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if not color or issecretvalue(color.r) then
		return name
	end
	return ("|cff%02x%02x%02x%s|r"):format(floor(color.r * 255 + 0.5), floor(color.g * 255 + 0.5), floor(color.b * 255 + 0.5), name)
end

local GRAY_CODE = "|cff999999"

-- Name, level in gray, and a note when someone is away or busy.
local function person(name, class, level, away, busy)
	local text = painted(name, class)
	if level and level > 0 then
		text = text .. " " .. GRAY_CODE .. level .. "|r"
	end
	if busy then
		text = text .. " " .. GRAY_CODE .. L["Busy"] .. "|r"
	elseif away then
		text = text .. " " .. GRAY_CODE .. L["Away"] .. "|r"
	end
	return text
end

local function grayLine(tip, left, right)
	tip:AddDoubleLine(left, right or "", 1, 1, 1, GRAY, GRAY, GRAY)
end

-- Friends that are online.
local function countFriends()
	local count = open((select(2, BNGetNumFriends())))
	if C_FriendList.IsLegacyFriendSystemEnabled() then
		count = count + open(C_FriendList.GetNumOnlineFriends())
	end
	return count
end

local function countGuild()
	if not IsInGuild() then
		return 0
	end
	-- One of them is the player.
	return max(0, open((select(2, GetNumGuildMembers()))) - 1)
end

local function more(tip, count, shown)
	shown = shown or MOST
	if count > shown then
		hint(tip, L["and %s more"]:format(count - shown))
	end
end

-- The localized names of classes in the old friend list, back to the game's file names.
local function classFile(localized)
	if not localized then
		return nil
	end
	for file, name in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do
		if name == localized then
			return file
		end
	end
	for file, name in pairs(LOCALIZED_CLASS_NAMES_FEMALE or {}) do
		if name == localized then
			return file
		end
	end
end

-- What a Battle.net friend does outside this game.
local function elsewhere(game)
	local program = word(game.clientProgram)
	if program == BNET_CLIENT_APP or program == "BSAp" then
		return L["Battle.net app"]
	end
	return word(game.richPresence) or program or ""
end

-- Two lists: friends in this game, with class, level and zone, and those elsewhere.
local function gatherFriends()
	local here, away = {}, {}
	for i = 1, open((BNGetNumFriends())) do
		local friend = C_BattleNet.GetFriendAccountInfo(i)
		local game = friend and friend.gameAccountInfo
		if game and yes(game.isOnline) then
			local account = word(friend.accountName) or "?"
			local playing = word(game.clientProgram) == BNET_CLIENT_WOW and WOW_PROJECT_ID and game.wowProjectID == WOW_PROJECT_ID
			local character = word(game.characterName)
			if playing and character then
				here[#here + 1] = {
					left = person(character, word(game.classFilename), game.characterLevel, yes(friend.isAFK) or yes(game.isGameAFK), yes(friend.isDND) or yes(game.isGameBusy)),
					right = word(game.areaName) or account,
					sort = character,
				}
			else
				away[#away + 1] = { left = account, right = elsewhere(game), sort = account }
			end
		end
	end
	if C_FriendList.IsLegacyFriendSystemEnabled() then
		for i = 1, open(C_FriendList.GetNumOnlineFriends()) do
			local friend = C_FriendList.GetFriendInfoByIndex(i)
			local name = friend and word(friend.name)
			if name then
				here[#here + 1] = {
					left = person(name, classFile(word(friend.className)), friend.level, yes(friend.afk), yes(friend.dnd)),
					right = word(friend.area) or "",
					sort = name,
				}
			end
		end
	end
	local function byName(a, b)
		return a.sort < b.sort
	end
	sort(here, byName)
	sort(away, byName)
	return here, away
end

local function tellFriends(tip)
	local here, away = gatherFriends()
	local count = #here + #away
	tip:AddDoubleLine(L["Friends online"], count, 1, 1, 1, 1, 1, 1)
	if count == 0 then
		hint(tip, L["No one is online"])
	end
	local shown = 0
	for _, list in ipairs({ here, away }) do
		if list[1] and shown < MOST then
			if #here > 0 and #away > 0 then
				hint(tip, list == here and L["In this game"] or L["Elsewhere"])
			end
			for _, row in ipairs(list) do
				grayLine(tip, row.left, row.right)
				shown = shown + 1
				if shown == MOST then
					break
				end
			end
		end
	end
	more(tip, count, shown)
	hint(tip, L["Click for friends"])
end

add({
	id = "friends",
	side = "right",
	icon = "group",
	filled = true,
	events = { "FRIENDLIST_UPDATE", "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE", "BN_FRIEND_INFO_CHANGED", "PLAYER_ENTERING_WORLD" },
	read = function()
		return ("%d"):format(countFriends())
	end,
	tell = tellFriends,
	press = "QuickJoinToastButton",
})

-- ---------------------------------------------------------------------------
-- Guild
-- ---------------------------------------------------------------------------

local CLASS_FILES = {}

local function classOf(id)
	if not id or issecretvalue(id) then
		return nil
	end
	if CLASS_FILES[id] == nil then
		local info = C_CreatureInfo and C_CreatureInfo.GetClassInfo(id)
		CLASS_FILES[id] = info and info.classFile or false
	end
	return CLASS_FILES[id] or nil
end


-- Members online, from the guild's club: the game's own guild window reads the same.
local function gatherGuild()
	local list = {}
	local PRESENT = Enum.ClubMemberPresence
	local club = C_Club and C_Club.GetGuildClubId and C_Club.GetGuildClubId()
	if not club or issecretvalue(club) or not PRESENT then
		return list
	end
	local members = C_Club.GetClubMembers(club)
	if not members or issecretvalue(members) then
		return list
	end
	for _, id in ipairs(members) do
		local info = C_Club.GetMemberInfo(club, id)
		local presence = info and info.presence
		if info and not info.isSelf and not issecretvalue(presence) and presence ~= PRESENT.Offline and presence ~= PRESENT.Unknown then
			local name = word(info.name)
			if name then
				local mobile = presence == PRESENT.OnlineMobile
				list[#list + 1] = {
					left = person(name, classOf(info.classID), not issecretvalue(info.level) and info.level or nil, presence == PRESENT.Away, presence == PRESENT.Busy),
					right = mobile and L["Battle.net app"] or word(info.zone) or "",
					rank = not issecretvalue(info.guildRankOrder) and info.guildRankOrder or 99,
					sort = name,
				}
			end
		end
	end
	sort(list, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.sort < b.sort
	end)
	return list
end

local function tellGuild(tip)
	local name = word((GetGuildInfo("player")))
	local list = gatherGuild()
	local count = max(#list, countGuild())
	tip:AddDoubleLine(name or L["Guild"], count, 1, 1, 1, 1, 1, 1)
	local motd = C_GuildInfo.GetMOTD and word(C_GuildInfo.GetMOTD())
	if motd then
		tip:AddLine(motd, GRAY, GRAY, GRAY, true)
	end
	if count == 0 then
		hint(tip, L["No one is online"])
	end
	for i = 1, min(MOST, #list) do
		grayLine(tip, list[i].left, list[i].right)
	end
	more(tip, count, min(MOST, #list))
	hint(tip, L["Click for the guild"])
end

add({
	id = "guild",
	side = "right",
	icon = "shield",
	filled = true,
	events = { "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "CLUB_MEMBER_PRESENCE_UPDATED", "PLAYER_ENTERING_WORLD" },
	read = function()
		if IsInGuild() then
			return ("%d"):format(countGuild())
		end
	end,
	tell = function(tip)
		-- The game asks the server at most every few seconds.
		if C_GuildInfo.GuildRoster then
			C_GuildInfo.GuildRoster()
		end
		tellGuild(tip)
	end,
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
		tip:AddDoubleLine(L["This session"], (change < 0 and "-" or "+") .. GetMoneyString(change < 0 and -change or change, true))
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
			tip:AddDoubleLine(names[i], GetMoneyString(purse[names[i]], true), nil, nil, nil, 1, 1, 1)
		end
		more(tip, #names)
		if #names > 1 then
			tip:AddDoubleLine(L["Together"], GetMoneyString(total, true), 1, 1, 1, 1, 1, 1)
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
		tip:AddDoubleLine(L["Home"], L["%s ms"]:format(home))
		tip:AddDoubleLine(L["World"], L["%s ms"]:format(world))
		tip:AddDoubleLine(L["Frames per second"], floor(GetFramerate() + 0.5))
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
