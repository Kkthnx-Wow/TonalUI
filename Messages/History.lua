local _, T = ...
local M = T.Messages
local H = {}
M.History = H

H.MAX_CHAT = 500
H.MAX_TOTAL = 10000
H.VERSION = 1
-- Seconds a conversation stays in the trash.
H.TRASH = 30 * 86400

local chats = {}
local total = 0

local PREFIX = { character = "c:", battlenet = "b:" }

local function readableText(value)
	return type(value) == "string" and not issecretvalue(value)
end

local function readableNumber(value)
	return type(value) == "number" and not issecretvalue(value) and value == value
end

-- A |K token only means something in the session that made it.
local function sessionName(name)
	return name:find("|K", 1, true) ~= nil
end

local function nameFromKey(key)
	return (key:sub(3):match("^([^#]+)#") or key:sub(3))
end

local function newDB()
	return { version = H.VERSION, chats = {}, missed = 0 }
end

-- Returns a clean message, or nil when the entry cannot be one.
local function cleanMessage(entry)
	if type(entry) ~= "table" or not readableNumber(entry.t) or not readableText(entry.x) then
		return nil
	end
	return { t = entry.t, x = entry.x, o = entry.o and true or nil, n = entry.n and true or nil }
end

local function addAside(aside, bucket, key, value)
	local list = aside[bucket]
	if not list then
		list = {}
		aside[bucket] = list
	end
	list[key] = value
end

local function freshKey(tbl, key)
	if tbl[key] == nil then
		return key
	end
	local base = tostring(key)
	local n = 2
	while tbl[base .. "#" .. n] ~= nil do
		n = n + 1
	end
	return base .. "#" .. n
end

local function receivedCount(messages)
	local count = 0
	for _, msg in ipairs(messages) do
		if not msg.o and not msg.n then
			count = count + 1
		end
	end
	return count
end

-- A character's name must be the one its key was made from; the key is what whispers were filed under.
local function savedName(key, entry)
	if entry.kind == "character" then
		return M.Identity.NameFits(entry.name, key) and entry.name or nameFromKey(key)
	end
	return sessionName(entry.name) and nameFromKey(key) or entry.name
end

