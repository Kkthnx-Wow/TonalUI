--[[-----------------------------------------------------------------------------
	The guild bank, the calendar, the chat channels and the ranks of the guild. All four stay
	the game's windows. Moving items and money of the guild is only allowed while the game's own
	fields are untouched, so nothing here writes them or calls the game's refresh.
	Names of guilds and people can be hidden values, so no text is read either.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme, Controls = T.HUD, T.Look, T.Media, T.Theme, T.Controls
local ipairs, pairs, hooksecurefunc, CreateFrame = ipairs, pairs, hooksecurefunc, CreateFrame

-- CARD: the corners of a card in a window. ROW: those of a line in a list. FIELD: how high the
-- game's edit boxes become, whose shape is 8 higher. SIDE: the gap to a window beside another.
local EDGE, CARD, ROW, FIELD, SIDE, WORDS = 8, 12, 8, 17, 4, 12

local function lit(text)
	text:SetTextColor(Theme.Color("onNight"))
end

local function quiet(text)
	text:SetTextColor(Theme.Color("onNightVariant"))
end

local function dark(text)
	text:SetTextColor(Theme.Color("night"))
end

-- A shape as large as another part, on a frame of its own.
local function ground(host, around, role, radius, left, top, right, bottom)
	local spot = CreateFrame("Frame", nil, host)
	spot:SetPoint("TOPLEFT", around, "TOPLEFT", left or 0, top or 0)
	spot:SetPoint("BOTTOMRIGHT", around, "BOTTOMRIGHT", right or 0, bottom or 0)
	spot:SetFrameLevel(host:GetFrameLevel())
	return spot, Look.Shape(spot, role, radius)
end

local function place(part, ...)
	part:ClearAllPoints()
	part:SetPoint(...)
end

local function dressClose(button, x, y)
	button:SetSize(24, 24)
	Look.IconButton(button, "close", 16)
	place(button, "TOPRIGHT", x or -EDGE, y or -EDGE)
end

local function dressCoins(money)
	local font = Look.Font("onNight", WORDS)
	for _, key in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do
		money[key]:SetNormalFontObject(font)
	end
end

-- The game hangs the title of a dialog over its upper edge. Ours stands inside the card.
local function dressHeader(header, window, y)
	Look.Hide(header)
	T.Social.Words(header.Text, "onNight", true, 14)
	place(header.Text, "CENTER", window, "TOP", 0, y or -15)
end

-- Edit boxes that the game made for its own frame around them.
local function lower(box, y)
	local point, around, corner, x, now = box:GetPoint()
	box:SetHeight(FIELD)
	box:SetPoint(point, around, corner, x, y or now)
end

-- ---------------------------------------------------------------------------
-- Guild bank
-- ---------------------------------------------------------------------------

-- HEAD, LINE: how far down the middles of the two rows are. TITLE: where their words begin,
-- behind the picture and the tabard.
local HEAD, LINE, TITLE, GRID, FOOT = -18, -40, 104, 18, 58
local PILL_W, PILL_H, PAGE = 52, 32, 24

local function dressSlot(button)
	Look.Item(button)
	Media.ClipIcon(button.searchOverlay, button)
end

local function refreshSlots(window)
	if window.mode == "bank" then
		for _, column in ipairs(window.Columns) do
			for _, button in ipairs(column.Buttons) do
				Look.RefreshItem(button)
			end
		end
	end
end

local function dressBankTab(tab)
	Look.Hide(tab)
	local button = tab.Button
	Look.Hide(button, button.IconTexture)
	local spot = CreateFrame("Frame", nil, button)
	spot:SetSize(PILL_W, PILL_H)
	spot:SetPoint("CENTER", 2, 0)
	Look.Reuse(button:GetCheckedTexture(), "nightContainer", PILL_H / 2, spot)
	button:GetCheckedTexture():SetDrawLayer("BACKGROUND", 1)
	Look.Press(button, Look.Light(button, PILL_H / 2, spot))
	local icon = button.IconTexture
	icon:ClearAllPoints()
	icon:SetSize(PAGE, PAGE)
	icon:SetPoint("CENTER", spot)
	Look.Picture(icon, button)
	button.SearchOverlay:SetAlpha(1)
	button.SearchOverlay:ClearAllPoints()
	button.SearchOverlay:SetAllPoints(icon)
	Media.ClipIcon(button.SearchOverlay, button)
end

local function dressBankTabs(window)
	local tabs = window.BankTabs
	for _, tab in ipairs(tabs) do
		dressBankTab(tab)
	end
	local rail = T.Social.Rail(window)
	rail:SetPoint("TOP", tabs[1], "TOP", 1, 0)
	-- As long as the tabs that the guild has.
	local function refresh()
		local last
		for _, tab in ipairs(tabs) do
			if tab:IsShown() then
				last = tab
			end
		end
		rail:SetShown(last ~= nil)
		if last then
			rail:SetPoint("BOTTOM", last, "BOTTOM", 1, 0)
		end
	end
	hooksecurefunc(window, "UpdateTabs", refresh)
	refresh()
end

local function dressBankHead(window)
	window.Portrait:SetAlpha(1)
	place(window.Portrait, "TOPLEFT", EDGE, -EDGE)
	-- The tabard of the guild, half as large, beside it. The game made it of three times four parts.
	local emblem = window.Emblem
	emblem.Left:SetAlpha(0)
	emblem.Right:SetAlpha(0)
	for _, part in ipairs({ "Background", "Border", "" }) do
		emblem[part .. "UL"]:SetSize(20, 20)
		emblem[part .. "UR"]:SetSize(20, 20)
		emblem[part .. "BL"]:SetSize(20, 10)
		emblem[part .. "BR"]:SetSize(20, 10)
	end
	place(emblem.BackgroundUL, "TOPLEFT", window, "TOPLEFT", 56, -13)

	local title, search = window.TitleText, _G.GuildItemSearchBox
	place(title, "LEFT", window, "TOPLEFT", TITLE, HEAD)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -40, HEAD)
	title:SetJustifyH("LEFT")
	T.Social.Words(title, "onNight", true, T.Character.TITLE)
	dressClose(window.CloseButton, -EDGE, -4)
	search:SetSize(160, 24)
	place(search, "TOPRIGHT", -14, LINE + 12)
	T.Social.Search(search, 24, WORDS)
	-- The name of the open tab and what the player may do there.
	local name = window.TabTitle
	place(name, "LEFT", window, "TOPLEFT", TITLE, LINE)
	name:SetPoint("RIGHT", search, "LEFT", -EDGE, 0)
	name:SetJustifyH("LEFT")
	name:SetWordWrap(false)
	T.Social.Words(name, "onNightVariant")
end

local function dressBankFoot(window)
	Look.Hide(window.MoneyFrameBG)
	Look.HideInside(window.MoneyFrameBG)
	T.Social.Words(window.LimitLabel, "onNightVariant")
	place(window.LimitLabel, "LEFT", window, "BOTTOMLEFT", GRID, 41)
	local limit = window.MoneyFrameBG.LimitLabel
	T.Social.Words(limit, "onNightVariant")
	T.Social.Words(window.MoneyFrameBG.UnlimitedLabel, "onNight")
	place(limit, "BOTTOMLEFT", window, "BOTTOMLEFT", GRID, 9)
	place(window.MoneyFrame, "BOTTOMRIGHT", window, "BOTTOMRIGHT", -14, 9)
	dressCoins(window.MoneyFrame)
	dressCoins(window.WithdrawMoneyFrame)
	place(window.DepositButton, "BOTTOMRIGHT", window, "BOTTOMRIGHT", -14, 30)
	place(window.WithdrawButton, "RIGHT", window.DepositButton, "LEFT", -EDGE, 0)
	T.Social.Button(window.DepositButton)
	T.Social.Button(window.WithdrawButton)
end

local function dressBankPages(window)
	local log, info, buy = window.Log, window.Info, window.BuyInfo
	for _, page in ipairs({ log, info }) do
		ground(page, window, "nightRaised", CARD, GRID, -55, -14, FOOT)
	end
	log.MessageFrame:SetFontObject(Look.Font("onNight", 14))
	Look.ScrollBar(log.ScrollBar)
	Look.ScrollBar(info.ScrollFrame.ScrollBar)
	T.Social.Words(info.ScrollFrame.EditBox or _G.GuildBankTabInfoEditBox, "onNight")
	T.Social.Button(info.SaveButton, true)
	place(info.SaveButton, "BOTTOMLEFT", window, "BOTTOMLEFT", GRID, 30)
	T.Social.Words(window.ErrorMessage, "onNight")
	T.Social.Texts(buy)
	dressCoins(_G.GuildBankFrameTabCostMoneyFrame)
	T.Social.Button(buy.PurchaseButton, true)
end

local function dressBank()
	local window = _G.GuildBankFrame
	Look.Hide(window)
	Look.Card(window, T.Character.RADIUS)
	T.SafeCall(dressBankHead, window)
	T.SafeCall(dressBankFoot, window)
	T.SafeCall(dressBankPages, window)
	for _, column in ipairs(window.Columns) do
		column.Background:SetAlpha(0)
		-- As much room above the slots as below them.
		ground(column, column, "nightRaised", CARD, 0, 4)
		for _, button in ipairs(column.Buttons) do
			dressSlot(button)
		end
	end
	T.SafeCall(dressBankTabs, window)
	T.Talk.Tabs(window, { _G.GuildBankFrameTab1, _G.GuildBankFrameTab2, _G.GuildBankFrameTab3, _G.GuildBankFrameTab4 })
	hooksecurefunc(window, "Update", refreshSlots)
	refreshSlots(window)
	-- Naming a tab and picking its picture. The game places this window each time it opens.
	T.SafeCall(T.Tools.Naming, _G.GuildBankPopupFrame)
end

-- ---------------------------------------------------------------------------
-- Calendar: the month
-- ---------------------------------------------------------------------------

local DAYS, WEEK, EVENTS = 42, 7, 4
-- A day is 91 wide and high. DAY: our shape in it. DATE: the pill behind the number.
local DAY, DATE_W, DATE_H, OUTSIDE = 89, 28, 20, 0.6

-- Button -> its shape, the pill behind the number and the number.
local days, dates, numbers = {}, {}, {}
local weekdays = {}
local chosen, today

local function refreshDay(button)
	local pill, number = dates[button], numbers[button]
	Controls.Paint(days[button], button == chosen and "nightContainer" or "nightRaised")
	Controls.Paint(pill, button == chosen and "nightPrimary" or button == today and "nightContainer" or "night")
	Theme.Bind(number, button == chosen and dark or lit)
end

local function refreshWeek()
	local open = chosen and (chosen:GetID() - 1) % WEEK + 1
	for i, name in ipairs(weekdays) do
		Theme.Bind(name, i == open and lit or quiet)
	end
end

local function chooseDay(button)
	local before = chosen
	chosen = button
	if before then
		refreshDay(before)
	end
	refreshDay(button)
	refreshWeek()
end

local function markToday(button)
	local before = today
	today = button
	if before then
		refreshDay(before)
	end
	refreshDay(button)
end

-- The game fills all days again for another month. What it still shows, it has just told.
local function updateDay(index, _, _, isSelected, _, isToday)
	local button = _G["CalendarDayButton" .. index]
	if button == chosen and not isSelected then
		chosen = nil
		refreshWeek()
	end
	if button == today and not isToday then
		today = nil
	end
	refreshDay(button)
end

-- An event on a day, as a chip.
local function dressChip(chip)
	local name = chip:GetName()
	ground(chip, chip, "night", 4, -2, 1, 2, -1)
	Look.Reuse(_G[name .. "Black"], "nightContainer", 4, chip)
	local light = chip:GetHighlightTexture()
	Look.Relight(light, 4, chip)
	T.Social.Face(_G[name .. "Text1"])
	T.Social.Face(_G[name .. "Text2"])
end

local function dressDay(button)
	local name = button:GetName()
	button:GetNormalTexture():SetAlpha(0)
	_G[name .. "EventBackgroundTexture"]:SetAlpha(0)
	days[button] = Look.Shape(button, "nightRaised", ROW)
	Look.Place(days[button], DAY, DAY, button)
	-- The game makes this light stronger itself for the chosen day, so it goes without a picture.
	button:GetHighlightTexture():SetTexture(nil)
	Look.Place(Look.Light(button, ROW), DAY, DAY, button)

	local date, veil = _G[name .. "DateFrame"], _G[name .. "DarkFrame"]
	Look.Hide(date)
	date:SetPoint("TOPLEFT", 8, -7)
	-- Just below the number: the picture of a holiday would cover the back of this frame.
	dates[button], numbers[button] = Look.Shape(date, "night", DATE_H / 2, "ARTWORK", -1), _G[name .. "DateFrameDate"]
	Look.Place(dates[button], DATE_W, DATE_H, date)
	T.Social.Face(numbers[button], true)
	-- Days of the months before and after.
	Look.Hide(veil)
	local cover = Look.Shape(veil, "night", ROW, "OVERLAY")
	Look.Place(cover, DAY, DAY, veil)
	cover:SetAlpha(OUTSIDE)

	local more = _G[name .. "MoreEventsButton"]
	more:SetSize(24, 24)
	place(more, "TOPRIGHT", -5, -5)
	Look.IconButton(more, "keyboard_arrow_down", 16)
	Look.Shape(more, "night", 12)
	for i = 1, EVENTS do
		dressChip(_G[name .. "EventButton" .. i])
	end
	refreshDay(button)
end

local function dressMonth(window)
	Look.Hide(window)
	-- The days end 10 before the right side and 4 above the lower one. The card ends 8 past them.
	local spot = CreateFrame("Frame", nil, window)
	spot:SetPoint("TOPLEFT", 4, 0)
	spot:SetPoint("BOTTOMRIGHT", -2, -4)
	spot:SetFrameLevel(window:GetFrameLevel())
	Look.Card(spot, T.Character.RADIUS)

	T.Social.Words(_G.CalendarMonthName, "onNight", true, T.Character.TITLE)
	T.Social.Words(_G.CalendarYearName, "onNightVariant")
	Look.IconButton(_G.CalendarPrevMonthButton, "chevron_left", 20)
	Look.IconButton(_G.CalendarNextMonthButton, "chevron_right", 20)
	dressClose(_G.CalendarCloseButton, -10, -8)
	local filter = window.FilterButton
	Look.Dropdown(filter)
	filter:SetHeight(24)
	place(filter, "TOPRIGHT", -42, -8)
	place(filter.Text, "LEFT", WORDS, 0)
	Look.IconButton(filter.ResetButton, "close", 12)
	for i = 1, WEEK do
		weekdays[i] = _G["CalendarWeekday" .. i .. "Name"]
		T.Social.Face(weekdays[i], true)
	end
	refreshWeek()

	-- Our pill shows which day is today. The game lets its glow come and go by itself.
	_G.CalendarTodayTexture:SetTexture(nil)
	_G.CalendarTodayTextureGlow:SetTexture(nil)
	_G.CalendarLastDayDarkTexture:SetTexture(nil)
	for i = 1, DAYS do
		dressDay(_G["CalendarDayButton" .. i])
	end
	hooksecurefunc("CalendarFrame_UpdateDay", updateDay)
	hooksecurefunc("CalendarFrame_SetSelectedDay", chooseDay)
	hooksecurefunc("CalendarFrame_SetToday", markToday)
end

-- ---------------------------------------------------------------------------
-- Calendar: the windows beside it
-- ---------------------------------------------------------------------------

-- How wide the boxes and lists are, 16 from both sides.
local PAPER = 288

-- What lies over a window while another one asks something.
local function dressVeil(veil, radius)
	if veil then
		local paper = veil:GetRegions()
		Look.Reuse(paper, "night", radius, veil, OUTSIDE)
	end
end

local function dressCard(window, name, close, keep)
	Look.Hide(window, keep)
	Look.Hide(window.Border)
	Look.Card(window, T.Character.RADIUS)
	dressHeader(window.Header, window)
	if close then
		-- Beside the title.
		dressClose(_G[close], -EDGE, -3)
	end
	local veil = _G[name .. "ModalOverlay"]
	if veil then
		veil:ClearAllPoints()
		veil:SetAllPoints(window)
		dressVeil(veil, T.Character.RADIUS)
	end
end

local function dressText(scroll)
	local text = scroll.ScrollBox.FontStringContainer.FontString
	T.Social.Face(text)
	Look.Calm(text)
end

-- A chosen row keeps the light of the pointer, so it has to be seen well.
local function dressRowLight(row)
	Look.Reuse(row:GetHighlightTexture(), "nightContainer", 4, row)
	row:GetHighlightTexture():SetDrawLayer("BACKGROUND", 1)
end

local function dressInvite(row)
	dressRowLight(row)
	for _, key in ipairs({ "Name", "Class", "Status" }) do
		T.Social.Face(row[key])
	end
	Look.Sign(row.PartyIcon)
end

local function dressInvites(list)
	list.NineSlice:SetAlpha(0)
	list:SetWidth(PAPER)
	ground(list, list, "nightRaised", CARD)
	Look.Rows(list, dressInvite)
	local name = list:GetName()
	for _, key in ipairs({ "Name", "Class", "Status" }) do
		local button = _G[name .. key .. "SortButton"]
		button:SetNormalFontObject(Look.Font("onNightVariant", 10))
		button:SetHighlightFontObject(Look.Font("onNight", 10))
		Look.Sign(_G[name .. key .. "SortButtonDirection"])
	end
end

local function dressBox(box)
	box:SetWidth(PAPER)
	box.NineSlice:SetAlpha(0)
	ground(box, box, "nightRaised", ROW)
	Look.ScrollBar(box.ScrollBar)
end

local function dressWait(frame)
	dressVeil(frame, CARD)
	T.Social.Texts(frame)
end

local function dressView(window)
	dressCard(window, "CalendarViewEventFrame", "CalendarViewEventCloseButton")
	Look.Picture(_G.CalendarViewEventIcon, window.HeaderFrame)
	T.Social.Texts(window.HeaderFrame)
	-- Clear of the picture. The other lines hang on this one.
	place(_G.CalendarViewEventTitle, "TOPLEFT", _G.CalendarViewEventIcon, "TOPRIGHT", EDGE, 0)
	local text = _G.CalendarViewEventDescriptionContainer
	dressBox(text)
	dressText(text.ScrollingFont)
	text:SetPoint("TOPLEFT", 16, -101)
	text:SetHeight(60)
	_G.CalendarViewEventDivider:SetAlpha(0)
	for _, key in ipairs({ "Accept", "Tentative", "Decline", "Remove" }) do
		local button = _G["CalendarViewEvent" .. key .. "Button"]
		-- It blinks while the game waits for an answer. The filled button asks as well.
		if button.flashTexture then
			button.flashTexture:SetTexture(nil)
		end
		T.Social.Button(button, key == "Accept")
	end
	dressInvites(_G.CalendarViewEventInviteList)
	dressWait(_G.CalendarViewEventFrameRetrievingFrame)
end

local function dressCreate(window)
	dressCard(window, "CalendarCreateEventFrame", "CalendarCreateEventCloseButton", _G.CalendarCreateEventIcon)
	Look.Picture(_G.CalendarCreateEventIcon, window)
	local section, list = _G.CalendarCreateEventInviteListSection, _G.CalendarCreateEventInviteList
	local edit, invite = _G.CalendarCreateEventInviteEdit, _G.CalendarCreateEventInviteButton
	-- Two rows that begin and end with the boxes below them.
	local title = _G.CalendarCreateEventTitleEdit
	lower(title, -86)
	title:SetPoint("TOPLEFT", 20, -86)
	title:SetWidth(163)
	window.HourDropdown:SetPoint("TOPLEFT", 16, -114)
	for key, y in pairs({ EventTypeDropdown = -82, DifficultyOptionDropdown = -114 }) do
		window[key]:SetWidth(110)
		window[key]:SetPoint("TOPLEFT", 194, y)
	end
	T.Social.Parts(window)
	T.Social.Button(_G.CalendarCreateEventCreateButton, true)
	_G.CalendarCreateEventMassInviteButton:SetPoint("BOTTOMLEFT", 16, 12)
	_G.CalendarCreateEventRaidInviteButton:SetPoint("BOTTOMLEFT", 16, 12)
	_G.CalendarCreateEventCreateButton:SetPoint("BOTTOMRIGHT", -16, 12)
	dressBox(_G.CalendarCreateEventDescriptionContainer)
	_G.CalendarCreateEventDivider:SetAlpha(0)
	-- The field and its button stand under the list, as wide as it.
	list:SetHeight(245)
	edit:SetHeight(FIELD)
	edit:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 4, -12)
	edit:SetWidth(188)
	invite:ClearAllPoints()
	invite:SetPoint("TOPLEFT", edit, "TOPRIGHT", 12, 4)
	invite:SetPoint("RIGHT", list, "RIGHT")
	invite:SetHeight(FIELD + 8)
	T.Social.Parts(section)
	dressInvites(list)
	dressWait(_G.CalendarCreateEventFrameRetrievingFrame)
