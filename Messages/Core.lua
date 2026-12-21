--[[-----------------------------------------------------------------------------
	Messages: whispers as conversations. The logic comes from the user's own addon Missive
	(Identity, History, Lock, Incoming, Sending, Rows, Labels, Links); TonalUI draws it.
	Design: docs/superpowers/specs/2026-12-21-tonalui-messages-plan.md.

	The parts talk through M:On and M:Emit, as in Missive, and every event is also fired as
	"Messages" .. event (T.Fire), for the rest of TonalUI. History is per character in
	TonalUIMessagesDB.

	Messages replaces Missive, so it stands down while Missive is loaded: two of them would both
	save and both notify.
-----------------------------------------------------------------------------]]

local _, T = ...

local M = {}
T.Messages = M

local EVENTS = {
	MESSAGE = true,
	CHAT_CHANGED = true,
	CHAT_REMOVED = true, -- key, and true when it went to make room
	CHATS_CLEARED = true,
	LOCK_CHANGED = true,
	MISSED_CHANGED = true,
}

local listeners = {}

function M:On(event, fn)
	assert(EVENTS[event], "unknown event " .. tostring(event))
	local list = listeners[event]
	if not list then
		list = {}
		listeners[event] = list
	end
	list[#list + 1] = fn
end

function M:Emit(event, ...)
	assert(EVENTS[event], "unknown event " .. tostring(event))
	local list = listeners[event]
	if list then
		for i = 1, #list do
			local ok, err = pcall(list[i], ...)
			if not ok then
				geterrorhandler()(err)
			end
		end
	end
	T.Fire("Messages" .. event, ...)
end

-- Until the window is built: nothing is on screen.
M.Window = { IsOnScreen = function() return false end }
-- The reply key comes later (plan, step 5). Until then the game's own reply key is untouched.
M.ReplyKey = { NoteUnread = function() end }

-- The per character table, set by History:Load.
M.char = nil

local function missiveLoaded()
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded("Missive")
	return loaded and true or false
end

-- Whether Messages runs in this session.
local running = false

function M.IsOn()
	return running
end

function M.MissiveLoaded()
	return missiveLoaded()
end

-- At PLAYER_LOGIN, from Messages/Start.lua.
function M.Begin()
	if not T.Settings.Get("messages.on") or missiveLoaded() then
		return false
	end
	running = true
	return true
end
