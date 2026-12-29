--[[-----------------------------------------------------------------------------
	Our icons for tank, healer, damage and newcomers in the game's group finder and in that for
	guilds, and those of the classes in the first. The game sets its own again on every fill, so
	they are swapped after it, by the name of the picture it has just set. The colors are those
	of the roles, not of the theme.
-----------------------------------------------------------------------------]]

local _, T = ...

local Look, Media = T.Look, T.Media
local ipairs, type, hooksecurefunc = ipairs, type, hooksecurefunc
local UnitClass, UnitGroupRolesAssigned = UnitClass, UnitGroupRolesAssigned

-- The round icon on the page to list yourself, in the units of the window.
local LARGE = 48

local Roles = {}
T.Roles = Roles

-- The game's picture -> ours.
local ROLES = {
	["groupfinder-icon-role-large-tank"] = "TANK",
	["groupfinder-icon-role-large-heal"] = "HEALER",
	["groupfinder-icon-role-large-dps"] = "DAMAGER",
	["groupfinder-icon-role-micro-tank"] = "TANK",
	["groupfinder-icon-role-micro-heal"] = "HEALER",
	["groupfinder-icon-role-micro-dps"] = "DAMAGER",
	["ui-lfg-roleicon-tank"] = "TANK",
	["ui-lfg-roleicon-healer"] = "HEALER",
	["ui-lfg-roleicon-dps"] = "DAMAGER",
	["ui-lfg-roleicon-tank-micro-groupfinder"] = "TANK",
	["ui-lfg-roleicon-healer-micro-groupfinder"] = "HEALER",
	["ui-lfg-roleicon-dps-micro-groupfinder"] = "DAMAGER",
	-- The game knows it, but only Callboard shows it: damage from afar.
	["ui-lfg-roleicon-rangeddps-micro-groupfinder"] = "RANGED",
	["newplayerchat-chaticon-newcomer"] = "NEWCOMER",
}
local CLASSES, NAMES = {}, {}
for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
	CLASSES["groupfinder-icon-class-" .. class:lower()] = class
	CLASSES["classicon-" .. class:lower()] = class -- GetClassAtlas in SharedConstants.lua
	NAMES[class] = true
end

-- How large a texture will be, in pixels. USUAL: the largest size in the rows, in units.
local USUAL = 24
local function pixels(texture)
	-- In a dungeon the names are hidden, and with them the width of what hangs on them.
	local wide = texture:GetWidth()
	if issecretvalue(wide) then
		wide = USUAL
	end
	return wide * texture:GetEffectiveScale() / T.Size.Root:GetEffectiveScale()
end

-- Our icon of a class on a picture of the game, which crops its own from a sheet.
function Roles.Class(texture, class)
	texture:SetTexCoord(0, 1, 0, 1)
	Media.Class(texture, class, pixels(texture))
end

-- By the name of the class, like "HUNTER". Anything else keeps the picture of the game.
function Roles.ClassByName(texture, class)
	if class and not issecretvalue(class) and NAMES[class] then
		Roles.Class(texture, class)
	end
end

-- In the round picture of a window. The icon has room around it, or the round mask would cut its
-- tips: what lies beyond the picture is clear. INSIDE: how large the icon is.
local INSIDE = 28
function Roles.Portrait(window, class)
	local portrait = window.PortraitContainer.portrait
	Roles.Class(portrait, class)
	local beyond = (portrait:GetWidth() / INSIDE - 1) / 2
	portrait:SetTexCoord(-beyond, 1 + beyond, -beyond, 1 + beyond)
end

-- Your own class, where the game shows your specialization.
function Roles.OwnPortrait(window)
	local _, class = UnitClass("player")
	Roles.Portrait(window, class)
end

-- By the number of the class, as lists of members have it. The sheet comes back for one that is hidden.
local SHEET = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"

function Roles.ClassByID(texture, id)
	local info = id and not issecretvalue(id) and C_CreatureInfo.GetClassInfo(id)
	if info then
		Roles.Class(texture, info.classFile)
	else
		texture:SetTexture(SHEET)
	end
end