end

local function dressMassInvite(window)
	dressCard(window, "CalendarMassInviteFrame", "CalendarMassInviteCloseButton")
	lower(_G.CalendarMassInviteMinLevelEdit, -124)
	lower(_G.CalendarMassInviteMaxLevelEdit, -124)
	T.Social.Parts(window)
	T.Social.Button(_G.CalendarMassInviteAcceptButton, true)
end

local function dressChoice(row)
	dressRowLight(row)
	T.Social.Face(row.Title)
	Look.Picture(row.Icon, row)
	if row.Time then
		T.Social.Words(row.Time, "onNightVariant")
	end
end

local function dressEventPicker(window)
	dressCard(window, "CalendarEventPickerFrame")
	Look.Rows(window, dressChoice)
	T.Social.Button(_G.CalendarEventPickerCloseButton)
end

local function dressTexturePicker(window)
	dressCard(window, "CalendarTexturePickerFrame")
	Look.Rows(window, dressChoice)
	T.Social.Button(_G.CalendarTexturePickerCancelButton)
	T.Social.Button(_G.CalendarTexturePickerAcceptButton, true)
	place(_G.CalendarTexturePickerAcceptButton, "RIGHT", _G.CalendarTexturePickerCancelButton, "LEFT", -EDGE, 0)
