--[[-----------------------------------------------------------------------------
	Our quest list, for the mouse. It takes the place of the section for quests in the game's tracker. The
	other sections (dungeons, achievements, recipes) stay the game's and stand above it.

	With a controller the game's own list stays: only that one can be reached in a fight, and only from it
	does the game put a quest item on a button. Questie's tracker stays as well.

	Items of quests are used through protected buttons. Those lie on the screen and not on the card, or the
	card could not change in a fight. While one shows, the rows keep their places until the fight ends.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Shell, Bars, Controls, Media, Size, Theme, Tween, L = T.HUD, T.Shell, T.Bars, T.Controls, T.Media, T.Size, T.Theme, T.Tween, T.L
local dp, dpEven, Get, After = T.dp, T.dpEven, T.Settings.Get, C_Timer.After
local ipairs, pairs, max, min, ceil, abs, remove, hooksecurefunc = ipairs, pairs, math.max, math.min, math.ceil, math.abs, table.remove, hooksecurefunc

-- In dp. HEAD is the heading of the list, GROUP that of a group. MARK is the disc with the state, SIDE where
-- the texts begin, KIND the icon for elite, dungeon, raid and PvP. LOW is the room kept free above the lower edge of the screen, for the bags and the menu.
local WIDTH, RADIUS, PAD, HEAD, GROUP = 288, 16, 8, 36, 28
local MARK, KIND, SIDE, BAR, ITEM, LOW = 24, 16, 40, 4, 32, 120
-- The least width, so that a title and its number still fit.
local NARROW = 200
-- How strong the light is on a row whose quest moved on.
local FLASH = 0.3

-- The disc and its icon for each state.
local STATES = {
	active = { "nightRaised", "onNightVariant" },
	ready = { "nightContainer", "nightYellow" },
	failed = { "nightRaised", "nightError" },
	offer = { "nightContainer", "nightYellow" },
	focus = { "nightPrimary", "night" },
}
local KINDS = { elite = "nightYellow", dungeon = "nightBlue", raid = "nightOrange", pvp = "nightRed" }

local card, more
local rows, freeRows, heads, items = {}, {}, {}, {}
-- Groups that the player folded, until a reload. all: the whole list.
local folded = {}
-- Quest and goal -> how far it was, to see what moved on.
local before = {}
local refresh, soon

-- With large sizes and rows of buttons at the edge there is less room beside the cards of bosses.
local function wide()
	local free = HUD.Root:GetWidth() / 2 - dp(HUD.BOSS) - Bars.Side() - 2 * dp(Shell.MARGIN)
	return min(dp(WIDTH), max(dp(NARROW), free))
end

-- Without the card the texts lie on the world, so there they get a shadow.
local function label(...)
	local text = Controls.Label(...)
	if not Get("tracker.card") then
		text:SetShadowColor(0, 0, 0, 1)
		text:SetShadowOffset(1, -1)
	end
	return text
end

-- ---------------------------------------------------------------------------
-- What a click does
-- ---------------------------------------------------------------------------

local function openMenu(row)
	local quest = row.quest
	local id = quest.id
	MenuUtil.CreateContextMenu(row, function(_, root)
		root:CreateTitle(quest.title)
		root:CreateButton(quest.focused and STOP_SUPER_TRACK_QUEST or SUPER_TRACK_QUEST, function()
			C_SuperTrack.SetSuperTrackedQuestID(quest.focused and 0 or id)
		end)
		-- Not in a fight, and not on a plain click: an addon that opens a quest on the map may leave marks on
		-- it that the game refuses in a later fight (QuestMapFrame.lua:1048, MapCanvas_DataProviderBase.lua:290).
		local map = root:CreateButton(OBJECTIVES_SHOW_QUEST_MAP, function()
			-- A fight may have begun since the menu opened.
			if not InCombatLockdown() then
				QuestMapFrame_OpenToQuestDetails(id)
			end
		end)
		map:SetEnabled(not InCombatLockdown())
		if QuestUtil.CanRemoveQuestWatch() then
			root:CreateButton(OBJECTIVES_STOP_TRACKING, function()
				C_QuestLog.RemoveQuestWatch(id)
			end)
		end
		if IsInGroup() and C_QuestLog.IsPushableQuest(id) then
			root:CreateButton(SHARE_QUEST, function()
				QuestUtil.ShareQuest(id)
			end)
		end
		root:CreateButton(ABANDON_QUEST_ABBREV, function()
			-- The game asks first.
			QuestMapQuestOptions_AbandonQuest(id)
		end)
	end)
end

local function onRow(row, mouse)
	local quest = row.quest
	if quest.offer then
		ShowQuestOffer(quest.id)
		RemoveAutoQuestPopUp(quest.id)
		soon()
	elseif mouse == "RightButton" then
		openMenu(row)
	elseif ChatFrameUtil.TryInsertQuestLinkForQuestID(quest.id) then
		return
	elseif IsModifiedClick("QUESTWATCHTOGGLE") then
		if QuestUtil.CanRemoveQuestWatch() then
			C_QuestLog.RemoveQuestWatch(quest.id)
		end
	elseif quest.auto and quest.ready then
		ShowQuestComplete(quest.id)
		RemoveAutoQuestPopUp(quest.id)
		soon()
	else
		C_SuperTrack.SetSuperTrackedQuestID(quest.focused and 0 or quest.id)
	end
end

local function onRowEnter(row)
	local quest = row.quest
	if IsInGroup() and not quest.offer then
		-- How far the others in the group are.
		Shell.ShowTip(row, function(tip)
			tip:SetQuestPartyProgress(quest.id)
		end)
	elseif quest.tag then
		-- What the icon beside the level says.
		Shell.ShowTip(row, function(tip)
			tip:AddLine(quest.title .. " " .. quest.tag)
		end)
	end
end

-- ---------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------

local function placeRow(row, y)
	row.y = y
	row:SetPoint("TOPLEFT", card, "TOPLEFT", dp(PAD / 2), -y)
end

local function paintIcon(icon)
	icon:SetVertexColor(Theme.Color(icon.role))
end

-- An icon of ours, for Controls.Paint too.
local function newIcon(frame)
	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon.role, icon.paint = "onNight", paintIcon
	Theme.Bind(icon, paintIcon)
	return icon
end

local function drawIcon(icon, name, role, size)
	Media.Quest(icon, name, dpEven(size))
	icon:SetSize(dpEven(size), dpEven(size))
	Controls.Paint(icon, role)
end

local function newRow()
	local row = CreateFrame("Button", nil, card)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.flash = Controls.Shape(row, "nightPrimary", 8, "BACKGROUND", 1)
	row.flash:SetAlpha(0)
	row.mark = CreateFrame("Frame", nil, row)
	row.mark.shape = Controls.Shape(row.mark, "nightRaised", MARK / 2)
	row.sign = newIcon(row.mark)
	row.sign:SetPoint("CENTER")
	row.rank = label(row, "labelMedium", "onNight")
	row.sort = newIcon(row)
	row.title = label(row, "titleSmall", "onNight")
	row.note = label(row, "bodySmall", "onNightVariant")
	row.lines = {}
	Controls.Interactive(row, 8, "onNight")
	row.shine = Tween.New("mark", 1, function(value)
		row.flash:SetAlpha(FLASH * (1 - value))
	end)
	row.slide = Tween.New("move", 0, function(value)
		placeRow(row, value)
	end)
	row:SetScript("OnClick", onRow)
	row:HookScript("OnEnter", onRowEnter)
	row:HookScript("OnLeave", Shell.HideTip)
	return row
end

-- The height of a text. Should the game ever hide it, one line of it.
local function high(text)
	local height = text:GetStringHeight()
	return issecretvalue(height) and dp(16) or ceil(height)
end

local function newLine(row)
	local line = {}
	line.text = label(row, "bodySmall", "onNight")
	line.count = label(row, "labelMedium", "onNight")
	line.check = newIcon(row)
	line.track, line.fill = CreateFrame("Frame", nil, row), CreateFrame("Frame", nil, row)
	Controls.Shape(line.track, "nightContainer", BAR / 2)
	Controls.Shape(line.fill, "nightPrimary", BAR / 2)
	line.fill:SetFrameLevel(line.track:GetFrameLevel() + 1)
	line.grow = Tween.New("move", 0, function(value)
		line.fill:SetShown(value > 0)
		-- Never shorter than its two round ends.
		line.fill:SetWidth(max(2 * dp(BAR / 2), (line.wide or 0) * value))
	end)
	row.lines[#row.lines + 1] = line
	return line
end

local function showLine(line, on)
	for _, key in ipairs({ "text", "count", "check", "track", "fill" }) do
		line[key]:SetShown(on)
	end
end

-- The game's colors for how hard a quest is stay as they are.
local function paintTitle(row)
	local color = row.quest.color
	if color then
		row.title:SetTextColor(color.r, color.g, color.b)
		row.rank:SetTextColor(color.r, color.g, color.b)
	else
		Controls.Paint(row.title, "onNight")
		Controls.Paint(row.rank, "onNight")
	end
end

local function drawGoal(row, line, goal, y, width, fresh)
	showLine(line, false)
	line.text:Show()
	line.text:SetText(goal.text)
	Controls.Paint(line.text, goal.done and "onNightVariant" or "onNight")
	local left, counted = dp(SIDE), goal.counted and not goal.done
	local room = width
	if goal.done then
		line.check:Show()
		drawIcon(line.check, "done", "nightGreen", 16)
		line.check:ClearAllPoints()
		line.check:SetPoint("TOPRIGHT", row, "TOPLEFT", left + width, -y + dp(2))
		room = width - dpEven(16) - dp(8)
	elseif counted then
		line.count:Show()
		line.count:SetText(goal.have .. "/" .. goal.need)
		line.count:ClearAllPoints()
		line.count:SetPoint("TOPRIGHT", row, "TOPLEFT", left + width, -y)
		room = width - ceil(line.count:GetStringWidth()) - dp(8)
	end
	line.text:SetWidth(room)
	line.text:ClearAllPoints()
	line.text:SetPoint("TOPLEFT", left, -y)
	y = y + high(line.text)
	if counted then
		line.track:Show()
		line.track:ClearAllPoints()
		line.track:SetPoint("TOPLEFT", left, -y - dp(4))
		line.track:SetSize(width, 2 * dp(BAR / 2))
		line.fill:ClearAllPoints()
		line.fill:SetPoint("TOPLEFT", line.track)
		line.fill:SetHeight(2 * dp(BAR / 2))
		line.wide = width
		local share = min(1, goal.have / goal.need)
		if fresh then
			line.grow:Snap(share)
		else
			line.grow:To(share)
			-- Also when only the width changed.
			if not line.grow.moving then
				line.grow:Snap(share)
			end
		end
		y = y + dp(4) + 2 * dp(BAR / 2) + dp(2)
	end
	return y + dp(4)
end

-- Writes a quest into a row and returns its height.
local function drawRow(row, quest, fresh)
	row.quest = quest
	local width = wide() - dp(PAD) - dp(SIDE) - dp(PAD) - (quest.item and dp(ITEM) + dp(8) or 0)
	local state = quest.offer and "offer" or quest.failed and "failed" or quest.ready and "ready" or quest.focused and "focus" or "active"
	row.mark:SetSize(dpEven(MARK), dpEven(MARK))
	row.mark:ClearAllPoints()
	row.mark:SetPoint("TOPLEFT", dp(PAD), -dp(4))
	-- The one in focus keeps its state, on the disc of the focus.
	local look = quest.focused and STATES.focus or STATES[state]
	Controls.Paint(row.mark.shape, look[1])
	drawIcon(row.sign, state, look[2], 16)
	-- The level stands at the end of the first line, the icon for the kind before it.
	row.rank:SetText(quest.level)
	row.rank:ClearAllPoints()
	row.rank:SetPoint("TOPRIGHT", row, "TOPLEFT", dp(SIDE) + width, -dp(11))
	local side = ceil(row.rank:GetStringWidth()) + dp(8)
	row.sort:SetShown(quest.kind ~= nil)
	if quest.kind then
		drawIcon(row.sort, quest.kind, KINDS[quest.kind], KIND)
		row.sort:ClearAllPoints()
		row.sort:SetPoint("TOPRIGHT", row, "TOPLEFT", dp(SIDE) + width - side + dp(4), -dp(8))
		side = side + dpEven(KIND)
	end
	row.title:SetText(quest.title)
	row.title:SetWidth(width - side)
	row.title:ClearAllPoints()
	row.title:SetPoint("TOPLEFT", dp(SIDE), -dp(9))
	paintTitle(row)
	local y = dp(9) + high(row.title) + dp(2)
	row.note:SetShown(quest.note ~= nil)
	if quest.note then
		Controls.Paint(row.note, quest.failed and "nightError" or "onNightVariant")
		row.note:SetText(quest.note)
		row.note:SetWidth(width)
		row.note:ClearAllPoints()
		row.note:SetPoint("TOPLEFT", dp(SIDE), -y)
		y = y + high(row.note) + dp(4)
	end
	for i, goal in ipairs(quest.goals) do
		y = drawGoal(row, row.lines[i] or newLine(row), goal, y, width, fresh)
	end
	for i = #quest.goals + 1, #row.lines do
		showLine(row.lines[i], false)
	end
	-- Never lower than the disc with the same room on both sides.
	y = max(y + dp(4), dpEven(MARK) + 2 * dp(4))
	return quest.item and max(y, dpEven(ITEM) + 2 * dp(6)) or y
end

-- Whether the quest got further since the last look.
local function movedOn(quest)
	local old, now, on = before[quest.id], { ready = quest.ready }, false
	for i, goal in ipairs(quest.goals) do
		if not goal.hidden then
			now[i] = goal.done and goal.need or goal.have
			on = on or old ~= nil and old[i] ~= nil and now[i] > old[i]
		end
	end
	before[quest.id] = now
	return on or old ~= nil and quest.ready and not old.ready
end

-- ---------------------------------------------------------------------------
-- Headings
-- ---------------------------------------------------------------------------

-- How many steps the mouse wheel has moved out at the top: a quest is one, and so is the heading of a folded group.
local skipped = 0

local function onHead(head)
	folded[head.key] = not folded[head.key] or nil
	-- What was moved out of this group no longer counts, or the next one would lose its first quests.
	skipped = skipped - (head.skipped or 0)
	refresh()
end

local function newHead(whole)
	local head = CreateFrame("Button", nil, card)
	head.label = label(head, whole and "titleSmall" or "labelMedium", whole and "onNight" or "nightPrimary")
	head.count = label(head, "labelMedium", "onNightVariant")
	head.arrow = Controls.Glyph(head, "keyboard_arrow_up", 18, "onNightVariant")
	Controls.Interactive(head, 8, "onNight")
	head:SetScript("OnClick", onHead)
	return head
end

-- While the rows cannot move, a heading cannot fold.
local function freeze(head, on)
	head:EnableMouse(not on)
	head.arrow:SetShown(not on)
end

local function drawHead(head, key, title, count, y, high)
	head.key = key
	head:SetSize(wide() - dp(PAD), dp(high))
	head:ClearAllPoints()
	head:SetPoint("TOPLEFT", card, "TOPLEFT", dp(PAD / 2), -y)
	head.arrow:ClearAllPoints()
	head.arrow:SetPoint("CENTER", head, "RIGHT", -dp(PAD) - dp(9), 0)
	Controls.SetIcon(head.arrow, folded[key] and "keyboard_arrow_down" or "keyboard_arrow_up")
	head.count:SetText(count)
	head.count:ClearAllPoints()
	head.count:SetPoint("RIGHT", -dp(PAD) - dp(22), 0)
	head.label:SetText(title)
	head.label:SetWordWrap(false)
	head.label:SetWidth(wide() - 3 * dp(PAD) - dp(30) - ceil(head.count:GetStringWidth()))
	head.label:ClearAllPoints()
	head.label:SetPoint("LEFT", dp(PAD), 0)
	freeze(head, false)
	head:Show()
end

-- ---------------------------------------------------------------------------
-- Items
-- ---------------------------------------------------------------------------

local function onItemEnter(button)
	Shell.ShowTip(button, function(tip)
		local index = C_QuestLog.GetLogIndexForQuestID(button.quest)
		if index then
			tip:SetQuestLogSpecialItem(index)
		end
	end)
end

local function coolItem(button)
	-- The place in the log changes when quests come and go, also in a fight.
	local index = C_QuestLog.GetLogIndexForQuestID(button.quest)
	local start, duration, enable
	if index then
		start, duration, enable = GetQuestLogSpecialItemCooldown(index)
	end
	if start then
		CooldownFrame_Set(button.cooldown, start, duration, enable)
	end
end

local function newItem()
	-- Not on the card, see above.
	local button = CreateFrame("Button", nil, HUD.Root, "SecureActionButtonTemplate")
	button:SetFrameLevel(card:GetFrameLevel() + 20)
	button:RegisterForClicks("AnyUp")
	button:SetAttribute("useOnKeyDown", false)
	button:SetAttribute("type", "item")
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetAllPoints(button)
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Media.ClipIcon(button.icon, button)
	Controls.Shape(button, "onNight", 4, "HIGHLIGHT"):SetAlpha(0.08)
	button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	button.cooldown:SetAllPoints(button)
	Bars.Sweep(button.cooldown, nil, 0, 0, 0, 0.65)
	button.count = label(button.cooldown, "labelSmall", "onNight")
	button.count:SetPoint("BOTTOMRIGHT", -2, 2)
	button:SetScript("OnEnter", onItemEnter)
	button:SetScript("OnLeave", Shell.HideTip)
	items[#items + 1] = button
	return button
end

-- wanted: quests with an item and how far their row lies below the top of the card. Not in combat.
local function placeItems(wanted)
	local left, bottom, wide, high = HUD.Rect(card.mover)
	for i, one in ipairs(wanted) do
		local button, item = items[i] or newItem(), one.quest.item
		button.quest = one.quest.id
		button:SetAttribute("item", item.link:match("item:%d+"))
		button.icon:SetTexture(item.icon)
		button.count:SetText(item.charges and item.charges > 1 and item.charges or "")
		button:SetSize(dpEven(ITEM), dpEven(ITEM))
		button:ClearAllPoints()
		button:SetPoint("TOPRIGHT", HUD.Root, "BOTTOMLEFT", left + wide - dp(PAD) - dp(4), bottom + high - one.y - dp(6))
		button:Show()
		coolItem(button)
	end
	for i = #wanted + 1, #items do
		items[i]:Hide()
	end
end

local function hasItems()
	return items[1] ~= nil and items[1]:IsShown()
end

-- ---------------------------------------------------------------------------
-- The game's tracker
-- ---------------------------------------------------------------------------

-- Whether the game shows sections besides its quests, and the lower edge of all that in pixels from the top
-- of the screen. Things such as the figure for broken armor push its tracker down, so that is measured.
local others, reach = false, 0

local function measureGame()
	local tracker = _G.ObjectiveTrackerFrame
	if not tracker or not tracker:IsShown() or not tracker:IsInDefaultPosition() then
		return 0
	end
	-- The time left for quests stands on top of the tracker, also when nothing else does.
	local timer = _G.QuestTimerFrame
	timer = timer and timer:IsShown() and timer
	local edge = timer or tracker
	if others then
		edge = tracker:IsCollapsed() and tracker.Header or tracker.NineSlice
	end
	local below = others or timer
	local at = below and edge:GetBottom() or not below and edge:GetTop()
	if not at then
		return 0
	end
	at = HUD.Root:GetHeight() - at * Bars.Scaled(edge)
	return below and at + dp(Shell.MARGIN) or at - (Shell.IsOn("tracker") and dp(Shell.Tracker.TOP) or 0)
end

-- The game measured with its quests, which nobody sees. So the others close the gap here. Only their places
-- change: nothing is written into the tracker, and its functions are not called.
local function closeGap(tracker)
	local last
	for _, module in ipairs(tracker.modules) do
		if module ~= _G.QuestObjectiveTracker and module ~= _G.CampaignQuestObjectiveTracker and module:GetContentsHeight() > 0 then
			module:ClearAllPoints()
			if last then
				module:SetPoint("TOP", last, "BOTTOM", 0, -tracker.moduleSpacing)
			else
				module:SetPoint("TOP", tracker, "TOP", 0, -tracker.topModulePadding)
			end
			module:SetPoint("LEFT", tracker, "LEFT", module.leftMargin, 0)
			last = module
		end
	end
	if last then
		tracker.NineSlice:SetPoint("BOTTOM", last, "BOTTOM", 0, -tracker.bottomModulePadding)
	end
	tracker.Header:SetAlpha(last and 1 or 0)
	tracker.Header.MinimizeButton:EnableMouse(last ~= nil)
	Shell.Tracker.ShowCard(last ~= nil)
	others = last ~= nil
	if abs(measureGame() - reach) > 0.5 then
		soon()
	end
end

local function putAway(module)
	if module then
		Shell.PutAway(module)
		-- The game gives it its place when you enter the world.
		hooksecurefunc(module, "SetContainer", Shell.PutAway)
	end
end

local function takeOver()
	putAway(_G.QuestObjectiveTracker)
	putAway(_G.CampaignQuestObjectiveTracker)
	-- The game updates through a copy of Update that a hook never sees. This it calls by name at the end.
	hooksecurefunc(_G.ObjectiveTrackerFrame, "UpdateHeaderPosition", closeGap)
	-- What an item or a place offers comes to the section that is put away.
	hooksecurefunc(_G.QuestObjectiveTracker, "AddAutoQuestPopUp", soon)
	hooksecurefunc(_G.QuestObjectiveTracker, "RemoveAutoQuestPopUp", soon)
	if _G.ObjectiveTrackerFrame.modules then
		closeGap(_G.ObjectiveTrackerFrame)
	end
end

-- The time left for quests comes and goes without the tracker.
local function followTimer()
	local timer = _G.QuestTimerFrame
	for _, script in ipairs({ "OnShow", "OnHide", "OnSizeChanged" }) do
		timer:HookScript(script, soon)
	end
	soon()
end

-- ---------------------------------------------------------------------------
-- The list
-- ---------------------------------------------------------------------------

-- From the top of the screen, in pixels: below the minimap, or the status bar.
local function top()
	local _, down = Shell.MapReach()
	return max((down > 0 and down or Shell.Top()) + dp(Shell.MARGIN), reach)
end

local function inwards()
	local _, factor = Size.Screen()
	return -(dp(Shell.MARGIN) + Bars.Side()) / factor
end

local function downwards()
	local _, factor = Size.Screen()
	return -top() / factor
end

local function measure()
	return wide(), card.high or dp(HEAD)
end

local function free(id)
	local row = rows[id]
	rows[id] = nil
	row:Hide()
	row.shine:Snap(1)
	row.slide:Stop()
	freeRows[#freeRows + 1] = row
end

-- In a fight, while an item shows: new numbers in the rows that are there. The rest waits.
local function touchUp(list)
	for _, head in ipairs(heads) do
		freeze(head, true)
	end
	freeze(card.head, true)
	for _, quest in ipairs(list) do
		local row = rows[quest.id]
		if row then
			local item = row.quest.item
			-- The room for the button stays as it is.
			quest.item = item and (quest.item or item)
			local old = row.quest
			if drawRow(row, quest) > row:GetHeight() + 0.5 then
				-- It would write into the row below. That waits too.
				drawRow(row, old)
			end
			if movedOn(quest) then
				row.shine:Snap(0)
				row.shine:To(1)
			end
		end
	end
end

-- Whether the wheel just turned, and how high each row was.
local turned, heights = false, {}
local draw
-- The room in pixels for the line about those that do not show.
local function footer()
	return dp(28)
end

-- tight: not everything fits, so the last line needs its room.
function draw(list, total, tight)
	local groups = T.QuestLog.Groups(list)
	local limit = min(HUD.Root:GetHeight() - top() - dp(LOW), dp(Get("tracker.height")))
	tight = tight or skipped > 0
	local most = tight and limit - footer() or limit
	local seen, wanted, y, used, left = {}, {}, dp(4), 0, 0
	-- passed: how many of the skipped steps went by, gone: how many quests that were. last: the quest skipped
	-- last, and whether its heading still shows.
	local passed, gone, last, headed = 0, 0, nil, false
	card.head = card.head or newHead(true)
	drawHead(card.head, "all", TRACKER_HEADER_QUESTS, total .. "/" .. C_QuestLog.GetMaxNumQuestsCanAccept(), y, HEAD)
	y = y + dp(HEAD)
	for _, group in ipairs(folded.all and {} or groups) do
		local gap = used > 0 and dp(8) or 0
		local open = not folded[group.key]
		local steps = open and #group or 1
		if passed + steps <= skipped then
			passed, gone, last, headed = passed + steps, gone + #group, open and group[#group].id or nil, false
		elseif left > 0 or y + gap + dp(GROUP) > most then
			left = left + #group
		else
			local above, placed = y, false
			used, y = used + 1, y + gap
			heads[used] = heads[used] or newHead()
			drawHead(heads[used], group.key, group.title, #group, y, GROUP)
			heads[used].skipped = open and skipped - passed or 0
			y = y + dp(GROUP)
			for _, quest in ipairs(open and group or {}) do
				if passed < skipped then
					passed, gone, last, headed = passed + 1, gone + 1, quest.id, true
				else
					local row = rows[quest.id]
					local fresh = not row
					row = row or remove(freeRows) or newRow()
					local tall = drawRow(row, quest, fresh)
					heights[quest.id] = tall
					if left == 0 and not next(seen) then
						-- The first one always shows, or a long quest could never be read.
						most = max(most, y + tall)
						limit = most + footer()
					end
					if left > 0 or y + tall > most then
						-- No room. It counts as not shown.
						left = left + 1
						rows[quest.id] = row
					else
						rows[quest.id], seen[quest.id], placed = row, true, true
						row:SetSize(wide() - dp(PAD), tall)
						row:Show()
						if fresh or turned then
							row.slide:Snap(y)
						else
							row.slide:To(y)
						end
						if quest.item then
							wanted[#wanted + 1] = { quest = quest, y = y }
						end
						if movedOn(quest) then
							row.shine:Snap(0)
							row.shine:To(1)
						end
						y = y + tall
					end
				end
			end
			if open and not placed then
				-- No room for its first quest, so its heading would stand over nothing.
				used, y = used - 1, above
			end
		end
	end
	if left > 0 and not tight then
		return draw(list, total, true)
	end
	if left == 0 and passed > 0 then
		-- Fewer quests than before, or shorter ones: back up as far as there is room. The last step needs no
		-- room for the line below any more.
		local back = y + (headed and 0 or dp(8) + dp(GROUP)) + (last and heights[last] or 0)
		if passed < skipped or back <= (passed == 1 and limit or most) then
			skipped = passed - 1
			return draw(list, total)
		end
	end
	skipped = passed
	for id in pairs(rows) do
		if not seen[id] then
			free(id)
		end
	end
	for i = used + 1, #heads do
		heads[i]:Hide()
	end
	local over = left + gone > 0
	more.left = left
	-- Only then, or the wheel would no longer move the camera there.
	card:EnableMouseWheel(over)
	more:SetShown(over)
	if over then
		more:SetText(L["More quests: %s"]:format(left + gone))
		more:ClearAllPoints()
		more:SetPoint("TOPLEFT", card, "TOPLEFT", dp(SIDE) + dp(PAD / 2), -limit + footer() + dp(4))
	end
	-- While it scrolls it keeps its height.
	card.high = over and limit or y + dp(4)
	card:SetShown(#list > 0)
	card.mover.update()
	if not InCombatLockdown() then
		placeItems(card:IsShown() and wanted or {})
	elseif wanted[1] then
		HUD.WhenSafe(refresh)
	end
end

function refresh()
	if not (InCombatLockdown() and hasItems()) then
		reach = measureGame()
	end
	local list, total = T.QuestLog.Read()
	if InCombatLockdown() and hasItems() then
		touchUp(list)
		return HUD.WhenSafe(refresh)
	end
	draw(list, total)
end

local function onWheel(_, delta)
	if InCombatLockdown() and hasItems() then
		return
	end
	if delta > 0 and skipped > 0 then
		skipped = skipped - 1
	elseif delta < 0 and more.left > 0 then
		skipped = skipped + 1
	else
		return
	end
	turned = true
	refresh()
	turned = false
end

-- The game sends several of these at once.
local waiting = false
function soon()
	if not waiting then
		waiting = true
		After(0, function()
			waiting = false
			T.SafeCall(refresh)
		end)
	end
end

local EVENTS = { "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_CHANGED", "SUPER_TRACKING_PATH_UPDATED", "QUEST_POI_UPDATE", "QUEST_AUTOCOMPLETE", "UPDATE_INVENTORY_ALERTS", "QUEST_TURNED_IN", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "PLAYER_MONEY", "PLAYER_REGEN_DISABLED" }

HUD.Part(function()
	if not Get("tracker.on") or not Get("tracker.own") or T.Pad.On() or HUD.Running({ "Questie" }) then
		return
	end
	card = CreateFrame("Frame", "TonalUIQuests", HUD.Root)
	card:SetFrameStrata("LOW")
	if Get("tracker.card") then
		HUD.Backdrop(card, RADIUS, 2, "night")
	end
	more = label(card, "bodySmall", "onNightVariant")
	HUD.Movable(card, { id = "quests", words = L["Quest tracker"], point = "TOPRIGHT", x = 0, y = 0, inwards = inwards, upwards = downwards, measure = measure, radius = RADIUS })
	if _G.ObjectiveTrackerFrame then
		takeOver()
	else
		EventUtil.ContinueOnAddOnLoaded("Blizzard_ObjectiveTracker", takeOver)
	end
	if _G.QuestTimerFrame then
		followTimer()
	else
		EventUtil.ContinueOnAddOnLoaded("Blizzard_QuestTimer", followTimer)
	end
	for _, event in ipairs(EVENTS) do
		card:RegisterEvent(event)
	end
	card:RegisterEvent("BAG_UPDATE_COOLDOWN")
	card:SetScript("OnMouseWheel", onWheel)
	card:SetScript("OnEvent", function(_, event)
		if event == "BAG_UPDATE_COOLDOWN" then
			for _, button in ipairs(items) do
				if button:IsShown() then
					coolItem(button)
				end
			end
		elseif event ~= "PLAYER_MONEY" or T.QuestLog.wantsMoney then
			soon()
		end
	end)
	T.Listen("SizeChanged", soon)
	T.Listen("HudChanged", soon)
	T.Listen("PlacesChanged", soon)
	refresh()
end)
