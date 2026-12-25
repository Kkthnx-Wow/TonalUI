--[[-----------------------------------------------------------------------------
	Options as data: what each one is called, what it accepts and its default.
	The settings window is built from this list.
-----------------------------------------------------------------------------]]

local _, T = ...

local ipairs, type, error = ipairs, type, error
local floor, min, max = math.floor, math.min, math.max

local Options = {}
T.Options = Options

local list, byKey = {}, {}

local clean = {
	toggle = function(_, value)
		if type(value) == "boolean" then
			return value
		end
	end,
	range = function(def, value)
		if type(value) ~= "number" or value ~= value then
			return nil
		end
		value = min(def.max, max(def.min, value))
		-- Rounding to 4 places makes 0.8 + 4 * 0.05 equal to a default of 1.
		value = def.min + floor((value - def.min) / def.step + 0.5) * def.step
		return floor(min(def.max, value) * 10000 + 0.5) / 10000
	end,
	choice = function(def, value)
		for _, allowed in ipairs(def.values) do
			if value == allowed then
				return value
			end
		end
	end,
	-- Letters, digits and what separates them, so that nothing in a shared profile is code.
	text = function(_, value)
		if type(value) == "string" and #value <= 1000 and value:match("^[%w_,;]*$") then
			return value
		end
	end,
	-- Words that the player types, in any language. Without a bar, so nothing in them is one of the game's codes.
	words = function(_, value)
		if type(value) == "string" and #value <= 400 and value:match("^[%w\128-\255 ,'%-]*$") then
			return value
		end
	end,
	color = function(_, value)
		if type(value) == "string" and value:match("^#%x%x%x%x%x%x$") then
			return value:upper()
		end
	end,
}

function Options.Register(def)
	if byKey[def.key] then
		error("TonalUI: option registered twice: " .. def.key, 2)
	elseif Options.Clean(def, def.default) ~= def.default then
		error("TonalUI: bad default for option: " .. def.key, 2)
	end
	byKey[def.key] = def
	list[#list + 1] = def
end

function Options.Get(key)
	return byKey[key] or error("TonalUI: unknown option: " .. tostring(key), 3)
end

function Options.Known(key)
	return byKey[key] ~= nil
end

-- The value made valid, or nil when nothing can be made of it.
function Options.Clean(def, value)
	return clean[def.type](def, value)
end

-- Every option, in the order they were registered.
function Options.List()
	return list
end

-- Options without a page are for developers and are not found.
function Options.Search(text)
	local found = {}
	text = T.Lower(text:match("^%s*(.-)%s*$"))
	if text == "" then
		return found
	end
	local inDescription = {}
	for _, def in ipairs(list) do
		if not def.page then
			-- Skipped.
		elseif T.Lower(def.name):find(text, 1, true) then
			found[#found + 1] = def
		elseif T.Lower(def.desc):find(text, 1, true) then
			inDescription[#inDescription + 1] = def
		end
	end
	for _, def in ipairs(inDescription) do
		found[#found + 1] = def
	end
	return found
end