end

local function dressHoliday(window)
	dressCard(window, "CalendarViewHolidayFrame", "CalendarViewHolidayCloseButton")
	-- A paper with scrollwork, whose strength the game sets each time. Without a place it is not drawn.
	window.Texture:ClearAllPoints()
	dressText(window.ScrollingFont)
end

local function dressRaid(window)
	dressCard(window, "CalendarViewRaidFrame", "CalendarViewRaidCloseButton")
	dressText(window.ScrollingFont)
end

-- How many of each class come, beside the window of an event.
local function dressClasses(box)
	local i = 1
	while _G["CalendarClassButton" .. i] do
		local button = _G["CalendarClassButton" .. i]
		local icon = button:GetNormalTexture()
		Look.Hide(button, icon)
		if button.class then
			T.Roles.Class(icon, button.class)
		end
		i = i + 1
	end
	-- Clear of the event window, with a rail behind them.
	_G.CalendarClassButton1:SetPoint("TOPLEFT", box, "TOPLEFT", 12, 0)
	local total = _G.CalendarClassTotalsButton
	Look.Hide(total)
	local rail = CreateFrame("Frame", nil, box)
	rail:SetPoint("TOPLEFT", _G.CalendarClassButton1, "TOPLEFT", -4, 6)
	rail:SetPoint("BOTTOMRIGHT", total, "BOTTOMRIGHT", 4, -6)
	rail:SetFrameLevel(box:GetFrameLevel())
	Look.Shape(rail, "night", CARD)
