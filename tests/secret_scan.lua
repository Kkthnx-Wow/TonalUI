-- Reads Lua source and finds answers of the game that can be secret and are used unasked: in a condition,
-- a comparison, a sum or as the key of a table. The stand-in cannot catch those (see Fake.hide in fake.lua).
-- It follows an answer into a local up to the first question about it, and no further: not into fields,
-- tables or other functions.
local Scan = {}

local function set(words)
	local all = {}
	for word in words:gmatch("%S+") do all[word] = true end
	return all
end

-- In front of an answer and behind it. Joining texts is allowed with a secret one, and what stands
-- last behind "and" or "or" is handed on unread.
local BEFORE, AFTER = set("== ~= < > <= >= + - * / % ^ [ #"), set("== ~= < > <= >= + - * / % ^")
local ASKED_BEFORE, ASKED_AFTER = set("if elseif while until not"), set("and or then do")
-- These may be handed anything: they ask first, and answer something plain.
local ASKS = set("issecretvalue known yes readable Hidden canaccessvalue")
local OPENS, CLOSES = set("function do then repeat"), set("end until")
-- What an answer may stand behind where it is kept.
local STARTS = set("= , and or not")
local WORDS = set("if elseif while until and or not then do return function local end else repeat for in break nil true false")

local function tokens(source)
	local list, at, line = {}, 1, 1
	local function skip(text) for _ in text:gmatch("\n") do line = line + 1 end end
	while at <= #source do
		local text = source:match("^%s+", at)
		local plain = true
		if not text then
			local comment = source:match("^%-%-", at) or ""
			local level = source:match("^%[(=*)%[", at + #comment)
			if level then
				local _, stop = source:find("]" .. level .. "]", at, true)
				text = source:sub(at, stop)
				plain = comment ~= ""
			elseif comment ~= "" then
				text = source:match("^[^\n]*", at)
			end
		end
		if text and plain then
			skip(text)
			at = at + #text
		else
			local quote = source:match("^[\"']", at)
			if not text and quote then
				local stop = at + 1
				while source:sub(stop, stop) ~= quote do stop = stop + (source:sub(stop, stop) == "\\" and 2 or 1) end
				text = source:sub(at, stop)
			end
			local isText = text ~= nil
			text = text or source:match("^[%a_][%w_]*", at) or source:match("^%d[%w.]*", at) or source:match("^%.%.%.?", at) or source:match("^[=~<>]=", at) or source:sub(at, at)
			list[#list + 1] = { text = isText and '""' or text, said = isText and text:sub(2, -2) or nil, line = line, name = not isText and text:find("^[%a_]") ~= nil and not WORDS[text] }
			skip(text)
			at = at + #text
		end
	end
	return list
end

local PAIRS = { ["("] = ")", ["["] = "]", ["{"] = "}" }

-- The place of the bracket that belongs to the one at a place. Works in both directions.
local function match(list, at, step)
	local depth = 0
	repeat
		local text = list[at].text
		if PAIRS[text] then depth = depth + step elseif text == ")" or text == "]" or text == "}" then depth = depth - step end
		at = at + step
	until depth == 0
	return at - step
end

-- Where an expression such as a.b[1]:Name begins.
local function first(list, at)
	while list[at - 1] and (list[at - 1].text == "." or list[at - 1].text == ":") do
		at = at - 2
		while list[at].text == ")" or list[at].text == "]" do at = match(list, at, -1) - 1 end
	end
	return at
end

local function text(list, at) return list[at] and list[at].text or "" end

-- How what lies between two places is read: "value" in a sum, comparison or as a key, "truth" when it is
-- only asked whether there is one. nil when it is only handed on.
local function read(list, from, to)
	while text(list, from - 1) == "(" and text(list, to + 1) == ")" and not (list[from - 2] and (list[from - 2].name or text(list, from - 2) == ")" or text(list, from - 2) == "]")) do
		from, to = from - 1, to + 1
	end
	local before, after = text(list, from - 1), text(list, to + 1)
	if (after == "==" or after == "~=") and text(list, to + 2) == "nil" then
		return "truth"
	elseif BEFORE[before] or AFTER[after] then
		return "value"
	elseif ASKED_BEFORE[before] or ASKED_AFTER[after] then
		return "truth"
	end
end

-- Whether that is an error with a secret answer. "if text" and "text == nil" are none (measured in the
-- game, 2026-12-25), and of numbers and tables nobody knows.
local function faulty(how, letter)
	return letter ~= "n" and (how == "value" or how == "truth" and letter ~= "t")
end

-- The places where an answer kept in a local is read before anybody asked whether it is secret.
local function follow(list, name, letter, at, report)
	local depth, last = 0, nil
	while list[at] do
		local word = list[at].text
		-- A new value ends it, but answer = answer and more reads the old one first.
		if last and list[at].line > last then return end
		if OPENS[word] then
			depth = depth + 1
		elseif CLOSES[word] then
			depth = depth - 1
			if depth < 0 then return end
		elseif word == "elseif" or word == "else" then
			depth = depth - 1
			if depth < 0 then return end
			if word == "else" then depth = depth + 1 end
		elseif word == name and list[at].name and text(list, at - 1) ~= "." and text(list, at - 1) ~= ":" then
			if text(list, at - 1) == "(" and ASKS[text(list, at - 2)] then return end
			-- Another local of that name.
			if text(list, at - 1) == "local" then return end
			if text(list, at + 1) == "=" then
				last = list[at].line
			elseif not PAIRS[text(list, at + 1)] and text(list, at + 1) ~= "." and text(list, at + 1) ~= ":" and faulty(read(list, at, at), letter) then
				report(list[at].line)
				return
			end
		end
		at = at + 1
	end
end

-- kinds: name -> kind and answers, see secret_names.lua. Returns a list of { name, kind, line, kept, own }: kept is
-- the local that held the answer, own means that it was asked about "player" and nobody else.
function Scan.Find(source, kinds)
	local list, found = tokens(source), {}
	local known = setmetatable({}, { __index = kinds })
	-- local after = C_Timer.After: another name for the same function.
	for at = 1, #list do
		if text(list, at) == "local" then
			local names, stop = {}, at + 1
			while list[stop] and list[stop].name do
				names[#names + 1] = list[stop].text
				stop = stop + (text(list, stop + 1) == "," and 2 or 1)
			end
			if text(list, stop) == "=" then
				local n, from = 1, stop + 1
				while list[from] and list[from].name do
					local to = from
					while text(list, to + 1) == "." do to = to + 2 end
					if names[n] and names[n] ~= text(list, to) and kinds[text(list, to)] and text(list, to + 1) ~= "(" then known[names[n]] = kinds[text(list, to)] end
					if text(list, to + 1) ~= "," then break end
					n, from = n + 1, to + 2
				end
			end
		end
	end
	for at = 1, #list do
		local from, to, name = nil, nil, nil
		if list[at].name and text(list, at + 1) == "(" and known[list[at].text] then
			name, from, to = list[at].text, first(list, at), match(list, at + 1, 1)
		elseif text(list, at) == ")" and text(list, at + 1) == "(" then
			-- (this or That)(unit)
			from = match(list, at, -1)
			for inner = from, at do
				if list[inner].name and known[list[inner].text] and text(list, inner + 1) ~= "(" then name = list[inner].text end
			end
			to = match(list, at + 1, 1)
		end
		if name and text(list, from - 1) ~= "function" then
			local own = list[to - 1].said == "player" and text(list, to - 2) == "("
			local kind, types = known[name]:match("^(%S+) ?(.*)$")
			-- select(2, Answer()) is the second answer, and those behind it.
			local skip = 0
			if text(list, from - 1) == "," and text(list, from - 3) == "(" and text(list, from - 4) == "select" then
				skip = (tonumber(text(list, from - 2)) or 1) - 1
				from, to = from - 4, to + 1
			end
			local function report(line, kept) found[#found + 1] = { name = name, kind = kind, line = line, kept = kept, own = own } end
			if faulty(read(list, from, to), types:sub(skip + 1, skip + 1)) then
				report(list[at].line)
			elseif STARTS[text(list, from - 1)] then
				-- local a, b = Answer(): which of the names it fills.
				local back, comma = from - 1, 0
				while list[back] and text(list, back) ~= "=" do
					local word = text(list, back)
					if word == ")" or word == "]" or word == "}" then
						back = match(list, back, -1)
					elseif word == "," then
						comma = comma + 1
					elseif PAIRS[word] or WORDS[word] and not STARTS[word] and word ~= "nil" then
						back = 0
					end
					back = back - 1
				end
				local names, start = {}, back - 1
				while list[start] and list[start].name do
					table.insert(names, 1, list[start].text)
					start = start - 1
					if text(list, start) == "," then start = start - 1 end
				end
				if text(list, start) == "local" then
					local last = text(list, to + 1) ~= ","
					for n = comma + 1, last and #names or math.min(comma + 1, #names) do
						local place = skip + n - comma
						follow(list, names[n], types:sub(place, place), to + 1, function(line) report(line, names[n]) end)
					end
				end
			end
		end
	end
	return found
end

return Scan
