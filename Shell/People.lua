--[[-----------------------------------------------------------------------------
	Friends, guild and group members, for the status bar and for Messages. A person has:
	name (to draw), target (a character that can be whispered), tag and account (a Battle.net
	friend), gameAccount (to invite one), guid (of the character), class, level, zone, online, away, busy, here (in this game),
	grouped (in the group already), faction ("Alliance" or "Horde"), rankName, note, favorite, playing (another
	game)
	The game hides some of these while chat is locked. Hidden values are left out.
-----------------------------------------------------------------------------]]

local _, T = ...

local L = T.L
local ipairs, pairs, sort, select, max = ipairs, pairs, table.sort, select, math.max
local issecretvalue = issecretvalue

local People = {}
T.People = People

-- A number the addon may read, or 0.
local function open(value)
	return not issecretvalue(value) and value or 0
end

-- A text the addon may show, or nil.
local function word(value)
	if issecretvalue(value) or value == nil or value == "" then
		return nil
	end
	return value
end

local function yes(value)
	return not issecretvalue(value) and value and true or false
end

-- ---------------------------------------------------------------------------
-- Friends
-- ---------------------------------------------------------------------------

-- The old friend list gives the name of a class in the game's language.
local classByWord
local function classFile(localized)
	if not classByWord then
		classByWord = {}
		for _, words in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
			for file, name in pairs(words) do
				classByWord[name] = file
			end
		end
	end
	return localized and classByWord[localized]
end

-- What a Battle.net friend does outside this game.
local function elsewhere(game)
	local program = word(game.clientProgram)
	if program == BNET_CLIENT_APP or program == "BSAp" then
		return L["Battle.net app"]
	end
	return word(game.richPresence) or program or ""
end

-- The old friend list and the guild say nothing about a faction, but the game knows the race of a character.
-- A race that is not listed gets no icon.
local FACTIONS = { Human = "Alliance", Dwarf = "Alliance", NightElf = "Alliance", Gnome = "Alliance", Orc = "Horde", Troll = "Horde", Tauren = "Horde", Scourge = "Horde" }

local function factionOf(guid)
	local race = guid and select(4, GetPlayerInfoByGUID(guid))
	return word(race) and FACTIONS[race]
end

-- By guid, because names are not formed the same way everywhere. By name only when a guid is missing.
function People.MarkGrouped(list)
	local guids, names = {}, {}
	for _, person in ipairs(People.Group()) do
		if person.guid then
			guids[person.guid] = true
		end
		names[person.name] = person.guid or true
	end
	for _, person in ipairs(list) do
		local same = names[person.name]
		person.grouped = person.here and (person.guid and guids[person.guid] or same and (same == true or not person.guid)) and true or false
	end
end

-- Favorites first.
local function byName(a, b)
	if a.favorite ~= b.favorite then
		return a.favorite == true
	end
	return a.name < b.name
end

