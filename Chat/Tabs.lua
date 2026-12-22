--[[-----------------------------------------------------------------------------
	The row of tabs above the messages. The game makes, names and selects them. It cuts every
	name to one short width and fades the tabs away, so their widths, their place in the row and
	how strong they are come from here.
-----------------------------------------------------------------------------]]

local _, T = ...

local Chat, HUD, Bars, Controls, Media, Theme, dp, dpEven = T.Chat, T.HUD, T.Bars, T.Controls, T.Media, T.Theme, T.dp, T.dpEven
local ipairs, pairs, hooksecurefunc, issecretvalue = ipairs, pairs, hooksecurefunc, issecretvalue
local max, min = math.max, math.min

-- In dp. ROW is how high the row is, GLOW what lights up in it, MARK the line of the open tab.
local ROW, GLOW, CORNER, MARK = Chat.HEAD, 28, 12, 3
-- In the game's units. TAB: how high the game makes a tab, SIDE: what a name keeps from either
-- side of it, APART: between two tabs, SECRET: a tab whose name may not be measured, MORE: the
-- room for the button of the hidden ones, STEP: how far the wheel goes.
local TAB, SIDE, APART, SECRET, MORE, STEP = 32, 10, 1, 90, 21, 60

-- Tab -> our parts on it.
local looks = {}

-- ---------------------------------------------------------------------------
-- One tab
-- ---------------------------------------------------------------------------

local function drawTab(look)
	local tab, own = look.tab, look.tab.selectedColorTable
	local scale = Bars.Scaled(tab)
	Media.Text(tab.Text, "labelLarge", nil, scale)
	-- In the middle of the row. The game hangs it low, and does so again for some windows.
	local point, to, toPoint, x = tab.Text:GetPoint(1)
	if point then
		tab.Text:SetPoint(point, to, toPoint, x, dp(ROW) / 2 / scale - TAB / 2)
	end
	-- Whispers keep the color the game gave their tab.
	if not own then
		tab.Text:SetTextColor(Theme.Color(look.selected and "nightPrimary" or "onNightVariant"))
		look.mark:SetVertexColor(Theme.Color("nightPrimary"))
	else
		look.mark:SetVertexColor(own.r, own.g, own.b)
	end
	-- A new color may bring the full strength back.
	tab.Text:SetAlpha(look.strength)
	look.line:SetShown(look.selected)
	look.dot:SetShown(not look.selected and ChatFrameUtil.IsTabAlerting(tab))
end

-- Our shapes are drawn at a scale of their own, so frames hold their places.
local function fitTab(look)
	local scale = Bars.Scaled(look.tab)
	local edge, side = dp((ROW - GLOW) / 2), dp((ROW - GLOW) / 2) / 2
	look.spot:SetPoint("BOTTOMLEFT", side, edge)
	look.spot:SetPoint("BOTTOMRIGHT", -side, edge)
	look.spot:SetHeight(dp(GLOW))
	look.line:SetPoint("BOTTOMLEFT", SIDE * scale, 0)
	look.line:SetPoint("BOTTOMRIGHT", -SIDE * scale, 0)
	look.line:SetHeight(dp(MARK))
	look.dot:SetSize(dpEven(6), dpEven(6))
	look.dot:SetPoint("CENTER", look, "BOTTOMRIGHT", -SIDE * scale / 2, dp(ROW) / 2 + dp(6))
	drawTab(look)
end

function Chat.DressTab(tab, frame)
	HUD.Strip(tab, tab.conversationIcon)
	-- A name is placed anew during the click on it. The game would then take back a push that is
	-- gone, and leave the name too high.
	tab:SetPushedTextOffset(0, 0)
	local flash = _G[tab:GetName() .. "Flash"]
	if flash then
		HUD.Strip(flash)
	end
	local look = HUD.Layer(tab)
	look.tab, look.frame, look.selected, look.strength = tab, frame, false, 1
	look:SetAllPoints(tab)
	look.spot, look.line = CreateFrame("Frame", nil, look), CreateFrame("Frame", nil, look)
	look.mark = Controls.Shape(look.line, "nightPrimary", MARK / 2)
	-- A shape of its own size: the large circle picture turns jagged this small.
	look.dot = CreateFrame("Frame", nil, look)
	look.dot:SetFrameLevel(look:GetFrameLevel() + 2)
	Controls.Shape(look.dot, "nightPrimary", 3)
	-- The game lights this up under the pointer.
	local glow = Controls.Shape(tab, "onNight", CORNER, "HIGHLIGHT")
	glow:SetAllPoints(look.spot)
	glow:SetAlpha(0.08)
	for _, part in ipairs({ look, glow, tab.Text }) do
		part:SetIgnoreParentAlpha(true)
	end
	looks[tab] = look
	look.fit = fitTab
	fitTab(look)
	Theme.Bind(look, drawTab)
end

-- How strong the tabs of a card are.
function Chat.FadeTabs(card, strength)
	for tab, look in pairs(looks) do
		if Chat.Card(look.frame) == card then
			look.strength = strength
			look:SetAlpha(strength)
			tab.Text:SetAlpha(strength)
		end
	end
end

local function onColors(tab, selected)
	local look = looks[tab]
	if look then
		look.selected = selected and true or false
		drawTab(look)
	end
end

local function onAlert(frame)
	local look = looks[_G[frame:GetName() .. "Tab"]]
	if look then
		drawTab(look)
	end
end

-- ---------------------------------------------------------------------------
-- The row
-- ---------------------------------------------------------------------------

-- How far the row is scrolled, how far it can be, and the tab that was open last time.
local offset, reach, shown = 0, 0, nil

