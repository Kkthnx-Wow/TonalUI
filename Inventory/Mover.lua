--[[-----------------------------------------------------------------------------
	Moves items between the bags and the bank, when the player asks for it at the bank. One stack
	at a time: pick it up, put it down, and wait until the server has moved it. Everything is read
	from the game again before each move, so it does no harm when the player moves things meanwhile.

	Only C_Container is called, never a function of the game's bank window: that would leave our
	marks on it, and the game would then refuse the player's own clicks there. It never moves
	anything during a fight.
-----------------------------------------------------------------------------]]

local _, T = ...

local L = T.L
local ipairs, pcall, error, print, wipe, min = ipairs, pcall, error, print, wipe, math.min
local band = bit.band
local C_Container, C_Item, After, GetTime = C_Container, C_Item, C_Timer.After, GetTime
local GetCursorInfo, CursorHasItem, ClearCursor, SpellIsTargeting, InCombatLockdown = GetCursorInfo, CursorHasItem, ClearCursor, SpellIsTargeting, InCombatLockdown

local Inventory = T.Inventory
local Store, Rules = Inventory.Store, Inventory.Rules
local Mover = {}
Inventory.Mover = Mover

-- The keyring is left out: only keys go there.
local BAGS, BANK, REAGENTS = { 0, 1, 2, 3, 4, 5 }, { 6, 7, 8, 9, 10, 11, 12, 13, 14 }, 5
-- Seconds between two looks at a move, until a move counts as failed, and how long to wait for items
-- the game has not loaded yet.
local LOOK, PATIENCE, LOADING = 0.05, 3, 2

local running = false
local loading           -- until when it waits for items to load
local job               -- what is being done, an entry of JOBS
local places = {}       -- what is to be moved, as records of look
local at                -- the place it is at
local move              -- the move the server has not answered: { place, count, room, target, slot, till }
local refused = {}      -- "bag:item ID" and "bag:slot:item ID" that did not take the item, and those item IDs
local moved = 0
local full, kept = false, false -- something found no room; something stayed for another reason

-- ---------------------------------------------------------------------------
-- What is moved
-- ---------------------------------------------------------------------------

local function marked(record)
	return Rules.Mark(record) ~= nil
end

-- A look at one slot, as a record that Rules understands. nil when it is empty.
local function look(bag, slot)
	local info = C_Container.GetContainerItemInfo(bag, slot)
	if not info then
		return nil
	end
	local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
	return {
		bag = bag, slot = slot, key = Store.Key(info.hyperlink), link = info.hyperlink, id = info.itemID,
		count = info.stackCount, quality = info.quality, bound = info.isBound, filtered = info.isFiltered, locked = info.isLocked,
		quest = quest and (quest.isQuestItem or quest.questID ~= nil) or false,
	}
end

-- The items that lie in the bank now, by key.
local banked = {}

local function readBanked()
	wipe(banked)
	for _, bag in ipairs(BANK) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local link = C_Container.GetContainerItemID(bag, slot) and C_Container.GetContainerItemLink(bag, slot)
			local key = Store.Key(link)
			if key then
				banked[key] = true
			end
		end
	end
end

-- take: out of the bank. Favorites and marked junk stay in the bags, whatever is asked for.
local JOBS = {
	materials = { wants = function(record) return not marked(record) and Rules.IsMaterial(record) end },
	known = { wants = function(record) return not marked(record) and banked[record.key] end },
	take = { take = true, wants = Rules.IsMaterial },
	found = { search = true, wants = function(record) return not marked(record) and not record.filtered end },
	takefound = { search = true, take = true, wants = function(record) return not record.filtered end },
}

local function anyFiltered(bags)
	for _, bag in ipairs(bags) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.isFiltered then
				return true
			end
		end
	end
	return false
end

-- True while the game's search leaves something out. It is one search for bags and bank.
function Mover.Searching()
	return anyFiltered(BAGS) or anyFiltered(BANK)
end

-- ---------------------------------------------------------------------------
-- Where it goes
-- ---------------------------------------------------------------------------

-- A stack of the same item with room -> bag, slot, how many more fit.
local function findStack(bags, record, most)
	for _, bag in ipairs(bags) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			if C_Container.GetContainerItemID(bag, slot) == record.id and not refused[bag .. ":" .. slot .. ":" .. record.id] then
				local there = look(bag, slot)
				if there and not there.locked and there.key == record.key and there.bound == record.bound and there.count < most then
					return bag, slot, most - there.count
				end
			end
		end
	end
end

-- An empty slot. special: in a bag for this kind of thing, or else in one for anything.
local function findEmpty(bags, record, special)
	local item = Store.ItemFor(record)
	-- What a bag says here is what it holds, not where it fits.
	local family = item and item.class ~= Enum.ItemClass.Container and item.class ~= Enum.ItemClass.Quiver and C_Item.GetItemFamily(record.link) or 0
	for _, bag in ipairs(bags) do
		local free, holds = C_Container.GetContainerNumFreeSlots(bag)
		if free > 0 and not refused[bag .. ":" .. record.id] then
			local fits
			if bag == REAGENTS then
				fits = special and item and item.reagent
			elseif (holds or 0) == 0 then
				fits = not special
			else
				fits = special and band(family, holds) ~= 0
			end
			if fits then
				for slot = 1, C_Container.GetContainerNumSlots(bag) do
					if not C_Container.GetContainerItemID(bag, slot) then
						return bag, slot
					end
				end
			end
		end
	end
end