-- Swaps one picture, if it shows a role or a class. The game's shade for a listing that is gone
-- stays, because that belongs to the texture and not to the picture.
function Roles.Swap(texture)
	local atlas = texture and texture:GetAtlas()
	-- In a dungeon the role and class of others are hidden, and with them the name of the picture.
	-- The game's stays then.
	if issecretvalue(atlas) or not atlas then
		return
	end
	-- The client can hand the name back in another case.
	atlas = atlas:lower()
	if ROLES[atlas] then
		Media.Role(texture, ROLES[atlas], pixels(texture))
	elseif CLASSES[atlas] then
		Roles.Class(texture, CLASSES[atlas])
	end
end

local function mark(atlas, height)
	local name = atlas:lower()
	return ROLES[name] and Media.RoleMark(ROLES[name], height) or CLASSES[name] and Media.ClassMark(CLASSES[name], height) or nil
end

-- The same inside a text. The game writes them as CreateAtlasMarkup does (SharedXMLBase/TextureUtil.lua).
function Roles.InText(text)
	return (text:gsub("|A:([^:|]+):(%d+)[^|]*|a", mark))
end

local function swapAll(list)
	for _, texture in ipairs(list) do
		Roles.Swap(texture)
	end
end

local function swapIcons(display)
	swapAll(display.Icons)
end

-- A button with one of our icons in its middle.
local function dress(button, role)
	local picture = button:GetNormalTexture()
	picture:ClearAllPoints()
	picture:SetPoint("CENTER", button)
	picture:SetSize(LARGE, LARGE)
	Media.Role(picture, role, pixels(picture))
	if button.Background then
		button.Background:SetAlpha(0)
	end
	-- The game's veil for a role your class does not have.
	if button.cover then
		button.cover:ClearAllPoints()
		button.cover:SetAllPoints(picture)
		button.cover:SetTexCoord(0, 1, 0, 1)
		Media.Disc(button.cover, pixels(picture))
		button.cover:SetVertexColor(T.Theme.Color("night"))
	end
end

-- The page to list yourself.
function Roles.Page(page)
	local solo, own, new = page.SoloRoleButtons, page.GroupRoleButtons.RoleIcon, page.NewPlayerFriendlyButton
	dress(solo.Tank, "TANK")
	dress(solo.Healer, "HEALER")
	dress(solo.DPS, "DAMAGER")
	dress(new, "NEWCOMER")
	-- The small sign at its corner says the same once more.
	for _, region in ipairs({ new:GetRegions() }) do
		if region:IsObjectType("Texture") and Look.Shows(region, "newplayerchat-chaticon-newcomer") then
			region:SetAlpha(0)
		end
	end
	local function showOwn(icon)
		local role = UnitGroupRolesAssigned("player")
		if icon == own and role ~= "NONE" then
			dress(own, role)
		end
	end
	hooksecurefunc("LFGListingRoleIcon_UpdateRoleTexture", showOwn)
	showOwn(own)
end

-- A listing. Its rows are filled before they are dressed.
function Roles.Entry(row)
	local data = row.DataDisplay
	Roles.Swap(row.ClassIcon)
	Roles.Swap(row.NewPlayerFriendlyIcon)
	for _, key in ipairs({ "TankIcon", "HealerIcon", "DamagerIcon" }) do
		Roles.Swap(data.RoleCount[key])
	end
	swapAll(data.Solo.Roles)
	swapAll(data.Enumerate.Icons)
end

-- The tooltip of a listing.
function Roles.Tip(tip)
	Roles.Swap(tip.NewPlayerFriendlyIcon)
	swapAll(tip.Leader.Roles)
	for row in tip.memberPool:EnumerateActive() do
		Roles.Swap(row.Role)
	end
end

-- Fills that come without a new row.
function Roles.Follow()
	if type(_G.LFGBrowseUtil_MapRoleStatesToRoleIcons) == "function" then
		hooksecurefunc("LFGBrowseUtil_MapRoleStatesToRoleIcons", swapAll)
	end
	if type(_G.LFGBrowseGroupDataDisplayEnumerate_Update) == "function" then
		hooksecurefunc("LFGBrowseGroupDataDisplayEnumerate_Update", swapIcons)
	end
end
