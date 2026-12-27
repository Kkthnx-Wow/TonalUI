local _, T = ...
local M = T.Messages
local L = T.L
local S = {}
M.Sending = S

S.MAX_BYTES = 255

local drafts = {}
-- What was sent last to each person.
local lastSent = {}

M:On("CHAT_REMOVED", function(key)
	drafts[key], lastSent[key] = nil, nil
end)
-- The name to whisper for a chat that is not saved yet, by chat key.
local known = {}

local REASONS = {
	locked = L["Chat is locked right now. Try again when it opens."],
	empty = L["Type a message first."],
	long = L["That message is too long. Shorten it and send again."],
	command = L["Commands go in normal chat."],
	nofriend = L["That friend is not on your Battle.net list."],
	failed = L["The game did not send it. Try again."],
}

function S:ReasonText(reason)
	return REASONS[reason] or REASONS.failed
end

function S:Start(id)
	if type(id) ~= "table" then
		return false
	end
	local fits
	if id.kind == "battlenet" then
		fits = M.Identity.TagFits(id.name, id.key)
	else
		fits = id.kind == "character" and M.Identity.NameFits(id.name, id.key)
	end
	if fits then
		known[id.key] = id.name
	end
	return fits
end

-- The name of a chat that was started and may not be saved yet.
function S:StartedName(key)
	return known[key]
end

function S:SetDraft(key, text)
	if type(text) == "string" and text ~= "" then
		drafts[key] = text
	else
		drafts[key] = nil
	end
end

function S:GetDraft(key)
	return drafts[key]
end

-- The game could not deliver it: the words are there to send again, unless new ones are written.
function S:Returned(key)
	drafts[key] = drafts[key] or lastSent[key]
	lastSent[key] = nil
end

-- Someone was written to by the first name alone, and the game files it under the whole one.
-- What is being written goes along. False when nothing was sent to the first name.
function S:MoveTo(key, whole)
	if not lastSent[key] then
		return false
	end
	drafts[whole], lastSent[whole] = drafts[key] or drafts[whole], lastSent[key]
	drafts[key], lastSent[key] = nil, nil
	M.Incoming:NoteSent(whole, GetServerTime())
	return true
end

local function done(key, text)
	lastSent[key] = text
	M.Incoming:NoteSent(key, GetServerTime())
	drafts[key] = nil
	return true
end

function S:Send(key, text)
	if M.Lock:IsLocked() then
		return false, "locked"
	end
	if type(text) ~= "string" then
		return false, "empty"
	end
	text = text:gsub("\r\n", "\n"):gsub("[\r\n]", " ")
	if not text:find("%S") then
		return false, "empty"
	end
	if text:find("^%s*/") then
		return false, "command"
	end
	if #text > S.MAX_BYTES then
		return false, "long"
	end

	if type(key) == "string" and key:sub(1, 2) == "b:" then
		local id = M.Identity.AccountID(key:sub(3))
		if not id then
			return false, "nofriend"
		end
		if not C_BattleNet.SendWhisper(id, text) then
			return false, "failed"
		end
		return done(key, text)
	end

	local chat = M.History:Get(key)
	local name = chat and M.Identity.NameFits(chat.name, key) and chat.name or known[key]
	if not name then
		return false, "failed"
	end
	C_ChatInfo.SendChatMessage(text, "WHISPER", nil, name)
	return done(key, text)
end