-- A whisper's name can be one of the game's hidden values, and so can its width.
local function wanted(frame, tab)
	if frame.chatTarget and (frame.chatType == "WHISPER" or frame.chatType == "BN_WHISPER") then
		return nil
	end
	local width = tab.Text:GetUnboundedStringWidth()
	if issecretvalue(width) then
		return nil
	end
	return width + (tab.sizePadding or 0) + 2 * SIDE
end

local function resize(tab, width, whole)
	tab:SetWidth(width)
	-- Without a width of its own a text is never cut.
	tab.Text:SetWidth(whole and 0 or max(1, width - 2 * SIDE - (tab.sizePadding or 0)))
end

local function scroll()
	offset = max(0, min(offset, reach))
	GENERAL_CHAT_DOCK.scrollFrame:SetHorizontalScroll(offset)
end

-- Every name in full while there is room. Then the row scrolls, by wheel or to the open tab,
-- and the game's button lists all of them.
function Chat.LayTabs()
	local dock = GENERAL_CHAT_DOCK
	local strip, more, selected = dock.scrollFrame, dock.overflowButton, FCFDock_GetSelectedWindow(dock)
	local room, total, list = dock:GetWidth(), 0, {}
	for _, frame in ipairs(FCFDock_GetChatFrames(dock)) do
		local tab = _G[frame:GetName() .. "Tab"]
		local width = wanted(frame, tab)
		if frame.isStaticDocked then
			resize(tab, width or SECRET, width ~= nil)
			room = room - (width or SECRET) - APART
		else
			list[#list + 1] = { tab = tab, width = width or SECRET, whole = width ~= nil, open = frame == selected }
			total = total + (width or SECRET) + APART
		end
	end
	local crowded = total - APART > room
	if crowded then
		room = room - MORE
	end
	room = max(1, room)
	more:SetShown(crowded)
	strip:SetPoint("BOTTOMRIGHT", dock, "BOTTOMRIGHT", crowded and -MORE or 0, -1)
	-- The game would go on moving the row to where the open tab would be in its own.
	strip:SetScript("OnUpdate", nil)

	local at, from, to = 0, nil, nil
	for _, entry in ipairs(list) do
		local width = min(entry.width, room)
		resize(entry.tab, width, entry.whole and width == entry.width)
		if entry.open then
			from, to = at, at + width
		end
		at = at + width + APART
	end
	reach = max(0, at - APART - room)
	if from and shown ~= selected then
		offset = min(max(offset, to - room), from)
	end
	shown = selected
	scroll()
end

-- The game's long name for the combat log takes the room of another tab. Only the text on the tab
-- changes: the game keeps its name, and one the player chose stays.
local function shorten(frame)
	local tab = frame == ChatFrame2 and _G[frame:GetName() .. "Tab"]
	if tab and tab.Text:GetText() == COMBAT_LOG then
		tab:SetText(T.L["Log"])
	end
end

local function onName(frame)
	shorten(frame)
	if frame.isDocked then
		Chat.LayTabs()
	end
end

-- The game's button for the tabs that do not fit, and the list it opens.
local function dressMore(button)
	button:GetNormalTexture():SetAlpha(0)
	local face = HUD.Layer(button)
	face:SetIgnoreParentAlpha(true)
	local glyph = Controls.Glyph(face, "keyboard_arrow_down", 18, "onNightVariant")
	glyph:SetPoint("CENTER")
	-- The game shows this under the pointer, and lets it flash for news in a hidden tab.
	local glow = button:GetHighlightTexture()
	glow:SetBlendMode("BLEND")
	glow:ClearAllPoints()
	glow:SetAllPoints(face)
	Theme.Bind(glow, function(self)
		self:SetVertexColor(Theme.Color("nightContainer"))
	end)
	face.fit = function(self)
		local size = 2 * dp(GLOW / 2)
		local scale = Bars.Scaled(button)
		self:SetSize(size, size)
		self:SetPoint("CENTER", button, "BOTTOM", 0, dp(ROW) / 2)
		Media.Round(glow, dp(GLOW / 2) / scale)
		local side, up = (button:GetWidth() - size / scale) / 2, button:GetHeight() - dp(ROW) / scale
		button:SetHitRectInsets(min(0, side), min(0, side), min(0, up), 0)
	end
	face:fit()

	local list = button.list
	HUD.Strip(list.NineSlice)
	local card = HUD.Layer(list)
	card:SetAllPoints(list)
	card:SetFrameLevel(max(0, list:GetFrameLevel() - 1))
	HUD.Backdrop(card, 8, 2, "night")
	return face
end

-- Returns the face of the button for hidden tabs, which fades with our own buttons.
function Chat.StartTabs()
	local dock = GENERAL_CHAT_DOCK
	local face = dressMore(dock.overflowButton)
	dock.scrollFrame:EnableMouseWheel(true)
	dock.scrollFrame:SetScript("OnMouseWheel", function(_, way)
		offset = offset - way * STEP
		scroll()
	end)
	shorten(ChatFrame2)
	hooksecurefunc("FCF_SetWindowName", onName)
	hooksecurefunc("FCFTab_UpdateColors", onColors)
	hooksecurefunc("FCF_StartAlertFlash", onAlert)
	hooksecurefunc("FCF_StopAlertFlash", onAlert)
	hooksecurefunc("FCFDock_UpdateTabs", function(which)
		if which == dock then
			Chat.LayTabs()
		end
	end)
	hooksecurefunc("FCFDockScrollFrame_JumpToTab", scroll)
	for _, frame in ipairs(FCFDock_GetChatFrames(dock)) do
		onColors(_G[frame:GetName() .. "Tab"], frame == FCFDock_GetSelectedWindow(dock))
	end
	return face
end
