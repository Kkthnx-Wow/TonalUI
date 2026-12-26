--[[-----------------------------------------------------------------------------
	"Open in Messages" in the game's menu of a player, after the user's own addon Missive.
	The menu of the game is only added to, through its own Menu.ModifyMenu.
-----------------------------------------------------------------------------]]

local _, T = ...
local M = T.Messages
local L = T.L

-- The game's menus of someone who can be whispered, by the end of "MENU_UNIT_".
local CHARACTERS = {
	"PLAYER", "ENEMY_PLAYER", "PARTY", "RAID_PLAYER", "RAID", "TARGET", "FOCUS", "FRIEND", "FRIEND_OFFLINE",
	"GUILD", "GUILD_OFFLINE", "CHAT_ROSTER", "COMMUNITIES_WOW_MEMBER", "COMMUNITIES_GUILD_MEMBER",
	"RECENT_ALLY", "RECENT_ALLY_OFFLINE",
}
local FRIENDS = { "BN_FRIEND", "BN_FRIEND_OFFLINE" }

local function readable(value)
	return not issecretvalue(value) and type(value) == "string" and value ~= ""
end

local function isSelf(name, guid)
	local own = UnitGUID("player")
	if guid and not issecretvalue(own) and guid == own then
		return true
	end
	local mine = T.Settings.Me()
	return mine and M.Identity.Lower(mine) == M.Identity.Lower(name)
end

-- Who a menu is about, or nil. Nothing is made of a name, surname or GUID that is hidden.
local function characterFrom(context)
	local name, surname, guid, unit = context.name, context.surname, context.guid, context.unit
	if not readable(name) or issecretvalue(surname) or issecretvalue(guid) or issecretvalue(unit) then
		return nil
	end
	if unit then
		-- A creature has this menu too when it is the target.
		local isPlayer = UnitIsPlayer(unit)
		if issecretvalue(isPlayer) or not isPlayer then
			return nil
		end
	end
	-- The game gives the two names apart or as one.
	local separator = Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR
	if readable(surname) and not name:find(separator, 1, true) then
		name = name .. separator .. surname
	end
	if isSelf(name, guid) then
		return nil
	end
	return M.Identity.Character(name, guid)
end

local function friendFrom(context)
	return readable(context.battleTag) and M.Identity.BattleNet(context.battleTag) or nil
end

local function addTo(menus, whoIn)
	for _, which in ipairs(menus) do
		Menu.ModifyMenu("MENU_UNIT_" .. which, function(_, root, context)
			local id = not issecretvalue(context) and type(context) == "table" and whoIn(context)
			if not id then
				return
			end
			root:CreateDivider()
			root:CreateButton(L["Open in Messages"], function()
				M.Sending:Start(id)
				M.Window.Open(id.key, true)
			end)
		end)
	end
end

-- The names of the key in Bindings.xml, for the game's own key page.
BINDING_HEADER_TONALUI = "TonalUI"
BINDING_NAME_TONALUI_MESSAGES = L["Open or close your conversations"]
BINDING_NAME_TONALUI_REPLY = L["Answer the last whisper"]

function M.AddToMenus()
	if Menu and Menu.ModifyMenu then
		addTo(CHARACTERS, characterFrom)
		addTo(FRIENDS, friendFrom)
	end
end