-- -> bag, slot, and how many fit there on top of a stack, or nil when the slot is empty.
local function findRoom(record)
	local bags = job.take and BAGS or BANK
	local item = Store.ItemFor(record)
	local most = item and item.stack or 1
	if most > 1 then
		local bag, slot, room = findStack(bags, record, most)
		if bag then
			return bag, slot, room
		end
	end
	local bag, slot = findEmpty(bags, record, true)
	if not bag then
		bag, slot = findEmpty(bags, record, false)
	end
	return bag, slot
end

-- ---------------------------------------------------------------------------
-- Moving
-- ---------------------------------------------------------------------------

local function say(words)
	print("TonalUI: " .. words)
end

local function isAtBank()
	local window = _G.BankFrame
	return window ~= nil and window:IsShown()
end

-- The player holds something, or is choosing what a spell or an item is for. Picking up an item would
-- then use it on that item.
local function hasHandsFull()
	return GetCursorInfo() ~= nil or SpellIsTargeting()
end

-- why: what kept it from moving everything, or nil. silent: say nothing when nothing was moved.
local function finish(why, silent)
	-- What was sent still arrives, also when the player leaves.
	if move then
		moved = moved + min(move.count, move.room or move.count)
	end
	running, move = false, nil
	local words
	if moved > 0 then
		words = (job.take and L["Taken out of the bank: %d"] or L["Put in the bank: %d"]):format(moved)
		if why then
			words = L["%s. %s."]:format(words, why)
		end
	else
		words = why or L["Nothing to move"]
	end
	if moved > 0 or not silent then
		say(words)
	end
	wipe(places)
	wipe(refused)
	wipe(banked)
end

local function refuse(target, slot, room, id)
	refused[room and target .. ":" .. slot .. ":" .. id or target .. ":" .. id] = true
	refused[id] = true
end

-- Looks at what the server made of the last move. True when it is over. Both ends count: a slot that only
-- seems empty would get the next item too, and the game would swap the two.
local function isAnswered()
	local place = move.place
	local info = C_Container.GetContainerItemInfo(place.bag, place.slot)
	local left = info and Store.Key(info.hyperlink) == place.key and info.stackCount or 0
	local there = C_Container.GetContainerItemInfo(move.target, move.slot)
	if left < move.count and not (info and info.isLocked) and there and not there.isLocked then
		moved = moved + move.count - left
		return true
	end
	return false
end

-- What the job wants, into places. False while the game has not loaded an item that may belong to it.
local function gather()
	wipe(places)
	kept = false
	local loaded = true
	for _, bag in ipairs(job.take and BANK or BAGS) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local record = look(bag, slot)
			if record and record.key then
				local item = Store.ItemFor(record)
				if item and not item.loaded then
					loaded = false
				end
				if job.wants(record) then
					if record.locked then
						kept = true
					else
						places[#places + 1] = record
					end
				end
			end
		end
	end
	return loaded
end

local step

-- An error must not leave it running, or the button would do nothing until a reload.
local function try()
	local fine, trouble = pcall(step)
	if not fine then
		running, move = false, nil
		error(trouble, 0)
	end
end

local function goOn()
	After(LOOK, try)
end

function step()
	if not running then
		return
	elseif move then
		if isAnswered() then
			move = nil
		elseif isAtBank() and not InCombatLockdown() then
			if GetTime() < move.till then
				return goOn()
			end
			-- It may still come, so nothing else is sent after it.
			move = nil
			return finish(L["The game did not move everything"])
		end
	end
	if not isAtBank() then
		return finish(nil, true)
	elseif InCombatLockdown() then
		return finish(L["Not during a fight"])
	elseif hasHandsFull() then
		return finish(L["Put down what you hold first"])
	elseif loading then
		if not gather() and GetTime() < loading then
			return goOn()
		end
		loading = nil
	end
	local place = places[at]
	if not place then
		return finish(full and (job.take and L["Your bags are full"] or L["The bank is full"])
			or kept and L["The game did not move everything"] or nil)
	end
	local record = look(place.bag, place.slot)
	if not record or record.key ~= place.key then
		at = at + 1
		return goOn()
	elseif record.locked then
		kept, at = true, at + 1
		return goOn()
	end
	local bag, slot, room = findRoom(record)
	if not bag then
		if refused[record.id] then
			kept = true
		else
			full = true
		end
		at = at + 1
		return goOn()
	end
	C_Container.PickupContainerItem(place.bag, place.slot)
	if not CursorHasItem() then
		kept, at = true, at + 1
		return goOn()
	end
	C_Container.PickupContainerItem(bag, slot)
	if CursorHasItem() then
		-- Not taken there: back to where it was, and the next place is tried.
		ClearCursor()
		refuse(bag, slot, room, record.id)
		return goOn()
	end
	move = { place = place, count = record.count, room = room, target = bag, slot = slot, till = GetTime() + PATIENCE }
	goOn()
end

function Mover.IsMoving()
	return running
end

-- what: "materials", "known" (what the bank has already) or "found" (what the search shows) into the
-- bank, "take" (materials) or "takefound" out of it.
function Mover.Start(what)
	if running or not isAtBank() then
		return
	elseif InCombatLockdown() then
		return say(L["Not during a fight"])
	elseif hasHandsFull() then
		return say(L["Put down what you hold first"])
	end
	job = JOBS[what]
	wipe(places)
	wipe(refused)
	moved, full, kept, at, move = 0, false, false, 1, nil
	if what == "known" then
		readBanked()
	end
	loading = (not job.search or Mover.Searching()) and GetTime() + LOADING or nil
	running = true
	try()
end