end

local ASIDE = { CalendarViewHolidayFrame = dressHoliday, CalendarViewRaidFrame = dressRaid, CalendarViewEventFrame = dressView,
	CalendarCreateEventFrame = dressCreate, CalendarMassInviteFrame = dressMassInvite, CalendarEventPickerFrame = dressEventPicker,
	CalendarTexturePickerFrame = dressTexturePicker }

local function dressCalendar()
	local window = _G.CalendarFrame
	T.SafeCall(dressMonth, window)
	dressVeil(_G.CalendarFrameModalOverlay, ROW)
	for name, dress in pairs(ASIDE) do
		T.SafeCall(dress, _G[name])
	end
	for _, name in ipairs({ "CalendarViewHolidayFrame", "CalendarViewRaidFrame", "CalendarViewEventFrame", "CalendarCreateEventFrame" }) do
		_G[name]:SetPoint("TOPLEFT", window, "TOPRIGHT", SIDE - 2, -24)
	end
	T.SafeCall(dressClasses, _G.CalendarClassButtonContainer)
end

-- ---------------------------------------------------------------------------
-- Chat channels
-- ---------------------------------------------------------------------------

-- Row -> the pill of the chosen channel, header -> its arrow.
local picks, arrows = {}, {}

local function refreshPick(row, isSelected)
	picks[row]:SetShown(isSelected and true or false)
