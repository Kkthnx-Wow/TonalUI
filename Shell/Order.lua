--[[-----------------------------------------------------------------------------
	Where each item of the status bar stands. The option keeps three lists of ids, for the left,
	the middle and the right: "clock,date;;money,bags". An item it does not name, such as a new
	one, stands at the end of its own side.
-----------------------------------------------------------------------------]]

local _, T = ...

local Shell = T.Shell
local ipairs, insert, remove, concat = ipairs, table.insert, table.remove, table.concat

local ZONES = { "left", "middle", "right" }
Shell.Zones = ZONES

-- zone -> ids in their order. A new table each time.
function Shell.Order()
	local known, order = {}, { left = {}, middle = {}, right = {} }
	for _, def in ipairs(Shell.Items) do
		known[def.id] = def
	end
	local at = 0
	for part in (T.Settings.Get("status.order") .. ";"):gmatch("([^;]*);") do
		at = at + 1
		for id in part:gmatch("[^,]+") do
			if known[id] and ZONES[at] then
				insert(order[ZONES[at]], id)
				known[id] = nil
			end
		end
	end
	for _, def in ipairs(Shell.Items) do
		if known[def.id] then
			insert(order[def.side], def.id)
		end
	end
	return order
end

local function find(order, id)
	for _, zone in ipairs(ZONES) do
		for i, other in ipairs(order[zone]) do
			if other == id then
				return zone, i
			end
		end
	end
end

local function save(order)
	local parts = {}
	for i, zone in ipairs(ZONES) do
		parts[i] = concat(order[zone], ",")
	end
	T.Settings.Set("status.order", concat(parts, ";"))
end

-- to: -1 or 1 for a step within its list, or a zone, where it goes to the end.
function Shell.MoveItem(id, to)
	local order = Shell.Order()
	local zone, i = find(order, id)
	if not zone or zone == to then
		return
	end
	local place = to
	if to == -1 or to == 1 then
		if not order[zone][i + to] then
			return
		end
		place = zone
	end
	remove(order[zone], i)
	insert(order[place], place == zone and i + to or #order[place] + 1, id)
	save(order)
end
