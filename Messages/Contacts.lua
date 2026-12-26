--[[-----------------------------------------------------------------------------
	Who the player can write to and what the game says about them: friends, guild and group members,
	from Shell/People.lua. Read again only when something changed and someone asks.
-----------------------------------------------------------------------------]]

local _, T = ...
local M = T.Messages
local C = {}
M.Contacts = C

local ipairs, pairs, find, sort = ipairs, pairs, string.find, table.sort

-- Seconds between two reports to the window.
local THROTTLE = 5
-- Seconds a list of the guild stays good. Its events come in bursts, and reading a thousand
-- members each time was felt.
local KEEP = 30
-- Event -> whether it is about the guild, which can have a thousand members and is only read
-- again for its own events.
local EVENTS = { FRIENDLIST_UPDATE = false, BN_FRIEND_LIST_SIZE_CHANGED = false, BN_FRIEND_ACCOUNT_ONLINE = false, BN_FRIEND_ACCOUNT_OFFLINE = false,
	BN_FRIEND_INFO_CHANGED = false, GUILD_ROSTER_UPDATE = true, GROUP_ROSTER_UPDATE = false, PLAYER_GUILD_UPDATE = true, INITIAL_CLUBS_LOADED = true, CLUB_MEMBER_PRESENCE_UPDATED = true, CLUB_MEMBERS_UPDATED = true }

local byKey, guild, dirty, waiting = {}, nil, true, false
-- When the guild was read, and whether it changed since.
local readAt, stale, due = 0, false, false

local function keyOf(person)
	local Lower = M.Identity.Lower
	return person.tag and "b:" .. Lower(person.tag) or person.target and "c:" .. Lower(person.target) or nil
end

local function read()
	byKey = {}
	-- A friend who is also in the guild or the group counts as the friend. A Battle.net friend
	-- has two keys then, so the search leaves out the other one (twin).
	local here = {}
	if stale and GetTime() - readAt >= KEEP then
		guild = nil
	end
	if not guild then
		readAt, stale = GetTime(), false
	end
	local members = guild or T.People.Guild(true)
	-- Empty can also mean that the game has not loaded it yet.
	guild = members[1] and members or nil
	-- The guild is kept for a while, the group may have changed since.
	T.People.MarkGrouped(members)
	for _, list in ipairs({ T.People.Friends(true), members, T.People.Group() }) do
		for _, person in ipairs(list) do
			person.twin = nil
			local key = keyOf(person)
			if key and not byKey[key] then
				byKey[key] = person
				local called = person.here and M.Identity.Lower(person.name)
				if called and person.tag then
					here[called] = true
				elseif called and here[called] then
					person.twin = true
				end
			end
		end
	end
	dirty = false
end

-- The person of a conversation, or nil for a stranger.
function C:Person(key)
	if dirty then
		read()
	end
	return byKey[key]
end

local function before(a, b)
	if a.person.online ~= b.person.online then
		return a.person.online
	end
	return a.key < b.key
end

-- wanted: in small letters. Those without a conversation in the list, online first, at most `most`.
function C:Search(wanted, most)
	if dirty then
		read()
	end
	local found, chats = {}, M.History:All()
	for key, person in pairs(byKey) do
		-- The live name of a Battle.net friend can be a token of the game, so the tag is searched.
		if (not chats[key] or chats[key].trashed) and not person.twin and (find(key, wanted, 3, true) or person.here and find(M.Identity.Lower(person.name), wanted, 1, true)) then
			found[#found + 1] = { key = key, person = person }
		end
	end
	sort(found, before)
	for i = #found, most + 1, -1 do
		found[i] = nil
	end
	return found
end

-- "Level 60 Mage, Westfall", or nil when the game says nothing.
function C:About(key)
	local person = self:Person(key)
	if not person then
		return nil
	end
	local class = person.class and (LOCALIZED_CLASS_NAMES_MALE or {})[person.class]
	return M.Labels.About({ known = true, online = person.online, level = person.level and person.level > 0 and person.level or nil, className = class,
		area = person.zone, status = person.away and "away" or person.busy and "busy" or nil })
end

local function report()
	waiting = false
	M:Emit("PRESENCE_CHANGED")
end

local changed
function changed(_, event)
	dirty = true
	-- Without a name of an event: chat was locked or opened, which hides or shows everything.
	if not event then
		guild = nil
	elseif EVENTS[event] then
		stale = true
		local left = KEEP - (GetTime() - readAt)
		if guild and left > 0 and not due then
			due = true
			C_Timer.After(left, function()
				due = false
				changed(nil, "GUILD_ROSTER_UPDATE")
			end)
		end
	end
	if not waiting then
		waiting = true
		C_Timer.After(THROTTLE, report)
	end
end

function C:Start()
	local frame = CreateFrame("Frame")
	for event in pairs(EVENTS) do
		frame:RegisterEvent(event)
	end
	frame:SetScript("OnEvent", changed)
	-- The lists can be hidden or empty while chat is locked.
	M:On("LOCK_CHANGED", function() changed() end)
end
