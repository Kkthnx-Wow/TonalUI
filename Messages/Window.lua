--[[-----------------------------------------------------------------------------
	The Messages window: the conversations on the left, the open one on the right with its
	messages and a field to answer. Our own card under T.Size.Root, in dp.

	Card: as the inventory window, modelled on the navigation drawer container,
	surfaceContainerLow, radius 16, padding 16, a shadow because it floats over the world.
	The top rows are small top app bars (64). The list uses the shared list item.

	Message bubbles are a WoW extension: Material has no chat bubble. They use its tokens: shape
	Large (16), bodyMedium, sent in primaryContainer and received in surfaceContainerHighest,
	12 and 8 inside (the 4 dp grid; no token, UNCONFIRMED as a Material value), 2 between messages
	of one group and 12 between groups.
-----------------------------------------------------------------------------]]

local _, T = ...

local M = T.Messages
local L, Controls, Theme, Media, Size, dp = T.L, T.Controls, T.Theme, T.Media, T.Size, T.dp
local ipairs, pairs, max, min, floor, ceil, sort = ipairs, pairs, math.max, math.min, math.floor, math.ceil, table.sort

local Window = {}
M.Window = Window

-- In dp.
local WIDTH, HEIGHT, LIST, TOP, PAD, RADIUS, SHADOW = 720, 520, 320, 64, 16, 16, 0.5
-- Room for the scroll bar beside a pane: its 4 dp thumb stands 4 clear of both sides.
local GUTTER = 12
local BUBBLE_X, BUBBLE_Y, BUBBLE_RADIUS, TIGHT, LOOSE, FIELD = 12, 8, 16, 2, 12, 56
-- A bubble takes at most this part of the pane, as messengers do.
local WIDEST = 0.75

local frame, list, view, field, title, empty, reason, closeButton, face
local rows, bubbles = {}, {}
local current -- the key of the open conversation

-- ---------------------------------------------------------------------------
-- The list
-- ---------------------------------------------------------------------------

local function name(chat, key)
	return M.Identity.DisplayName(chat, key)
end

