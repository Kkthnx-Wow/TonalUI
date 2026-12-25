--[[-----------------------------------------------------------------------------
	The game's chat windows on cards of ours. The game keeps the messages, the tabs and the
	typing field, so commands, links and whisper windows work as always. Nothing is written into
	a chat window, its messages are never replaced on their way in, and the typing field is never
	opened from here: after that the game would refuse commands such as /cast.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Shell, Controls, Media, Tween, L, dp, dpEven = T.HUD, T.Bars, T.Shell, T.Controls, T.Media, T.Tween, T.L, T.dp, T.dpEven
local Get, strip = T.Settings.Get, HUD.Strip
local ipairs, pairs, hooksecurefunc = ipairs, pairs, hooksecurefunc

local Chat = {}
T.Chat = Chat

-- In dp. HEAD is the row with the tabs, PAD what the messages keep from the edge, GAP what they
-- keep from the row, SMALL a button in the row.
local RADIUS, HEAD, PAD, GAP, SMALL, MARGIN = 16, 36, 12, 4, 28, 8
-- From the left edge with a controller, in dp: the game's pointer stands 22 of its units left of the
-- typing field (Blizzard_GamepadSmartNavigation/SmartNavigation.xml:59-63).
local POINTER = 24
-- The way back to the newest message, and the sign of the stick that scrolls, as large as the one on
-- scroll bars (Windows/Hints.lua). In dp.
local ARROW, STICK = 36, 24
-- What the game's wheel goes, in lines (ScrollUtil.lua:197-204).
local WHEEL = 3
-- How strong the buttons stay with the pointer away.
local REST = 0.6
Chat.HEAD = HEAD

-- Chat window -> its card. The first one, and all that are docked to it, share the holder.
local cards = {}
local holder, more

-- The card that a window is on now.
function Chat.Card(frame)
	return (frame == ChatFrame1 or frame.isDocked) and holder or cards[frame]
end

-- ---------------------------------------------------------------------------
-- Small parts
-- ---------------------------------------------------------------------------

local function fitSmall(self)
	self:SetSize(dpEven(SMALL), dpEven(SMALL))
end

local function smallButton(parent, icon, tip, onClick)
	local button = CreateFrame("Button", nil, parent)
	button.glyph = Controls.Glyph(button, icon, 18, "onNightVariant")
	button.glyph:SetPoint("CENTER")
	Controls.Interactive(button, SMALL / 2, "onNight")
	T.Size.Bind(button, fitSmall)
	button:SetScript("OnClick", onClick)
	Controls.Tip(button, tip)
	return button
end

-- Whether the signs of the controller are ours. The option needs a reload, so the first answer stays.
local signs
local function hasSigns()
	if signs == nil then
		signs = T.Pad.On() and Get("pad.on")
	end
	return signs
end
Chat.HasSigns = hasSigns

-- With a controller the d-pad finds every button below a window that has the focus, and ours would do
-- nothing when pressed there (Blizzard_GamepadSmartNavigation/Utility.lua).
local function keepFromPad(button)
	if T.Pad.On() and SmartNavigation_MarkFrameIgnored then
		T.Pad.WhenMayMake(function()
			T.SafeCall(SmartNavigation_MarkFrameIgnored, button)
		end)
	end
end

-- Puts one of the game's buttons, invisible, on one of ours: the click stays the game's.
local function lend(theirs, ours)
	strip(theirs)
	theirs:SetParent(ours)
	theirs:ClearAllPoints()
	theirs:SetAllPoints(ours)
	for _, script in ipairs({ "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp" }) do
		theirs:HookScript(script, function(_, ...)
			ours:GetScript(script)(ours, ...)
		end)
	end
end

-- ---------------------------------------------------------------------------
-- Cards
-- ---------------------------------------------------------------------------

local function fitCard(card)
	card.line:ClearAllPoints()
	card.line:SetPoint("TOPLEFT", 0, -dp(HEAD))
	card.line:SetPoint("TOPRIGHT", 0, -dp(HEAD))
	card.line:SetHeight(dp(1))
	card.copy:ClearAllPoints()
	local edge = (dp(HEAD) - dpEven(SMALL)) / 2
	if card.menu then
		card.menu:ClearAllPoints()
		card.menu:SetPoint("TOPRIGHT", -edge, -edge)
		card.copy:SetPoint("RIGHT", card.menu, "LEFT", 0, 0)
	else
		card.copy:SetPoint("TOPRIGHT", -edge, -edge)
	end
	if card.stick then
		card.stick:SetPoint("RIGHT", card.copy, "LEFT", -dp(GAP), 0)
	end
end

local function drawCard(card, near)
	local strength, fades = REST + (1 - REST) * near, Get("chat.fade")
	card.head:SetAlpha(strength)
	card.body:SetAlpha(fades and near or 1)
	-- Names stay easy to read on the card, and step back only without it.
	Chat.FadeTabs(card, fades and strength or 1)
	if card == holder then
		Chat.FadeFilters(fades and strength or 1)
		if more then
			more:SetAlpha(strength)
		end
	end
end

-- of() gives the window whose messages the copy button copies.
local function fillCard(card, of)
	card.body = CreateFrame("Frame", nil, card)
	card.body:SetAllPoints(card)
	card.body:SetFrameStrata("BACKGROUND")
	HUD.Backdrop(card.body, RADIUS, 2, "night")
	card.head = CreateFrame("Frame", nil, card)
	card.head:SetAllPoints(card)
	card.head:SetFrameStrata("LOW")
	card.line = Controls.Line(card.head, "nightLine")
	card.copy = smallButton(card.head, "content_copy", L["Copy chat"], function()
		Chat.CopyFrom(of())
	end)
	if hasSigns() then
		card.stick = T.Pad.StickSign(card.head, STICK)
		card.stick:Hide()
	end
	card.near = Tween.New("reveal", 0, function(value)
		drawCard(card, value)
	end)
	drawCard(card, 0)
end

local function place(card)
	local frame = card.frame
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", frame, "TOPLEFT", -dp(PAD), dp(HEAD) + dp(GAP))
	card:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", dp(PAD), -dp(PAD))
	fitCard(card)
end

-- For a window that was pulled out of the row. It stays where the game has it.
local function ownCard(frame)
	local card = HUD.Layer(frame)
	card.frame = frame
	fillCard(card, function()
		return frame
	end)
	keepFromPad(card.copy)
	card.fit = place
	place(card)
	cards[frame] = card
	return card
end

-- ---------------------------------------------------------------------------
-- The way back to the newest message
-- ---------------------------------------------------------------------------

local function fitArrow(arrow)
	arrow:SetSize(dpEven(ARROW), dpEven(ARROW))
	arrow:SetPoint("BOTTOMRIGHT", 0, 0)
end

-- The game puts its sign of the stick on the scroll bar, which is put away. Ours stands in the row of
-- names, where it covers no message, while a window of the card has the focus: with a controller that
-- is the same as typing.
local focused

local function showStick()
	local card = focused and Chat.Card(focused)
	holder.stick:SetShown(card == holder)
	for _, other in pairs(cards) do
		other.stick:SetShown(card == other)
	end
end

local function watchFocus(frame)
	frame.editBox:HookScript("OnEditFocusGained", function()
		focused = frame
		showStick()
	end)
	frame.editBox:HookScript("OnEditFocusLost", function()
		if focused == frame then
			focused = nil
			showStick()
		end
	end)
end

local function addArrow(frame)
	local layer = HUD.Layer(frame)
	layer:SetAllPoints(frame)
	layer:SetFrameLevel(frame:GetFrameLevel() + 5)
	local arrow = CreateFrame("Button", nil, layer)
	Controls.Shape(arrow, "nightContainer", 12)
	arrow.glyph = Controls.Glyph(arrow, "arrow_downward", 20, "onNight")
	arrow.glyph:SetPoint("CENTER")
	Controls.Interactive(arrow, 12, "onNight")
	Controls.Tip(arrow, L["To the newest message. Shift and the wheel do the same, Ctrl and the wheel go a page"])
	T.Size.Bind(arrow, fitArrow)
	arrow:Hide()
	keepFromPad(arrow)
	if frame.ScrollToBottomButton then
		-- The game's click asks the parent of its button for this.
		function arrow:ScrollToBottom()
			frame:ScrollToBottom()
		end
		lend(frame.ScrollToBottomButton, arrow)
	end
	-- On the upper edge of the button. Material's place, 12 in from its right end, would put a large number
	-- over the edge of the card.
	arrow.badge = Controls.Badge(arrow, true)
	arrow.badge:SetPoint("RIGHT", arrow, "TOPRIGHT")
	-- What came in since the player reads further up. The text is not needed, so hidden lines count too.
	local count = 0
	hooksecurefunc(frame, "AddMessage", function()
		if not frame:AtBottom() then
			count = count + 1
		end
	end)
	frame:AddOnDisplayRefreshedCallback(function()
		local below = not frame:AtBottom()
		count = below and count or 0
		arrow:SetShown(below)
		arrow.badge:SetCount(count)
	end)
	return arrow
end

-- After the game's own three lines: with Shift to the first or last, with Ctrl what is left of a page.
local function onWheel(frame, way)
	if IsShiftKeyDown() then
		if way > 0 then
			frame:ScrollToTop()
		else
			frame:ScrollToBottom()
		end
	elseif IsControlKeyDown() then
		frame:ScrollByAmount(way * (frame:GetPagingScrollAmount() - WHEEL))
	end
end

-- ---------------------------------------------------------------------------
-- Windows
-- ---------------------------------------------------------------------------

local dressed = {}

-- Only the typeface. How large it is, is an option of the game for each window.
local function setFont(frame)
	local _, size, flags = frame:GetFont()
	if size and size > 0 then
		frame:SetFont(Media.Regular, size, flags or "")
	end
end

local function dress(frame)
	dressed[frame] = true
	local name = frame:GetName()
	for _, part in ipairs(CHAT_FRAME_TEXTURES) do
		local texture = _G[name .. part]
		if texture and texture:IsObjectType("Texture") then
			texture:SetTexture(nil)
		end
	end
	Shell.PutAway(frame.buttonFrame)
	if frame.ScrollBar then
		Shell.PutAway(frame.ScrollBar)
	end
	setFont(frame)
	addArrow(frame)
	-- The game reads this once, when it makes the window.
	if GetCVarBool("chatMouseScroll") then
		frame:HookScript("OnMouseWheel", onWheel)
	end
	-- The game may not say that the pointer left a link when the window goes.
	frame:HookScript("OnHide", Chat.LeaveLink)
	if hasSigns() then
		watchFocus(frame)
	end
	Chat.DressTab(_G[name .. "Tab"], frame)
	Chat.DressInput(frame)
	Chat.SetArrows(frame.editBox)
	Chat.WatchLinks(frame)
	Chat.KeepWindow(frame)
end

-- New windows, and those that were pulled out or put back.
local function refresh()
	for _, name in pairs(CHAT_FRAMES) do
		local frame = _G[name]
		if not dressed[frame] then
			T.SafeCall(dress, frame)
		end
		if frame ~= ChatFrame1 then
			local out = not frame.isDocked
			if out and not cards[frame] then
				-- With a controller not in a fight. Until then the window has no card.
				if T.Pad.MayMake() then
					ownCard(frame)
				else
					T.Pad.WhenMayMake(refresh)
				end
			end
			if cards[frame] then
				cards[frame]:SetShown(out)
			end
		end
		Chat.PlaceInput(frame)
	end
	T.SafeCall(Chat.DressFilters)
	-- A window may have changed its card.
	drawCard(holder, holder.near.value)
	for _, card in pairs(cards) do
		drawCard(card, card.near.value)
	end
end

local function hover(near)
	return function(frame)
		local card = Chat.Card(frame)
		if card then
			card.near:To(near)
		end
	end
end

-- ---------------------------------------------------------------------------
-- The place of the first window
-- ---------------------------------------------------------------------------

-- Edit Mode puts the window back whenever it goes over its layout, and sets its size. Held at
-- two corners, a size does not matter.
local pinning
local function pin()
	if pinning or EditModeManagerFrame:IsEditModeActive() then
		return
	end
	pinning = true
	local frame = ChatFrame1
	local scale = Bars.Scaled(frame)
	local clear, set = frame.ClearAllPointsBase or frame.ClearAllPoints, frame.SetPointBase or frame.SetPoint
	-- Edit Mode also keeps its wide frame around the window on the screen.
	frame:SetClampRectInsets(0, 0, 0, 0)
	clear(frame)
	set(frame, "TOPLEFT", holder, "TOPLEFT", dp(PAD) / scale, -(dp(HEAD) + dp(GAP)) / scale)
	set(frame, "BOTTOMRIGHT", holder, "BOTTOMRIGHT", -dp(PAD) / scale, dp(PAD) / scale)
	pinning = false
end

local seating
local function seatDock()
	if seating then
		return
	end
	seating = true
	local dock = GENERAL_CHAT_DOCK
	local scale = Bars.Scaled(dock)
	dock:ClearAllPoints()
	Chat.FitHints()
	-- The first name stands above the messages. With a controller LB comes before it, as far from the
	-- left edge of the card as from the upper one, and the stick after RB. Their room stays empty while
	-- they are hidden, or all names would jump whenever the chat gets the focus.
	local left = T.Pad.On() and dp(MARGIN) / scale or dp(PAD) / scale - 10
	local right = 2 * dpEven(SMALL) + dp(MARGIN) + (holder.stick and dpEven(STICK) + dp(GAP) or 0)
	dock:SetPoint("BOTTOMLEFT", holder, "TOPLEFT", left, -dp(HEAD) / scale)
	dock:SetPoint("BOTTOMRIGHT", holder, "TOPRIGHT", -right / scale, -dp(HEAD) / scale)
	seating = false
end

-- How far the card stays from the lower edge with a controller, in pixels: the typing field and the
-- game's hints are below it.
local function lowest()
	return dp(MARGIN) + Chat.InputReach()
end

-- A place that was chosen with the mouse may be too low for that.
local function lift()
	local left, bottom = HUD.Rect(holder.mover)
	if bottom < lowest() then
		holder:ClearAllPoints()
		holder:SetPoint("BOTTOMLEFT", HUD.Root, "BOTTOMLEFT", left, lowest())
	end
end

local function arrange()
	if T.Pad.On() then
		lift()
	end
	fitCard(holder)
	pin()
	seatDock()
	Chat.LayTabs()
	for frame in pairs(dressed) do
		Chat.PlaceInput(frame)
	end
end

-- Toasts of friends come out of the game's friends button. So it stays, unseen, and only they
-- show. Our status bar clicks it.
local function hideFriends()
	local button = _G.QuickJoinToastButton
	if button then
		button:SetAlpha(0)
		button:EnableMouse(false)
		for _, toast in ipairs({ button.Toast, button.Toast2 }) do
			toast:SetIgnoreParentAlpha(true)
		end
	end
end

HUD.Part(function()
	if not Get("chat.on") then
		return
	end
	holder = CreateFrame("Frame", "TonalUIChat", HUD.Root)
	fillCard(holder, function()
		return FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
	end)
	holder.menu = smallButton(holder.head, "more_vert", L["Chat menu"])
	lend(ChatFrameMenuButton, holder.menu)
	if _G.ChatFrameChannelButton then
		Shell.PutAway(_G.ChatFrameChannelButton)
	end
	hideFriends()
	Chat.StartLines()
	refresh()
	more = Chat.StartTabs()
	drawCard(holder, 0)
	HUD.Movable(holder, {
		id = "chat",
		words = L["Chat"],
		point = "BOTTOMLEFT",
		x = T.Pad.On() and POINTER or MARGIN,
		y = MARGIN,
		upwards = T.Pad.On() and function()
			local _, factor = T.Size.Screen()
			return lowest() / factor
		end or nil,
		measure = function()
			return dpEven(Get("chat.width")), dpEven(Get("chat.height"))
		end,
		radius = RADIUS,
		inside = arrange,
	})

	hooksecurefunc(ChatFrame1, "SetPoint", pin)
	if ChatFrame1.UpdateClampOffsets then
		hooksecurefunc(ChatFrame1, "UpdateClampOffsets", pin)
	end
	hooksecurefunc(EditModeManagerFrame, "UpdateLayoutInfo", pin)
	EventRegistry:RegisterCallback("EditMode.Exit", pin, holder)
	hooksecurefunc(GENERAL_CHAT_DOCK, "SetPoint", seatDock)

	hooksecurefunc("FCF_FadeInChatFrame", hover(1))
	hooksecurefunc("FCF_FadeOutChatFrame", hover(0))
	for _, change in ipairs({ "FCFDock_AddChatFrame", "FCFDock_RemoveChatFrame", "FCF_OpenTemporaryWindow", "FCF_OpenNewWindow" }) do
		hooksecurefunc(change, refresh)
	end
	-- After these the game goes over every window again.
	local watcher = CreateFrame("Frame")
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_CHAT_WINDOWS", "UPDATE_FLOATING_CHAT_WINDOWS", "UI_SCALE_CHANGED", "ADDON_LOADED" }) do
		watcher:RegisterEvent(event)
	end
	local waiting
	watcher:SetScript("OnEvent", function(_, event, name)
		-- The combat log comes as an addon of its own.
		if event == "ADDON_LOADED" and name ~= "Blizzard_CombatLog" then
			return
		end
		if not waiting then
			waiting = true
			C_Timer.After(0, function()
				waiting = false
				refresh()
				arrange()
			end)
		end
	end)
	-- After the chat setup has made its windows.
	function Chat.Refresh()
		refresh()
		arrange()
	end
	T.Listen("HudChanged", function()
		drawCard(holder, holder.near.value)
		for _, card in pairs(cards) do
			drawCard(card, card.near.value)
		end
	end)
end)
