--[[-----------------------------------------------------------------------------
	What each of your characters has: bags, bank, worn gear and mail, as they were when that
	character last saw them. The game only tells about the one you play, and about its bank and
	mail only while they are open, so this is written down in TonalUIDB.inventory.people.

	One line per kind of item, "item:...;count": two stacks of the same thing become one. Bags
	and worn gear are read a moment after they change and never in a fight, where each arrow would
	count as a change. Bank and mail are read in a fight too, because they may close before it ends.
	Works with the game's own bags too, and needs nothing of the inventory window.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD = T.L, T.HUD
local pairs, ipairs, type, tonumber, time, sort, match, concat = pairs, ipairs, type, tonumber, time, table.sort, string.match, table.concat
local C_Container, C_Timer, InCombatLockdown = C_Container, C_Timer, InCombatLockdown
local Hidden = issecretvalue

local Inventory = T.Inventory
local Store = Inventory.Store
local Records = {}
Inventory.Records = Records

T.Options.Register({ key = "records.on", type = "toggle", default = true, page = "inventory", name = L["Remember your items"], desc = L["Bags, bank, worn gear and mail of each character, so you can look them up anywhere"] })
T.Options.Register({ key = "records.tip", type = "toggle", default = true, page = "inventory", name = L["Who has it, in the tooltip"], desc = L["Lists your characters that have the item, and where"] })

Records.PLACES = { "bags", "bank", "worn", "mail" }
Records.NAMES = { bags = L["Bags"], bank = L["Bank"], worn = L["Worn"], mail = L["Mail"] }

local BAGS = { 0, 1, 2, 3, 4, 5, -1 }
local FIRST_BANK, LAST_BANK, LAST_WORN = 6, 14, 19
-- Seconds from a change until it is read, so that a batch of them is read once.
local PAUSE = 1
-- The most characters in a tooltip. The stone that everyone has says nothing.
local MOST, HEARTHSTONE = 6, 6948

local Get = T.Settings.Get
local AWAY = { bank = true, mail = true } -- only known while they are open
local due, waiting = {}, false -- place -> true when it has to be read again
local atBank, atMail = false, false
local visited = {}             -- bank and mail: read since they were opened
local totals = {}              -- name -> { [item ID] = { bags = n, bank = n, ... } }

local function people()
	local saved = T.Settings.Place("inventory")
	if type(saved.people) ~= "table" then saved.people = {} end
	return saved.people
end

-- ---------------------------------------------------------------------------
-- Reading the game
-- ---------------------------------------------------------------------------

-- Adds an item to a list: by its identity, so that stacks come together.
local function put(list, link, id, count)
	link = link and match(link, "item:[%-%d:]+") or id and "item:" .. id
	if not link then return end
	local key = Store.Key(link)
	local at = list.at[key]
	if at then
		list.counts[at] = list.counts[at] + count
	else
		at = #list.links + 1
		list.at[key], list.links[at], list.counts[at] = at, link, count
	end
end

local function readBags(list, bags)
	local slots = 0
	for _, bag in ipairs(bags) do
		local size = C_Container.GetContainerNumSlots(bag) or 0
		slots = slots + size
		for slot = 1, size do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info then put(list, info.hyperlink, info.itemID, info.stackCount or 1) end
		end
	end
	-- No slots at all: the game has not told yet, and what was known stays.
	return slots > 0
end

local bankBags = {}
for bag = FIRST_BANK, LAST_BANK do bankBags[#bankBags + 1] = bag end

local readers = {
	bags = function(list) return readBags(list, BAGS) end,
	bank = function(list) return atBank and readBags(list, bankBags) end,
	worn = function(list)
		for slot = 1, LAST_WORN do
			local id = GetInventoryItemID("player", slot)
			if id then put(list, GetInventoryItemLink("player", slot), id, 1) end
		end
		return true
	end,
	mail = function(list)
		if not atMail then return false end
		for letter = 1, GetInboxNumItems() do
			for i = 1, ATTACHMENTS_MAX_RECEIVE do
				local _, id, _, count = GetInboxItem(letter, i)
				if id then put(list, GetInboxItemLink and GetInboxItemLink(letter, i), id, count or 1) end
			end
		end
		return true
	end,
}

-- closing: the bank or the mailbox just closed. Nothing in it can then mean that the game has
-- already put it away.
local function read(place, closing)
	local list = { at = {}, links = {}, counts = {} }
	if not readers[place](list) or closing and #list.links == 0 then return false end
	visited[place] = true
	local all, me = people(), T.Settings.Me()
	local mine = type(all[me]) == "table" and all[me] or {}
	all[me] = mine
	mine.class = select(2, UnitClass("player"))
	local lines = { seen = time() }
	for i, link in ipairs(list.links) do lines[i] = link .. ";" .. list.counts[i] end
	mine[place] = lines
	totals[me] = nil
	return true
end

-- Bags and worn gear wait for the end of a fight.
local function mayRead(place)
	return AWAY[place] or not InCombatLockdown()
end

-- Reads what is due.
function Records.Flush(closing)
	waiting = false
	if not Get("records.on") then return end
	local any = false
	for _, place in ipairs(Records.PLACES) do
		if due[place] and mayRead(place) then
			due[place] = nil
			any = read(place, closing == true) or any
		end
	end
	if any then T.Fire("RecordsChanged") end
end

local function later(place)
	due[place] = true
	if not waiting and mayRead(place) then
		waiting = true
		C_Timer.After(PAUSE, function() Records.Flush() end)
	end
end

-- The bank or the mailbox changed. Taking out the last thing is written down at once, as after
-- closing nothing in it proves nothing.
local function changed(place)
	later(place)
	if not visited[place] or not Get("records.on") then return end
	local list = { at = {}, links = {}, counts = {} }
	if readers[place](list) and #list.links == 0 and read(place) then
		due[place] = nil
		T.Fire("RecordsChanged")
	end
end

-- ---------------------------------------------------------------------------
-- Asking
-- ---------------------------------------------------------------------------

-- Names of the characters there is something of: this one first, then by name.
function Records.People()
	local names, me = {}, T.Settings.Me()
	for name, one in pairs(people()) do
		if type(name) == "string" and type(one) == "table" then names[#names + 1] = name end
	end
	sort(names, function(a, b)
		if (a == me) ~= (b == me) then return a == me end
		return a < b
	end)
	return names
end

function Records.Class(name)
	local one = people()[name]
	return type(one) == "table" and one.class or nil
end

-- When a place was read, or nil when it never was.
function Records.Seen(name, place)
	local one = people()[name]
	local lines = type(one) == "table" and one[place]
	return type(lines) == "table" and tonumber(lines.seen) or nil
end

-- Calls fn(link, count) for every kind of item in a place.
function Records.Each(name, place, fn)
	local one = people()[name]
	local lines = type(one) == "table" and one[place]
	if type(lines) ~= "table" then return end
	for _, line in ipairs(lines) do
		local link, count = match(line, "^(item:[%-%d:]+);(%d+)$")
		if link then fn(link, tonumber(count)) end
	end
end

function Records.Forget(name)
	people()[name] = nil
	totals[name] = nil
	T.Fire("RecordsChanged")
end

local function total(name)
	local all = totals[name]
	if not all then
		all = {}
		for _, place in ipairs(Records.PLACES) do
			Records.Each(name, place, function(link, count)
				local id = tonumber(match(link, "item:(%d+)"))
				if id then
					all[id] = all[id] or {}
					all[id][place] = (all[id][place] or 0) + count
				end
			end)
		end
		totals[name] = all
	end
	return all
end

-- Who has an item: { { name, count, words }, ... }, the most first, and how many in all.
function Records.Who(id)
	local list, sum = {}, 0
	for _, name in ipairs(Records.People()) do
		local has = total(name)[id]
		if has then
			local count, words = 0, {}
			for _, place in ipairs(Records.PLACES) do
				if has[place] then
					count = count + has[place]
					words[#words + 1] = Records.NAMES[place] .. " " .. has[place]
				end
			end
			list[#list + 1] = { name = name, count = count, words = concat(words, ", "), only = has.bags == count }
			sum = sum + count
		end
	end
	sort(list, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		return a.name < b.name
	end)
	return list, sum
end

local function onItem(tip, data)
	if tip ~= GameTooltip and tip ~= ItemRefTooltip or not Get("records.on") or not Get("records.tip") then return end
	local id = data.id
	-- A recipe shows what it makes as well; only the first item is meant.
	if Hidden(id) or not id or id == HEARTHSTONE or tip:GetPrimaryTooltipData() ~= data then return end
	local list, sum = Records.Who(id)
	-- What only lies in the bags you carry can be seen there.
	if #list == 0 or #list == 1 and list[1].name == T.Settings.Me() and list[1].only then return end
	local r, g, b = T.Theme.Color("onNightVariant")
	for i = 1, math.min(MOST, #list) do
		local one = list[i]
		local color = RAID_CLASS_COLORS[Records.Class(one.name)]
		tip:AddDoubleLine(one.name, one.words, color and color.r or 1, color and color.g or 1, color and color.b or 1, r, g, b)
	end
	if #list > 1 then
		tip:AddDoubleLine(L["Together"], sum, r, g, b, 1, 1, 1)
	end
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------

local handlers = {
	PLAYER_ENTERING_WORLD = function() later("bags"); later("worn") end,
	BAG_UPDATE_DELAYED = function()
		later("bags")
		if atBank then changed("bank") end
	end,
	PLAYERBANKSLOTS_CHANGED = function() if atBank then changed("bank") end end,
	PLAYER_EQUIPMENT_CHANGED = function() later("worn") end,
	BANKFRAME_OPENED = function() atBank, visited.bank = true, nil; later("bank") end,
	BANKFRAME_CLOSED = function()
		-- What changed in the last second.
		if due.bank then Records.Flush(true) end
		atBank, due.bank = false, nil
	end,
	MAIL_SHOW = function() atMail, visited.mail = true, nil end,
	MAIL_INBOX_UPDATE = function() if atMail then changed("mail") end end,
	MAIL_CLOSED = function()
		if due.mail then Records.Flush(true) end
		atMail, due.mail = false, nil
	end,
	PLAYER_REGEN_ENABLED = function() if next(due) then later(next(due)) end end,
	PLAYER_LOGOUT = function() if next(due) then Records.Flush(true) end end,
}

HUD.Part(function()
	local events = CreateFrame("Frame")
	for event in pairs(handlers) do events:RegisterEvent(event) end
	events:SetScript("OnEvent", function(_, event) handlers[event]() end)
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onItem)
	-- After a reload in a fight this runs when the world was already entered.
	later("bags")
	later("worn")
	T.Listen("SettingChanged", function(key)
		if key == "records.on" and Get(key) then later("bags"); later("worn") end
	end)
end)