local function last(chat)
	local msg = chat.messages[#chat.messages]
	return msg and msg.t or 0
end

-- Pinned first, then the newest.
local function ordered()
	local keys = {}
	for key in pairs(M.History:All()) do
		keys[#keys + 1] = key
	end
	local chats = M.History:All()
	sort(keys, function(a, b)
		local ca, cb = chats[a], chats[b]
		if (ca.pinned and true or false) ~= (cb.pinned and true or false) then
			return ca.pinned and true or false
		end
		local ta, tb = last(ca), last(cb)
		if ta ~= tb then
			return ta > tb
		end
		return a < b
	end)
	return keys
end

local function setFace(disc, glyph, picture, chat)
	local class = chat and chat.class
	picture:SetShown(class and true or false)
	glyph:SetShown(not class)
	if class then
		Media.Class(picture, class, T.dpEven(28), T.Settings.Get("class.style"))
	end
end

local function badgeOf(row)
	local badge = CreateFrame("Frame", nil, row)
	Controls.Shape(badge, "error", 8)
	badge.count = Controls.Label(badge, "labelSmall", "onError")
	badge.count:SetPoint("CENTER")
	Size.Bind(badge, function(self)
		self:SetHeight(T.dpEven(16))
	end)
	return badge
end

local function newRow()
	local trailing = CreateFrame("Frame", nil, list.content)
	local row = Controls.ListItem(list.content, { icon = "person", trailing = trailing, onClick = function(self)
		Window.Open(self.key)
	end })
	trailing:SetParent(row)
	row.time = Controls.Label(trailing, "labelSmall", "onSurfaceVariant")
	row.time:SetPoint("TOPRIGHT")
	row.badge = badgeOf(trailing)
	row.badge:SetPoint("BOTTOMRIGHT")
	-- One line each, so every row has the same height.
	row.title:SetWordWrap(false)
	row.desc:SetWordWrap(false)
	row.picture = row.disc:CreateTexture(nil, "OVERLAY")
	row.picture:SetPoint("CENTER")
	Size.Bind(trailing, function(self)
		self:SetSize(dp(48), dp(36))
	end)
	return row
end

local function fillList()
	local width = list:GetWidth()
	local y, now = 0, GetServerTime()
	local keys = ordered()
	for i, key in ipairs(keys) do
		local chat = M.History:Get(key)
		local row = rows[i] or newRow()
		rows[i] = row
		row.key = key
		local msg = chat.messages[#chat.messages]
		local text = msg and M.Emoji.Preview(msg.x) or ""
		if msg and msg.o then
			text = L["You: %s"]:format(text)
		end
		row:SetWords(name(chat, key), text)
		row.time:SetText(msg and M.Labels.Short(msg.t, now) or "")
		local unread = chat.unread or 0
		row.badge:SetShown(unread > 0)
		row.badge.count:SetText(unread > 99 and "99+" or unread)
		row.badge:SetWidth(max(T.dpEven(16), ceil(row.badge.count:GetStringWidth()) + 2 * dp(4)))
		setFace(row.disc, row.glyph, row.picture, chat)
		row.picture:SetSize(T.dpEven(28), T.dpEven(28))
		row:SetSelected(key == current)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -y)
		local height = row:Arrange(width)
		row:SetSize(width, height)
		row:Show()
		y = y + height
	end
	for i = #keys + 1, #rows do
		rows[i]:Hide()
	end
	frame.none:SetShown(#keys == 0)
	list:SetContent(width, y)
end

-- ---------------------------------------------------------------------------
-- The open conversation
-- ---------------------------------------------------------------------------

local function isGameLink(link)
	return type(link) == "string" and (link:find("^item:") or link:find("^quest:") or link:find("^spell:") or link:find("^enchant:")) and true or false
end

-- The game's way, SetItemRef, goes through its panels, which refuse addons in combat.
local function showItem(link)
	if not ItemRefTooltip:IsShown() then
		ItemRefTooltip:SetOwner(UIParent, "ANCHOR_PRESERVE")
	end
	ItemRefTooltip:ItemRefSetHyperlink(link)
end

-- A web address opens the copy window; an item or quest shows its tooltip, as a click in chat.
local function clickLink(link)
	local address = M.Links.URL(link)
	if address then
		T.Chat.CopyAddress(address)
	elseif isGameLink(link) and not IsModifiedClick() then
		showItem(link)
	end
end

local function newBubble()
	local bubble = CreateFrame("Frame", nil, view.content)
	bubble.shape = Controls.Shape(bubble, "surfaceContainerHighest", BUBBLE_RADIUS)
	bubble.text = Controls.Label(bubble, "bodyMedium", "onSurface")
	bubble.text:SetWordWrap(true)
	-- A long address or a word without spaces still stays inside.
	bubble.text:SetNonSpaceWrap(true)
	bubble:EnableMouse(true)
	bubble:SetHyperlinksEnabled(true)
	bubble:SetScript("OnHyperlinkEnter", function(self, link)
		if isGameLink(link) then
			GameTooltip:SetOwner(self, "ANCHOR_CURSOR_RIGHT")
			GameTooltip:SetHyperlink(link)
			GameTooltip:Show()
		end
	end)
	bubble:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
	bubble:SetScript("OnHyperlinkClick", function(_, link) clickLink(link) end)
	-- A line between messages: a day, a time, "new", or a notice of the game.
	bubble.line = Controls.Label(view.content, "labelSmall", "onSurfaceVariant")
	bubble.line:SetJustifyH("CENTER")
	return bubble
end

local function linkColor()
	local r, g, b = Theme.Color("primary")
	return ("ff%02x%02x%02x"):format(floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))
end

-- unread: how many were new when the conversation was opened, for the "New messages" line.
-- bottom: go to the end; otherwise the view stays where the player read, unless it was there.
local newCount = 0
-- While Window.Open works, the changes it makes itself draw nothing.
local opening = false

local function fillView(bottom)
	local chat = current and M.History:Get(current)
	empty:SetText(next(M.History:All()) and L["Choose a conversation"] or L["No whispers yet"])
	empty:SetShown(not current)
	local wasAtEnd = view.glide.target >= view.content:GetHeight() - view:GetHeight() - dp(48)
	title:SetText(chat and name(chat, current) or current and M.Sending:StartedName(current) or "")
	face:SetShown(current and true or false)
	setFace(face, face.glyph, face.picture, chat)
	local width = view:GetWidth()
	local widest = floor(width * WIDEST)
	local messages = chat and chat.messages or {}
	local built = M.Rows.Build(messages, M.Rows.FirstUnread(messages, newCount))
	local y, n, now, color = 0, 0, GetServerTime(), linkColor()
	local newLine
	local previous
	for _, row in ipairs(built) do
		n = n + 1
		local bubble = bubbles[n] or newBubble()
		bubbles[n] = bubble
		bubble:Hide()
		bubble.line:Hide()
		if row.type == "message" then
			local msg = row.msg
			-- A line belongs to what follows it.
			y = y + dp((previous == "message" and not row.first) and TIGHT or previous == "line" and TIGHT * 4 or LOOSE)
			Controls.Paint(bubble.shape, msg.o and "primaryContainer" or "surfaceContainerHighest")
			Controls.Paint(bubble.text, msg.o and "onPrimaryContainer" or "onSurface")
			bubble.text:SetWidth(widest - 2 * dp(BUBBLE_X))
			bubble.text:SetText(M.Links.Decorate(msg.x, color))
			-- The width of the text on one line, so a short message gets a short bubble.
			local textWidth = min(widest - 2 * dp(BUBBLE_X), ceil(bubble.text:GetStringWidth()))
			bubble.text:SetWidth(textWidth + 1)
			local height = ceil(bubble.text:GetStringHeight()) + 2 * dp(BUBBLE_Y)
			bubble:SetSize(textWidth + 1 + 2 * dp(BUBBLE_X), max(height, 2 * dp(BUBBLE_RADIUS)))
			bubble.text:ClearAllPoints()
			bubble.text:SetPoint("TOPLEFT", dp(BUBBLE_X), -dp(BUBBLE_Y))
			bubble:ClearAllPoints()
			-- The pane's right edge is GUTTER from the card; the bubbles end PAD from it.
			if msg.o then
				bubble:SetPoint("TOPRIGHT", view.content, "TOPRIGHT", -(dp(PAD) - dp(GUTTER)), -y)
			else
				bubble:SetPoint("TOPLEFT", view.content, "TOPLEFT", dp(PAD), -y)
			end
			bubble:Show()
			y = y + bubble:GetHeight()
		else
			local words
			if row.type == "date" then
				words = M.Labels.Day(row.t, now)
			elseif row.type == "time" then
				words = M.Labels.Clock(row.t)
			elseif row.type == "new" then
				words = L["New messages"]
			elseif row.type == "notice" then
				words = M.Links.Plain(row.msg.x)
			end
			y = y + dp(LOOSE * 2)
			if row.type == "new" then newLine = y end
			bubble.line:SetWidth(width - 2 * dp(PAD))
			bubble.line:SetText(words or "")
			Controls.Paint(bubble.line, row.type == "new" and "primary" or "onSurfaceVariant")
			bubble.line:ClearAllPoints()
			bubble.line:SetPoint("TOP", view.content, "TOP", 0, -y)
			bubble.line:Show()
			y = y + ceil(bubble.line:GetStringHeight())
		end
		previous = row.type == "message" and "message" or "line"
	end
	for i = n + 1, #bubbles do
		bubbles[i]:Hide()
		bubbles[i].line:Hide()
	end
	y = y + dp(PAD)
	view:SetContent(width, y)
	if bottom == "new" and newLine then
		view:ScrollTo(newLine - dp(PAD), true)
	elseif bottom or wasAtEnd then
		view:ScrollTo(y, true)
	end
end

-- The field: what stops sending, or the draft.
local function refreshField()
	local locked = M.Lock:IsLocked()
	local usable = current ~= nil and not locked
	-- A field that keeps the keyboard while it is off would take the keys of the game.
	if not usable then
		field.box:ClearFocus()
		field.picker:Hide()
	end
	field.box:SetEnabled(usable)
	field.emoji:SetEnabled(usable)
	field:SetAlpha(usable and 1 or Controls.DisabledContent)
	field.words:SetText(locked and L["Chat is locked right now. Try again when it opens."] or L["Message"])
	-- Whispers that could not be read wait in normal chat; it says so until the window closes.
	local said = reason:GetText()
	if said == nil or said == "" or reason.missed then
		local missed = M.Lock:MissedText()
		reason:SetText(missed or "")
		reason.missed = missed ~= nil
	end
	field.words:SetShown(field.box:GetText() == "")
	field.send:SetShown(field.box:GetText() ~= "")
end

local function send()
	if not current then return end
	local ok, why = M.Sending:Send(current, field.box:GetText())
	if ok then
		reason:SetText("")
		field.box:SetText("")
		-- The answer shows when the game echoes it; the view goes to the end for it.
		view:ScrollTo(view.content:GetHeight(), true)
	else
		reason:SetText(M.Sending:ReasonText(why))
		reason.missed = false
	end
	refreshField()
end

-- ---------------------------------------------------------------------------
-- Layout
-- ---------------------------------------------------------------------------

local function arrange()
	local pad, top = dp(PAD), dp(TOP)
	local left = dp(LIST)
	frame:SetSize(dp(WIDTH), dp(HEIGHT))
	frame.heading:ClearAllPoints()
	-- In line with the pictures of the rows: 8 to the list, 16 inside a row.
	frame.heading:SetPoint("LEFT", frame, "TOPLEFT", dp(8) + pad, -floor(top / 2))
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", frame, "TOPLEFT", dp(8), -top)
	list:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", left - dp(GUTTER), pad)
	frame.none:ClearAllPoints()
	frame.none:SetPoint("TOP", list, "TOP", 0, -dp(24))
	frame.divider:ClearAllPoints()
	frame.divider:SetPoint("TOPLEFT", frame, "TOPLEFT", left, 0)
	frame.divider:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", left, 0)
	frame.divider:SetWidth(max(1, floor(dp(1))))
	local size = T.dpEven(40)
	face:SetSize(size, size)
	face.picture:SetSize(T.dpEven(28), T.dpEven(28))
	face:ClearAllPoints()
	face:SetPoint("LEFT", frame, "TOPLEFT", left + pad, -floor(top / 2))
	title:ClearAllPoints()
	title:SetPoint("LEFT", face, "RIGHT", dp(16), 0)
	title:SetPoint("RIGHT", closeButton, "LEFT", -dp(8), 0)
	closeButton:ClearAllPoints()
	-- Its 24 dp icon ends 16 from the edge, with the field and the bubbles.
	closeButton:SetPoint("RIGHT", frame, "TOPRIGHT", -dp(8), -floor(top / 2))
	local high = T.dpEven(FIELD)
	field:ClearAllPoints()
	field:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", left + pad, pad)
	field:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -pad, pad)
	field:SetHeight(high)
	reason:ClearAllPoints()
	reason:SetPoint("BOTTOMLEFT", field, "TOPLEFT", dp(16), dp(4))
	reason:SetPoint("BOTTOMRIGHT", field, "TOPRIGHT", -dp(16), dp(4))
	view:ClearAllPoints()
	view:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -top)
	view:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -dp(GUTTER), high + pad + dp(24))
	frame.topLine:ClearAllPoints()
	frame.topLine:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -top)
	frame.topLine:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -top)
	frame.topLine:SetHeight(max(1, floor(dp(1))))
	empty:ClearAllPoints()
	empty:SetPoint("CENTER", view, "CENTER")
	if frame:IsShown() then
		if not opening then
			fillList()
			fillView()
		end
	end
