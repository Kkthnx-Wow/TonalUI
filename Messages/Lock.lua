local _, T = ...
local M = T.Messages
local L = T.L
local Lock = {}
M.Lock = Lock

-- Reads waiting whispers back after a lock. Off: they are only counted.
local REPLAY = true

local CHAT = Enum.AddOnRestrictionType.Chat
local INACTIVE = Enum.AddOnRestrictionState.Inactive

local SECOND_TRY = 5

local SENT = M.Identity.SENT
local BATTLE_NET = { CHAT_MSG_BN_WHISPER = true, CHAT_MSG_BN_WHISPER_INFORM = true }

local chatState = INACTIVE
local announced = false
-- M.char.missed holds the missed lines plus these, so that a reload
-- while locked still knows how many there were.
local waiting = {}
local round = 0

-- The Chat restriction reports "Activating" before the game enforces it, and
-- InChatMessagingLockdown only answers true once it does.
function Lock:IsLocked()
	return chatState ~= INACTIVE or C_ChatInfo.InChatMessagingLockdown()
end

local startRound

local function refresh()
	local now = Lock:IsLocked()
	if now == announced then
		return
	end
	announced = now
	if now then
		round = round + 1
	else
		startRound()
	end
	M:Emit("LOCK_CHANGED", now)
end

local function read(fn, lineID)
	local value = fn(lineID)
	if not issecretvalue(value) and type(value) == "string" then
		return value
	end
end

local function readable(value)
	return not issecretvalue(value) and type(value) == "string" and value ~= ""
end

-- The game may give back the player instead of the person a line was sent to.
-- Also true when the player's own name or GUID cannot be read to compare.
local function mayBeSelf(name, guid)
	local first, full, own = UnitName("player"), GetUnitName("player", true), UnitGUID("player")
	if not (readable(first) and readable(full) and readable(own)) then
		return true
	end
	local lower = M.Identity.Lower
	name = lower(name)
	return name == lower(first) or name == lower(full) or guid == own
end

-- Returns who the line is from or to, its text, and the name and GUID as the
-- game gave them; nil when it cannot be read or the person is not certain.
-- It may raise an error, which means not readable as well.
local function readBack(line)
	local text = read(C_ChatInfo.GetChatLineText, line.lineID)
	local name = read(C_ChatInfo.GetChatLineSenderName, line.lineID)
	if not text or text == "" or not name or name == "" then
		return nil
	end
	if BATTLE_NET[line.event] then
		return M.Identity.FromFriendName(name), text, name
	end
	local guid = read(C_ChatInfo.GetChatLineSenderGUID, line.lineID)
	if not guid then
		return nil
	end
	if SENT[line.event] and mayBeSelf(name, guid) then
		return nil
	end
	return M.Identity.Character(name, guid), text, name, guid
end

-- A later round, or a new lock, cancels the timers of the one before.
local function after(seconds, fn)
	local mine = round
	C_Timer.After(seconds, function()
		if mine == round then
			fn()
		end
	end)
end

local function replay(lastTry)
	refresh()
	if announced then
		return
	end
	local i, lost = 1, false
	while waiting[i] do
		local line = waiting[i]
		local ok, id, text, name, guid
		if REPLAY then
			ok, id, text, name, guid = pcall(readBack, line)
		end
		if ok and id then
			table.remove(waiting, i)
			M.char.missed = M.char.missed - 1
			M.History:Add(id, { t = line.when, x = text, o = SENT[line.event] })
		elseif lastTry or not REPLAY then
			table.remove(waiting, i)
			lost = true
		else
			i = i + 1
		end
	end
	if lost then
		M:Emit("MISSED_CHANGED", Lock:Missed())
	elseif #waiting > 0 then
		after(SECOND_TRY, function() replay(true) end)
	end
end

function startRound()
	round = round + 1
	if #waiting > 0 then
		after(0, replay)
	end
end

function Lock:Queue(event, lineID, when)
	waiting[#waiting + 1] = { event = event, lineID = lineID, when = when }
	M.char.missed = M.char.missed + 1
	refresh()
	if not announced then
		startRound()
	end
end

-- For a whisper that will never be readable, so there is nothing to wait for.
function Lock:AddMissed()
	M.char.missed = M.char.missed + 1
	M:Emit("MISSED_CHANGED", self:Missed())
end

-- Whispers that could not be read, without those still waiting.
function Lock:Missed()
	return M.char.missed - #waiting
end

function Lock:MissedText()
	local count = self:Missed()
	if count == 0 then
		return nil
	elseif count == 1 then
		return L["1 whisper could not be read. It is in normal chat."]
	end
	return L["%d whispers could not be read. They are in normal chat."]:format(count)
end

function Lock:ClearMissed()
	if self:Missed() > 0 then
		M.char.missed = #waiting
		M:Emit("MISSED_CHANGED", 0)
	end
end

-- Runs at login when Messages is on.
function Lock:Start()
	chatState = C_RestrictedActions.GetAddOnRestrictionState(CHAT)
	local frame = CreateFrame("Frame")
	frame:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
	frame:SetScript("OnEvent", function(_, _, kind, state)
		if kind == CHAT then
			chatState = state
		end
		C_Timer.After(0, refresh)
		refresh()
	end)
	refresh()
end
