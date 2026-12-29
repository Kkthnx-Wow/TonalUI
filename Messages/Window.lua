--[[-----------------------------------------------------------------------------
	The Messages window: the conversations on the left, the open one on the right with its
	messages and a field to answer. Our own card under T.Size.Root, in dp.

	Card: as the inventory window, modelled on the navigation drawer container,
	surfaceContainerLow, radius 16, padding 16, a shadow because it floats over the world.
	On the left stands the search bar (56) with 8 around it. The top row on the right is a small
	top app bar, 72 high in place of 64 so that both stand in line. The list uses the shared list
	item with the corners of a drawer entry (28) and 2 between, so that chosen neighbours stay apart.
	Messages/Select.lua has the bar for several of them, the archive and the trash.

	Message bubbles are a WoW extension: Material has no chat bubble. They use its tokens: shape
	Large (16), bodyMedium, sent in primaryContainer and received in surfaceContainerHighest,
	12 and 8 inside (the 4 dp grid; no token, UNCONFIRMED as a Material value), 2 between messages
	of one group and 12 between groups.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local M = T.Messages
local Select = M.Select
local L, Controls, Theme, Media, Size, dp = T.L, T.Controls, T.Theme, T.Media, T.Size, T.dp
local ipairs, pairs, max, min, floor, ceil, sort = ipairs, pairs, math.max, math.min, math.floor, math.ceil, table.sort
local tremove, issecretvalue = table.remove, issecretvalue

local Window = {}
M.Window = Window

-- In dp.
local WIDTH, HEIGHT, LIST, TOP, PAD, RADIUS = 720, 520, 320, 72, 16, 16
-- Room for the scroll bar beside a pane: its 4 dp thumb stands 4 clear of both sides.
local GUTTER = 12
-- The heading above the people that a search found.
local HEAD = 40
-- Between two rows. AVATAR: the disc at the start of a row, FACE: the class icon in it, DOT: who is online,
-- as a badge without a number (6, BadgeTokens.kt) made larger, because it stands on a picture.
local ROWS, AVATAR, FACE, DOT, PIN = 2, 40, 28, 10, 16
local BUBBLE_X, BUBBLE_Y, BUBBLE_RADIUS, TIGHT, LOOSE, FIELD = 12, 8, 16, 2, 12, 56
-- Above and below the words in the field.
local FIELD_PAD = 16
-- A bubble takes at most this part of the pane, as messengers do.
local WIDEST = 0.75
-- So many messages of a conversation are drawn, and as many more with each click. The list draws
-- so many conversations, and more when it is scrolled near its end.
local STEP, LISTED = 100, 50

local frame, list, view, field, title, about, empty, reason, closeButton, moreButton, face, search
local rows, bubbles = {}, {}
-- Message -> the bubble it was drawn in last. A bubble that still fits is only moved, as measuring
-- hundreds of texts for each whisper takes a moment. round: goes up when all have to be drawn
-- again, because texts can measure wrong before they were shown for the first time.
local drawn, round = {}, 0
local current -- the key of the open conversation
local earliest -- the first message of it that is drawn
local earlier -- the button above it
local listed = LISTED
local waiting = 0 -- conversations below the ones that are drawn

-- ---------------------------------------------------------------------------
-- The list
-- ---------------------------------------------------------------------------

local function name(chat, key, names)
	return M.Identity.DisplayName(chat, key, names)
end

local function last(chat)
	local msg = chat.messages[#chat.messages]
	return msg and msg.t or 0
end

-- Messages in small letters, for searching while the window is open. Beside the messages, as those are saved.
local lowered = {}

-- wanted: in small letters. The saved name is searched, as a live Battle.net name can be a
-- token of the game.
local function hasText(chat, wanted)
	local Lower = M.Identity.Lower
	if Lower(chat.name):find(wanted, 1, true) then
		return true
	end
	for i = #chat.messages, 1, -1 do
		local msg = chat.messages[i]
		local text = lowered[msg]
		if not text then
			text = Lower(msg.x)
			lowered[msg] = text
		end
		if text:find(wanted, 1, true) then
			return true
		end
	end
	return false
end

-- The last search and what it found, until a conversation changes: it reads every message.
local lastWanted, lastKeys

-- Pinned first, then the newest. wanted: only those with this text, or nil for all in the open folder.
-- A search finds what is in the archive too.
local function ordered(wanted)
	if wanted and wanted == lastWanted then
		return lastKeys
	end
	local keys = {}
	local chats = M.History:All()
	for key, chat in pairs(chats) do
		local folder = M.History:Folder(key)
		if (folder == Select.folder or wanted and folder == "archived") and (not wanted or hasText(chat, wanted)) then
			keys[#keys + 1] = key
		end
	end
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
	lastWanted, lastKeys = wanted, keys
	return keys
end

-- The first letter of a name, or nil for a number or a sign.
local function initial(called)
	local first = called and called:match("^[A-Za-z\195-\244][\128-\191]*")
	return first and first:upper()
end

-- The class, or the first letter of the name, or a person.
local function setFace(face, class, called)
	local letter = not class and initial(called) or nil
	face.picture:SetShown(class and true or false)
	face.letter:SetText(letter or "")
	face.glyph:SetShown(not class and not letter)
	if class then
		Media.Class(face.picture, class, T.dpEven(FACE))
	end
end

-- The containers behind a letter: each person keeps one.
local FACES = { { "primaryContainer", "onPrimaryContainer" }, { "tertiaryContainer", "onTertiaryContainer" }, { "secondaryContainer", "onSecondaryContainer" } }

-- Behind the icon of a class: dark in both themes, as the icons are made for.
local CLASS_GROUND = "nightContainer"

local function facePair(key)
	local sum = 0
	for i = 1, #key do
		sum = sum + key:byte(i)
	end
	return FACES[sum % #FACES + 1]
end

-- What can be done with a conversation, under the button or the row it was asked from.
local function openMenu(anchor, key)
	local chat, person = M.History:Get(key), M.Contacts:Person(key)
	local items = {}
	if person and person.online and T.People.CanInvite(person) then
		items[#items + 1] = { "invite", L["Invite to group"] }
	end
	if chat then
		if anchor.isRow then
			items[#items + 1] = { "select", L["Select"] }
		end
		Select.AddEntries(items, key)
	end
	if #items == 0 then
		return
	end
	Controls.OpenMenu(anchor, items, nil, function(what)
		if what == "invite" then
			T.People.Invite(person)
		elseif what == "select" then
			Select.Begin(key)
		else
			Select.Act(what, { key })
		end
	end, frame)
end

-- As in a messenger, the picture chooses the conversation; Ctrl does it anywhere on the row.
local function clickRow(row, mouse)
	if Select.IsOn() or not row.id and mouse ~= "RightButton" and (IsControlKeyDown() or not T.Steer.On() and row.disc:IsMouseOver()) then
		Select.Toggle(row.key)
		return
	end
	if mouse == "RightButton" then
		openMenu(row, row.key)
		return
	end
	local id = row.id
	-- Someone found by the search: the conversation begins here.
	if id and not M.Sending:Start(id) then
		return
	end
	search.box:SetText("")
	search.box:ClearFocus()
	Window.Open(row.key, id ~= nil)
end

local function newRow()
	local trailing = CreateFrame("Frame", nil, list.content)
	local row = Controls.ListItem(list.content, { icon = "person", trailing = trailing, onClick = clickRow, radius = 28 })
	row.isRow = true
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	trailing:SetParent(row)
	row.time = Controls.Label(trailing, "labelSmall", "onSurfaceVariant")
	row.time:SetPoint("TOPRIGHT")
	row.badge = Controls.Badge(trailing)
	row.badge:SetPoint("BOTTOMRIGHT")
	row.pin = Controls.Glyph(trailing, "push_pin", PIN, "onSurfaceVariant", true)
	-- One line each, so every row has the same height.
	row.title:SetWordWrap(false)
	row.desc:SetWordWrap(false)
	row.picture = row.disc:CreateTexture(nil, "OVERLAY")
	row.picture:SetPoint("CENTER")
	row.letter = Controls.Label(row.disc, "titleMedium", "onPrimaryContainer")
	row.letter:SetPoint("CENTER")
	-- Who is online: a dot on the picture, cut out of it by a ring in the color of the ground.
	row.dot = CreateFrame("Frame", nil, row.disc)
	row.dot.ring = Controls.Shape(row.dot, "surfaceContainerLow", DOT / 2 + 2)
	local inner = CreateFrame("Frame", nil, row.dot)
	Controls.Shape(inner, "primary", DOT / 2)
	Size.Bind(row.dot, function(self)
		local across = 2 * dp(DOT / 2)
		self:SetSize(across + 2 * dp(2), across + 2 * dp(2))
		self:SetPoint("BOTTOMRIGHT", dp(2), -dp(2))
		inner:SetSize(across, across)
		inner:SetPoint("CENTER")
	end)
	Size.Bind(trailing, function(self)
		self:SetSize(dp(48), dp(36))
	end)
	return row
end

-- What was typed in the search bar, and in small letters; nil for nothing.
local function searched()
	local typed = search.box:GetText():match("^%s*(.-)%s*$")
	if typed ~= "" then
		return typed, M.Identity.Lower(typed)
	end
end

-- A name a character can have: letters, and a space or a mark between two names.
local function canBeName(typed)
	return #typed >= 2 and not typed:find("[%d#@|/%[%]%c]")
end

local NONE = { inbox = L["No whispers yet"], archived = L["The archive is empty"], trash = L["The trash is empty"] }

-- Seconds without a key until the search begins.
local PAUSE = 0.2
-- Most people the search offers below the conversations.
local FOUND = 20

local function setStyle(label, style)
	if label.style ~= style then
		label.style = style
		Media.Text(label, style)
	end
end

-- The look of a row that is not its words: what is new stands out, what is chosen has a check mark.
local function dressRow(row, class, called, chat)
	local choosing, chosen = Select.IsOn(), Select.Has(row.key)
	local lit, new = chosen or not choosing and row.key == current, chat ~= nil and chat.unread > 0
	row:SetSelected(lit)
	setStyle(row.title, new and "titleMedium" or "bodyLarge")
	setStyle(row.desc, new and "titleSmall" or "bodyMedium")
	local strong = lit and "onSecondaryContainer" or "onSurface"
	Controls.Paint(row.desc, new and strong or lit and "onSecondaryContainer" or "onSurfaceVariant")
	Controls.Paint(row.time, new and strong or lit and "onSecondaryContainer" or "onSurfaceVariant")
	Controls.Paint(row.pin, lit and "onSecondaryContainer" or "onSurfaceVariant")
	local shown = not chosen and class or nil
	setFace(row, shown, not chosen and called or nil)
	row.picture:SetSize(T.dpEven(FACE), T.dpEven(FACE))
	Controls.SetIcon(row.glyph, chosen and "check" or "person", true)
	local pair = facePair(row.key)
	Controls.Paint(row.discShape, chosen and "primary" or shown and CLASS_GROUND or pair[1])
	Controls.Paint(row.glyph, chosen and "onPrimary" or pair[2])
	Controls.Paint(row.letter, pair[2])
	local person = chat and not chosen and M.Contacts:Person(row.key)
	row.dot:SetShown(person and person.online and true or false)
	Controls.Paint(row.dot.ring, lit and "secondaryContainer" or "surfaceContainerLow")
	row.badge:SetCount(chat and chat.unread or 0)
	row.pin:SetShown(chat ~= nil and chat.pinned == true)
	row.pin:ClearAllPoints()
	if new then
		row.pin:SetPoint("RIGHT", row.badge, "LEFT", -dp(4), 0)
	else
		row.pin:SetPoint("BOTTOMRIGHT", row.trailing)
	end
end

local function fillList()
	local width = list:GetWidth()
	local y, n, now = 0, 0, GetServerTime()
	local typed, wanted = searched()
	local look = ("%d %d %d"):format(width, dp(100), round)
	local names

	local function add(key, id, first, second, class, called, chat)
		n = n + 1
		local row = rows[n] or newRow()
		rows[n] = row
		row.key, row.id = key, id
		-- People that were found have no time and no count, so their words get that room.
		row.trailing:SetWidth(id and 1 or dp(48))
		local sign = ("%s\n%s\n%s\n%s"):format(look, id and "found" or "", first, second or "")
		if row.sign ~= sign then
			row.sign, row.fits = sign, false
			row:SetWords(first, second)
		end
		dressRow(row, class, called, chat)
		return row
	end
	local function put(row)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -y)
		if not row.fits then
			row.fits = true
			row:SetSize(width, row:Arrange(width))
		end
		row:Show()
		y = y + row:GetHeight() + dp(ROWS)
	end

	local keys = ordered(wanted)
	waiting = max(0, #keys - listed)
	for i = 1, #keys - waiting do
		local key = keys[i]
		local chat = M.History:Get(key)
		local msg = chat.messages[#chat.messages]
		local text = msg and M.Emoji.Preview(msg.x) or ""
		if msg and msg.o then
			text = L["You: %s"]:format(text)
		end
		if chat.kind == "battlenet" then
			names = names or M.Identity.FriendNames()
		end
		local row = add(key, nil, name(chat, key, names), text, chat.class, chat.name, chat)
		row.time:SetText(msg and M.Labels.Short(msg.t, now) or "")
		put(row)
	end

	frame.others:Hide()
	if wanted and waiting == 0 and not Select.IsOn() then
		local people = M.Contacts:Search(wanted, FOUND)
		local known = M.History:Get("c:" .. wanted)
		local exact = known ~= nil and not known.trashed
		if #people > 0 then
			frame.others:ClearAllPoints()
			frame.others:SetPoint("LEFT", list.content, "TOPLEFT", dp(PAD), -y - dp(HEAD) / 2)
			frame.others:Show()
			y = y + dp(HEAD)
		end
		for _, found in ipairs(people) do
			local person = found.person
			local id = person.tag and M.Identity.BattleNet(person.tag) or M.Identity.Character(person.target)
			exact = exact or found.key == "c:" .. wanted
			local row = add(found.key, id, person.name, M.Contacts:About(found.key) or person.account, person.class, person.name)
			row.time:SetText("")
			put(row)
		end
		if not exact and canBeName(typed) then
			local row = add("c:" .. wanted, M.Identity.Character(typed), L["Write to %s"]:format(typed), L["Any character by this name"])
			row.time:SetText("")
			put(row)
		end
	end
	for i = n + 1, #rows do
		rows[i]:Hide()
	end
	frame.none:SetText(wanted and L["Nothing found"] or NONE[Select.folder])
	frame.none:SetShown(n == 0)
	list:SetContent(width, y)
end

-- ---------------------------------------------------------------------------
-- The open conversation
-- ---------------------------------------------------------------------------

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
	elseif T.Chat.HasTooltip(link) and not IsModifiedClick() then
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
		if T.Chat.HasTooltip(link) then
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

local function linkColor(role)
	local r, g, b = Theme.Color(role)
	return ("ff%02x%02x%02x"):format(floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))
end

-- unread: how many were new when the conversation was opened, for the "New messages" line.
-- bottom: go to the end; otherwise the view stays where the player read, unless it was there.
local newCount = 0
-- The message that line stands above. It stays there when more whispers come in.
local newFrom
-- While Window.Open works, the changes it makes itself draw nothing.
local opening = false

-- Who the open conversation is with: the picture, the name, and what the game says about them.
local function fillTop()
	local chat = current and M.History:Get(current)
	local person = current and M.Contacts:Person(current)
	title:SetText(chat and name(chat, current) or current and (person and person.name or M.Sending:StartedName(current)) or "")
	about:SetText(current and M.Contacts:About(current) or "")
	face:SetShown(current and true or false)
	if current then
		local pair = facePair(current)
		local class = chat and chat.class or person and person.class
		setFace(face, class, chat and chat.name or person and person.name or M.Sending:StartedName(current))
		Controls.Paint(face.shape, class and CLASS_GROUND or pair[1])
		Controls.Paint(face.glyph, pair[2])
		Controls.Paint(face.letter, pair[2])
	end
	moreButton:SetShown(chat ~= nil or person ~= nil and T.People.CanInvite(person))
	local two = about:GetText() ~= "" and about:GetText() ~= nil
	title:ClearAllPoints()
	title:SetPoint(two and "BOTTOMLEFT" or "LEFT", face, "RIGHT", dp(16), 0)
	title:SetPoint(two and "BOTTOMRIGHT" or "RIGHT", moreButton, "LEFT", -dp(8), 0)
end

local function drawBubble(bubble, msg, widest, color)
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
end

-- Which message to begin with. The first new one is always among them.
local function firstShown(messages)
	local from
	for i, msg in ipairs(messages) do
		if msg == earliest then
			from = i
			break
		end
	end
	from = from or max(1, #messages - STEP + 1)
	for i = 1, from - 1 do
		if messages[i] == newFrom then
			from = i
			break
		end
	end
	earliest = messages[from]
	return from
end

local fillView

-- What the player looked at stays in its place.
local function showEarlier()
	local messages = M.History:Get(current).messages
	local from = max(1, firstShown(messages) - STEP)
	earliest = messages[from]
	local before, at = view.content:GetHeight(), view.glide.target
	fillView(false)
	view:ScrollTo(at + view.content:GetHeight() - before, true)
end

function fillView(bottom)
	local chat = current and M.History:Get(current)
	empty:SetText(next(M.History:All()) and L["Choose a conversation"] or L["Look for someone on the left to write to them"])
	empty:SetShown(not current)
	local wasAtEnd = view.glide.target >= view.content:GetHeight() - view:GetHeight() - dp(48)
	fillTop()
	local width = view:GetWidth()
	local widest = floor(width * WIDEST)
	local messages = chat and chat.messages or {}
	local built = M.Rows.Build(messages, newFrom, firstShown(messages))
	earlier:Hide()
	local y, now, color, own = 0, GetServerTime(), linkColor("primary"), linkColor("linkOnContainer")
	local newLine
	local previous
	local look = ("%d %d %d %s"):format(widest, dp(100), round, color)
	-- The bubbles of messages that are still here stay theirs, the others are free.
	local before, free = drawn, {}
	drawn = {}
	for _, row in ipairs(built) do
		local bubble = row.type == "message" and before[row.msg]
		if bubble then
			drawn[row.msg], bubble.taken = bubble, true
		end
	end
	for i = #bubbles, 1, -1 do
		local bubble = bubbles[i]
		if not bubble.taken then
			free[#free + 1] = bubble
			bubble:Hide()
			bubble.line:Hide()
		end
		bubble.taken = nil
	end
	for _, row in ipairs(built) do
		local bubble = row.type == "message" and drawn[row.msg]
		if not bubble and row.type ~= "earlier" then
			bubble = tremove(free)
			if not bubble then
				bubble = newBubble()
				bubbles[#bubbles + 1] = bubble
			end
			bubble.look = nil
		end
		if row.type == "earlier" then
			y = y + dp(TIGHT * 4)
			earlier:ClearAllPoints()
			earlier:SetPoint("TOP", view.content, "TOP", 0, -y)
			earlier:Show()
			y = y + earlier:GetHeight()
		elseif row.type == "message" then
			local msg = row.msg
			-- A line belongs to what follows it.
			y = y + dp((previous == "message" and not row.first) and TIGHT or previous == "line" and TIGHT * 4 or LOOSE)
			drawn[msg] = bubble
			if bubble.look ~= look then
				bubble.look = look
				drawBubble(bubble, msg, widest, msg.o and own or color)
			end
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
	y = y + dp(PAD)
	view:SetContent(width, y)
	if bottom == "new" and newLine then
		view:ScrollTo(newLine - dp(PAD), true)
	elseif bottom or wasAtEnd then
		view:ScrollTo(y, true)
	end
end

-- Marks the open conversation read and draws nothing. Returns whether anything was new; then
-- the "New messages" line stands above the first of it.
local function readCurrent()
	local chat = current and M.History:Get(current)
	if not chat or chat.unread == 0 then
		return false
	end
	newCount, newFrom = chat.unread, M.Rows.FirstUnread(chat.messages, chat.unread)
	local before = opening
	opening = true
	M.History:MarkRead(current)
	opening = before
	return true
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

-- The field is as high as its words, and the messages above it end where it begins. A text box
-- does not say how high its words are, so a hidden label of the same width does.
local function fitField()
	local width, text = dp(WIDTH) - dp(LIST) - 2 * dp(PAD) - 2 * dp(56), field.box:GetText()
	field.ruler:SetWidth(width)
	field.ruler:SetText(text ~= "" and text or " ")
	local words = ceil(field.ruler:GetStringHeight()) + 2
	local high = max(T.dpEven(FIELD), 2 * ceil((words + 2 * dp(FIELD_PAD)) / 2))
	if field.high == high and field.wide == width then
		return
	end
	field.high, field.wide = high, width
	field.box:ClearAllPoints()
	field.box:SetPoint("TOPLEFT", dp(56), -floor((high - words) / 2))
	field.box:SetSize(width, words)
	field:SetHeight(high)
	local atEnd = view.glide.target >= view.content:GetHeight() - view:GetHeight() - dp(48)
	view:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -dp(GUTTER), high + dp(PAD) + dp(24))
	if atEnd and frame:IsShown() and not opening then
		view:ScrollTo(view.content:GetHeight(), true)
	end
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

-- bottom: as for fillView.
local function arrange(_, bottom)
	local pad, top = dp(PAD), dp(TOP)
	local left = dp(LIST)
	frame:SetSize(dp(WIDTH), dp(HEIGHT))
	search:ClearAllPoints()
	search:SetPoint("TOPLEFT", frame, "TOPLEFT", dp(8), -dp(8))
	search:SetPoint("TOPRIGHT", frame, "TOPLEFT", left - dp(GUTTER), -dp(8))
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", frame, "TOPLEFT", dp(8), -top)
	list:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", left - dp(GUTTER), pad)
	frame.none:ClearAllPoints()
	frame.none:SetPoint("TOP", list, "TOP", 0, -dp(24))
	frame.divider:ClearAllPoints()
	frame.divider:SetPoint("TOPLEFT", frame, "TOPLEFT", left, 0)
	frame.divider:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", left, 0)
	frame.divider:SetWidth(max(1, floor(dp(1))))
	local size = T.dpEven(AVATAR)
	face:SetSize(size, size)
	face.picture:SetSize(T.dpEven(FACE), T.dpEven(FACE))
	face:ClearAllPoints()
	face:SetPoint("LEFT", frame, "TOPLEFT", left + pad, -floor(top / 2))
	about:ClearAllPoints()
	about:SetPoint("TOPLEFT", face, "RIGHT", dp(16), 0)
	about:SetPoint("TOPRIGHT", moreButton, "LEFT", -dp(8), 0)
	moreButton:ClearAllPoints()
	moreButton:SetPoint("RIGHT", closeButton, "LEFT", 0, 0)
	closeButton:ClearAllPoints()
	-- Its 24 dp icon ends 16 from the edge, with the field and the bubbles.
	closeButton:SetPoint("RIGHT", frame, "TOPRIGHT", -dp(8), -floor(top / 2))
	field:ClearAllPoints()
	field:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", left + pad, pad)
	field:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -pad, pad)
	reason:ClearAllPoints()
	reason:SetPoint("BOTTOMLEFT", field, "TOPLEFT", dp(16), dp(4))
	reason:SetPoint("BOTTOMRIGHT", field, "TOPRIGHT", -dp(16), dp(4))
	view:ClearAllPoints()
	view:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -top)
	field.high = nil
	fitField()
	frame.topLine:ClearAllPoints()
	frame.topLine:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -top)
	frame.topLine:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -top)
	frame.topLine:SetHeight(max(1, floor(dp(1))))
	empty:ClearAllPoints()
	empty:SetPoint("CENTER", view, "CENTER")
	if frame:IsShown() then
		if not opening then
			fillList()
			fillView(bottom)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------

local function dropped()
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
-- LINES: so many rows show, the rest is scrolled to.
local COLUMNS, CELL, EMOJI, LINES = 8, 40, 24, 5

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
	Controls.Elevate(panel, 2)
	panel.scroll = Controls.Scroll(panel)
	panel.cells = {}
	for i, entry in ipairs(M.Emoji.LIST) do
		local cell = CreateFrame("Button", nil, panel.scroll.content)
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
		-- Its bar stands in the space at the right end.
		self:SetSize(COLUMNS * size + pad + dp(GUTTER), min(rows, LINES) * size + 2 * pad)
		self.scroll:ClearAllPoints()
		self.scroll:SetPoint("TOPLEFT", pad, -pad)
		self.scroll:SetPoint("BOTTOMRIGHT", -dp(GUTTER), pad)
		self:ClearAllPoints()
		self:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, dp(4))
		for i, cell in ipairs(self.cells) do
			cell:SetSize(size, size)
			cell:ClearAllPoints()
			cell:SetPoint("TOPLEFT", ((i - 1) % COLUMNS) * size, -floor((i - 1) / COLUMNS) * size)
			cell.picture:SetSize(dp(EMOJI), dp(EMOJI))
			cell.picture:SetPoint("CENTER")
		end
		self.scroll:SetContent(COLUMNS * size, rows * size)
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
	bar.box:SetMultiLine(true)
	bar.ruler = Controls.Label(bar, "bodyLarge", "onSurface")
	bar.ruler:SetWordWrap(true)
	bar.ruler:SetNonSpaceWrap(true)
	bar.ruler:SetPoint("TOPLEFT")
	bar.ruler:SetAlpha(0)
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
		-- Both stay with the last line.
		self.send:ClearAllPoints()
		self.send:SetPoint("RIGHT", self, "BOTTOMRIGHT", -dp(8), T.dpEven(FIELD) / 2)
		self.emoji:ClearAllPoints()
		self.emoji:SetPoint("LEFT", self, "BOTTOMLEFT", dp(8), T.dpEven(FIELD) / 2)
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
		fitField()
		refreshField()
	end)
	bar:EnableMouse(true)
	T.Steer.Box(bar.box, bar, 28)
	T.Steer.Through(bar)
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
	Controls.Elevate(frame, 3)
	-- Escape closes it, as the game's own panels.
	UISpecialFrames[#UISpecialFrames + 1] = "TonalUIMessages"

	local handle = CreateFrame("Frame", nil, frame)
	Controls.Drag(handle, frame, dropped)
	Size.Bind(handle, function(self)
		self:SetPoint("TOPLEFT")
		self:SetPoint("TOPRIGHT")
		self:SetHeight(dp(TOP))
	end)

	-- Before the field: what is typed here filters the list and finds people to write to.
	local typing
	local function find()
		typing = nil
		if frame:IsShown() then
			fillList()
			list:ScrollTo(0, true)
		end
	end
	-- Waits until the player stops typing, as a long history takes a moment to search.
	search = Controls.Search(frame, L["Search or write"], function(text)
		if typing then
			typing:Cancel()
			typing = nil
		end
		if text == "" then
			find()
		else
			typing = C_Timer.NewTimer(PAUSE, find)
		end
	end, { icon = "more_vert", tip = L["More options"], onClick = Select.OpenFolders })
	search:SetFrameLevel(handle:GetFrameLevel() + 2)
	frame.divider = Controls.Line(frame, "outlineVariant")
	list = Controls.Scroll(frame)
	list.moved = function(self, offset)
		if waiting > 0 and offset + 2 * self:GetHeight() > self.content:GetHeight() then
			listed = listed + LISTED
			fillList()
		end
	end
	view = Controls.Scroll(frame)
	earlier = Controls.Button(view.content, "text", L["Show earlier messages"], showEarlier)
	face = CreateFrame("Frame", nil, frame)
	face.shape = Controls.Shape(face, "primaryContainer", AVATAR / 2)
	face.glyph = Controls.Glyph(face, "person", 24, "onPrimaryContainer", true)
	face.glyph:SetPoint("CENTER")
	face.picture = face:CreateTexture(nil, "OVERLAY")
	face.picture:SetPoint("CENTER")
	face.letter = Controls.Label(face, "titleMedium", "onPrimaryContainer")
	face.letter:SetPoint("CENTER")
	title = Controls.Label(frame, "titleMedium", "onSurface")
	title:SetWordWrap(false)
	about = Controls.Label(frame, "bodyMedium", "onSurfaceVariant")
	about:SetWordWrap(false)
	moreButton = Controls.IconButton(frame, "more_vert", function(self)
		if current then
			openMenu(self, current)
		end
	end, L["More options"])
	moreButton:SetFrameLevel(handle:GetFrameLevel() + 2)
	closeButton = Controls.IconButton(frame, "close", function() frame:Hide() end, L["Close"])
	closeButton:SetFrameLevel(handle:GetFrameLevel() + 2)
	empty = Controls.Label(frame, "bodyMedium", "onSurfaceVariant", L["Choose a conversation"])
	field = makeField()
	reason = Controls.Label(frame, "bodySmall", "error")
	reason:SetWordWrap(false)
	frame.none = Controls.Label(frame, "bodyMedium", "onSurfaceVariant", L["No whispers yet"])
	frame.others = Controls.Label(list.content, "titleSmall", "onSurfaceVariant", L["Friends, guild and group"])
	frame.topLine = Controls.Line(frame, "outlineVariant")

	frame:SetScript("OnShow", function()
		round = round + 1
		-- Back after the interface was hidden: whispers may have come meanwhile.
		local new = not opening and readCurrent()
		place()
		arrange(frame, new and "new" or nil)
		refreshField()
	end)
	T.Steer.Add(frame, { scroll = view })
	T.Steer.Keep(view)
	T.Steer.OnHide(frame, function()
		field.box:ClearFocus()
		field.picker:Hide()
		search.box:SetText("")
		search.box:ClearFocus()
		Select.Reset()
		lastWanted, lastKeys, lowered = nil, nil, {}
		if reason.missed then
			M.Lock:ClearMissed()
		end
	end)
	Size.Bind(frame, arrange)
	Theme.Bind(frame, function(self)
		if self:IsShown() then fillView(false) end
	end)

	local function letGo()
		current = nil
		field.box:SetText("")
		field.box:ClearFocus()
		reason:SetText("")
		refreshField()
	end
	Select.Build({
		window = frame, radius = RADIUS, search = search, list = list,
		keys = function()
			local _, wanted = searched()
			return ordered(wanted)
		end,
		redraw = function()
			if frame:IsVisible() and not opening then
				fillList()
				T.Steer.Changed()
			end
		end,
		moved = function()
			lastWanted, lastKeys, listed = nil, nil, LISTED
			search.box:SetText("")
			list:ScrollTo(0, true)
		end,
		-- An open conversation that went elsewhere, or now counts as unread, closes.
		together = function(fn)
			local was = current and M.History:Get(current)
			local folder, unread = current and M.History:Folder(current), was and was.unread
			opening = true
			fn()
			opening = false
			lastWanted, lastKeys = nil, nil
			local chat = current and M.History:Get(current)
			if chat and (M.History:Folder(current) ~= folder or chat.unread > (unread or 0)) then
				letGo()
			end
			Select.Refresh()
			if frame:IsVisible() then
				fillList()
				fillView(false)
				T.Steer.Changed()
			end
		end,
	})

	local function changed(key)
		lastWanted, lastKeys = nil, nil
		-- Open fills both once, after its own changes.
		if opening or not frame:IsVisible() then return end
		if key == current then
			opening = true
			M.History:MarkRead(current)
			opening = false
			fillView(false)
			-- What could not be delivered comes back.
			if field.box:GetText() == "" then
				field.box:SetText(M.Sending:GetDraft(key) or "")
			end
		end
		Select.Refresh()
		fillList()
	end
	M:On("CHAT_CHANGED", changed)
	M:On("CHAT_REMOVED", function(key)
		if key == current then
			letGo()
		end
		changed()
	end)
	M:On("PRESENCE_CHANGED", function()
		if frame:IsVisible() then
			fillTop()
			fillList()
		end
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
	if key and key ~= current then
		earliest = nil
	end
	current = key or current
	-- Opened from outside the trash it is wanted again, or it would be deleted with what is written next.
	if key and Select.folder ~= "trash" and M.History:Folder(key) == "trash" then
		M.History:Move(key, "inbox")
	end
	if key and Select.folder ~= "inbox" and M.History:Folder(key) == "inbox" then
		Select.Open("inbox")
	end
	opening = true
	frame:Show()
	if current then
		newCount, newFrom = 0, nil
		readCurrent()
		field.box:SetText(M.Sending:GetDraft(current) or "")
		reason:SetText("")
	end
	opening = false
	fillList()
	fillView(newCount > 0 and "new" or true)
	refreshField()
	T.Steer.Enter(frame)
	T.Steer.Changed()
	-- With a controller A begins to write.
	if focus and current and field.box:IsEnabled() and not T.Steer.On() then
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
		if M.History:Folder(key) == "inbox" then
			local t = last(chat)
			if (chat.unread or 0) > 0 and (not bestTime or t > bestTime) then
				best, bestTime = key, t
			end
			if not anyTime or t > anyTime then
				any, anyTime = key, t
			end
		end
	end
	return best or any
end

-- Whoever wrote last. Lines of the game and what the player wrote do not count.
function Window.LastWriter()
	local best, bestTime
	for key, chat in pairs(M.History:All()) do
		if M.History:Folder(key) == "inbox" then
			for i = #chat.messages, 1, -1 do
				local msg = chat.messages[i]
				if not msg.o and not msg.n then
					if not bestTime or msg.t > bestTime then
						best, bestTime = key, msg.t
					end
					break
				end
			end
		end
	end
	return best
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

-- For the tests: how many were new when the open conversation was opened.
function Window.NewCount()
	return newCount
end

-- The window goes along to where the game files what was written to a first name, or it would stay empty.
local function follow(key)
	if current and not M.History:Get(current) and M.Identity.IsFirstName(current, key) and M.Sending:MoveTo(current, key) then
		if frame:IsShown() then
			local focus = field.box:HasFocus()
			Window.Open(key, not issecretvalue(focus) and focus)
		else
			current = key
		end
	end
end

-- A whisper for the player that is not on screen tells in a notification; a click opens it.
M:On("MESSAGE", function(key, msg)
	if msg.o then
		follow(key)
	end
	if msg.o or msg.n or Window.IsOnScreen(nil, key) or not T.Notify then
		return
	end
	local chat = M.History:Get(key)
	T.Notify.Post({ kind = "whisper", icon = "chat", title = chat and name(chat, key) or "", text = M.Emoji.Preview(msg.x), open = function()
		Window.Open(key, true)
	end })
end)

-- The window is laid out before its texts have their new size, so what was measured then is wrong.
T.Listen("SizeChanged", function()
	if frame and frame:IsShown() then
		round = round + 1
		fillList()
		fillView(true)
	end
end)

-- The status bar presses this, by its name, through its protected button.
local opener = CreateFrame("Button", "TonalUIMessagesButton", UIParent)
opener:Hide()
local function openToWrite(key)
	Window.Open(key)
	-- A frame later: the letter of the key that opened it would land in the field.
	C_Timer.After(0, function()
		if frame and frame:IsVisible() and current and field.box:IsEnabled() and not T.Steer.On() then
			field.box:SetFocus()
		end
	end)
end

opener:SetScript("OnClick", function()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		openToWrite(Window.Newest())
	end
end)

-- For the key in Bindings.xml. After whispers that could not be read who wrote last is someone else,
-- so it only opens the window then. Never ChatFrameUtil.ReplyTell: commands typed after it could be
-- refused, and it compares a sender that can be hidden (ChatFrameUtil.lua:635-642).
function _G.TonalUI_Reply()
	if not M.IsOn() then
		print("TonalUI: " .. (M.MissiveNote() or L["Turn on the conversations window on the Chat page first."]))
		return
	end
	local known = not M.Lock:IsLocked() and M.Lock:Missed() == 0
	local key = known and Window.LastWriter()
	if key then
		openToWrite(key)
	else
		Window.Open()
	end
end