end

-- ---------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------

local function dropped(handle)
	if not handle.moving then return end
	handle.moving = false
	frame:StopMovingOrSizing()
	frame:SetUserPlaced(false)
	local root = T.Size.Root
	local saved = T.Settings.Place("messages")
	saved.x, saved.y = floor(frame:GetLeft() + 0.5) / root:GetWidth(), floor(frame:GetTop() + 0.5) / root:GetHeight()
end

local function place()
	local saved = T.Settings.Place("messages")
	local root = T.Size.Root
	frame:ClearAllPoints()
	-- On whole pixels, so the edges stay sharp.
	if saved.x and saved.y then
		frame:SetPoint("TOPLEFT", root, "BOTTOMLEFT", floor(saved.x * root:GetWidth() + 0.5), floor(saved.y * root:GetHeight() + 0.5))
	else
		frame:SetPoint("TOPLEFT", root, "TOPLEFT", floor((root:GetWidth() - dp(WIDTH)) / 2), -floor((root:GetHeight() - dp(HEIGHT)) / 2))
	end
end

-- The emoji picker: a grid above the field, in the look of a menu (surfaceContainer,
-- extra small corners, the menu's shadow). A pick puts the shortcut in the field; the
-- picker stays open for more until its button or Escape closes it.
local COLUMNS, CELL, EMOJI = 8, 40, 24

local function insertEmoji(cell)
	local box = field.box
	local text = box:GetText()
	box:SetFocus()
	-- On a word of its own, so that the short ones such as ":)" are read as a picture.
	box:Insert(((text == "" or text:sub(-1) == " ") and "" or " ") .. cell.entry[2] .. " ")
end

local function makePicker(bar)
	local panel = CreateFrame("Frame", nil, bar)
	panel:SetFrameLevel(bar:GetFrameLevel() + 10)
	panel:EnableMouse(true)
	panel:Hide()
	Controls.Shape(panel, "surfaceContainer", 4)
	Controls.Shadow(panel, 0.4)
	panel.cells = {}
	for i, entry in ipairs(M.Emoji.LIST) do
		local cell = CreateFrame("Button", nil, panel)
		cell.entry = entry
		cell.picture = cell:CreateTexture(nil, "OVERLAY")
		cell.picture:SetTexture(M.Emoji.PATH .. entry[1] .. ".tga")
		Controls.Interactive(cell, CELL / 2, "onSurface")
		Controls.Tip(cell, entry[2])
		cell:SetScript("OnClick", insertEmoji)
		panel.cells[i] = cell
	end
	Size.Bind(panel, function(self)
		local pad, size, rows = dp(8), T.dpEven(CELL), math.ceil(#self.cells / COLUMNS)
		self:SetSize(COLUMNS * size + 2 * pad, rows * size + 2 * pad)
		self:ClearAllPoints()
		self:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, dp(4))
		for i, cell in ipairs(self.cells) do
			cell:SetSize(size, size)
			cell:ClearAllPoints()
			cell:SetPoint("TOPLEFT", pad + ((i - 1) % COLUMNS) * size, -pad - math.floor((i - 1) / COLUMNS) * size)
			cell.picture:SetSize(dp(EMOJI), dp(EMOJI))
			cell.picture:SetPoint("CENTER")
		end
	end)
	return panel
end

local function makeField()
	local bar = CreateFrame("Frame", nil, frame)
	Controls.Shape(bar, "surfaceContainerHigh", 28)
	bar.words = Controls.Label(bar, "bodyLarge", "onSurfaceVariant", L["Message"])
	bar.words:SetWordWrap(false)
	bar.box = CreateFrame("EditBox", nil, bar)
	bar.box:SetAutoFocus(false)
	bar.box:SetMaxBytes(M.Sending.MAX_BYTES + 1)
	Size.Bind(bar.box, function(self) Media.Text(self, "bodyLarge") end)
	Theme.Bind(bar.box, function(self) self:SetTextColor(Theme.Color("onSurface")) end)
	bar.send = Controls.IconButton(bar, "arrow_upward", send, L["Send"])
	bar.send:SetFrameLevel(bar.box:GetFrameLevel() + 2)
	bar.picker = makePicker(bar)
	bar.emoji = Controls.IconButton(bar, "sentiment_satisfied", function()
		bar.picker:SetShown(not bar.picker:IsShown())
	end, L["Emoji"])
	bar.emoji:SetFrameLevel(bar.box:GetFrameLevel() + 2)
	Size.Bind(bar, function(self)
		self.words:ClearAllPoints()
		-- As in a search bar: the leading icon 16 from the edge, the text 16 after it.
		self.words:SetPoint("LEFT", dp(56), 0)
		self.words:SetPoint("RIGHT", -dp(56), 0)
		self.box:ClearAllPoints()
		self.box:SetPoint("TOPLEFT", dp(56), 0)
		self.box:SetPoint("BOTTOMRIGHT", -dp(56), 0)
		self.send:ClearAllPoints()
		self.send:SetPoint("RIGHT", -dp(8), 0)
		self.emoji:ClearAllPoints()
		self.emoji:SetPoint("LEFT", dp(8), 0)
	end)
	bar.box:SetScript("OnEnterPressed", send)
	bar.box:SetScript("OnEscapePressed", function(self)
		if bar.picker:IsShown() then
			bar.picker:Hide()
		else
			self:ClearFocus()
		end
	end)
	bar.box:SetScript("OnTextChanged", function(self, typed)
		if current then M.Sending:SetDraft(current, self:GetText()) end
		if typed then reason:SetText("") end
		refreshField()
	end)
	bar:EnableMouse(true)
	bar:SetScript("OnMouseDown", function() if bar.box:IsEnabled() then bar.box:SetFocus() end end)
	return bar
end

local function build()
	frame = CreateFrame("Frame", "TonalUIMessages", T.Size.Root)
	frame:Hide()
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	Controls.Shape(frame, "surfaceContainerLow", RADIUS)
	Controls.Shadow(frame, SHADOW)
	-- Escape closes it, as the game's own panels.
	UISpecialFrames[#UISpecialFrames + 1] = "TonalUIMessages"

	local handle = CreateFrame("Frame", nil, frame)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function(self) self.moving = true; frame:StartMoving() end)
	handle:SetScript("OnDragStop", dropped)
	handle:SetScript("OnHide", dropped)
	Size.Bind(handle, function(self)
		self:SetPoint("TOPLEFT")
		self:SetPoint("TOPRIGHT")
		self:SetHeight(dp(TOP))
	end)

	frame.heading = Controls.Label(frame, "titleLarge", "onSurface", L["Whispers"])
	frame.divider = Controls.Line(frame, "outlineVariant")
	list = Controls.Scroll(frame)
	view = Controls.Scroll(frame)
	face = CreateFrame("Frame", nil, frame)
	Controls.Shape(face, "primaryContainer", 20)
	face.glyph = Controls.Glyph(face, "person", 24, "onPrimaryContainer", true)
	face.glyph:SetPoint("CENTER")
	face.picture = face:CreateTexture(nil, "OVERLAY")
	face.picture:SetPoint("CENTER")
	title = Controls.Label(frame, "titleMedium", "onSurface")
	title:SetWordWrap(false)
	closeButton = Controls.IconButton(frame, "close", function() frame:Hide() end, L["Close"])
	closeButton:SetFrameLevel(handle:GetFrameLevel() + 2)
	empty = Controls.Label(frame, "bodyMedium", "onSurfaceVariant", L["Choose a conversation"])
	field = makeField()
	reason = Controls.Label(frame, "bodySmall", "error")
	reason:SetWordWrap(false)
	frame.none = Controls.Label(frame, "bodyMedium", "onSurfaceVariant", L["No whispers yet"])
	frame.topLine = Controls.Line(frame, "outlineVariant")

	frame:SetScript("OnShow", function()
		place()
		arrange()
		refreshField()
	end)
	frame:SetScript("OnHide", function()
		field.box:ClearFocus()
		field.picker:Hide()
		if reason.missed then
			M.Lock:ClearMissed()
		end
	end)
	Size.Bind(frame, arrange)
	Theme.Bind(frame, function(self)
		if self:IsShown() then fillView(false) end
	end)

	local function changed(key)
		-- Open fills both once, after its own changes.
		if opening or not frame:IsVisible() then return end
		if key == current then
			M.History:MarkRead(current)
			fillView(false)
		end
		fillList()
	end
	M:On("CHAT_CHANGED", changed)
	M:On("CHAT_REMOVED", function(key)
		if key == current then current = nil end
		changed()
	end)
	M:On("LOCK_CHANGED", function() if frame:IsShown() then refreshField() end end)
	M:On("MISSED_CHANGED", function() if frame:IsShown() then refreshField() end end)
end

-- ---------------------------------------------------------------------------
-- Opening
-- ---------------------------------------------------------------------------

function Window.IsOnScreen(_, key)
	-- Visible, not only shown: with the interface hidden (Alt+Z) nobody reads it.
	return frame ~= nil and frame:IsVisible() and current == key
end

-- key: a conversation to open, or nil for the list. focus puts the cursor in the field.
function Window.Open(key, focus)
	if not M.IsOn() then return end
	if not frame then build() end
	current = key or current
	opening = true
	frame:Show()
	if current then
		-- Counted before they are marked read, for the "New messages" line.
		local chat = M.History:Get(current)
		newCount = chat and chat.unread or 0
		M.History:MarkRead(current)
		field.box:SetText(M.Sending:GetDraft(current) or "")
		reason:SetText("")
	end
	opening = false
	fillList()
	fillView(newCount > 0 and "new" or true)
	refreshField()
	if focus and current and field.box:IsEnabled() then
		field.box:SetFocus()
	end
end

function Window.Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		Window.Open()
	end
end

-- The newest conversation with something unread, or the newest of all.
function Window.Newest()
	local best, bestTime, any, anyTime
	for key, chat in pairs(M.History:All()) do
		local t = last(chat)
		if (chat.unread or 0) > 0 and (not bestTime or t > bestTime) then
			best, bestTime = key, t
		end
		if not anyTime or t > anyTime then
			any, anyTime = key, t
		end
	end
	return best or any
end

function Window.Unread()
	local count = 0
	if M.char then
		for _, chat in pairs(M.History:All()) do
			count = count + (chat.unread or 0)
		end
	end
	return count
end

function Window.Frame()
	return frame
end

-- For the tests: how many were new when the open conversation was opened.
function Window.NewCount()
	return newCount
end

-- A whisper for the player that is not on screen tells in a notification; a click opens it.
M:On("MESSAGE", function(key, msg)
	if msg.o or msg.n or Window.IsOnScreen(nil, key) or not T.Notify then
		return
	end
	local chat = M.History:Get(key)
	T.Notify.Post({ kind = "whisper", icon = "chat", title = chat and name(chat, key) or "", text = M.Emoji.Preview(msg.x), open = function()
		Window.Open(key, true)
	end })
end)

-- The status bar presses this, by its name, through its protected button.
local opener = CreateFrame("Button", "TonalUIMessagesButton", UIParent)
opener:Hide()
opener:SetScript("OnClick", function()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		Window.Open(Window.Newest(), true)
	end
end)
