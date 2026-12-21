local _, T = ...
local M = T.Messages
local I = {}
M.Identity = I

local find, gsub, lower, char, byte = string.find, string.gsub, string.lower, string.char, string.byte

-- string.lower leaves two-byte capitals alone: Latin-1, Latin Extended-A, Cyrillic and Ukrainian Ghe with upturn are folded here.
function I.Lower(text)
	text = lower(text)
	if not find(text, "[\195\196\197\208\210]") then
		return text
	end
	-- À-Ö and Ø-Þ move up 32; × (215) and ÷ stay.
	text = gsub(text, "\195([\128-\150\152-\158])", function(c)
		return "\195" .. char(byte(c) + 32)
	end)
	-- Latin Extended-A: pairs, capital first, except where the order flips; İ stays.
	text = gsub(text, "([\196\197])([\128-\191])", function(a, b)
		local cp = (byte(a) - 192) * 64 + byte(b) - 128
		local lowered
		if cp == 0x130 or cp == 0x138 or cp == 0x149 or cp == 0x17F then
			return
		elseif cp == 0x178 then
			lowered = 0xFF
		elseif (cp >= 0x139 and cp <= 0x148) or (cp >= 0x179 and cp <= 0x17E) then
			lowered = cp % 2 == 1 and cp + 1 or cp
		elseif cp % 2 == 0 and cp <= 0x177 then
			lowered = cp + 1
		else
			return
		end
		return char(192 + math.floor(lowered / 64), 128 + lowered % 64)
	end)
	text = gsub(text, "\210\144", "\210\145")
	-- Ѐ-Џ become \209\144-\159, А-П become а-п, Р-Я become р-я.
	text = gsub(text, "\208([\128-\175])", function(c)
		local b = byte(c)
		if b < 144 then
			return "\209" .. char(b + 16)
		elseif b < 160 then
			return "\208" .. char(b + 32)
		end
		return "\209" .. char(b - 32)
	end)
	return text
end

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

-- The same for the saved name of a Battle.net friend and a "b:" key.
function I.TagFits(name, key)
	return readable(name) and name ~= "" and readable(key) and key:sub(1, 2) == "b:" and I.Lower(name) == I.TagName(key:sub(3))
end

function I.TagName(battleTag)
	local name = battleTag:match("^([^#]+)#") or battleTag
	return name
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
	return I.Character(playerName, guid)
end

-- A Battle.net account ID lasts one session, so it is found again on each call.
function I.AccountID(battleTag)
	if not readable(battleTag) then
		return nil
	end
	local wanted = I.Lower(battleTag)
	for i = 1, BNGetNumFriends() do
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
	for i = 1, BNGetNumFriends() do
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
function I.DisplayName(chat, key)
	key = key or chat.key
	if chat.kind == "battlenet" and readable(key) then
		local wanted = key:sub(3)
		for i = 1, BNGetNumFriends() do
			local info = C_BattleNet.GetFriendAccountInfo(i)
			if info and readable(info.battleTag) and I.Lower(info.battleTag) == wanted then
				if readable(info.accountName) and info.accountName ~= "" then
					return info.accountName
				end
				break
			end
		end
	end
	return chat.name
end