end

local function dressChannel(row)
	picks[row] = Look.Shape(row, "nightContainer", ROW)
	-- The game sets the strength and the picture of both again, so they go without.
	row.NormalTexture:SetTexture(nil)
	row.HighlightTexture:SetAlpha(0)
	Look.Press(row, Look.Light(row, ROW))
	T.Social.Face(row.Text)
	if row.Collapsed then
		row.Collapsed:SetAlpha(0)
		arrows[row] = Look.Glyph(row, "keyboard_arrow_up", 18, "onNightVariant")
		arrows[row]:SetPoint("RIGHT", -4, 0)
	end
	hooksecurefunc(row, "SetIsSelectedChannel", refreshPick)
end

-- The game takes all rows back and fills them again.
local function refreshChannels(list)
	local open = list:GetSelectedChannelButton()
	for _, row in ipairs(list.buttons) do
		if not picks[row] then
			dressChannel(row)
		end
		refreshPick(row, row == open)
		if arrows[row] then
			arrows[row]:SetShown(row.Collapsed:IsShown())
			-- The gold of a heading is written into its words.
			T.Social.Words(row.Text, "nightPrimary", true)
			-- The name of a community is hidden in a dungeon, so that heading stays gold.
			local words = row.Text:GetText()
			if not issecretvalue(words) then
				local plain = (words or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
				row.Text:SetText(plain)
			end
			Look.SetIcon(arrows[row], Look.Shows(row.Collapsed, "voicechat-channellist-category-plus") and "keyboard_arrow_down" or "keyboard_arrow_up")
		end
	end
end

local function dressMember(row)
	row.NormalTexture:SetTexture(nil)
	Look.Relight(row.HighlightTexture, ROW, row)
	T.Social.Face(row.Name)
end

local function dressChannels(window)
	window.NineSlice:SetAlpha(0)
	Look.Hide(window)
	window.PortraitContainer:SetAlpha(0)
	for _, inset in ipairs({ window.Inset, window.LeftInset, window.RightInset }) do
		Look.Hide(inset)
		inset.NineSlice:SetAlpha(0)
	end
	Look.Card(window, T.Character.RADIUS)
	T.Social.Title(window, 16, 19)

	-- The game makes the left side wider while its list has a bar, and the right one follows.
	local list, roster = window.ChannelList, window.ChannelRoster
	list:SetPoint("TOPLEFT", 13, -67)
	list:SetPoint("BOTTOMLEFT", 13, 40)
	roster:SetPoint("TOPLEFT", window.LeftInset, "TOPRIGHT", EDGE, 0)
	roster:SetPoint("BOTTOMRIGHT", -26, 38)
	ground(window.LeftInset, window.LeftInset, "nightRaised", CARD)
	ground(roster, roster, "nightRaised", CARD, 0, 0, 18, 0)
	Look.ScrollBar(list.ScrollBar)
	T.Social.Words(roster.ChannelName, "onNight", true)
	T.Social.Words(roster.ChannelCount, "onNightVariant")
	Look.Rows(roster, dressMember)
	hooksecurefunc(list, "Update", refreshChannels)
	-- The game makes this table when it fills the list, which is after the login.
	if list.buttons then
		refreshChannels(list)
	end

	place(window.NewButton, "BOTTOMLEFT", EDGE, EDGE)
	place(window.SettingsButton, "BOTTOMRIGHT", -EDGE, EDGE)
	T.Social.Button(window.NewButton, true)
	T.Social.Button(window.SettingsButton)
end

local function dressNewChannel(popup)
	Look.Hide(popup.BG)
	Look.Card(popup, T.Character.RADIUS, popup.BG)
	dressHeader(popup.Header, popup, -20)
	dressClose(popup.CloseButton)
	popup.Name:SetPoint("TOPLEFT", WORDS, -60)
	for _, box in ipairs({ popup.Name, popup.Password }) do
		box:SetWidth(188)
		T.Social.Words(box.Label, "onNightVariant")
		place(box.Label, "BOTTOMLEFT", box, "TOPLEFT", 0, EDGE)
		Look.Field(box, 4, 4)
	end
	place(popup.OKButton, "BOTTOMLEFT", EDGE, EDGE)
	place(popup.CancelButton, "LEFT", popup.OKButton, "RIGHT", 4, 0)
	T.Social.Button(popup.OKButton, true)
	T.Social.Button(popup.CancelButton)
end

-- ---------------------------------------------------------------------------
-- Ranks of the guild
-- ---------------------------------------------------------------------------

local known = {}

local function once(frame, dress)
	if frame and not known[frame] then
		known[frame] = true
		dress(frame)
	end
end

-- On a card the field of Look.Field would not show, so it is as dark as the window.
local function dressField(box, reach, right)
	Look.Hide(box)
	local spot = ground(box, box, "night", 4, -4, reach, right, -reach)
	Look.FocusRing(box, 4, spot)
	Look.Face(box)
	T.Social.Texts(box)
end

-- The label beside it comes first: after that the box also has our arrow.
local function dressChooser(button)
	T.Social.Texts(button)
	T.Social.Dropdown(button)
end

-- The game spells the label of these boxes in small letters, and gives some their font again.
local function faceLabel(button)
	T.Social.Face(button.text)
	Look.Calm(button.text)
end

local function dressRank(row)
	lower(row.nameBox)
	Look.Field(row.nameBox, 4, 4)
	T.Social.Words(row.rankLabel, "onNightVariant")
	Look.IconButton(row.deleteButton, "delete", 16)
	Look.IconButton(row.downButton, "arrow_downward", 16)
	Look.IconButton(row.upButton, "arrow_upward", 16)
end

local function dressTabRights(tab)
	Look.Hide(tab)
	-- The list shows 10 less than the width of a tab.
	ground(tab, tab, "nightRaised", CARD, 0, 0, -10, 0)
	local owned, buy = tab.owned, tab.buy
	local box = owned.editBox
	place(owned.tabIcon, "TOPLEFT", EDGE, -6)
	Look.Picture(owned.tabIcon, owned)
	place(box, "BOTTOMLEFT", WORDS, EDGE)
	box:SetHeight(FIELD)
	dressField(box, 4, 4)
	T.Social.Texts(owned)
	T.Social.Check(owned.viewCB)
	T.Social.Check(owned.depositCB)
	faceLabel(owned.viewCB)
	faceLabel(owned.depositCB)
	T.Social.Parts(buy)
	T.Social.Button(buy.button, true)
	dressCoins(buy.money)
end

-- The numbers of the game for what a rank may do.
local RIGHTS = { 2, 5, 6, 7, 8, 15, 16, 18, 19, 21 }
local PAPERS = { "OfficerBg", "RosterBg", "BankBg" }

local function dressRights(page)
	local name = page:GetName()
	for _, key in ipairs(PAPERS) do
		local paper = _G[name .. key]
		paper:SetAlpha(0)
		-- The game takes the last one away in a guild without a bank.
		ground(page, paper, "nightRaised", CARD):SetShown(paper:IsShown())
	end
	-- In line with the boxes of the cards below.
	page.OfficerCheckbox:SetPoint("TOPLEFT", _G[name .. "OfficerBg"], "TOPLEFT", 7, -3)
	page.OfficerPermissions:SetPoint("TOPLEFT", _G[name .. "OfficerBg"], "TOPLEFT", 28, -22)
	page.OfficerPermissions:SetWidth(254)
	-- Flat enough for its line, and clear of the words behind it.
	page.goldBox:SetHeight(14)
	dressField(page.goldBox, 2, 0)
	T.Social.Texts(page)
	dressChooser(page.dropdown)
	for _, id in ipairs(RIGHTS) do
		once(_G[name .. "Checkbox" .. id], T.Social.Check)
	end
	T.Social.Check(page.OfficerCheckbox)
end

local function dressBankRights(page)
	Look.Hide(page.inset)
	Look.HideInside(page.inset)
	if page.inset.NineSlice then
		page.inset.NineSlice:SetAlpha(0)
	end
	Look.ScrollBar(page.inset.scrollFrame.ScrollBar)
	T.Social.Texts(page)
	dressChooser(page.dropdown)
end

-- Its frame arranges what lies in it, so it gets no part of ours.
local function dressDiscord(page)
	T.Social.Texts(page)
	dressChooser(page.serverDropdown)
	dressChooser(page.channelDropdown)
	T.Social.Button(page.channelButton, true)
end

local function dressLink(frame)
	T.Social.Parts(frame, true)
	-- The game leaves room for two lines, and our wider letters make three (seen 2026-12-22).
	if frame.unlinkedTitle then
		frame.unlinkedTitle:SetSize(280, 48)
	end
end

-- The game makes the rows when they are needed first.
local function sweepRanks()
	for i = 1, 10 do
		once(_G["GuildControlUIRankOrderFrameRank" .. i], dressRank)
		once(_G["GuildControlBankTab" .. i], dressTabRights)
	end
	once(_G.DiscordLinkFrame, dressLink)
	once(_G.DiscordUnlinkFrame, dressLink)
	local rights = _G.GuildControlUI.rankPermFrame
	for _, id in ipairs(RIGHTS) do
		local check = _G[rights:GetName() .. "Checkbox" .. id]
		if check then
			faceLabel(check)
		end
	end
	faceLabel(rights.OfficerCheckbox)
end

local function dressRanks()
	local window = _G.GuildControlUI
	Look.Hide(window)
	Look.Hide(_G.GuildControlUIHbar)
	Look.Card(window, T.Character.RADIUS)
	T.Social.Words(_G.GuildControlUITitle, "onNight", true, T.Character.TITLE)
	dressClose(window.CloseButton)
	T.Social.Dropdown(window.dropdown)
	T.SafeCall(T.Social.Parts, window.orderFrame)
	T.SafeCall(dressRights, window.rankPermFrame)
	T.SafeCall(dressBankRights, window.bankTabFrame)
	T.SafeCall(dressDiscord, window.discordFrame)
	sweepRanks()
	for _, name in ipairs({ "RankOrder", "RankPermissions", "BankTabPermissions", "Discord" }) do
		hooksecurefunc("GuildControlUI_" .. name .. "_Update", sweepRanks)
	end
	-- Its events reach functions that the game kept from before our hooks.
	window:HookScript("OnEvent", sweepRanks)
	window.discordFrame:HookScript("OnEvent", sweepRanks)
end

-- ---------------------------------------------------------------------------
-- Start
-- ---------------------------------------------------------------------------

local LATE = {
	{ "GuildBankFrame", "Blizzard_GuildBankUI", dressBank },
	{ "CalendarFrame", "Blizzard_Calendar", dressCalendar },
	{ "GuildControlUI", "Blizzard_GuildControlUI", dressRanks },
}

HUD.Part(function()
	if not T.Settings.Get("vault.on") then
		return
	end
	if _G.ChannelFrame then
		T.SafeCall(dressChannels, _G.ChannelFrame)
		T.SafeCall(dressNewChannel, _G.CreateChannelPopup)
	end
	for _, entry in ipairs(LATE) do
		local name, addon, dress = entry[1], entry[2], entry[3]
		if _G[name] then
			T.SafeCall(dress)
		else
			EventUtil.ContinueOnAddOnLoaded(addon, function()
				T.SafeCall(dress)
			end)
		end
	end
end)
