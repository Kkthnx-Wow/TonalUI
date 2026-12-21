--[[-----------------------------------------------------------------------------
	Speech bubbles on a card of ours. The game makes them and uses them again, and does not
	announce a new one, so they are looked for after someone spoke. In dungeons and raids
	addons may not touch them, and they keep the look of the game.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Controls, Media, dp = T.HUD, T.Bars, T.Controls, T.Media, T.dp
local ipairs, max, issecretvalue, After, GetTime = ipairs, math.max, issecretvalue, C_Timer.After, GetTime

-- In dp, and for how many seconds to look for a new bubble.
local RADIUS, SIDE, OVER, WAIT = 16, 14, 10, 0.5
local TAIL_WIDE, TAIL_HIGH = 16, 8

local EVENTS = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_MONSTER_PARTY", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER" }

local dressed = {}

local function fit(card)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", card.words, "TOPLEFT", -dp(SIDE), dp(OVER))
	card:SetPoint("BOTTOMRIGHT", card.words, "BOTTOMRIGHT", dp(SIDE), -dp(OVER))
	card.tail:SetSize(dp(TAIL_WIDE), dp(TAIL_HIGH))
	card.tail:SetPoint("TOP", card, "BOTTOM", 0, 0)
end

-- The part of a bubble that holds its text and pictures.
local function dress(holder)
	dressed[holder] = true
	HUD.Strip(holder)
	local card = HUD.Layer(holder)
	card:SetFrameLevel(max(0, holder:GetFrameLevel() - 1))
	card.words = holder.String
	HUD.Backdrop(card, RADIUS, 0.5, "night")
	card.tail = Controls.Line(card, "night")
	card.tail:SetTexture(Media.Tail)
	HUD.Veil(card.tail)
	card.fit = fit
	fit(card)
end

local function look()
	local bubbles = C_ChatBubbles.GetAllChatBubbles()
	if issecretvalue(bubbles) then
		return
	end
	for _, bubble in ipairs(bubbles) do
		if not issecretvalue(bubble) and not bubble:IsForbidden() then
			local holder = bubble:GetChildren()
			if holder and not dressed[holder] and holder.String and not holder:IsForbidden() then
				T.SafeCall(dress, holder)
			end
		end
	end
end

-- Each message is looked for on the next frame, when the game has made its bubble. A slower
-- look follows for a while, for bubbles the game makes later; looking every frame would make a
-- table and a timer each frame for as long as the chat is busy.
local SLOW = 0.1
local stop, looking, soon = 0, false, false
local function lookSoon()
	soon = false
	look()
end
local function keepLooking()
	look()
	looking = GetTime() < stop
	if looking then
		After(SLOW, keepLooking)
	end
end

HUD.Part(function()
	if not T.Settings.Get("bubbles.on") then
		return
	end
	local _, size, flags = ChatBubbleFont:GetFont()
	if size and size > 0 then
		ChatBubbleFont:SetFont(Media.Regular, size, flags or "")
	end
	local watcher = CreateFrame("Frame")
	for _, event in ipairs(EVENTS) do
		watcher:RegisterEvent(event)
	end
	watcher:SetScript("OnEvent", function()
		stop = GetTime() + WAIT
		if not soon then
			soon = true
			After(0, lookSoon)
		end
		if not looking then
			looking = true
			After(SLOW, keepLooking)
		end
	end)
end)
