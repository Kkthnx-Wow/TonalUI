--[[-----------------------------------------------------------------------------
	Notifications: short cards at the top of the screen, and the list of what came in, beside
	quick settings. Nothing here is protected, so all of it may change in combat. The list
	hangs on a protected frame that quick settings shows with itself and sizes out of combat.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Shell, Controls, Size, Tween, dp, dpEven = T.L, T.HUD, T.Shell, T.Controls, T.Size, T.Tween, T.dp, T.dpEven
local ipairs, pairs, tinsert, tremove, floor, max, min = ipairs, pairs, table.insert, table.remove, math.floor, math.max, math.min
local issecretvalue, InCombatLockdown, GetTime, After = issecretvalue, InCombatLockdown, GetTime, C_Timer.After
local Get = T.Settings.Get

local Notify = {}
T.Notify = Notify

-- In dp. A card has the medium corners of Material's cards, 16 at the sides and 12 above and
-- below, and a disc of 40 as in a list. LINE is the line height of bodyMedium.
local WIDTH, RADIUS, SIDE, EDGE, DISC, ICON, NEAR, GAP, SLIDE, LINE = 360, 12, 16, 12, 40, 24, 16, 8, 24, 20
-- The list: the corners of quick settings, and rows as Material's list items.
-- Rows stand a little in from the sides, so the light under the pointer has round ends.
local SHEET, ROW_EDGE, ROW_INSET, ROW_RADIUS, DOT = 28, 10, 8, 12, 6
-- Cards at once, and entries the list keeps.
local MOST, KEEP = 3, 20

local holder
local cards, spare, queue = {}, {}, {}
-- Newest first. Each: { kind, icon, title, text, urgent, danger, time, seen }.
local entries = {}

-- ---------------------------------------------------------------------------
-- What the player wants now
-- ---------------------------------------------------------------------------

-- The game hides this while it locks chat. Then the last known state counts.
local quiet = false
function Shell.IsQuiet()
	local now = UnitIsDND("player")
	if not issecretvalue(now) then
		quiet = now and true or false
	end
	return quiet
end

-- A text the addon may show, or nil.
local function open(value)
	if value == nil or issecretvalue(value) or value == "" then
		return nil
	end
	return value
end

-- ---------------------------------------------------------------------------
-- Cards
-- ---------------------------------------------------------------------------

local release, showNext, dismiss

-- How far down our cards reach, with the gap after them. The game's toasts stand below.
local reach = 0

local function placeCards()
	local y = 0
	for _, card in ipairs(cards) do
		card.target = y
		card.move:To(y)
		y = y + card:GetHeight() + dp(GAP)
	end
	if y ~= reach then
		reach = y
		T.Fire("NotificationsMoved")
	end
end

function Notify.Holder()
	return holder
end

function Notify.Reach()
	return reach
end

local function fitCard(card)
	local width = dp(WIDTH)
	local disc = dpEven(DISC)
	local left = dp(SIDE) + disc + dp(NEAR)
	local room = width - left - dpEven(40) - dp(4)
	card.title:SetWidth(room)
	card.text:SetWidth(room)
	local high = card.title:GetStringHeight()
	if card.text:GetText() ~= "" then
		high = high + dp(2) + min(card.text:GetStringHeight(), 2 * dp(LINE))
	end
	local inside = max(disc, high)
	card:SetSize(width, inside + 2 * dp(EDGE))
	card.disc:SetSize(disc, disc)
	card.disc:SetPoint("CENTER", card, "TOPLEFT", dp(SIDE) + disc / 2, -dp(EDGE) - floor(inside / 2))
	card.title:SetPoint("TOPLEFT", left, -dp(EDGE) - floor((inside - high) / 2))
	card.text:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -dp(2))
	-- In line with the first line of the title, which on a card of one line is also the middle
	-- of the disc. On a taller card it keeps 4 dp from the top.
	local close = dpEven(40)
	local first = dp(EDGE) + floor((inside - high) / 2) + floor(dp(LINE) / 2)
	card.close:ClearAllPoints()
	card.close:SetPoint("CENTER", card, "TOPRIGHT", -dp(4) - close / 2, -max(first, dp(4) + close / 2))
end

local function paintDisc(disc, glyph, danger)
	Controls.Paint(disc, danger and "errorContainer" or "secondaryContainer")
	Controls.Paint(glyph, danger and "onErrorContainer" or "onSecondaryContainer")
end

-- The time a card stays runs out while the pointer is away. Each wait has a number, so one that
-- the card no longer needs does nothing.
local function await(card, seconds)
	local turn = card.turn + 1
	card.turn = turn
	After(seconds, function()
		if card.turn ~= turn then
			return
		end
		if card:IsMouseOver() then
			await(card, 1)
		else
			dismiss(card)
		end
	end)
end

local function newCard()
	local card = CreateFrame("Button", nil, holder)
	card.turn = 0
	card:SetFrameLevel(holder:GetFrameLevel() + 2)
	card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	card.shape = Controls.Shape(card, "surfaceContainerHigh", RADIUS)
	Controls.Elevate(card, 3)
	card.disc = CreateFrame("Frame", nil, card)
	card.discShape = Controls.Shape(card.disc, "secondaryContainer", DISC / 2)
	card.glyph = Controls.Glyph(card.disc, "notifications", ICON, "onSecondaryContainer", true)
	card.glyph:SetPoint("CENTER")
	card.title = Controls.Label(card, "titleSmall", "onSurface")
	card.title:SetWordWrap(false)
	card.text = Controls.Label(card, "bodyMedium", "onSurfaceVariant")
	if card.text.SetMaxLines then
		card.text:SetMaxLines(2)
	end
	Controls.Interactive(card, RADIUS, "onSurface")
	card.close = Controls.IconButton(card, "close", function()
		dismiss(card)
	end, L["Close"])
	card.close:SetFrameLevel(card:GetFrameLevel() + 3)
	card:SetScript("OnClick", function(self)
		local entry = self.entry
		dismiss(self)
		if entry and entry.open then
			entry.open()
		end
	end)
	card.move = Tween.New("move", 0, function(value)
		card:SetPoint("TOP", holder, "TOP", 0, -floor(value + 0.5))
	end)
	card.fade = Tween.New("appear", 0, function(value)
		card:SetAlpha(value)
		if value == 0 and card.leaving then
			release(card)
		end
	end)
	Size.Bind(card, function(self)
		if self.entry then
			fitCard(self)
			placeCards()
		end
	end)
	return card
end

local function show(entry)
	local card = tremove(spare) or newCard()
	card.entry, card.leaving = entry, false
	card.glyph:Show()
	Controls.SetIcon(card.glyph, entry.icon, true)
	paintDisc(card.discShape, card.glyph, entry.danger)
	card.title:SetText(entry.title)
	card.text:SetText(entry.text or "")
	fitCard(card)
	cards[#cards + 1] = card
	local y = 0
	for i = 1, #cards - 1 do
		y = y + cards[i]:GetHeight() + dp(GAP)
	end
	card:ClearAllPoints()
	card.move:Snap(y - dp(SLIDE))
	card.fade:Snap(0)
	card:Show()
	placeCards()
	card.fade:To(1)
	await(card, Get("notify.time"))
end

function release(card)
	card.leaving, card.entry = false, nil
	card:Hide()
	spare[#spare + 1] = card
	showNext()
end

function dismiss(card)
	if card.leaving or not card.entry then
		return
	end
	card.leaving, card.turn = true, card.turn + 1
	for i, other in ipairs(cards) do
		if other == card then
			tremove(cards, i)
			break
		end
	end
	placeCards()
	if card.fade.value == 0 then
		release(card)
	else
		card.fade:To(0)
	end
end

local function isHeld(entry)
	return Shell.IsQuiet() or (InCombatLockdown() and not entry.urgent)
end

local function isListed(entry)
	for _, other in ipairs(entries) do
		if other == entry then
			return true
		end
	end
	return false
end

-- What was seen or cleared in the list meanwhile needs no card any more.
function showNext()
	while #cards < MOST and queue[1] do
		local entry = tremove(queue, 1)
		if not entry.seen and isListed(entry) and not isHeld(entry) then
			show(entry)
		end
	end
end

local function placeHolder(self)
	self:SetSize(dp(WIDTH), 1)
	self:ClearAllPoints()
	local top = -Shell.Top() - dp(Shell.MARGIN)
	if Get("notify.place") == "right" then
		self:SetPoint("TOPRIGHT", HUD.Root, "TOPRIGHT", -dp(Shell.MARGIN), top)
	else
		self:SetPoint("TOP", HUD.Root, "TOP", 0, top)
	end
end

-- ---------------------------------------------------------------------------
-- Posting
-- ---------------------------------------------------------------------------

-- entry: { kind, icon, title, text, urgent, danger }. kind is the end of an option's key.
function Notify.Post(entry)
	if not holder or not Get("notify." .. entry.kind) then
		return
	end
	entry.time, entry.seen = GetTime(), false
	tinsert(entries, 1, entry)
	entries[KEEP + 1] = nil
	T.Fire("NotificationsChanged")
	if isHeld(entry) then
		return
	end
	if #cards < MOST then
		show(entry)
	else
		queue[#queue + 1] = entry
	end
end

function Notify.List()
	return entries
end

function Notify.Unseen()
	for _, entry in ipairs(entries) do
		if not entry.seen then
			return true
		end
	end
	return false
end

function Notify.SeeAll()
	for _, entry in ipairs(entries) do
		entry.seen = true
	end
	T.Fire("NotificationsChanged")
end

function Notify.Remove(entry)
	for i, other in ipairs(entries) do
		if other == entry then
			tremove(entries, i)
			break
		end
	end
	T.Fire("NotificationsChanged")
end

function Notify.Clear()
	for i = #entries, 1, -1 do
		entries[i] = nil
	end
	T.Fire("NotificationsChanged")
end

-- ---------------------------------------------------------------------------
-- What the game tells
-- ---------------------------------------------------------------------------

local function from(name)
	name = open(name)
	return name and L["From %s"]:format(name) or ""
end

-- A click on a whisper starts the answer, as the game's own reply key does.
-- With Messages on, it tells of whispers itself and opens the conversation; only one it
-- leaves to the game, from a game master or not readable now, is told here.
local function whisper(text, name, _, _, _, flags)
	if T.Messages and T.Messages.IsOn() and not issecretvalue(text) and not issecretvalue(flags) and flags ~= "GM" then return end
	name = open(name)
	Notify.Post({ kind = "whisper", icon = "chat", title = name or L["Whisper"], text = open(text) or "", open = name and function()
		ChatFrameUtil.SendTell(name)
	end })
end

-- The name of a Battle.net friend comes as a token, which the game draws as their name.
local function friendWhisper(text, name)
	if T.Messages and T.Messages.IsOn() and not issecretvalue(text) then return end
	name = open(name)
	Notify.Post({ kind = "whisper", icon = "chat", title = name or L["Whisper"], text = open(text) or "", open = name and function()
		ChatFrameUtil.SendBNetTell(name)
	end })
end

-- Mail, gear and bags only tell of a change, never of how things stood at login.
local had = {}

local function checkMail(silent)
	local now = HasNewMail() and true or false
	if now and not had.mail and not silent then
		Notify.Post({ kind = "mail", icon = "mail", title = L["New mail"], text = from((GetLatestThreeSenders())) })
	end
	had.mail = now
end

local function checkArmor(silent)
	local share = Shell.Worst()
	local low = share ~= nil and share < 0.3
	if low and not had.armor and not silent then
		local left = floor(share * 100 + 0.5) .. "%"
		Notify.Post({ kind = "armor", icon = "shield", danger = true, title = L["Your gear is damaged"], text = L["%s durability left"]:format(left) })
	end
	had.armor = low
end

local function checkBags(silent)
	local free = Shell.FreeSlots()
	local level = free == 0 and 2 or free < 3 and 1 or 0
	if level > (had.bags or 0) and not silent then
		if level == 2 then
			Notify.Post({ kind = "bags", icon = "backpack", danger = true, title = L["Bags full"], text = "" })
		else
			Notify.Post({ kind = "bags", icon = "backpack", danger = true, title = L["Bags almost full"], text = L["%s free slots left"]:format(free) })
		end
	end
	had.bags = level
end

local function checkAll(silent)
	checkMail(silent)
	checkArmor(silent)
	checkBags(silent)
end

local told = false

local EVENTS = {
	CHAT_MSG_WHISPER = whisper,
	CHAT_MSG_BN_WHISPER = friendWhisper,
	UPDATE_PENDING_MAIL = function()
		checkMail()
	end,
	UPDATE_INVENTORY_DURABILITY = function()
		checkArmor()
	end,
	BAG_UPDATE_DELAYED = function()
		checkBags()
	end,
	PLAYER_ENTERING_WORLD = function()
		checkAll(true)
	end,
	READY_CHECK = function(name)
		-- As the game's own ready check window: one the player starts is not told.
		local mine = open(name) and UnitIsUnit("player", name)
		if not issecretvalue(mine) and mine then
			return
		end
		Notify.Post({ kind = "ready", icon = "check", urgent = true, title = L["Ready check"], text = from(name) })
	end,
	PARTY_INVITE_REQUEST = function(name)
		Notify.Post({ kind = "invite", icon = "group", urgent = true, title = L["Group invite"], text = from(name) })
	end,
	LFG_PROPOSAL_SHOW = function()
		Notify.Post({ kind = "queue", icon = "groups", urgent = true, title = L["Your group is ready"], text = "" })
	end,
	PLAYER_LEVEL_UP = function(level)
		Notify.Post({ kind = "level", icon = "star", title = L["Level %s"]:format(level), text = L["You reached a new level"] })
	end,
	PLAYER_REGEN_ENABLED = function()
		told = false
	end,
}

-- A change to the HUD in combat waits, and the player hears of it once each fight.
local function onSetting(key)
	local def = T.Options.Get(key)
	-- With the settings window open, its own snackbar says so.
	if not told and def and def.hud and InCombatLockdown() and not T.Window.IsOpen() then
		told = true
		Notify.Post({ kind = "waits", icon = "hourglass_top", urgent = true, title = L["Applies when combat ends"], text = def.name or "" })
	end
end

-- ---------------------------------------------------------------------------
-- The list beside quick settings
-- ---------------------------------------------------------------------------

local sheet, rows = nil, {}

local function age(entry)
	local minutes = floor((GetTime() - entry.time) / 60)
	if minutes < 1 then
		return L["Just now"]
	elseif minutes < 60 then
		return L["%s min"]:format(minutes)
	end
	return L["%s h"]:format(floor(minutes / 60))
end

local function newRow()
	local row = CreateFrame("Button", nil, sheet)
	Controls.Interactive(row, ROW_RADIUS, "onSurface")
	row:SetScript("OnClick", function(self)
		if self.entry and self.entry.open then
			self.entry.open()
		end
	end)
	row.disc = CreateFrame("Frame", nil, row)
	row.discShape = Controls.Shape(row.disc, "secondaryContainer", DISC / 2)
	row.glyph = Controls.Glyph(row.disc, "notifications", ICON, "onSecondaryContainer", true)
	row.glyph:SetPoint("CENTER")
	row.title = Controls.Label(row, "titleSmall", "onSurface")
	row.title:SetWordWrap(false)
	row.text = Controls.Label(row, "bodyMedium", "onSurfaceVariant")
	row.text:SetWordWrap(false)
	row.age = Controls.Label(row, "labelSmall", "onSurfaceVariant")
	row.age:SetJustifyH("RIGHT")
	row.close = Controls.IconButton(row, "close", function()
		Notify.Remove(row.entry)
	end, L["Close"])
	rows[#rows + 1] = row
	return row
end

-- Fills the list from the top down, as far as the room that quick settings gives.
local function fillSheet()
	if not sheet then
		return
	end
	local width = dp(WIDTH)
	local inset = dp(ROW_INSET)
	local wide = width - 2 * inset
	-- The same distances from the sheet's edge as on a card, counted from the row.
	local side = dp(SIDE) - inset
	local disc = dpEven(DISC)
	local y = dp(16)
	sheet.heading:SetPoint("TOPLEFT", dp(24), -y)
	y = y + dp(28)
	local room = (Shell.Shade.room or Shell.Shade:GetHeight()) - dpEven(40) - dp(16) - dp(8)
	local used = 0
	for i, entry in ipairs(entries) do
		local row = rows[i] or newRow()
		row.entry = entry
		Controls.SetIcon(row.glyph, entry.icon, true)
		paintDisc(row.discShape, row.glyph, entry.danger)
		row.title:SetText(entry.title)
		row.text:SetText(entry.text or "")
		row.age:SetText(age(entry))
		local left = side + disc + dp(NEAR)
		local right = dpEven(40)
		local ageWide = row.age:GetStringWidth() + dp(8)
		row.title:SetWidth(wide - left - right - ageWide)
		row.text:SetWidth(wide - left - right)
		local high = row.title:GetStringHeight() + (entry.text ~= "" and dp(2) + row.text:GetStringHeight() or 0)
		local tall = max(disc, high) + 2 * dp(ROW_EDGE)
		if y + tall > room then
			row:Hide()
			break
		end
		used = i
		row:SetSize(wide, tall)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", sheet, "TOPLEFT", inset, -y)
		row.disc:SetSize(disc, disc)
		row.disc:SetPoint("CENTER", row, "LEFT", side + disc / 2, 0)
		row.title:SetPoint("TOPLEFT", left, -floor((tall - high) / 2))
		row.text:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -dp(2))
		row.age:SetPoint("TOPRIGHT", row, "TOPRIGHT", -right, -floor((tall - high) / 2))
		row.close:SetPoint("RIGHT")
		-- Only rows that do something light up under the pointer.
		row:SetUsable(entry.open ~= nil)
		row:Show()
		y = y + tall
	end
	for i = used + 1, #rows do
		rows[i]:Hide()
	end
	sheet.empty:SetShown(#entries == 0)
	if #entries == 0 then
		sheet.empty:SetPoint("TOPLEFT", dp(24), -y)
		y = y + dp(LINE) + dp(8)
	end
	sheet.clear:SetShown(#entries > 0)
	if #entries > 0 then
		sheet.clear:SetPoint("TOPRIGHT", sheet, "TOPRIGHT", -dp(12), -y - dp(4))
		y = y + dpEven(40) + dp(8)
	end
	sheet:SetSize(width, y + dp(12))
	-- The pointer keeps quick settings open while it is on this protected frame, so it is only
	-- as high as the list. Its size can only change out of combat; then it keeps the last one.
	if not InCombatLockdown() then
		Shell.Shade:SetHeight(sheet:GetHeight())
	end
end

local function buildSheet(shade)
	sheet = CreateFrame("Frame", nil, shade)
	sheet:SetFrameLevel(shade:GetFrameLevel() + 5)
	sheet:SetPoint("TOPRIGHT", shade, "TOPRIGHT")
	Controls.Shape(sheet, "surfaceContainer", SHEET)
	Controls.Elevate(sheet, 3, 28)
	sheet.heading = Controls.Label(sheet, "titleSmall", "primary", L["Notifications"])
	sheet.empty = Controls.Label(sheet, "bodyMedium", "onSurfaceVariant", L["No notifications"])
	sheet.clear = Controls.Button(sheet, "text", L["Clear all"], Notify.Clear)
	local fade = Tween.New("appear", 1, function(value)
		sheet:SetAlpha(value)
	end)
	-- After the panel's secure script, which shows the shade, has run.
	Shell.Quick:HookScript("OnShow", function()
		fillSheet()
		fade:Snap(0)
		fade:To(1)
		Notify.SeeAll()
	end)
	Size.Bind(sheet, fillSheet)
	Shell.FitShade = fillSheet
end

-- ---------------------------------------------------------------------------
-- The dot on the status bar
-- ---------------------------------------------------------------------------

local dot

local function buildDot(bar)
	dot = CreateFrame("Frame", nil, bar)
	dot:SetFrameLevel(bar:GetFrameLevel() + 6)
	Controls.Shape(dot, "danger", DOT / 2)
	Size.Bind(dot, function(self)
		self:SetSize(dpEven(DOT), dpEven(DOT))
		self:SetPoint("CENTER", bar.arrow, "TOPRIGHT", -dp(4), -dp(4))
	end)
	dot:Hide()
end

-- ---------------------------------------------------------------------------

HUD.Part(function()
	if not Get("notify.on") then
		return
	end
	holder = CreateFrame("Frame", "TonalUINotifications", HUD.Root)
	holder:SetFrameStrata("DIALOG")
	Size.Bind(holder, placeHolder)
	for _, message in ipairs({ "HudChanged", "PlacesChanged" }) do
		T.Listen(message, function()
			placeHolder(holder)
		end)
	end
	if Shell.Shade then
		buildSheet(Shell.Shade)
	end
	if Shell.Bar then
		buildDot(Shell.Bar)
	end
	T.Listen("NotificationsChanged", function()
		if dot then
			dot:SetShown(Notify.Unseen() and not (Shell.Shade and Shell.Shade:IsShown()))
		end
		if sheet and Shell.Shade:IsShown() then
			for _, entry in ipairs(entries) do
				entry.seen = true
			end
			fillSheet()
		end
	end)
	T.Listen("SettingChanged", onSetting)
	checkAll(true)
	local events = CreateFrame("Frame")
	for event in pairs(EVENTS) do
		events:RegisterEvent(event)
	end
	events:SetScript("OnEvent", function(_, event, ...)
		EVENTS[event](...)
	end)
end)
