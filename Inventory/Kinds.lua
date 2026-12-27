--[[-----------------------------------------------------------------------------
	Bags for one kind of thing: what they hold, and the color and picture their slots get. Used by
	our inventory and on the game's bag and bank windows.

	The game gives each bag a bit field, 0 for a bag that takes anything
	(C_Container.GetContainerNumFreeSlots), and names none of the bits. They are from
	warcraft.wiki.gg/wiki/ItemFamily, read 2026-12-26. Which bags there are in Forever is from
	thott.bot, build 71619: quivers, ammo pouches and bags for soul shards, herbs, enchanting,
	mining, leatherworking and skinning. The others share one color.

	The pictures are the game's own for empty slots of such bags. It has them, but its bag windows
	do not use them. We draw them without their brown and let them glow faintly in our color.

	The reagent bag is known by its place (ContainerFrame.lua:104). What bit field it has was not
	seen yet.
-----------------------------------------------------------------------------]]

local _, T = ...

local Theme, Media = T.Theme, T.Media
local ipairs, band = ipairs, bit.band
local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots

local Kinds = {}
T.BagKinds = Kinds

local KEYS, REAGENTS = -1, 5
local PICTURE = "bags-item-slot-"
-- What is cut off a picture, the frame drawn into it.
local EDGE = 0.08

-- { bits, color, picture }. A bag with several of them is the first that fits.
local BITS = {
	{ 0x1, "Ammo", "quivers" }, -- arrows
	{ 0x2, "Ammo", "ammobags" }, -- bullets
	{ 0x4, "Soul", "soulBags" },
	{ 0x20, "Herb", "herbBags" },
	{ 0x40, "Enchant", "enchantingbags" },
	{ 0x400, "Ore", "miningBags" },
	{ 0x8 + 0x2000000, "Leather", "leatherworkingBags" }, -- leatherworking, skinning
	{ 0x10, "Other", "inscriptionBags" },
	{ 0x80, "Other", "engineeringBags" },
	{ 0x100, "Other", "keychain" },
	{ 0x200, "Other", "gemBags" },
	{ 0x8000, "Other", "tackleboxes" },
	{ 0x10000, "Other", "cookingbags" },
}

-- The color of a bag, a name in the roles of the palette, and its picture. nil for one that takes anything.
function Kinds.Of(bag, family)
	if bag == REAGENTS then return "Reagent", "reagentBags" end
	if bag == KEYS then return "Other", "keychain" end
	if not family or family == 0 then return nil end
	for _, entry in ipairs(BITS) do
		if band(family, entry[1]) ~= 0 then return entry[2], entry[3] end
	end
	return "Other"
end

-- Bags whose free slots take the same things have the same answer. Arrows do not fit where
-- bullets do, though both have one color.
function Kinds.Group(bag, family)
	return bag == REAGENTS and "Reagent" or family or 0
end

-- ---------------------------------------------------------------------------
-- On a slot
-- ---------------------------------------------------------------------------

local tiles = setmetatable({}, { __mode = "k" })    -- button -> its tint
local pictures = setmetatable({}, { __mode = "k" }) -- button -> the picture on it, made when first needed
local roles = setmetatable({}, { __mode = "k" })    -- tint or picture -> its color
local dark = setmetatable({}, { __mode = "k" })     -- button -> true in a window of the game, always on dark ground

local function paint(texture)
	texture:SetVertexColor(Theme.Color(roles[texture]))
end

local function repaint(texture, role)
	if roles[texture] ~= role then
		roles[texture] = role
		paint(texture)
	end
end

-- Over the tile of an empty slot and below everything else.
function Kinds.Dress(button, night)
	local tile = button:CreateTexture(nil, "BACKGROUND", nil, 0)
	tile:SetAllPoints(button)
	tile:SetTexture(Media.IconShape)
	tile:Hide()
	tiles[button], dark[button] = tile, night or nil
	roles[tile] = "bagOther"
	Theme.Bind(tile, paint)
end

local function newPicture(button)
	local picture = button:CreateTexture(nil, "BACKGROUND", nil, 1)
	picture:SetAllPoints(button)
	picture:SetDesaturated(true)
	-- Adds light only, so its dark ground takes the color of the tint.
	picture:SetBlendMode("ADD")
	Media.ClipIcon(picture, button)
	roles[picture] = "bagOtherArt"
	Theme.Bind(picture, paint)
	pictures[button] = picture
	return picture
end

-- Shows on an empty slot what its bag is for. bag, family: as for Kinds.Of. Without them, nothing.
function Kinds.Show(button, bag, family)
	local kind, name
	if bag then kind, name = Kinds.Of(bag, family) end
	local tile, picture = tiles[button], pictures[button]
	tile:SetShown(kind ~= nil)
	-- A build of the game without the picture still has the color.
	local info = name and C_Texture.GetAtlasInfo(PICTURE .. name)
	if picture then picture:SetShown(info ~= nil) end
	if not kind then return end
	repaint(tile, (dark[button] and "nightBag" or "bag") .. kind)
	if not info then return end
	picture = picture or newPicture(button)
	local left, right, top, bottom = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
	local x, y = (right - left) * EDGE, (bottom - top) * EDGE
	picture:SetTexture(info.file)
	picture:SetTexCoord(left + x, right - x, top + y, bottom - y)
	repaint(picture, "bag" .. kind .. "Art")
end

-- The same for a bag as the game knows it now.
function Kinds.ShowAt(button, bag)
	local _, family = GetContainerNumFreeSlots(bag)
	Kinds.Show(button, bag, family)
end

-- For the tests.
function Kinds.Parts(button)
	return tiles[button], pictures[button]
end