-- Every friend, those in this game first. all: also who is offline.
function People.Friends(all)
	local list = {}
	for i = 1, open((BNGetNumFriends())) do
		local friend = C_BattleNet.GetFriendAccountInfo(i)
		local game = friend and friend.gameAccountInfo
		local online = game ~= nil and yes(game.isOnline)
		if friend and (online or all) then
			local account = word(friend.accountName) or "?"
			local person = { name = account, account = account, tag = word(friend.battleTag), online = online, favorite = yes(friend.isFavorite) or nil, note = word(friend.note) }
			local character = online and word(game.characterName)
			if character and word(game.clientProgram) == BNET_CLIENT_WOW and WOW_PROJECT_ID and game.wowProjectID == WOW_PROJECT_ID then
				person.name, person.here = character, true
				person.class, person.level = word(game.classFilename), open(game.characterLevel)
				person.zone = word(game.areaName)
				person.gameAccount, person.guid = word(game.gameAccountID), word(game.playerGuid)
				person.faction = word(game.factionName)
			elseif online then
				person.zone = elsewhere(game)
				person.playing = person.zone ~= L["Battle.net app"]
			end
			person.away = online and (yes(friend.isAFK) or yes(game.isGameAFK))
			person.busy = online and (yes(friend.isDND) or yes(game.isGameBusy))
			list[#list + 1] = person
		end
	end
	if C_FriendList.IsLegacyFriendSystemEnabled() then
		for i = 1, open(all and C_FriendList.GetNumFriends() or C_FriendList.GetNumOnlineFriends()) do
			local friend = C_FriendList.GetFriendInfoByIndex(i)
			local name = friend and word(friend.name)
			if name then
				local online = not all or yes(friend.connected)
				list[#list + 1] = { name = name, target = name, guid = word(friend.guid), here = online, online = online, class = classFile(word(friend.className)), level = open(friend.level),
					zone = online and word(friend.area) or nil, away = yes(friend.afk), busy = yes(friend.dnd), note = word(friend.notes), faction = factionOf(word(friend.guid)) }
			end
		end
	end
	sort(list, byName)
	People.MarkGrouped(list)
	return list
end

function People.CountFriends()
	local count = open((select(2, BNGetNumFriends())))
	if C_FriendList.IsLegacyFriendSystemEnabled() then
		count = count + open(C_FriendList.GetNumOnlineFriends())
	end
	return count
end

-- ---------------------------------------------------------------------------
-- Guild
-- ---------------------------------------------------------------------------

local CLASS_FILES = {}

local function classOf(id)
	if issecretvalue(id) or not id then
		return nil
	end
	if CLASS_FILES[id] == nil then
		local info = C_CreatureInfo and C_CreatureInfo.GetClassInfo(id)
		CLASS_FILES[id] = info and info.classFile or false
	end
	return CLASS_FILES[id] or nil
end

local function byRank(a, b)
	if a.rank ~= b.rank then
		return a.rank < b.rank
	end
	return a.name < b.name
end

local asked

-- Until someone asks for the members, the game knows how many there are but no names. Its own guild
-- window asks the same way. CLUB_MEMBERS_UPDATED tells when they are there.
local function ask(club)
	if asked ~= club and not C_Club.AreMembersReady(club) then
		asked = club
		C_Club.FocusMembers(club)
	end
end

-- Members from the guild's club: the game's own guild window reads the same. Without the player.
function People.Guild(all)
	local list = {}
	local PRESENT = Enum.ClubMemberPresence
	local club = C_Club and C_Club.GetGuildClubId and C_Club.GetGuildClubId()
	if issecretvalue(club) or not club or not PRESENT then
		return list
	end
	ask(club)
	local members = C_Club.GetClubMembers(club)
	if issecretvalue(members) or not members then
		return list
	end
	for _, id in ipairs(members) do
		-- In a dungeon the game may hide any of these.
		local info = not issecretvalue(id) and C_Club.GetMemberInfo(club, id)
		info = not issecretvalue(info) and info and not issecretvalue(info.isSelf) and not info.isSelf and info or nil
		local presence = info and info.presence
		local name = info and word(info.name)
		if name and not issecretvalue(presence) then
			local online = presence ~= PRESENT.Offline and presence ~= PRESENT.Unknown
			if online or all then
				local mobile = presence == PRESENT.OnlineMobile
				list[#list + 1] = { name = name, target = name, guid = word(info.guid), here = online and not mobile, online = online, class = classOf(info.classID), level = open(info.level),
					zone = mobile and L["Battle.net app"] or word(info.zone), away = presence == PRESENT.Away, busy = presence == PRESENT.Busy, rank = max(0, open(info.guildRankOrder)), rankName = word(info.guildRank), note = word(info.memberNote) }
			end
		end
	end
	sort(list, byRank)
	People.MarkGrouped(list)
	return list
end

function People.CountGuild()
	if not IsInGuild() then
		return 0
	end
	-- One of them is the player.
	return max(0, open((select(2, GetNumGuildMembers()))) - 1)
end

-- ---------------------------------------------------------------------------
-- Group
-- ---------------------------------------------------------------------------

-- Everyone in the party or raid, without the player and without creatures.
function People.Group()
	local list = {}
	local kind = IsInRaid() and "raid" or "party"
	for i = 1, open(kind == "raid" and GetNumGroupMembers() or GetNumSubgroupMembers()) do
		local unit = kind .. i
		local name = yes(UnitIsPlayer(unit)) and not T.Values.IsPlayer(unit) and word(GetUnitName(unit, true))
		if name then
			local online = yes(UnitIsConnected(unit))
			list[#list + 1] = { name = name, target = name, guid = word(UnitGUID(unit)), here = online, online = online, grouped = true, class = word((select(2, UnitClass(unit)))),
				level = open(UnitLevel(unit)) }
		end
	end
	return list
end

-- ---------------------------------------------------------------------------
-- What to do with them
-- ---------------------------------------------------------------------------

-- Opens a conversation, or the game's chat field while Messages is off.
function People.Whisper(person)
	local M = T.Messages
	if M and M.IsOn() then
		local id = person.tag and M.Identity.BattleNet(person.tag) or person.target and M.Identity.Character(person.target)
		if id and M.Sending:Start(id) then
			M.Window.Open(id.key, true)
			return
		end
	end
	if person.account then
		ChatFrameUtil.SendBNetTell(person.account)
	elseif person.target then
		ChatFrameUtil.SendTell(person.target)
	end
end

function People.CanInvite(person)
	return person.here and not person.grouped and (person.gameAccount or person.target) and true or false
end

-- Asks to join when they are in a group already, as the game's own friends list does. The game
-- says itself why something is not possible.
function People.Invite(person)
	if not People.CanInvite(person) then
		return
	end
	local join = GetDisplayedInviteType and GetDisplayedInviteType(person.guid) == "REQUEST_INVITE"
	if person.gameAccount and join then
		BNRequestInviteFriend(person.gameAccount)
	elseif person.gameAccount then
		C_BattleNet.InviteFriend(person.gameAccount)
	elseif join then
		C_PartyInfo.RequestInviteFromUnit(person.target)
	else
		C_PartyInfo.InviteUnit(person.target)
	end
end