local function cleanChat(key, entry, aside)
	if type(key) ~= "string" or type(entry) ~= "table" then
		return nil
	end
	local prefix = PREFIX[entry.kind]
	if not prefix or key:sub(1, 2) ~= prefix or not readableText(entry.name) or type(entry.messages) ~= "table" then
		return nil
	end
	local messages, rejected, indexes = {}, {}, {}
	for k, value in pairs(entry.messages) do
		if readableNumber(k) and k >= 1 and k == math.floor(k) then
			indexes[#indexes + 1] = k
		else
			rejected[#rejected + 1] = value
		end
	end
	table.sort(indexes)
	for _, k in ipairs(indexes) do
		local msg = cleanMessage(entry.messages[k])
		if msg then
			messages[#messages + 1] = msg
		else
			rejected[#rejected + 1] = entry.messages[k]
		end
	end
	if #rejected > 0 then
		addAside(aside, "messages", key, rejected)
	end
	while #messages > H.MAX_CHAT do
		table.remove(messages, 1)
	end
	local unread = readableNumber(entry.unread) and math.floor(entry.unread) or 0
	return {
		kind = entry.kind,
		name = savedName(key, entry),
		guid = readableText(entry.guid) and entry.guid or nil,
		class = readableText(entry.class) and entry.class or nil,
		pinned = entry.pinned and true or nil,
		archived = entry.archived and true or nil,
		-- When it went to the trash.
		trashed = readableNumber(entry.trashed) and entry.trashed or nil,
		unread = math.max(0, math.min(unread, receivedCount(messages))),
		messages = messages,
	}
end

-- Where the oldest message other than `keep` sits; messages are in time order.
local function oldestIndex(chat, keep)
	return keep and chat.messages[1] == keep and 2 or 1
end

-- The chat holding the oldest message other than `keep`; those in the trash go first, pinned ones last.
local function dropOldest(keep)
	local pickedKey, pickedTime
	local pinnedKey, pinnedTime
	local trashKey, trashTime
	for key, chat in pairs(chats) do
		local first = chat.messages[oldestIndex(chat, keep)]
		if first then
			if chat.trashed then
				if not trashTime or first.t < trashTime then
					trashKey, trashTime = key, first.t
				end
			elseif chat.pinned then
				if not pinnedTime or first.t < pinnedTime then
					pinnedKey, pinnedTime = key, first.t
				end
			elseif not pickedTime or first.t < pickedTime then
				pickedKey, pickedTime = key, first.t
			end
		end
	end
	return trashKey or pickedKey or pinnedKey
end

local function removeOldest(chat, keep)
	local gone = table.remove(chat.messages, oldestIndex(chat, keep))
	total = total - 1
	if chat.unread > 0 and not gone.o and not gone.n then
		chat.unread = math.min(chat.unread, receivedCount(chat.messages))
	end
end

-- Loads the saved table into M.char (TonalUIMessagesDB). Anything that cannot be used is
-- kept under setAside. Only what was in the trash for 30 days is deleted.
function H:Load(saved)
	local db = newDB()
	local aside = {}
	local oldAside

	if saved ~= nil and (type(saved) ~= "table" or saved.version ~= H.VERSION) then
		aside.whole = saved
	elseif saved then
		oldAside = saved.setAside
		if readableNumber(saved.missed) and saved.missed > 0 then
			db.missed = math.floor(saved.missed)
		end
		if type(saved.chats) == "table" then
			for key, entry in pairs(saved.chats) do
				local chat = cleanChat(key, entry, aside)
				if chat then
					db.chats[key] = chat
				else
					addAside(aside, "chats", key, entry)
				end
			end
		elseif saved.chats ~= nil then
			aside.chats = { chats = saved.chats }
		end
	end

	if oldAside ~= nil then
		if type(oldAside) ~= "table" then
			oldAside = { old = oldAside }
		end
		for bucket, value in pairs(aside) do
			local target = oldAside[bucket]
			if type(value) == "table" and type(target) == "table" and bucket ~= "whole" then
				for k, v in pairs(value) do
					target[freshKey(target, k)] = v
				end
			else
				oldAside[freshKey(oldAside, bucket)] = value
			end
		end
		aside = oldAside
	end
	if next(aside) ~= nil then
		db.setAside = aside
	end

	M.char = db
	TonalUIMessagesDB = db
	chats = db.chats
	total = 0
	local now = GetServerTime()
	for key, chat in pairs(chats) do
		if chat.trashed and now - chat.trashed > H.TRASH then
			chats[key] = nil
		else
			total = total + #chat.messages
		end
	end
	while total > H.MAX_TOTAL do
		removeOldest(chats[dropOldest()])
	end
	for key, chat in pairs(chats) do
		if #chat.messages == 0 and not chat.pinned then
			chats[key] = nil
		end
	end
end

function H:Get(key)
	return chats[key]
end

-- The live table, key to chat. Callers must not change it.
function H:All()
	return chats
end

-- How many messages there are in all.
function H:Count()
	return total
end

function H:Add(id, msg)
	assert(type(id) == "table" and readableText(id.key) and PREFIX[id.kind], "Add needs an identity")
	assert(readableText(id.name), "the name must be a readable string")
	assert(type(msg) == "table" and readableNumber(msg.t), "a message needs a readable time")
	assert(readableText(msg.x), "a message needs readable text")

	local key = id.key
	local chat = chats[key]
	if not chat then
		chat = { kind = id.kind, name = sessionName(id.name) and nameFromKey(key) or id.name, unread = 0, messages = {} }
		chats[key] = chat
	end
	if not sessionName(id.name) then
		chat.name = id.name
	end
	if readableText(id.guid) then
		chat.guid = id.guid
	end
	if readableText(id.class) then
		chat.class = id.class
	end

	local stored = { t = msg.t, x = msg.x, o = msg.o and true or nil, n = msg.n and true or nil }
	-- Someone writes again: the conversation is back in the list, with all that was said.
	if not stored.n then
		chat.archived, chat.trashed = nil, nil
	end
	local list = chat.messages
	-- A whisper read back after a lock can be older than what came in since.
	local at = #list + 1
	while at > 1 and list[at - 1].t > stored.t do
		at = at - 1
	end
	table.insert(list, at, stored)
	total = total + 1
	if not stored.o and not stored.n then
		-- Unread counts back from the end, so a late whisper marks the received ones after it too.
		local fromHere = 0
		for i = at, #list do
			if not list[i].o and not list[i].n then
				fromHere = fromHere + 1
			end
		end
		chat.unread = math.max(chat.unread + 1, fromHere)
	end
	if #list > H.MAX_CHAT then
		removeOldest(chat, stored)
	end

	local touched, removed
	while total > H.MAX_TOTAL do
		local victimKey = dropOldest(stored)
		local victim = chats[victimKey]
		removeOldest(victim, stored)
		if #victim.messages == 0 and not victim.pinned then
			chats[victimKey] = nil
			removed = removed or {}
			removed[#removed + 1] = victimKey
		elseif victimKey ~= key then
			touched = touched or {}
			touched[victimKey] = true
		end
	end

	M:Emit("MESSAGE", key, stored)
	if chats[key] then
		M:Emit("CHAT_CHANGED", key)
	end
	if touched then
		for k in pairs(touched) do
			if chats[k] then
				M:Emit("CHAT_CHANGED", k)
			end
		end
	end
	if removed then
		for _, k in ipairs(removed) do
			M:Emit("CHAT_REMOVED", k, true)
		end
	end
end

function H:MarkRead(key)
	local chat = chats[key]
	if chat and chat.unread > 0 then
		chat.unread = 0
		M:Emit("CHAT_CHANGED", key)
	end
end

function H:SetPinned(key, on)
	local chat = chats[key]
	on = on and true or nil
	if chat and chat.pinned ~= on then
		chat.pinned = on
		M:Emit("CHAT_CHANGED", key)
	end
end

-- As if the last whisper had not been read. Not when there is none.
function H:MarkUnread(key)
	local chat = chats[key]
	if chat and chat.unread == 0 and receivedCount(chat.messages) > 0 then
		chat.unread = 1
		M:Emit("CHAT_CHANGED", key)
	end
end

-- Where a conversation lies: "inbox", "archived" or "trash".
function H:Folder(key)
	local chat = chats[key]
	return chat and (chat.trashed and "trash" or chat.archived and "archived") or "inbox"
end

-- The newest message, to see later whether another one came.
function H:Last(key)
	local chat = chats[key]
	return chat and chat.messages[#chat.messages]
end

-- Out of the list it is read and no longer pinned. Returns what H:PutBack needs.
function H:Move(key, folder)
	local chat = chats[key]
	if not chat or self:Folder(key) == folder then
		return nil
	end
	local was = { last = self:Last(key), pinned = chat.pinned, archived = chat.archived, trashed = chat.trashed, unread = chat.unread }
	chat.archived = folder == "archived" or nil
	chat.trashed = folder == "trash" and GetServerTime() or nil
	if folder ~= "inbox" then
		chat.pinned, chat.unread = nil, 0
	end
	M:Emit("CHAT_CHANGED", key)
	return was
end

function H:PutBack(key, was)
	local chat = chats[key]
	if chat then
		-- With something new in it a conversation stays in the list.
		if self:Last(key) == was.last then
			chat.archived, chat.trashed = was.archived, was.trashed
		end
		if self:Folder(key) == "inbox" then
			chat.pinned = was.pinned
		end
		chat.unread = math.min(chat.unread + was.unread, receivedCount(chat.messages))
		M:Emit("CHAT_CHANGED", key)
	end
end

function H:Delete(key)
	local chat = chats[key]
	if not chat then
		return false
	end
	total = total - #chat.messages
	chats[key] = nil
	M:Emit("CHAT_REMOVED", key)
	return true
end

function H:Clear()
	local keys = {}
	for key in pairs(chats) do
		keys[#keys + 1] = key
	end
	if M.char then
		M.char.chats = {}
		M.char.setAside = nil
		chats = M.char.chats
	else
		chats = {}
	end
	total = 0
	for _, key in ipairs(keys) do
		M:Emit("CHAT_REMOVED", key)
	end
end
