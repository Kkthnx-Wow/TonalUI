--[[-----------------------------------------------------------------------------
	The game's small notices near the chat: the warning that the world refreshes, friends who
	come online, and the time played. Only their look is ours. The warning also stands clear of
	the typing field, with the button that folds it away at its left.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Chat, Controls, Media, Theme, dp = T.HUD, T.Bars, T.Chat, T.Controls, T.Media, T.Theme, T.dp
local ipairs, max, hooksecurefunc = ipairs, math.max, hooksecurefunc

-- In dp.
local RADIUS, SMALL, GAP = 12, 8, 8

local function addCard(frame, radius, keep)
	HUD.Strip(frame, keep)
	local card = HUD.Layer(frame)
	card:SetAllPoints(frame)
	card:SetFrameLevel(max(0, frame:GetFrameLevel() - 1))
	HUD.Backdrop(card, radius, 2, "night")
end

-- One of our icons on a button of the game.
local function addIcon(button, icon, size)
	local face = HUD.Layer(button)
	face:SetAllPoints(button)
	local glyph = Controls.Glyph(face, icon, size, "onNightVariant")
	glyph:SetPoint("CENTER")
	button:HookScript("OnEnter", function()
		Controls.Paint(glyph, "onNight")
	end)
	button:HookScript("OnLeave", function()
		Controls.Paint(glyph, "onNightVariant")
	end)
end

local function paintText(text)
	text:SetTextColor(Theme.Color("onNight"))
end

-- ---------------------------------------------------------------------------
-- Battle.net toasts
-- ---------------------------------------------------------------------------

-- In dp. The disc stands in the room the game leaves left of the texts.
local DISC, GLYPH = 32, 20
-- In the units of the toast: where the game's texts start.
local TEXTS = 44

-- The game's kinds of toasts with our icon for each. BNet.lua keeps their numbers to itself:
-- 3 broadcast, 4 and 5 friend requests, 6 and 7 community invitations.
local ICONS = { [3] = "chat", [4] = "handshake", [5] = "handshake", [6] = "groups", [7] = "groups" }

local function iconFor(kind)
	return ICONS[kind] or "person"
end

-- The game's picture is a grey figure from an old sheet. A disc of ours takes its place.
local function dressFriend(friend)
	addCard(friend, RADIUS, friend.IconTexture)
	friend.IconTexture:SetAlpha(0)
	local face = HUD.Layer(friend)
	face:SetSize(1, 1)
	local disc = CreateFrame("Frame", nil, face)
	Controls.Shape(disc, "nightRaised", DISC / 2)
	local glyph = Controls.Glyph(disc, "person", GLYPH, "nightPrimary", true)
	glyph:SetPoint("CENTER")
	face.fit = function(self)
		self:ClearAllPoints()
		self:SetPoint("CENTER", friend, "LEFT", TEXTS / 2 * Bars.Scaled(friend), 0)
		disc:SetSize(2 * dp(DISC / 2), 2 * dp(DISC / 2))
		disc:SetPoint("CENTER")
	end
	face:fit()
	-- The game sets the kind just before it shows the toast, also when one is already showing.
	if not _G.AlertFrame_ShowNewAlert then
		return
	end
	hooksecurefunc("AlertFrame_ShowNewAlert", function(frame)
		if frame == friend then
			Controls.SetIcon(glyph, iconFor(friend.toastType), true)
		end
	end)
end

-- The game hangs the stack of toasts by the chat on the column of buttons beside it, which is
-- put away at the edge of the screen. So the stack stands above the card, and above the world
-- refresh warning while that shows. With no room above, it starts below the card.
local LOW = 64
-- How wide a toast is, in units of the game (BNet.xml, SocialToastTemplate).
local WIDE = 250

-- With a large scale the card of the pet can stand where a toast or the warning would. They go above it then.
-- away, width and height are in pixels.
local function clearOfPet(card, cardScale, away, width, height)
	local pet = _G.TonalUIPet
	local left = pet and pet:GetLeft()
	if issecretvalue(left) or not left then
		return away
	end
	local petScale, from = Bars.Scaled(pet), card:GetTop() * cardScale + away
	local x = card:GetLeft() * cardScale
	local over = pet:GetTop() * petScale + dp(GAP)
	if left * petScale < x + width and pet:GetRight() * petScale > x and from < over and from + height > pet:GetBottom() * petScale then
		return away + over - from
	end
	return away
end

local function placeStack()
	local stack, card = _G.ChatAlertFrame, Chat.Card(ChatFrame1)
	if not stack or not card or not card:GetTop() then
		return
	end
	local scale, cardScale = Bars.Scaled(stack), Bars.Scaled(card)
	local warning = _G.ShardTransferImminentFrame
	local away = Chat.InputReach(true) + dp(GAP)
	if warning and warning:IsShown() and warning:GetTop() then
		away = warning:GetTop() * Bars.Scaled(warning) - card:GetTop() * cardScale + dp(GAP)
	end
	away = clearOfPet(card, cardScale, away, WIDE * scale, dp(LOW))
	stack:ClearAllPoints()
	if card:GetTop() * cardScale + away + dp(LOW) <= HUD.Root:GetHeight() then
		stack:SetPoint("BOTTOMLEFT", card, "TOPLEFT", 0, away / scale)
	else
		stack:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 0, -(max(away, Chat.InputReach() + dp(GAP)) + dp(LOW)) / scale)
	end
end

-- The game measures this text for the height of its frame, so the size stays.
local function dressText(text)
	local _, size, flags = text:GetFont()
	if size and size > 0 then
		Media.Font(text, Media.Regular, size, flags or "")
	end
	Theme.Bind(text, paintText)
end

-- Above the chat and its typing field, or below both where there is no room.
local function place()
	local frame, fold = _G.ShardTransferImminentFrame, _G.ShardTransferImminentMinimizeButton
	local card = Chat.Card(ChatFrame1)
	if not card then
		return
	end
	local scale = Bars.Scaled(frame)
	local away = Chat.InputReach(true) + dp(GAP)
	local top = card:GetTop()
	local x = fold:GetWidth() + dp(GAP) / scale
	if top then
		away = clearOfPet(card, Bars.Scaled(card), away, (x + frame:GetWidth()) * scale, frame:GetHeight() * scale)
	end
	local above = not top or top * Bars.Scaled(card) + away + frame:GetHeight() * scale <= HUD.Root:GetHeight()
	frame:ClearAllPoints()
	if above then
		frame:SetPoint("BOTTOMLEFT", card, "TOPLEFT", x, away / scale)
	else
		frame:SetPoint("TOPLEFT", card, "BOTTOMLEFT", x, -(Chat.InputReach() + dp(GAP)) / scale)
	end
	fold:ClearAllPoints()
	fold:SetPoint("RIGHT", frame, "LEFT", -dp(GAP) / scale, 0)
end

HUD.Part(function()
	local warning, fold = _G.ShardTransferImminentFrame, _G.ShardTransferImminentMinimizeButton
	if warning and fold then
		addCard(warning, RADIUS)
		dressText(warning.Text)
		addCard(fold, SMALL)
		addIcon(fold, "hourglass_top", 16)
		place()
		warning:HookScript("OnShow", place)
		for _, message in ipairs({ "PlacesChanged", "SizeChanged", "HudChanged" }) do
			T.Listen(message, place)
		end
	end
	if _G.ChatAlertFrame then
		placeStack()
		if warning then
			warning:HookScript("OnShow", placeStack)
			warning:HookScript("OnHide", placeStack)
			warning:HookScript("OnSizeChanged", placeStack)
		end
		for _, message in ipairs({ "PlacesChanged", "SizeChanged", "HudChanged" }) do
			T.Listen(message, placeStack)
		end
	end
	local friend = _G.BNToastFrame
	if friend then
		dressFriend(friend)
		-- The card of the pet is placed after this file ran.
		friend:HookScript("OnShow", placeStack)
		if friend.CloseButton then
			HUD.Strip(friend.CloseButton)
			addIcon(friend.CloseButton, "close", 14)
		end
	end
	local played = _G.TimeAlertFrame
	if played then
		addCard(played, RADIUS)
		dressText(played.Text)
		if played.CloseButton then
			HUD.Strip(played.CloseButton)
			addIcon(played.CloseButton, "close", 14)
		end
	end
end)
