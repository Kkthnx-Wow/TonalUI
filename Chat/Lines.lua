--[[-----------------------------------------------------------------------------
	What can be done to a line of chat besides web addresses: short names of channels, and the
	player's name and words in color. Chat/Copy.lua changes the stored line, once for all of
	it. Also the tooltip of a link under the pointer, and the arrow keys in the typing field.
-----------------------------------------------------------------------------]]

local _, T = ...

local Chat, Shell, Theme, L = T.Chat, T.Shell, T.Theme, T.L
local Get, SafeCall, Lower = T.Settings.Get, T.SafeCall, T.Lower
local ipairs, pairs, type, byte, find, sub, issecretvalue = ipairs, pairs, type, string.byte, string.find, string.sub, issecretvalue

-- ---------------------------------------------------------------------------
-- Names of channels
-- ---------------------------------------------------------------------------

-- The game's name in brackets -> ours. It is read from the texts the game writes a line with, and
-- never written there: that would taint the chat.
local short = {}
for kind, letters in pairs({
	GUILD = L["G"], OFFICER = L["O"], PARTY = L["P"], PARTY_LEADER = L["PL"], PARTY_GUIDE = L["PL"], RAID = L["R"], RAID_LEADER = L["RL"], INSTANCE_CHAT = L["I"], INSTANCE_CHAT_LEADER = L["IL"],
}) do
	local words = _G["CHAT_" .. kind .. "_GET"]
	local name = type(words) == "string" and words:match("^|Hchannel:[^|]*|h(%b[])|h")
	if name then
		short[name] = "[" .. letters .. "]"
	end
end

-- The short form of what a link shows, or nil. "[2. Trade - City]" is only its number. The notices of
-- joined and left channels have other links and keep the whole name.
function Chat.ShortName(link, words)
	if find(link, "^channel:channel:") then
		local number = words:match("^%[(%d+)%. ")
		return number and "[" .. number .. "]"
	end
	return find(link, "^channel:") and short[words]
end

-- ---------------------------------------------------------------------------
-- The player's name and words
-- ---------------------------------------------------------------------------

-- Only what people say to several at once. A whisper is for the player anyway.
local SAID = {}
for _, kind in ipairs({ "SAY", "YELL", "EMOTE", "GUILD", "OFFICER", "PARTY", "PARTY_LEADER", "PARTY_GUIDE", "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER", "CHANNEL", "COMMUNITIES_CHANNEL" }) do
	SAID["CHAT_MSG_" .. kind] = true
end

-- In small letters, the name first.
local wanted = {}

