--[[-----------------------------------------------------------------------------
	The look of Questie's quest tracker, for those who use it in place of the game's. Questie
	fills it and lays it out, and keeps its own settings: we only listen to its functions and
	change fonts, colors and pictures, and give the headings the room for our pills.
	When a function we listen to is gone in another version, the tracker keeps its own look.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Controls, Media, Theme, dp = T.HUD, T.Bars, T.Controls, T.Media, T.Theme, T.dp
local ipairs, pairs, type, floor, ceil, max, issecretvalue, hooksecurefunc = ipairs, pairs, type, math.floor, math.ceil, math.max, issecretvalue, hooksecurefunc
local InCombatLockdown = InCombatLockdown

-- In dp, as in the game's tracker. FOCUS: the round button beside a quest.
local RADIUS, GLYPH, FOCUS, SIGN = 16, 18, 14, 10
-- In the units of Questie, because its own rows have to make room.
-- EDGE: from the card to a pill. AROUND: above and below the text in it. GAP: below the pill of the whole list. ARROW: the room for its arrow.
-- OVER: above a heading that follows quests. SIGNS: from the start of the first pill to its icon,
-- which is wider than Questie's.
local EDGE, AROUND, GAP, ARROW, OVER, SIGNS = 6, 5, 6, 18, 4, 6
-- A line of our font is this much higher than its size.
local LINE = 2400 / 2048
-- Questie's texts begin at the top of their row. There the middle of our capitals is this share of
-- the size below it (measured in the game, 2026-12-22).
local MIDDLE = 0.46
-- Questie's own: its rows begin this far inside the tracker, its heading ends this far above the
-- lower edge, and a row keeps this much room at the right.
local ROWS, BELOW, RIGHT = 10, 5, 30

-- What we listen to: module and function.
local NEEDED = {
	{ "TrackerHeaderFrame", "Update" },
	{ "TrackerLinePool", "GetNextLine" },
	{ "TrackerLinePool", "GetCurrentLine" },
	{ "TrackerLinePool", "GetLine" },
	{ "TrackerLinePool", "GetNextItemButton" },
	{ "TrackerLinePool", "GetCurrentButton" },
	{ "LineBuilder", "AddHeader" },
	{ "TrackerLayout", "GetMargins" },
	{ "TrackerLayout", "UpdateWidth" },
	{ "TrackerLayout", "TrackLineWidth" },
	{ "QuestieTracker", "UpdateFormatting" },
	{ "QuestieTracker", "UpdateHeight" },
	{ "QuestieTracker", "QueueUpdate" },
}

-- Questie writes its colors into the texts. Its plain ones become ours. Those for the difficulty
-- of a quest are the game's and stay.
local ROLES = {
	C0C0C0 = "nightPrimary",
	["28FF28"] = "nightPrimary",
	EEEEEE = "onNight",
	FFFF00 = "onNight",
}

local modules = {}
local roles = setmetatable({}, { __mode = "k" })
-- By row of the tracker: its pill, when it is a heading.
local pills = {}
local rows, buttons = {}, {}
local base, head, card
-- While we change a text ourselves.
local busy = false

-- ---------------------------------------------------------------------------
-- Texts
-- ---------------------------------------------------------------------------

local function paint(label)
	label:SetTextColor(Theme.Color(roles[label] or "onNight"))
end

-- The size stays the one Questie got from the game, which makes small ones larger.
local function onFont(label)
	if not busy then
		busy = true
		local _, size, flags = label:GetFont()
		Media.Font(label, Media.Regular, size, flags)
		busy = false
	end
end

-- folded() tells whether our arrow stands for the " +" at the end, own() whether the color says how
-- hard a quest is: yellow and gray ones have the codes of Questie's plain texts.
local function newText(label, folded, own)
	local function onText(_, text)
		if busy or issecretvalue(text) or type(text) ~= "string" then
			return
		end
		local code, plain = text:match("^|c%x%x(%x%x%x%x%x%x)(.*)$")
		if code then
			plain = plain:gsub("|r$", "")
			roles[label] = not (own and own()) and ROLES[code:upper()] or nil
			-- With more than one color in it, it stays as it is.
			if not roles[label] or plain:find("|c", 1, true) then
				return
			end
		end
		plain = plain or text
		if folded() then
			plain = plain:gsub(" %+$", "")
		end
		if plain ~= text then
			busy = true
			label:SetText(plain)
			busy = false
		end
		paint(label)
	end
	if label:GetFont() then
		onFont(label)
	end
	label:SetShadowOffset(0, 0)
	onText(label, label:GetText())
	hooksecurefunc(label, "SetFont", onFont)
	hooksecurefunc(label, "SetText", onText)
	Theme.Bind(label, paint)
end

-- ---------------------------------------------------------------------------
-- Parts
-- ---------------------------------------------------------------------------

local function setArrow(glyph, folded)
	Controls.SetIcon(glyph, folded and "keyboard_arrow_down" or "keyboard_arrow_up")
end

local function hover(button, glyph)
	button:HookScript("OnEnter", function()
		Controls.Paint(glyph, "onNight")
	end)
	button:HookScript("OnLeave", function()
		Controls.Paint(glyph, "onNightVariant")
	end)
end

local function newPill(parent, role, button)
	local pill = HUD.Layer(parent)
	-- Always above the card, or it is left to chance which of the two covers the other.
	pill:SetFrameLevel(max(base:GetFrameLevel() + 1, button:GetFrameLevel() - 1))
	pill.shape = Controls.Shape(pill, role, AROUND)
	pill.arrow = Controls.Glyph(pill, "keyboard_arrow_up", GLYPH, "onNightVariant")
	pill.arrow:SetPoint("RIGHT", -dp(4), 0)
	hover(button, pill.arrow)
	return pill
end

-- Both ends are round, whatever size the player gave the texts.
local function fitPill(pill, wide, high)
	local scale = Bars.Scaled(base)
	local half = floor(high * scale / 2 + 0.5)
	pill:SetSize(floor(wide * scale + 0.5), 2 * half)
	Media.Round(pill.shape, half)
end

-- Questie hangs its buttons 1 above the top of a row, for texts of the size it asked for. So ours
-- move to the middle of the text that is there. In pixels.
local function lower(row, button)
	local _, size = row.label:GetFont()
	return (button:GetHeight() / 2 - 1 - size * MIDDLE) * Bars.Scaled(button)
end

local function dressFold(row, button)
	button.texture:SetAlpha(0)
	local face = HUD.Layer(button)
	face:SetAllPoints(button)
	local glyph = Controls.Glyph(face, "keyboard_arrow_up", GLYPH, "onNightVariant")
	local function draw()
		glyph:SetPoint("CENTER", 0, lower(row, button))
		local light = button:GetHighlightTexture()
		if light then
			light:SetAlpha(0)
		end
		setArrow(glyph, button.mode == 0)
	end
	hooksecurefunc(button, "SetMode", draw)
	hover(button, glyph)
	draw()
end

-- Whether the quest is done or in focus is only told by the picture Questie chooses.
local function dressFocus(row, button)
	local badge = HUD.Layer(button)
	badge.shape = Controls.Shape(badge, "nightContainer", FOCUS / 2)
	badge.glyph = Controls.Glyph(badge, "location_searching", SIGN, "nightPrimary")
	badge.glyph:SetPoint("CENTER")
	badge.fit = function(self)
		self:SetSize(2 * dp(FOCUS / 2), 2 * dp(FOCUS / 2))
	end
	badge:fit()
	hooksecurefunc(button, "SetNormalTexture", function(_, picture)
		button:GetNormalTexture():SetAlpha(0)
		badge:SetPoint("CENTER", 0, lower(row, button))
		if type(picture) == "string" then
			local focused = picture:find("focused", 1, true)
			Controls.SetIcon(badge.glyph, picture:find("poi_complete", 1, true) and "check" or "location_searching")
			Controls.Paint(badge.glyph, focused and "night" or "nightPrimary")
			Controls.Paint(badge.shape, focused and "nightPrimary" or "nightContainer")
		end
	end)
	hooksecurefunc(button, "SetHighlightTexture", function()
		button:GetHighlightTexture():SetAlpha(0)
	end)
end

local function dressItem(button)
	local clipped = false
	hooksecurefunc(button, "SetItem", function()
		local icon = button:GetNormalTexture()
		if not icon or not button.itemId then
			return
		end
		if not clipped then
			clipped = true
			Media.ClipIcon(icon, button)
		end
		-- Pictures of items have a frame of their own at the edge.
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		Bars.Hover(button)
	end)
	hooksecurefunc(button.count, "SetFont", onFont)
end

local function dressRow(row)
	rows[row] = true
	newText(row.label, function()
		return row.mode == "zone" and row.expandZone.mode == 0
	end, function()
		return row.mode == "quest"
	end)
	hooksecurefunc(row, "SetMode", function()
		if pills[row] then
			pills[row]:Hide()
		end
		-- Questie counts with the size it asked for, also when the game made it larger.
		local _, size = row.label:GetFont()
		row.label:SetHeight(max(row.label:GetHeight(), ceil(size * LINE)))
	end)
	if row.expandQuest then
		dressFold(row, row.expandQuest)
	end
	if row.questFocus then
		dressFocus(row, row.questFocus)
	end
end

-- ---------------------------------------------------------------------------
-- Headings
-- ---------------------------------------------------------------------------

-- Headings begin in one column, and their signs stand above those of the quests.
local function textColumn()
	return EDGE + head.questieIcon:GetWidth() + 2 + 2 * SIGNS
end

local function signColumn()
	return ROWS + modules.TrackerLayout.GetMargins().buttonSize / 2
end

-- The heading of a zone becomes a pill, so its row grows by what that needs.
local function onZone()
	local row = modules.TrackerLinePool.GetCurrentLine()
	if not row or row.mode ~= "zone" then
		return
	end
	local label, zone = row.label, row.expandZone
	label:ClearAllPoints()
	local over = row == modules.TrackerLinePool.GetLine(1) and 0 or OVER
	local _, size = label:GetFont()
	local high, middle, column = size + 2 * AROUND, size * MIDDLE, textColumn()
	label:SetPoint("TOPLEFT", row, "TOPLEFT", column - ROWS, middle - high / 2 - over)
	-- It begins further in than Questie counted.
	local wide = label:GetUnboundedStringWidth() + column
	modules.TrackerLayout.UpdateWidth(wide + RIGHT)
	modules.TrackerLayout.TrackLineWidth(wide)
	label:SetWidth(max(1, base:GetWidth() - column - RIGHT))
	row:SetHeight(high + over + 4)
	local pill = pills[row]
	if not pill then
		pill = newPill(row, "nightRaised", zone)
		pills[row] = pill
	end
	pill:SetPoint("LEFT", label, "TOPLEFT", (EDGE - column) * Bars.Scaled(base), -middle * Bars.Scaled(base))
	setArrow(pill.arrow, zone.mode == 0)
	pill:Show()
end

local function dressHead(frame)
	head = frame
	local title, icon = frame.trackedQuests, frame.questieIcon
	newText(title.label, function()
		return title.mode == 0
	end)
	head.pill = newPill(base, "nightContainer", title)
	-- Questie puts its heading as low as the tracker. Its text belongs above our pill.
	head:SetFrameLevel(head.pill:GetFrameLevel() + 1)
	icon.texture:SetAlpha(0)
	local face = HUD.Layer(icon)
	face:SetAllPoints(icon)
	local glyph = Controls.Glyph(face, "assignment", GLYPH, "onNightVariant")
	head.glyph = glyph
	hover(icon, glyph)
end

local function dressBase(frame)
	base = frame
	if T.Settings.Get("tracker.card") then
		-- Its own background is an option of Questie, and would lie on ours.
		if base.ClearBackdrop then
			base:ClearBackdrop()
		end
		card = HUD.Layer(base)
		card:SetFrameLevel(base:GetFrameLevel())
		card:SetAllPoints(base)
		HUD.Backdrop(card, RADIUS, 2, "night")
	end
end

-- Runs after Questie measured its heading and before it measures the tracker.
local function onHead()
	if not base then
		dressBase(modules.TrackerBaseFrame.baseFrame)
		dressHead(modules.TrackerHeaderFrame.headerFrame)
	end
	local title = head.trackedQuests
	head.pill:SetShown(head:IsShown())
	-- Without the heading, its icon still shows under the pointer.
	head.glyph:SetPoint("CENTER", 0, 0)
	if not head:IsShown() or InCombatLockdown() then
		return
	end
	local _, size = title.label:GetFont()
	local icon = head.questieIcon
	title.label:SetPoint("TOPLEFT", icon, "TOPRIGHT", 2 + 2 * SIGNS, 0)
	head:SetWidth(title.label:GetUnboundedStringWidth() + size + 2 * SIGNS + ARROW)
	-- The pill is as far from the card above or below as at its sides.
	local high = size + 2 * AROUND
	if head:GetPoint(1) == "BOTTOMLEFT" then
		-- Below the quests, which begin right above it, or folded.
		if title.mode == 1 then
			head:SetHeight(EDGE - BELOW + high + 2)
		end
		icon:SetPoint("TOPLEFT", head, "TOPLEFT", EDGE, EDGE - BELOW + high / 2 + size * MIDDLE - head:GetHeight())
	else
		icon:SetPoint("TOPLEFT", head, "TOPLEFT", EDGE, ROWS - EDGE - high / 2 + size * MIDDLE)
		head:SetHeight(EDGE + high + GAP - ROWS)
	end
	setArrow(head.pill.arrow, title.mode == 0)
	head.pill:ClearAllPoints()
	-- In the middle of the text, as the icon.
	local scale = Bars.Scaled(base)
	head.pill:SetPoint("LEFT", title.label, "TOPLEFT", (EDGE - textColumn()) * scale, -size * MIDDLE * scale)
	head.glyph:SetPoint("CENTER", ceil((signColumn() - EDGE - icon:GetWidth() / 2) * scale), (icon:GetHeight() / 2 - size * MIDDLE) * scale)
end

-- A heading as the last row lost the room for its pill, because Questie only counts its text there.
local function growLast()
	local row = modules.TrackerLinePool.GetCurrentLine()
	local quests = modules.TrackerQuestFrame.questFrame
	if InCombatLockdown() or not base or not row or not quests or row.mode ~= "zone" or not pills[row] or head.trackedQuests.mode ~= 1 then
		return
	end
	local more = 2 * AROUND + OVER
	local _, size = row.label:GetFont()
	more = size + more - row:GetHeight()
	row:SetHeight(row:GetHeight() + more)
	local all = quests.ScrollChildFrame
	local cut = all:GetHeight() > quests:GetHeight() + 1
	all:SetHeight(all:GetHeight() + more)
	-- With a height the player chose, or at the highest, the list scrolls. While the player drags,
	-- Questie saves the height it finds, so it has to stay.
	local need = all:GetHeight() - quests:GetHeight()
	if not cut and need > 0 and not modules.TrackerBaseFrame.isSizing then
		quests:SetHeight(quests:GetHeight() + need)
		base:SetHeight(base:GetHeight() + need)
	end
end

-- The tracker has its size now.
local function onLayout()
	if not base then
		return
	end
	local title, icon, column = head.trackedQuests, head.questieIcon, textColumn()
	local free = not InCombatLockdown()
	if card then
		-- Folded without a heading, nothing is left to lie on it.
		card:SetShown(head:IsShown() or title.mode == 1)
	end
	if head:IsShown() then
		local _, size = title.label:GetFont()
		local alone = title.mode == 0 or not modules.TrackerLinePool.GetCurrentLine()
		-- Questie leaves the tracker as it was when there is no quest to show.
		if free and alone and not modules.TrackerBaseFrame.isSizing then
			base:SetSize(max(base:GetWidth(), head:GetWidth() + size + 10), size + 2 * AROUND + 2 * EDGE)
		end
	end
	local wide = base:GetWidth() - 2 * EDGE
	if head:IsShown() then
		local _, size = title.label:GetFont()
		fitPill(head.pill, wide, size + 2 * AROUND)
		if free then
			-- The whole pill folds the list.
			title:SetWidth(max(1, wide - icon:GetWidth() - 2))
			title:SetHitRectInsets(0, 0, -AROUND, -AROUND)
		end
	end
	local first = modules.TrackerLinePool.GetLine(1)
	for row, pill in pairs(pills) do
		if pill:IsShown() then
			local _, size = row.label:GetFont()
			fitPill(pill, wide, size + 2 * AROUND)
			-- Without the heading, its icon lies at the end of the first pill.
			local room = row == first and not head:IsShown() and icon:GetWidth() + 4 or 0
			pill.arrow:SetPoint("RIGHT", -dp(4) - room * Bars.Scaled(base), 0)
			if free then
				row.expandZone:SetWidth(max(1, wide - (column - EDGE) - room))
				row.expandZone:SetHitRectInsets(EDGE - column, 0, -AROUND, -AROUND)
			end
		end
	end
end

local function onHeight()
	growLast()
	onLayout()
end

-- ---------------------------------------------------------------------------

local function onRow()
	local row = modules.TrackerLinePool.GetCurrentLine()
	if row and not rows[row] then
		dressRow(row)
	end
end

local function onItem()
	local button = modules.TrackerLinePool.GetCurrentButton()
	if button and not buttons[button] then
		buttons[button] = true
		dressItem(button)
	end
end

HUD.Part(function()
	local loader = _G.QuestieLoader
	if not T.Settings.Get("tracker.on") or not C_AddOns.IsAddOnLoaded("Questie") or not loader or not loader.ImportModule then
		return
	end
	for _, need in ipairs(NEEDED) do
		local name, fn = need[1], need[2]
		modules[name] = loader:ImportModule(name)
		if type(modules[name]) ~= "table" or type(modules[name][fn]) ~= "function" then
			return
		end
	end
	modules.TrackerBaseFrame = loader:ImportModule("TrackerBaseFrame")
	modules.TrackerQuestFrame = loader:ImportModule("TrackerQuestFrame")
	local pool, tracker = modules.TrackerLinePool, modules.QuestieTracker
	hooksecurefunc(pool, "GetNextLine", onRow)
	hooksecurefunc(pool, "GetNextItemButton", onItem)
	hooksecurefunc(modules.LineBuilder, "AddHeader", onZone)
	hooksecurefunc(modules.TrackerHeaderFrame, "Update", onHead)
	hooksecurefunc(tracker, "UpdateHeight", onHeight)
	hooksecurefunc(tracker, "UpdateFormatting", onLayout)
	T.Listen("SizeChanged", function()
		if base then
			tracker.QueueUpdate()
		end
	end)
	-- Drawn before us, so it has to be drawn once more.
	if modules.TrackerBaseFrame.IsInitialized then
		tracker.QueueUpdate()
	end
end)
