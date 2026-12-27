local _, T = ...
local M = T.Messages
local I = {}
M.Identity = I

I.Lower = T.Lower

local function readable(value)
	return type(value) == "string" and not issecretvalue(value)
end

local function classOf(guid)
	if guid and GetPlayerInfoByGUID then
		return (select(2, GetPlayerInfoByGUID(guid)))
	end
end

local function cleanGuid(guid)
	if not issecretvalue(guid) and type(guid) == "string" and guid ~= "" then
		return guid
	end
end

function I.Character(fullName, guid)
	assert(readable(fullName) and fullName ~= "", "a character name must be a readable string")
	guid = cleanGuid(guid)
	return {
		key = "c:" .. I.Lower(fullName),
		kind = "character",
		name = fullName,
		guid = guid,
		class = classOf(guid),
	}
end

-- The shown name of a Battle.net friend is a session token, so the saved name
-- is the BattleTag without its number.
function I.BattleNet(battleTag)
	assert(readable(battleTag) and battleTag ~= "", "a BattleTag must be a readable string")
	return {
		key = "b:" .. I.Lower(battleTag),
		kind = "battlenet",
		name = I.TagName(battleTag),
	}
end

-- Whether a character name is the one a "c:" key was made from.
function I.NameFits(name, key)
	return readable(name) and name ~= "" and readable(key) and key:sub(1, 2) == "c:" and I.Lower(name) == key:sub(3)
end

-- Whether a "c:" key holds only the first name of another.
function I.IsFirstName(key, whole)
	local start = key .. Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR
	return key:sub(1, 2) == "c:" and whole:sub(1, #start) == start
end

-- NameFits for the saved name of a Battle.net friend and a "b:" key.
function I.TagFits(name, key)
	return readable(name) and name ~= "" and readable(key) and key:sub(1, 2) == "b:" and I.Lower(name) == I.TagName(key:sub(3))
end

function I.TagName(battleTag)
	local name = battleTag:match("^([^#]+)#") or battleTag
	return name
end

-- A whisper can come with the first name alone. The game knows the whole name of its character,
-- so the answers stay in the conversation of what was sent.
local function wholeName(name, guid)
	guid = cleanGuid(guid)
	local whole = guid and GetPlayerInfoByGUID and select(6, GetPlayerInfoByGUID(guid))
	local start = name .. Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR
	return readable(whole) and whole:sub(1, #start) == start and whole or name
end

local WHISPER = { CHAT_MSG_WHISPER = "character", CHAT_MSG_WHISPER_INFORM = "character" }
I.SENT = { CHAT_MSG_WHISPER_INFORM = true, CHAT_MSG_BN_WHISPER_INFORM = true }
local BN_WHISPER = { CHAT_MSG_BN_WHISPER = true, CHAT_MSG_BN_WHISPER_INFORM = true }

-- Payload: text 1, playerName 2, specialFlags 6, guid 12, bnSenderID 13.
function I.FromEvent(event, ...)
	local playerName, specialFlags, guid, bnSenderID = select(2, ...), select(6, ...), select(12, ...), select(13, ...)
	if BN_WHISPER[event] then
		if issecretvalue(bnSenderID) then
			return nil, "secret"
		end
		if type(bnSenderID) ~= "number" or bnSenderID == 0 then
			return nil, "unknown"
		end
		local info = C_BattleNet and C_BattleNet.GetAccountInfoByID(bnSenderID)
		if not info then
			return nil, "unknown"
		end
		if issecretvalue(info.battleTag) then
			return nil, "secret"
		end
		if not readable(info.battleTag) or info.battleTag == "" then
			return nil, "unknown"
		end
		return I.BattleNet(info.battleTag)
	end
	if not WHISPER[event] then
		return nil, "unknown"
	end
	if issecretvalue(playerName) then
		return nil, "secret"
	end
	if not issecretvalue(specialFlags) and specialFlags == "GM" then
		return nil, "gm"
	end
	if not readable(playerName) or playerName == "" then
		return nil, "unknown"
	end
	return I.Character(wholeName(playerName, guid), guid)
end

-- The game may hide it while it locks chat.
local function friendCount()
	local count = BNGetNumFriends()
	return not issecretvalue(count) and count or 0
end

-- A Battle.net account ID lasts one session, so it is found again on each call.
function I.AccountID(battleTag)
	if not readable(battleTag) then
		return nil
	end
	local wanted = I.Lower(battleTag)
	for i = 1, friendCount() do
		local info = C_BattleNet.GetFriendAccountInfo(i)
		if info and readable(info.battleTag) and I.Lower(info.battleTag) == wanted then
			return info.bnetAccountID
		end
	end
end

-- The friend shown under this live name, or nil when none or more than one is.
function I.FromFriendName(accountName)
	if not readable(accountName) then
		return nil
	end
	local tag
	for i = 1, friendCount() do
		local info = C_BattleNet.GetFriendAccountInfo(i)
		if info and readable(info.accountName) and info.accountName == accountName then
			if tag or not readable(info.battleTag) or info.battleTag == "" then
				return nil
			end
			tag = info.battleTag
		end
	end
	return tag and I.BattleNet(tag)
end

-- The name to draw, never to save, search, sort or compare. For a Battle.net
-- chat it is the friend's live name; the key is the chat's key in History.
-- names: from FriendNames, for who draws many at once.
function I.DisplayName(chat, key, names)
	key = key or chat.key
	if chat.kind == "battlenet" and readable(key) then
		return (names or I.FriendNames())[key:sub(3)] or chat.name
	end
	return chat.name
end

-- Battle tag in small letters -> the friend's live name. Only good for the moment, as a name can
-- be a token of this session.
function I.FriendNames()
	local names = {}
	for i = 1, friendCount() do
		local info = C_BattleNet.GetFriendAccountInfo(i)
		if info and readable(info.battleTag) and readable(info.accountName) and info.accountName ~= "" then
			local tag = I.Lower(info.battleTag)
			names[tag] = names[tag] or info.accountName
		end
	end
	return names
end
