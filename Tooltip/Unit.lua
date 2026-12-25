--[[-----------------------------------------------------------------------------
	What a tooltip says about units and items, on top of what the game writes. The game's own
	lines stay. What the game hides is left as it is.
-----------------------------------------------------------------------------]]

local _, T = ...

local Tips, Values, Theme, L = T.Tips, T.Values, T.Theme, T.L
local Get = T.Settings.Get
local Hidden = T.Values.Hidden
local InCombatLockdown, UnitTokenFromGUID, UnitName, UnitExists = InCombatLockdown, UnitTokenFromGUID, UnitName, UnitExists
local GetGuildInfo, UnitIsAFK, UnitIsDND, IsShiftKeyDown = GetGuildInfo, UnitIsAFK, UnitIsDND, IsShiftKeyDown

-- The guild stands in one of the first lines below the name.
local GUILD_LINES = 3
-- The icon of a role behind the name, in dp: half of its smallest file, below that it gets jagged.
local ROLE = 16

local function colored(words, r, g, b)
	return "|cff" .. T.Color.ToHex(r, g, b):sub(2) .. words .. "|r"
end

local function paintGuild(tip, unit)
	local guild, rank = GetGuildInfo(unit)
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
			if Get("tip.details") and not Hidden(rank) and rank and rank ~= "" then
				line:SetText(words .. " " .. colored(rank, Theme.Color("onNightVariant")))
			end
			return
		end
	end
end

-- Behind the name: away or busy, in brackets because names have two parts here, and the role in the group. Only what the game does not hide.
local function addDetails(tip, unit, line)
	local words = line:GetText()
	if Hidden(words) or not words then
		return
	end
	local away, busy, more = UnitIsAFK(unit), UnitIsDND(unit), ""
	-- Should the game write its own sign there, one is enough.
	if words:find(_G.CHAT_FLAG_AFK or "<AFK>", 1, true) or words:find(_G.CHAT_FLAG_DND or "<DND>", 1, true) then
		away, busy = false, false
	end
	if not Hidden(away) and away then
		more = " " .. colored("(" .. L["Away"] .. ")", Theme.Color("onNightVariant"))
	elseif not Hidden(busy) and busy then
		more = " " .. colored("(" .. L["Busy"] .. ")", Theme.Color("onNightVariant"))
	end
	local role = Values.Role(unit)
	if role ~= "NONE" then
		more = more .. " " .. T.Media.RoleMark(role, T.dp(ROLE) / T.Bars.Scaled(tip))
	end
	if more ~= "" then
		line:SetText(words .. more)
	end
end

local function addTarget(tip, unit)
	local target = unit .. "target"
	local there = UnitExists(target)
	if Hidden(there) or not there then
		return
	end
	local name, surname = UnitName(target)
	if Hidden(name) or Hidden(surname) or not name then
		return
	end
	if Values.IsPlayer(target) then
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
		if Get("tip.details") then
			T.SafeCall(addDetails, tip, unit, first)
		end
	end
	paintGuild(tip, unit)
	if Get("tip.target") then
		addTarget(tip, unit)
	end
end

-- True keeps the game from showing it.
local function refuse(tip)
	if Tips.Card(tip) and Get("tip.calm") and InCombatLockdown() and not IsShiftKeyDown() then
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
