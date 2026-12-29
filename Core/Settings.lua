--[[-----------------------------------------------------------------------------
	Saved settings. Profiles are shared by the account, each character remembers
	which one it uses, and only values that differ from the default are stored.
-----------------------------------------------------------------------------]]

local _, T = ...

local pairs, type, next, wipe, tonumber, pcall = pairs, type, next, wipe, tonumber, pcall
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

-- Mouse and controller have places of their own in the same profile: "place.player" is the one for the
-- mouse, "place.pad.player" the one for the controller. So no part may have an id that begins with "pad.".
local placeKey = "place."

-- prefix: "" or "pad.". HUD/Movers.lua says once which set counts, before the first part is built.
function Settings.PlaceSet(prefix)
	placeKey = "place." .. prefix
end

-- Where the player put a part of the HUD: a point of the screen and the distance from it in dp.
-- Fractions matter: a whole dp is not always a whole pixel.
-- Kept as one text, so copying a profile never shares it. nil when it was not moved: a place of the
-- other set never counts, because one for the mouse can lie on the controller buttons.
function Settings.Position(id)
	local text = profile[placeKey .. id]
	if type(text) == "string" then
		local point, x, y = text:match("^(%u+) (%-?%d+%.?%d*) (%-?%d+%.?%d*)$")
		if POINTS[point] then
			return point, tonumber(x), tonumber(y)
		end
	end
end

-- True when that is another place than before.
function Settings.SetPosition(id, point, x, y)
	local key, place = placeKey .. id, point and ("%s %.2f %.2f"):format(point, x, y) or nil
	local moved = profile[key] ~= place
	profile[key] = place
	return moved
end

-- First name and surname of this character.
function Settings.Me()
	return character
end

-- How long each flight takes in seconds, by "from > to". The same for all characters.
function Settings.Flights()
	if type(db.flights) ~= "table" then
		db.flights = {}
	end
	return db.flights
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
	if (a == DEFAULT) ~= (b == DEFAULT) then
		return a == DEFAULT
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

function Settings.Has(name)
	return db.profiles[name] ~= nil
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

-- ---------------------------------------------------------------------------
-- Profiles as text
-- ---------------------------------------------------------------------------

local MARK, LONGEST = "TonalUI1:", 40000

-- The current profile as one line of text, to keep or to give to someone.
function Settings.Export()
	local code = C_EncodingUtil
	return MARK .. code.EncodeBase64(code.CompressString(code.SerializeCBOR(profile)))
end

local function decode(text)
	local code = C_EncodingUtil
	return code.DeserializeCBOR(code.DecompressString(code.DecodeBase64(text)))
end

-- A new profile from such a text. It comes from a stranger, so only options that exist and places
-- of the known form are taken. What acts by itself (sells, pays, joins groups) or saves what others
-- said the player turns on.
-- Returns false when the text is none of ours or the name is taken.
function Settings.Import(name, text)
	name = cleanName(name)
	text = type(text) == "string" and text:gsub("%s", "") or ""
	if not name or db.profiles[name] or #text > LONGEST or text:sub(1, #MARK) ~= MARK then
		return false
	end
	local ok, values = pcall(decode, text:sub(#MARK + 1))
	if not ok or type(values) ~= "table" then
		return false
	end
	local taken = {}
	for key, value in pairs(values) do
		if type(key) ~= "string" or key:match("^auto%.") or key == "chat.keep" then
			-- Skipped.
		elseif T.Options.Known(key) then
			taken[key] = T.Options.Clean(T.Options.Get(key), value)
		elseif key:match("^place%.[%w_%.]+$") and type(value) == "string" and #value < 60 and value:match("^%u+ %-?%d+%.?%d* %-?%d+%.?%d*$") then
			taken[key] = value
		end
	end
	db.profiles[name] = taken
	return true
end
