--[[-----------------------------------------------------------------------------
	Chat setup, for the first-run setup: five tabs (General, Log, Whispers, Trade, Loot).
	Channels the player joined stay; trade channels move to their own tab. The game keeps all of
	this per character. Nothing here is protected, but it waits for the end of a fight anyway,
	because it replaces windows the player may be typing in.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, Chat = T.L, T.Chat
local ipairs, pairs, issecretvalue = ipairs, pairs, issecretvalue

-- The game's message groups. A group this client does not have is skipped by the game itself
-- (ChatFrameMixin:AddMessageGroup looks it up in ChatTypeGroup first).
local GENERAL = {
	"SAY", "EMOTE", "YELL", "GUILD", "OFFICER", "GUILD_ACHIEVEMENT", "GUILD_DISCORD",
	"MONSTER_SAY", "MONSTER_EMOTE", "MONSTER_YELL", "MONSTER_WHISPER", "MONSTER_BOSS_EMOTE", "MONSTER_BOSS_WHISPER",
	"PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER",
	"BG_HORDE", "BG_ALLIANCE", "BG_NEUTRAL", "SYSTEM", "ERRORS", "AFK", "DND", "IGNORED", "ACHIEVEMENT",
	"CHANNEL", "BN_INLINE_TOAST_ALERT", "TARGETICONS", "PING",
}
local WHISPERS = { "WHISPER", "BN_WHISPER" }
local LOOT = { "COMBAT_XP_GAIN", "COMBAT_HONOR_GAIN", "COMBAT_FACTION_CHANGE", "LOOT", "CURRENCY", "MONEY", "SKILL", "TRADESKILLS", "OPENING" }

local function groups(frame, list)
	frame:RemoveAllMessageGroups()
	for _, group in ipairs(list) do
		frame:AddMessageGroup(group)
	end
end

-- Trade channels by their number, so the names are in the game's language. Forever also has a
-- trade channel of its own for the zone.
local function isTrade(name)
	local trade = C_ChatInfo.GetChannelShortcutForChannelID(2)
	return name == "TradeLocal" or (trade and trade ~= "" and name:find(trade, 1, true) == 1)
end

-- Every channel shown in any window now, so none is lost.
local function joined()
	local list, seen = {}, {}
	for _, name in ipairs(CHAT_FRAMES) do
		local frame = _G[name]
		for _, channel in pairs(frame and frame.channelList or {}) do
			if type(channel) == "string" and not seen[channel] then
				seen[channel] = true
				list[#list + 1] = channel
			end
		end
	end
	return list
end

local function window(name, list)
	local frame = FCF_OpenNewWindow(name, true)
	if frame then
		FCF_SetLocked(frame, true)
		groups(frame, list or {})
	end
	return frame
end

-- With a controller the game asks each typing field for the focus while its windows change
-- (FloatingChatFrame.lua:133, 2284, 2301). A hidden answer would be an error halfway through.
local function hidesFocus()
	for _, name in ipairs(CHAT_FRAMES) do
		local frame = _G[name]
		if frame and frame.editBox and issecretvalue(frame.editBox:HasFocus()) then
			return true
		end
	end
	return false
end

-- Returns false when nothing was changed: in combat, or with true after it while the game hides
-- where the focus is.
function Chat.Setup()
	if InCombatLockdown() then
		return false
	end
	if T.Pad.On() and hidesFocus() then
		return false, true
	end
	local channels = joined()
	FCF_ResetChatWindows()
	local general = ChatFrame1
	FCF_SetLocked(general, true)
	groups(general, GENERAL)
	general:RemoveAllChannels()
	FCF_SetLocked(ChatFrame2, true)
	window(L["Whispers"], WHISPERS)
	local trade = window(L["Trade"])
	window(L["Loot"], LOOT)
	for _, channel in ipairs(channels) do
		if isTrade(channel) then
			if trade then
				trade:AddChannel(channel)
			end
		else
			general:AddChannel(channel)
		end
	end
	FCF_SelectDockFrame(general)
	if Chat.Refresh then
		Chat.Refresh()
	end
	return true
end
