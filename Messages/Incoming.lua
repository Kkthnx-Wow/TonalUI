local _, T = ...
local M = T.Messages
local Incoming = {}
M.Incoming = Incoming

local RECENT = 300

-- When Messages last sent to each person, by chat key.
local sentAt = {}

function Incoming:NoteSent(key, when)
	sentAt[key] = when
end

local function sentLately(key)
	return sentAt[key] ~= nil and GetServerTime() - sentAt[key] <= RECENT
end

-- A global string with one %s, or %1$s in some languages, as a pattern that
-- captures the name.
local function toPattern(text)
	text = text:gsub("%%%%", "\1"):gsub("%%%d*%$?s", "\2")
	text = text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
	return "^" .. text:gsub("\1", "%%%%"):gsub("\2", "(.+)") .. "$"
end

local NOT_FOUND = type(ERR_CHAT_PLAYER_NOT_FOUND_S) == "string" and toPattern(ERR_CHAT_PLAYER_NOT_FOUND_S)

local SENT = M.Identity.SENT

-- Payload: text 1, playerName 2, specialFlags 6, lineID 11, guid 12, bnSenderID 13.
local function onWhisper(event, ...)
	local text, flags = ..., select(6, ...)
	-- Asked before anything secret: the flags of a GM whisper stay readable.
	if not issecretvalue(flags) and flags == "GM" then
		-- Blizzard's reply key may lead to the game master now.
		if not SENT[event] then
			M.ReplyKey:NoteUnread(GetServerTime())
		end
		return
	end
	local id, reason = M.Identity.FromEvent(event, ...)
	local secret = issecretvalue(text) or reason == "secret"
	local readable = id and not secret and type(text) == "string"
	if not SENT[event] then
		M.Notify:Arrived()
		if not readable then
			M.ReplyKey:NoteUnread(GetServerTime())
		end
	end
	if secret then
		M.Lock:Queue(event, select(11, ...), GetServerTime())
		return
	elseif not readable then
		M.Lock:AddMissed()
		return
	end
	M.History:Add(id, { t = GetServerTime(), x = text, o = SENT[event] })
end

local function addNotice(id, text)
	M.History:Add(id, { t = GetServerTime(), x = text, n = true })
end

local function onSystem(_, text)
	if not NOT_FOUND or issecretvalue(text) or type(text) ~= "string" then
		return
	end
	local name = text:match(NOT_FOUND)
	local id = name and M.Identity.Character(name)
	if not id or not sentLately(id.key) then
		return
	end
	-- The game repeats the name as it was typed; the chat's own spelling stays.
	local chat = M.History:Get(id.key)
	id.name = chat and chat.name or id.name
	addNotice(id, text)
end

local function onFriendOffline(_, ...)
	local text, accountName = ...
	if issecretvalue(text) or type(text) ~= "string" then
		return
	end
	local id = M.Identity.FromEvent("CHAT_MSG_BN_WHISPER", ...) or M.Identity.FromFriendName(accountName)
	if id and sentLately(id.key) then
		-- A |K name only means something in this session, so it is not saved.
		addNotice(id, (text:gsub("|K.-|k", function() return id.name end)))
	end
end

local HANDLERS = {
	CHAT_MSG_WHISPER = onWhisper,
	CHAT_MSG_WHISPER_INFORM = onWhisper,
	CHAT_MSG_BN_WHISPER = onWhisper,
	CHAT_MSG_BN_WHISPER_INFORM = onWhisper,
	CHAT_MSG_SYSTEM = onSystem,
	CHAT_MSG_BN_WHISPER_PLAYER_OFFLINE = onFriendOffline,
}

-- Runs at login when Messages is on.
function Incoming:Start()
	local frame = CreateFrame("Frame")
	for event in pairs(HANDLERS) do
		frame:RegisterEvent(event)
	end
	frame:SetScript("OnEvent", function(_, event, ...)
		HANDLERS[event](event, ...)
	end)
end
