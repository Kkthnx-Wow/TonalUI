--[[-----------------------------------------------------------------------------
	What a tooltip says about units and items, on top of what the game writes. The game's own
	lines stay. What the game hides is left as it is.
-----------------------------------------------------------------------------]]

local _, T = ...

local Tips, Values, Theme, L = T.Tips, T.Values, T.Theme, T.L
local Get = T.Settings.Get
local Hidden = T.Values.Hidden
local InCombatLockdown, UnitTokenFromGUID, UnitName, UnitExists, UnitIsUnit = InCombatLockdown, UnitTokenFromGUID, UnitName, UnitExists, UnitIsUnit
local GetGuildInfo = GetGuildInfo

-- The guild stands in one of the first lines below the name.
local GUILD_LINES = 3

local function paintGuild(tip, unit)
	local guild = GetGuildInfo(unit)
	if Hidden(guild) or not guild then
		return
	end
	for i = 2, GUILD_LINES do
		local line = tip:GetLeftLine(i)
		local words = line and line:GetText()
		if Hidden(words) or not words then
			return
		elseif words:find(guild, 1, true) then
			line:SetTextColor(Theme.Color("nightPrimary"))
			return
		end
	end
end

local function colored(words, r, g, b)
	return "|cff" .. T.Color.ToHex(r, g, b):sub(2) .. words .. "|r"
end

local function addTarget(tip, unit)
	local target = unit .. "target"
	local there = UnitExists(target)
	if Hidden(there) or not there then
		return
	end
	local name, surname = UnitName(target)
	local you = UnitIsUnit(target, "player")
	if Hidden(name) or Hidden(surname) or Hidden(you) or not name then
		return
	end
	if you then
		name = colored(L["You"], Theme.Color("nightDanger"))
	else
		if surname and surname ~= "" then
			name = name .. " " .. surname
		end
		local r, g, b = Values.Color(target, true)
		if Hidden(r) then
			return
		end
		name = colored(name, r, g, b)
	end
	tip:AddLine(L["Target: %s"]:format(name), Theme.Color("onNightVariant"))
end

local function onUnit(tip, data)
	local card = Tips.Card(tip)
	if not card or Hidden(data.guid) or not data.guid then
		return
	end
	local unit = UnitTokenFromGUID(data.guid)
	if Hidden(unit) or not unit then
		return
	end
	local r, g, b = Values.Color(unit, true)
	card.health:SetLook(r, g, b)
	local first = tip:GetLeftLine(1)
	if first then
		first:SetTextColor(r, g, b)
	end
	paintGuild(tip, unit)
	if Get("tip.target") then
		addTarget(tip, unit)
	end
end

-- True keeps the game from showing it.
local function refuse(tip)
	if Tips.Card(tip) and Get("tip.calm") and InCombatLockdown() then
		tip:Hide()
		return true
	end
end

local function onItem(tip, data)
	if not Tips.Card(tip) or not Get("tip.quality") or tip:GetPrimaryTooltipData() ~= data then
		return
	end
	local id = data.id
	if Hidden(id) or Hidden(data.hyperlink) or not id then
		return
	end
	local quality = C_Item.GetItemQualityByID(data.hyperlink or id)
	if Hidden(quality) or not quality or quality < Enum.ItemQuality.Uncommon then
		return
	end
	local color = ITEM_QUALITY_COLORS[quality]
	if color then
		Tips.Ring(tip, color.r, color.g, color.b)
	end
end

function Tips.Fill()
	local kinds = Enum.TooltipDataType
	TooltipDataProcessor.AddTooltipPreCall(kinds.Unit, refuse)
	TooltipDataProcessor.AddTooltipPostCall(kinds.Unit, onUnit)
	TooltipDataProcessor.AddTooltipPostCall(kinds.Item, onItem)
end
