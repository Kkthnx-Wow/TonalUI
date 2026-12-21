--[[-----------------------------------------------------------------------------
	Saved settings. Profiles are shared by the account, each character remembers
	which one it uses, and only values that differ from the default are stored.
-----------------------------------------------------------------------------]]

local _, T = ...

local pairs, type, next, wipe, tonumber = pairs, type, next, wipe, tonumber
local sort = table.sort

local DEFAULT = "Default"
local VERSION = 1
local POINTS = { CENTER = true, LEFT = true, RIGHT = true, TOP = true, BOTTOM = true, TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true }

local Settings = {}
T.Settings = Settings

local db, character, profile

local function cleanName(name)
	name = type(name) == "string" and name:match("^%s*(.-)%s*$")
	return name ~= "" and name or nil
end

local function use(name)
	db.characters[character] = name ~= DEFAULT and name or nil
	profile = db.profiles[name]
end

function Settings.Init()
	db = type(TonalUIDB) == "table" and TonalUIDB or {}
	TonalUIDB = db
	db.version = db.version or VERSION
	if type(db.profiles) ~= "table" then
		db.profiles = {}
	end
	if type(db.characters) ~= "table" then
		db.characters = {}
	end
	for name, values in pairs(db.profiles) do
		if type(values) ~= "table" then
			db.profiles[name] = {}
		end
	end
	db.profiles[DEFAULT] = db.profiles[DEFAULT] or {}
	-- On Forever this gives first name and surname. Only the two together are unique,
	-- and the realm functions return nothing.
	local first, surname = UnitName("player")
	character = surname and surname ~= "" and first .. " " .. surname or first
	use(Settings.Current())
end

-- Before login this gives the default.
function Settings.Get(key)
	local def = T.Options.Get(key)
	local value = profile and profile[key]
	if value ~= nil then
		value = T.Options.Clean(def, value)
	end
	if value == nil then
		return def.default
	end
	return value
end

function Settings.Set(key, value)
	local def = T.Options.Get(key)
	value = T.Options.Clean(def, value)
	if value == nil or value == Settings.Get(key) then
		return
	end
	if value == def.default then
		profile[key] = nil
	else
		profile[key] = value
	end
	T.Fire("SettingChanged", key, value)
end

-- A table that remembers where a window is. Shared by all profiles.
function Settings.Place(name)
	local place = db[name]
	if type(place) ~= "table" then
		place = {}
		db[name] = place
	elseif type(place.x or 0) ~= "number" or type(place.y or 0) ~= "number" then
		-- Only the place: the table may hold more, such as the marks of the inventory.
		place.x, place.y = nil, nil
	end
	return place
end

-- Where the player put a part of the HUD: a point of the screen and the distance from it in dp.
-- Fractions matter: a whole dp is not always a whole pixel.
-- Kept as one text, so copying a profile never shares it. nil when it was not moved.
function Settings.Position(id)
	local text = profile["place." .. id]
	if type(text) == "string" then
		local point, x, y = text:match("^(%u+) (%-?%d+%.?%d*) (%-?%d+%.?%d*)$")
		if POINTS[point] then
			return point, tonumber(x), tonumber(y)
		end
	end
end

function Settings.SetPosition(id, point, x, y)
	profile["place." .. id] = point and ("%s %.2f %.2f"):format(point, x, y) or nil
end

-- The money in copper of every character, and the name of this one.
function Settings.Purse()
	if type(db.money) ~= "table" then
		db.money = {}
	end
	return db.money, character
end

-- Whether this character keeps another addon's unit frames.
function Settings.IsKept()
	return type(db.keepOther) == "table" and db.keepOther[character] == true
end

function Settings.SetKept(kept)
	if type(db.keepOther) ~= "table" then
		db.keepOther = {}
	end
	db.keepOther[character] = kept or nil
end

-- The first-run setup, once for each character.
function Settings.IsSetupDone()
	return type(db.setup) == "table" and db.setup[character] == true
end

function Settings.SetSetupDone()
	if type(db.setup) ~= "table" then
		db.setup = {}
	end
	db.setup[character] = true
end

function Settings.Current()
	local name = db.characters[character]
	return name and db.profiles[name] and name or DEFAULT
end

-- Numbers count as numbers, so "Raid 2" comes before "Raid 10".
local function sortKey(name)
	return (name:lower():gsub("%d+", function(digits)
		return ("0"):rep(12 - #digits) .. digits
	end))
end

local function before(a, b)
	if (a == "Default") ~= (b == "Default") then
		return a == "Default"
	end
	local x, y = sortKey(a), sortKey(b)
	if x ~= y then
		return x < y
	end
	return a < b
end

function Settings.List()
	local names = {}
	for name in pairs(db.profiles) do
		names[#names + 1] = name
	end
	sort(names, before)
	return names
end

function Settings.Create(name, copyFrom)
	name = cleanName(name)
	if not name or db.profiles[name] then
		return false
	end
	local values = {}
	for key, value in pairs(copyFrom and db.profiles[copyFrom] or values) do
		values[key] = value
	end
	db.profiles[name] = values
	return true
end

function Settings.Switch(name)
	if not db.profiles[name] then
		return false
	end
	if name ~= Settings.Current() then
		use(name)
		T.Fire("ProfileChanged")
	end
	return true
end

function Settings.Delete(name)
	if name == DEFAULT or not db.profiles[name] then
		return false
	end
	local wasCurrent = name == Settings.Current()
	db.profiles[name] = nil
	for who, used in pairs(db.characters) do
		if used == name then
			db.characters[who] = nil
		end
	end
	if wasCurrent then
		use(DEFAULT)
		T.Fire("ProfileChanged")
	end
	return true
end

function Settings.Reset()
	if next(profile) ~= nil then
		wipe(profile)
		T.Fire("ProfileChanged")
	end
end