local function readWords()
	wanted = {}
	if not Get("chat.mention") then
		return
	end
	local name = UnitName("player")
	if not issecretvalue(name) and name then
		wanted[1] = Lower(name:match("^%S+") or name)
	end
	for word in Get("chat.words"):gmatch("[^%s,]+") do
		wanted[#wanted + 1] = Lower(word)
	end
end

-- Whether the sign that ends or begins at a place belongs to a word. Letters of Chinese and Korean
-- have three bytes and no spaces between words, so they end a word, as punctuation does.
local function isLetter(text, at, forward)
	local code = byte(text, at)
	if not code then
		return false
	elseif code < 128 then
		return find(sub(text, at, at), "%w") ~= nil
	end
	while not forward and code and code < 192 do
		at = at - 1
		code = byte(text, at)
	end
	return code ~= nil and code >= 195 and code < 224
end

-- Where a wanted word is in a text of small letters, from a place on.
local function nextWord(text, from)
	local first, last
	for _, word in ipairs(wanted) do
		local at = from
		while true do
			local a, b = find(text, word, at, true)
			if not a or first and a >= first then
				break
			elseif byte(word) >= 224 or not isLetter(text, a - 1) and not isLetter(text, b + 1, true) then
				first, last = a, b
				break
			end
			at = b + 1
		end
	end
	return first, last
end

-- Whether a line may hold one of the words: said by someone else, and for several.
function Chat.MayMention(text, event, args)
	if not wanted[1] or issecretvalue(event) or not event or not SAID[event] or type(args) ~= "table" then
		return false
	end
	local who, me = args[12], UnitGUID("player")
	if issecretvalue(who) or issecretvalue(me) or who == me then
		return false
	end
	return nextWord(Lower(text), 1) ~= nil
end

-- One run without spaces with the words in it in color, or nil when there are none.
-- apart(part) fits a part in color into the color around it.
function Chat.MarkWords(text, apart)
	local low = Lower(text)
	local first, last = nextWord(low, 1)
	if not first or #low ~= #text then
		return nil
	end
	-- Not the primary color: it follows the class, and as a mage, shaman or warlock it is almost that of party
	-- chat. Web addresses have it too.
	local color, out, at = "|cff" .. T.Color.ToHex(Theme.Color("nightYellow")):sub(2), "", 1
	while first do
		out = out .. sub(text, at, first - 1) .. apart(color .. sub(text, first, last) .. "|r")
		at = last + 1
		first, last = nextWord(low, at)
	end
	return out .. sub(text, at)
end

-- Rings once for what comes at the same time or is shown in two windows. In seconds.
local QUIET, rung = 3, nil

function Chat.Mentioned(frame)
	if not Get("chat.mentionSound") then
		return
	end
	if not rung or GetTime() - rung >= QUIET then
		rung = GetTime()
		PlaySound(SOUNDKIT.UI_BNET_TOAST)
	end
	if not frame:IsVisible() then
		Chat.MarkTab(frame)
	end
end

-- ---------------------------------------------------------------------------
-- Links under the pointer
-- ---------------------------------------------------------------------------

local KINDS = { item = true, spell = true, quest = true, enchant = true, achievement = true }

-- Whether the game has a tooltip for a link. For Messages too.
function Chat.HasTooltip(link)
	return type(link) == "string" and not issecretvalue(link) and KINDS[link:match("^(%a+):")] or false
end

local pointed

local function fill(tip)
	tip:SetHyperlink(pointed)
end

local function onEnter(_, frame, link)
	local card = Get("chat.hover") and Chat.HasTooltip(link) and Chat.Card(frame)
	if card then
		pointed = link
		SafeCall(Shell.ShowTip, card, fill)
	end
end

function Chat.LeaveLink(frame)
	local card = Chat.Card(frame)
	if card then
		Shell.HideTip(card)
	end
end

local function onLeave(_, frame)
	Chat.LeaveLink(frame)
end

-- ---------------------------------------------------------------------------
-- Arrow keys
-- ---------------------------------------------------------------------------

-- Typing field -> how the game had it. The list of names below the field changes it for a while and
-- puts back what it found (AutoComplete.lua:171-174, 238).
local boxes = {}

function Chat.SetArrows(box)
	if Get("chat.arrows") then
		if boxes[box] == nil then
			boxes[box] = box:GetAltArrowKeyMode()
		end
		box:SetAltArrowKeyMode(false)
	elseif boxes[box] ~= nil then
		box:SetAltArrowKeyMode(boxes[box])
		boxes[box] = nil
	end
end

-- ---------------------------------------------------------------------------

function Chat.StartLines()
	readWords()
	EventRegistry:RegisterCallback("ChatFrame.OnHyperlinkEnter", onEnter, Chat)
	EventRegistry:RegisterCallback("ChatFrame.OnHyperlinkLeave", onLeave, Chat)
	local function refresh()
		readWords()
		for _, name in ipairs(CHAT_FRAMES) do
			Chat.SetArrows(_G[name].editBox)
		end
	end
	T.Listen("ProfileChanged", refresh)
	T.Listen("SettingChanged", function(key)
		if key == "chat.mention" or key == "chat.words" or key == "chat.arrows" then
			refresh()
		end
	end)
end
