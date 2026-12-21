local _, T = ...
local M = T.Messages
local R = {}
M.Rows = R

local GROUP_GAP = 300

local function dayOf(t)
	return date("%Y%j", t)
end

local function received(msg)
	return not msg.o and not msg.n
end

-- The message the unread ones start with, or nil.
function R.FirstUnread(messages, unread)
	if type(messages) ~= "table" or type(unread) ~= "number" or issecretvalue(unread) or unread < 1 then
		return nil
	end
	local seen, first = 0, nil
	for i = #messages, 1, -1 do
		if received(messages[i]) then
			seen, first = seen + 1, messages[i]
			if seen >= unread then
				break
			end
		end
	end
	return first
end

-- The rows without those for the time, or with them under each group instead.
local function moveTimes(rows, below)
	local moved = {}
	for _, row in ipairs(rows) do
		if row.type ~= "time" then
			moved[#moved + 1] = row
		end
		if below and row.last then
			moved[#moved + 1] = { type = "time", t = row.msg.t, o = row.msg.o and true or false }
		end
	end
	return moved
end

-- `newFrom` is the message the "new" row goes above, or nil. `times` is where the look
-- wants the time of a group: "below" it, in a block ("inside", "insideTop"), else above it.
function R.Build(messages, newFrom, times)
	local rows = {}
	if type(messages) ~= "table" then
		return rows
	end
	local day, side, lastT, open

	for _, msg in ipairs(messages) do
		local theirDay = dayOf(msg.t)
		if theirDay ~= day then
			day, open = theirDay, false
			rows[#rows + 1] = { type = "date", t = msg.t }
		end
		if msg == newFrom then
			open = false
			rows[#rows + 1] = { type = "new" }
		end
		if msg.n then
			open = false
			rows[#rows + 1] = { type = "notice", msg = msg }
		else
			local own = msg.o and true or false
			if not open or own ~= side or msg.t - lastT > GROUP_GAP then
				rows[#rows + 1] = { type = "time", t = msg.t, o = own }
				open = true
			end
			side, lastT = own, msg.t
			rows[#rows + 1] = { type = "message", msg = msg }
		end
	end

	for i, row in ipairs(rows) do
		if row.type == "message" then
			row.first = not rows[i - 1] or rows[i - 1].type ~= "message"
			row.last = not rows[i + 1] or rows[i + 1].type ~= "message"
			row.position = row.first and (row.last and "single" or "first") or row.last and "last" or "middle"
		end
	end
	if times == "below" or times == "inside" or times == "insideTop" then
		return moveTimes(rows, times == "below")
	end
	return rows
end
