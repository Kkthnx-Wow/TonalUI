-- The guild bank, the calendar, the chat channels and the ranks of the guild, built like
-- Blizzard_GuildBankUI, Blizzard_Calendar, Blizzard_Channels (all Mainline) and Blizzard_GuildControlUI.
-- client:guildBank(mode, count) opens "bank", "log", "tabinfo" or "buy" with count tabs.
-- client:calendar(options) shows a month, client:calendarWindow(name) one of the windows beside it.
-- client:channels(selected) and client:newChannel() open the channels, client:ranks(page) the ranks.
return function(_, client, env)
	local M = client.parts
	local child, atlas, words = M.child, M.atlas, M.words
	local WHITE, GOLD, GREY = { 1, 1, 1 }, { 1, 0.82, 0 }, { 0.5, 0.5, 0.5 }

	local function put(w, ...) w:ClearAllPoints(); w:SetPoint(...); return w end
	local function between(w, l, t, r, b, around)
		w:ClearAllPoints()
		w:SetPoint("TOPLEFT", around or w:GetParent(), "TOPLEFT", l, t); w:SetPoint("BOTTOMRIGHT", around or w:GetParent(), "BOTTOMRIGHT", r, b)
		return w
	end
	local function global(name, w) env[name] = w; return w end
	local function named(frame, key, ...) frame[key] = atlas(frame, ...); return frame[key] end
	local function press(parent, name, width, height, kind)
		local b = client.windowButton(parent, name, width, height, kind)
		function b:LockHighlight() self.locked = true end
		function b:UnlockHighlight() self.locked = false end
		function b:Enable() self:SetEnabled(true) end
		function b:Disable() self:SetEnabled(false) end
		if kind ~= "CheckButton" then b.GetCheckedTexture, b.GetDisabledCheckedTexture = nil, nil end
		return b
	end
	local function button(parent, name, text, width, height)
		local b = M.button(parent, text, width, name)
		b:SetHeight(height or 22)
		function b:Enable() self:SetEnabled(true) end
		function b:Disable() self:SetEnabled(false) end
		return b
	end
	local function field(parent, name, width, height) local b = M.field(parent, name); b:SetSize(width, height); return b end
	local function check(parent, name, key, text)
		local b = M.check(parent, key)
		if name then env[name] = b; b.frameName = name end
		function b:Disable() self:SetEnabled(false) end
		b[key or "Text"]:SetText(text or "Yes"); put(b[key or "Text"], "LEFT", b, "RIGHT", 1, 0)
		return b
	end
	local function search(parent, name, width, height)
		local box = child(parent, "EditBox", name, width, height)
		box.font, box.fontSize = "Fonts\\FRIZQT__.TTF", 12
		for _, key in ipairs({ "Left", "Middle", "Right", "searchIcon" }) do named(box, key, key) end
		box.Instructions = words(box, "Search")
		box.clearButton = press(box, nil, 17, 17)
		named(box.clearButton, "Icon", "clear")
		return box
	end
	local function money(parent, name)
		local m, last = child(parent, "Frame", name, 128, 13), nil
		for _, key in ipairs({ "CopperButton", "SilverButton", "GoldButton" }) do
			local b = press(m, nil, 32, 13)
			b:GetNormalTexture():SetAtlas("coin"); b:GetNormalTexture().painted = key == "GoldButton" and { 0.95, 0.75, 0.2 } or key == "SilverButton" and { 0.75, 0.75, 0.78 } or { 0.75, 0.45, 0.25 }; b:GetNormalTexture():ClearAllPoints(); b:GetNormalTexture():SetSize(13, 13); b:GetNormalTexture():SetPoint("RIGHT")
			b:SetText("12"); put(b.words, "RIGHT", -13, 0)
			b:SetPoint("RIGHT", last or m, last and "LEFT" or "RIGHT", last and -4 or -13, 0)
			m[key], last = b, b
		end
		return m
	end
	local function bar(parent, around, x)
		local b = M.scrollBar(parent)
		b.Background:SetTexture(nil); b.Background = nil
		put(b, "TOPLEFT", around, "TOPRIGHT", x, -4); b:SetPoint("BOTTOMLEFT", around, "BOTTOMRIGHT", x, 4)
		return b
	end
	local function list(pane, l, t, r, b, x)
		between(M.list(pane), l, t, r, b)
		pane.ScrollBox.pad = { 0, 0, 0, 0 }
		pane.ScrollBar.Background:SetTexture(nil); pane.ScrollBar.Background = nil
		put(pane.ScrollBar, "TOPLEFT", pane.ScrollBox, "TOPRIGHT", x or 6, 0); pane.ScrollBar:SetPoint("BOTTOMLEFT", pane.ScrollBox, "BOTTOMRIGHT", x or 6, 0)
	end
	local function edges(frame, name) frame.NineSlice = child(frame); frame.NineSlice:SetAllPoints(frame); atlas(frame.NineSlice, name or "TooltipBorder"); return frame end
	local function inset(parent, key) local f = edges(child(parent), "InsetFrame"); named(f, "Bg", "marble", "BACKGROUND"); parent[key] = f; return f end

	local waiting = { Blizzard_GuildBankUI = {}, Blizzard_Calendar = {}, Blizzard_GuildControlUI = {} }
	local before = env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if waiting[name] then waiting[name][#waiting[name] + 1] = fn else return before(name, fn) end
	end
	-- What only has corners in the XML is as large as nothing until the game has laid it out.
	local function late(from, ready)
		for i = from, #client.widgets do
			local w = client.widgets[i]
			local width, height = w.GetWidth, w.GetHeight
			if w.isFrame then
				function w:GetWidth() return (ready() or (self.width or 0) > 1) and width(self) or 0 end
				function w:GetHeight() return (ready() or (self.height or 0) > 1) and height(self) or 0 end
			end
		end
	end
	local function loaded(name, from)
		local done = false
		late(from, function() return done end)
		for _, fn in ipairs(waiting[name]) do fn() end
		done = true
	end

	-- ------------------------------------------------------------- guild bank
	local function slot(parent, i)
		local b = press(parent, nil, 37, 37)
		b.icon = atlas(b, nil, "BORDER"); b.IconBorder = atlas(b, "WhiteIconFrame", "OVERLAY"); b.IconBorder:Hide()
		b.Count = words(b, "", WHITE, 14); put(b.Count, "BOTTOMRIGHT", -5, 2)
		b.searchOverlay = atlas(b, "Black", "OVERLAY"); b.searchOverlay:SetAlpha(0.8); b.searchOverlay:Hide()
		b.Cooldown = child(b, "Cooldown"); b.Cooldown:SetAllPoints(b)
		if i == 1 then put(b, "TOPLEFT", 7, -3) elseif i == 8 then put(b, "TOPLEFT", parent.Buttons[1], "TOPRIGHT", 12, 0) else put(b, "TOPLEFT", parent.Buttons[i - 1], "BOTTOMLEFT", 0, -7) end
		return b
	end
	local function loadBank()
		local from = #client.widgets + 1
		local w = child(env.UIParent, "Frame", "GuildBankFrame", 750, 428)
		w:SetPoint("TOPLEFT", 16, -104); w:SetFrameLevel(10); w:Hide()
		for _, key in ipairs({ "TitleBg", "Bg", "TopTileStreaks", "TabTitleBG", "TabTitleBGLeft", "TabTitleBGRight", "TabLimitBG", "RedMarbleBG", "BlackBG" }) do named(w, key, key, "BACKGROUND") end
		w.Bg:Hide(); w.TopTileStreaks:Hide()
		w.TitleText = put(words(w, "Keepers of the Vale"), "TOP", -6, -4)
		w.CloseButton = put(press(w, nil, 24, 24), "TOPRIGHT")
		put(w.TabTitleBG, "TOP", 0, -30); w.TabTitleBG:SetSize(10, 18)
		put(w.TabLimitBG, "TOP", 0, -370); w.TabLimitBG:SetSize(10, 18)
		w.TabTitle, w.LimitLabel = put(words(w), "CENTER", w.TabTitleBG, "CENTER", 0, 1), put(words(w, "", GOLD, 10), "CENTER", w.TabLimitBG, "CENTER", 0, 1)
		w.ErrorMessage = put(words(w, "Your guild has no bank."), "TOP", 0, -216)
		w.Portrait = put(atlas(w, "Icon2", "BACKGROUND", 40, 40), "TOPLEFT", 7, -5)
		local e = put(child(w, "Frame", nil, 700, 80), "TOP", -70, 59)
		w.Emblem = e
		named(e, "Left", "EmblemBorder"); named(e, "Right", "EmblemBorder")
		for i, part in ipairs({ "Background", "Border", "" }) do
			local layer = i == 1 and "BACKGROUND" or "BORDER"
			local ul = named(e, part .. "UL", i == 1 and "Icon3" or nil, layer, 40, 40)
			if i == 1 then put(ul, "TOP", e, "TOP", 56, -19) else put(ul, "TOPLEFT", e.BackgroundUL, "TOPLEFT") end
			put(named(e, part .. "UR", i == 1 and "Icon3" or nil, layer, 40, 40), "LEFT", ul, "RIGHT")
			put(named(e, part .. "BL", i == 1 and "Icon3" or nil, layer, 40, 20), "TOP", ul, "BOTTOM")
			put(named(e, part .. "BR", i == 1 and "Icon3" or nil, layer, 40, 20), "LEFT", e[part .. "BL"], "RIGHT")
		end
		w.Columns = {}
		for i = 1, 7 do
			local c = child(w, "Frame", nil, 100, 311)
			if i == 1 then put(c, "TOPLEFT", 18, -59) else put(c, "TOPLEFT", w.Columns[i - 1], "TOPRIGHT", 3, 0) end
			named(c, "Background", "Slots", "BACKGROUND")
			c.Buttons = {}
			for n = 1, 14 do c.Buttons[n] = slot(c, n) end
			w.Columns[i], w["Column" .. i] = c, c
		end
		local foot = between(child(w), 1, -403, -4, 2)
		atlas(foot, "ThinGoldEdge")
		w.MoneyFrameBG = foot
		foot.LimitLabel = put(words(foot, "Available:", GOLD, 10), "BOTTOMLEFT", w, "BOTTOMLEFT", 8, 6)
		foot.UnlimitedLabel = put(words(foot, "Unlimited", WHITE, 10), "LEFT", foot.LimitLabel, "RIGHT", 5, 0)
		w.MoneyFrame = put(money(w, "GuildBankMoneyFrame"), "BOTTOMRIGHT", -2, 6)
		w.WithdrawMoneyFrame = put(money(w), "LEFT", foot.LimitLabel, "RIGHT", 13, 0)
		w.WithdrawMoneyFrame:Hide()
		w.DepositButton = put(button(w, nil, "Deposit", 100, 21), "BOTTOMRIGHT", -8, 30)
		w.WithdrawButton = put(button(w, nil, "Withdraw", 100, 21), "RIGHT", w.DepositButton, "LEFT", 3, 0)
		w.Tabs, w.BankTabs = {}, {}
		for i, text in ipairs({ "Bank", "Log", "Money Log", "Info" }) do
			local t = button(w, "GuildBankFrameTab" .. i, text, 80, 32)
			for _, key in ipairs({ "LeftActive", "MiddleActive", "RightActive" }) do named(t, key, "TabActive"); t[key]:Hide() end
			t.Text = t.words
			w.Tabs[i] = i == 1 and put(t, "BOTTOMLEFT", 7, -30) or put(t, "LEFT", w.Tabs[i - 1], "RIGHT", 3, 0)
		end
		for i = 1, 8 do
			local t = child(w, "Frame", "GuildBankTab" .. i, 42, 50)
			if i == 1 then put(t, "TOPLEFT", w, "TOPRIGHT", -1, -17) else put(t, "TOPLEFT", w.BankTabs[i - 1], "BOTTOMLEFT") end
			atlas(t, "SkillLineTab", "BACKGROUND", 64, 64)
			t.Button = put(press(t, nil, 36, 34, "CheckButton"), "TOPLEFT", 2, -8)
			t.Button.IconTexture = named(t.Button, "IconTexture", "Icon" .. (i % 5 + 1), "BORDER")
			named(t.Button, "SearchOverlay", "Black"); t.Button.SearchOverlay:Hide()
			t.Button.NormalTexture = t.Button:GetNormalTexture()
			w.BankTabs[i] = t
		end
		local buy = put(child(w, "Frame", nil, 20, 20), "TOP", 0, -194)
		w.BuyInfo = buy
		buy.TabText = put(words(buy, "Do you wish to purchase a tab for the guild vault?", WHITE), "TOP")
		buy.PurchasedText = put(words(buy, "2 of 6 purchased", WHITE, 10), "TOP", buy.TabText, "BOTTOM", 0, -2)
		local cost = put(global("GuildBankFrameTabCost", words(buy, "Cost:")), "TOP", -93, -38)
		put(money(buy, "GuildBankFrameTabCostMoneyFrame"), "LEFT", cost, "RIGHT", 10, 0)
		buy.PurchaseButton = put(button(buy, nil, "Purchase", 124, 21), "LEFT", env.GuildBankFrameTabCostMoneyFrame, "RIGHT", 12, 0)
		local log = put(child(w, "Frame", nil, 10, 10), "TOPLEFT")
		w.Log, log.MessageFrame = log, put(child(log, "Frame", nil, 688, 304), "TOPLEFT", 24, -64)
		local line = put(words(log.MessageFrame, "Kaelin deposited Linen Cloth x 20 ( 3 hours ago )", WHITE, 14), "TOPLEFT")
		log.MessageFrame.SetFontObject = function(_, font) line:SetFont(font:GetFont()); line:SetTextColor(unpack(font.painted)) end
		log.ScrollBar = bar(log, log.MessageFrame, 6)
		local info = put(child(w, "Frame", nil, 10, 10), "TOPLEFT", 32, -74)
		w.Info = info
		info.SaveButton = put(button(info, nil, "Save Changes", 120, 22), "BOTTOMLEFT", w, "BOTTOMLEFT", 20, 31)
		info.ScrollFrame = put(child(info, "ScrollFrame", nil, 691, 306), "TOPLEFT", -9, 12)
		info.ScrollFrame.ScrollBar = bar(info.ScrollFrame, info.ScrollFrame, 4)
		local edit = child(info.ScrollFrame, "EditBox", "GuildBankTabInfoEditBox", 690, 218)
		edit.font, edit.fontSize = "Fonts\\FRIZQT__.TTF", 12
		edit:SetText("Herbs and ore for the raid.")
		put(edit, "TOPLEFT")
		info.ScrollFrame.EditBox = edit
		put(search(w, "GuildItemSearchBox", 130, 20), "TOPRIGHT", -15, -36)

		function w:Update()
			local bank = self.mode == "bank"
			self.Log:SetShown(self.mode == "log"); self.Info:SetShown(self.mode == "tabinfo"); self.BuyInfo:SetShown(self.mode == "buy"); self.ErrorMessage:Hide()
			for c, column in ipairs(self.Columns) do
				column:SetShown(bank)
				for i, b in ipairs(column.Buttons) do
					local full = bank and (c * 14 + i) % 4 ~= 0
					b.icon:SetShown(full); b.icon:SetTexture(full and "Icon" .. (i % 5 + 1) or nil)
					b.Count:SetText(full and i % 3 == 0 and "20" or ""); b.IconBorder:SetShown(full and i % 5 == 0)
					b.IconBorder:SetVertexColor(0.12, 1, 0)
				end
			end
			self:UpdateTabs()
		end
		function w:UpdateTabs()
			for i, t in ipairs(self.BankTabs) do t:SetShown(i <= self.count); t.Button:SetChecked(i == 1 and self.mode ~= "buy") end
			self.TabTitle:SetText(self.mode == "bank" and "Consumables  (Full access)" or "Consumables Log")
			self.TabTitleBG:SetWidth(self.TabTitle:GetWidth() + 20)
			self.LimitLabel:SetText("Remaining Daily Withdrawals for Consumables: 20 Stacks"); self.LimitLabel:SetShown(self.mode == "bank" or self.mode == "log")
			put(self.TabLimitBG, "TOP", self, "TOP", 6, -378)
		end
		w.mode, w.count = "bank", 3
		-- The game places it beside the bank and its tabs each time it shows.
		client.iconNaming(w, "GuildBankPopupFrame", "Enter Tab Name (Max 16 Characters):"):SetScript("OnShow", function(self) put(self, "TOPLEFT", w, "TOPRIGHT", 38, 9) end)
		loaded("Blizzard_GuildBankUI", from)
	end
	function client:guildBankNaming() self:guildBank(); env.GuildBankPopupFrame:Show(); return env.GuildBankPopupFrame end
	function client:guildBank(mode, count)
		if not env.GuildBankFrame then loadBank() end
		local w = env.GuildBankFrame
		w.mode, w.count = mode or "bank", count or 3
		w:Update()
		local open = ({ bank = 1, buy = 1, log = 2, tabinfo = 4 })[w.mode]
		for i, t in ipairs(w.Tabs) do env[i == open and "PanelTemplates_SelectTab" or "PanelTemplates_DeselectTab"](t) end
		w:Show()
		self:settle()
		return w
	end

	-- ------------------------------------------------------------- calendar
	local function header(window, text)
		local h = put(child(window, "Frame", nil, 200, 39), "TOP", 0, 11)
		for _, key in ipairs({ "LeftBG", "RightBG", "CenterBG" }) do named(h, key, "UI-Frame-DiamondMetal-Header") end
		h.Text = put(words(h, text), "TOP", 0, -13)
		window.Header = h
	end
	local function region(parent, name, picture, layer, width, height, ...)
		local t = global(name, atlas(parent, picture, layer, width, height))
		if ... then put(t, ...) end
		return t
	end
	local function label(parent, name, text, color, size, ...) local f = global(name, words(parent, text, color, size)); if ... then put(f, ...) end; return f end
	local function day(w, i)
		local name = "CalendarDayButton" .. i
		local b = press(w, name, 91, 91)
		function b:GetID() return i end
		if i == 1 then put(b, "TOPLEFT", env.CalendarWeekday1Background, "BOTTOMLEFT") elseif i % 7 == 1 then put(b, "TOPLEFT", env["CalendarDayButton" .. i - 7], "BOTTOMLEFT") else put(b, "TOPLEFT", env["CalendarDayButton" .. i - 1], "TOPRIGHT") end
		b:GetNormalTexture():SetTexture("CalendarBackground"); b:GetHighlightTexture():SetTexture("Highlights"); b:GetHighlightTexture():SetAlpha(0.5)
		region(b, name .. "EventTexture", nil, "BORDER"):Hide(); region(b, name .. "EventBackgroundTexture", "CalendarEventBackground"):Hide(); region(b, name .. "PendingInviteTexture", "EventNotification", "OVERLAY"):Hide()
		local over = child(b, "Frame", name .. "OverlayFrame"); over:SetAllPoints(b); over:Hide()
		region(over, name .. "OverlayFrameTexture", nil, "BACKGROUND")
		local date = put(child(b, "Frame", name .. "DateFrame", 23, 18), "TOPLEFT", 5, -5)
		region(date, name .. "DateFrameBackground", "DateBackgrounds", "BORDER"):Hide()
		label(date, name .. "DateFrameDate", "", WHITE)
		local more = put(press(b, name .. "MoreEventsButton", 15, 11), "TOPRIGHT", -5, -7)
		more:GetNormalTexture():SetTexture("MoreArrow"); more:Hide()
		local veil = put(child(b, "Frame", name .. "DarkFrame", 91, 91), "CENTER"); veil:SetFrameLevel(b:GetFrameLevel() + 2); veil:Hide()
		region(veil, name .. "DarkFrameTop", "CalendarShadows", "OVERLAY"); region(veil, name .. "DarkFrameBottom", "CalendarShadows", "OVERLAY")
		for n = 1, 4 do
			local e = press(b, name .. "EventButton" .. n, 83, 12)
			e:GetNormalTexture():SetTexture(nil)
			if n == 1 then put(e, "BOTTOMLEFT", 4, 3) else put(e, "BOTTOMLEFT", env[name .. "EventButton" .. n - 1], "TOPLEFT", 0, 3) end
			e.black = region(e, name .. "EventButton" .. n .. "Black", "EventHighlight"); e.black:Hide()
			for t = 1, 2 do local f = label(e, name .. "EventButton" .. n .. "Text" .. t, "", t == 1 and GOLD or WHITE, 10, "TOPLEFT"); f:SetSize(83, 12); f:SetJustifyH("LEFT"); f:SetWordWrap(false) end
			e:Hide()
		end
	end
	local function eventWindow(name, width, height, text, close, dialog)
		local w = child(env.CalendarFrame, "Frame", name, width, height)
		put(w, "TOPLEFT", env.CalendarFrame, "TOPRIGHT", 0, -24)
		w:SetFrameLevel(20); w:Hide()
		w.Border = child(w); w.Border:SetAllPoints(w); w.Border:SetFrameLevel(20); atlas(w.Border, "DialogBorderDark", "BACKGROUND")
		header(w, text)
		if close then put(press(w, close, 24, 24), "TOPRIGHT", -7, -7) end
		if not dialog then
			local veil = between(child(w, "Frame", name .. "ModalOverlay"), 10, -10, -10, 10); veil:Hide()
			atlas(veil, "Black", "BACKGROUND"):SetAlpha(0.5)
		end
		return w
	end
	local function scrolling(parent, l, t, width, height, text, color)
		local s = put(child(parent, "Frame", nil, width, height), "TOPLEFT", l, t)
		s.ScrollBox = child(s); s.ScrollBox:SetAllPoints(s)
		local box = child(s.ScrollBox); box:SetAllPoints(s)
		s.ScrollBox.FontStringContainer = box
		box.FontString = put(words(box, text, color, 12), "TOPLEFT"); box.FontString:SetWidth(width); box.FontString:SetJustifyH("LEFT")
		return s
	end
	local function invites(section, name, y, height)
		local l = edges(put(child(section, "Frame", name, 294, height), "TOP", 0, y))
		list(l, 8, -8, -20, 8, 4)
		for i, key in ipairs({ "Name", "Class", "Status" }) do
			local b = put(press(l, name .. key .. "SortButton", 45, 14), "BOTTOMLEFT", l, "TOPLEFT", 8 + (i - 1) * 100, 0)
			b:GetNormalTexture():SetTexture(nil); b:SetText(key)
			region(b, name .. key .. "SortButtonDirection", "MoreArrow", "BACKGROUND", 15, 11, "LEFT", b, "RIGHT")
			env[name .. key .. "SortButtonDirection"]:SetShown(i == 1)
		end
		return l
	end
	local function invited(box)
		local b = press(box, nil, 260, 14)
		b:GetNormalTexture():SetTexture(nil)
		put(named(b, "ModIcon", "Leader", "BORDER", 14, 14), "LEFT"); put(named(b, "PartyIcon", "ReadyCheck", "BORDER", 14, 14), "LEFT"); b.PartyIcon:Hide()
		b.Name, b.Class, b.Status = put(words(b, "", GOLD, 10), "LEFT", b.PartyIcon, "RIGHT"), put(words(b, "", GOLD, 10), "LEFT", 110, 0), put(words(b, "Accepted", { 0.1, 1, 0.1 }, 10), "RIGHT")
		return b
	end
	local function choice(box)
		local b = press(box, nil, 235, 16)
		b:GetNormalTexture():SetTexture(nil)
		put(named(b, "Icon", "Icon2", "BORDER", 16, 16), "LEFT")
		b.Title, b.Time = put(words(b, "Raid night"), "LEFT", b.Icon, "RIGHT"), put(words(b, "20:00", WHITE), "RIGHT")
		return b
	end
	local function waitFrame(section, name)
		local f = between(child(section, "Frame", name .. "RetrievingFrame"), 12, -64, -12, 10); f:Hide()
		atlas(f, "Black", "BACKGROUND"); words(f, "Retrieving invite list")
	end
	local function framed(b, name) region(b, name .. "Border", "UI-Button-Borders", "BACKGROUND"); return b end

	local function eventWindows()
		local w = eventWindow("CalendarViewHolidayFrame", 320, 320, "Midsummer Fire Festival", "CalendarViewHolidayCloseButton")
		w.Texture = between(atlas(w, "Icon1", "BORDER"), 12, -13, -11, 11, w); w.Texture:SetAlpha(0.4)
		w.ScrollingFont = scrolling(w, 15, -30, 270, 278, "Bonfires burn in every city.", WHITE)
		w = eventWindow("CalendarViewRaidFrame", 320, 150, "Molten Core", "CalendarViewRaidCloseButton")
		w.ScrollingFont = scrolling(w, 15, -30, 270, 108, "Your lock ends at 08:00.", WHITE)

		w = eventWindow("CalendarViewEventFrame", 320, 500, "Event Invitation", "CalendarViewEventCloseButton")
		local head = put(child(w, "Button", nil, 320, 100), "TOPLEFT")
		w.HeaderFrame = head
		local last = region(head, "CalendarViewEventIcon", "Icon4", "BORDER", 60, 60, "TOPLEFT", 16, -26)
		for i, line in ipairs({ { "Title", "Molten Core" }, { "CommunityName", "Keepers of the Vale" }, { "TypeName", "Raid" }, { "CreatorName", "Created by Kaelin" }, { "DateLabel", "Friday, 19 June" }, { "TimeLabel", "20:00" } }) do
			local f = label(head, "CalendarViewEvent" .. line[1], line[2], i > 4 and WHITE or GOLD, i == 1 and 12 or 10)
			if i == 1 then put(f, "TOPLEFT", last, "TOPRIGHT", 2, 0) else put(f, "TOPLEFT", last, "BOTTOMLEFT") end
			if i < 5 then f:SetSize(220, 12); f:SetJustifyH("LEFT") end
			last = f
		end
		local text = edges(put(child(w, "Frame", "CalendarViewEventDescriptionContainer", 287, 65), "TOPLEFT", 16, -95))
		text.ScrollingFont = scrolling(text, 8, -6, 250, 54, "Bring fire resistance.", GOLD)
		text.ScrollBar = put(bar(text, text, -16), "TOPRIGHT", -8, -3); text.ScrollBar:SetPoint("BOTTOMRIGHT", -8, 3)
		local section = put(child(w, "Frame", "CalendarViewEventInviteListSection", 320, 320), "TOPLEFT", 0, -170)
		region(section, "CalendarViewEventDivider", "Divider", "BORDER", 303, 16, "TOPLEFT", 10, -50)
		for _, b in ipairs({ { "Accept", "TOPRIGHT", -10, 4 }, { "Tentative", "TOPLEFT", 10, 4 }, { "Decline", "TOPRIGHT", -10, -26 }, { "Remove", "TOPLEFT", 10, -26 } }) do
			local made = put(button(section, "CalendarViewEvent" .. b[1] .. "Button", b[1], 128), b[2], section, "TOP", b[3], b[4])
			if b[1] ~= "Remove" then made.flashTexture = atlas(made, "ButtonGlow", "OVERLAY"); made.flashTexture:Hide() end
		end
		invites(section, "CalendarViewEventInviteList", -80, 230)
		waitFrame(section, "CalendarViewEventFrame")

		w = eventWindow("CalendarCreateEventFrame", 320, 580, "Create Event", "CalendarCreateEventCloseButton")
		region(w, "CalendarCreateEventIcon", "Icon4", "BORDER", 50, 50, "TOPLEFT", 16, -26)
		region(w, "CalendarCreateEventFrameButtonBackground", "UI-Button-Borders")
		label(w, "CalendarCreateEventCreatorName", "Created by Kaelin", GOLD, 10, "TOPLEFT", env.CalendarCreateEventIcon, "TOPRIGHT", 5, 0)
		label(w, "CalendarCreateEventDateLabel", "Friday, 19 June", WHITE, 10, "TOPLEFT", env.CalendarCreateEventCreatorName, "BOTTOMLEFT")
		put(field(w, "CalendarCreateEventTitleEdit", 120, 20), "TOPLEFT", 25, -84):SetText("Raid night")
		for _, d in ipairs({ { "EventTypeDropdown", 100, 190, -82, "Raid" }, { "HourDropdown", 52, 20, -114, "8" }, { "MinuteDropdown", 52, 0, 0, "00", "HourDropdown" }, { "AMPMDropdown", 57, 0, 0, "PM", "MinuteDropdown" }, { "DifficultyOptionDropdown", 110, 190, -114, "Normal" }, { "CommunityDropdown", 208, 82, -50, "Guild" } }) do
			w[d[1]] = put(M.dropdown(w, d[5]), "TOPLEFT", d[3], d[4]); w[d[1]]:SetWidth(d[2])
			if d[6] then put(w[d[1]], "LEFT", w[d[6]], "RIGHT", 5, 0) end
		end
		w.CommunityDropdown:Hide()
		section = put(child(w, "Frame", "CalendarCreateEventInviteListSection", 320, 330), "TOPLEFT", 0, -210)
		region(section, "CalendarCreateEventDivider", "Divider", "BORDER", 303, 16, "TOPLEFT", 10, -20)
		put(check(section, "CalendarCreateEventAutoApproveCheck", nil, "Auto-approve"), "TOPLEFT", 20, 0); put(check(section, "CalendarCreateEventLockEventCheck", nil, "Lock event"), "TOPRIGHT", -95, 0)
		local l = invites(section, "CalendarCreateEventInviteList", -50, 250)
		local edit = put(field(section, "CalendarCreateEventInviteEdit", 192, 20), "TOPLEFT", l, "BOTTOMLEFT", 6, -3)
		edit:SetText("Player name")
		local ask = put(button(section, "CalendarCreateEventInviteButton", "Invite", 90), "TOPLEFT", edit, "TOPRIGHT", 0, 1); ask:SetPoint("TOPRIGHT", l, "BOTTOMRIGHT", 0, 1)
		text = edges(put(child(w, "Frame", "CalendarCreateEventDescriptionContainer", 287, 65), "TOPLEFT", 16, -146))
		text.ScrollBar = put(bar(text, text, -16), "TOPRIGHT", -8, -4); text.ScrollBar:SetPoint("BOTTOMRIGHT", -8, 4)
		framed(put(button(w, "CalendarCreateEventMassInviteButton", "Mass Invite", 106), "BOTTOMLEFT", 12, 12), "CalendarCreateEventMassInviteButton")
		framed(put(button(w, "CalendarCreateEventRaidInviteButton", "Invite Members", 120), "BOTTOMLEFT", 12, 12), "CalendarCreateEventRaidInviteButton"):Hide()
		framed(put(button(w, "CalendarCreateEventCreateButton", "Create", 95), "BOTTOMRIGHT", -11, 12), "CalendarCreateEventCreateButton")
		waitFrame(section, "CalendarCreateEventFrame")

		w = eventWindow("CalendarMassInviteFrame", 320, 210, "Mass Invite", "CalendarMassInviteCloseButton")
		put(words(w, "Invite members by level and rank.", WHITE, 10), "TOP", 0, -76)
		label(w, "CalendarMassInviteLevelText", "Level", GOLD, 10, "TOPLEFT", 46, -103); label(w, "CalendarMassInviteFrameLevelDivider", "-", GOLD, 10, "TOPLEFT", 84, -127); label(w, "CalendarMassInviteRankText", "Lowest rank", GOLD, 10, "TOPLEFT", 170, -103)
		w.CommunityDropdown, w.RankDropdown = put(M.dropdown(w, "Guild"), "TOP", 0, -30), put(M.dropdown(w, "Member"), "TOPLEFT", 149, -120)
		w.CommunityDropdown:SetWidth(228); w.RankDropdown:SetWidth(122)
		put(field(w, "CalendarMassInviteMinLevelEdit", 25, 20), "TOPLEFT", 50, -122); put(field(w, "CalendarMassInviteMaxLevelEdit", 25, 20), "TOPLEFT", 97, -122)
		put(button(w, "CalendarMassInviteAcceptButton", "Accept", 95), "TOP", 0, -160)

		w = eventWindow("CalendarEventPickerFrame", 290, 226, "Events", nil, true)
		region(w, "CalendarEventPickerFrameButtonBackground", "UI-Button-Borders")
		list(w, 20, -26, -35, 37, 9)
		framed(put(button(w, "CalendarEventPickerCloseButton", "Close", 95), "BOTTOMRIGHT", -11, 12), "CalendarEventPickerCloseButton")
		w = eventWindow("CalendarTexturePickerFrame", 290, 286, "Choose a dungeon", nil, true)
		list(w, 20, -26, -31, 36, 5)
		framed(put(button(w, "CalendarTexturePickerCancelButton", "Cancel", 95), "BOTTOMRIGHT", -11, 12), "CalendarTexturePickerCancelButton")
		framed(put(button(w, "CalendarTexturePickerAcceptButton", "Accept", 95), "RIGHT", env.CalendarTexturePickerCancelButton, "LEFT", -3, 0), "CalendarTexturePickerAcceptButton")

		local box = child(env.CalendarFrame, "Frame", "CalendarClassButtonContainer", 24, 535)
		box:SetFrameLevel(22); box:Hide()
		for i = 1, 9 do
			local b = press(box, "CalendarClassButton" .. i, 20, 20)
			if i == 1 then put(b, "TOPLEFT") else put(b, "TOPLEFT", env["CalendarClassButton" .. i - 1], "BOTTOMLEFT", 0, -12) end
			b:GetNormalTexture():SetTexture("Icon" .. (i % 5 + 1)); atlas(b, "SkillLineTab", "BACKGROUND", 36, 36)
			b.class = ({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" })[i]
			label(b, "CalendarClassButton" .. i .. "Count", tostring(i), WHITE, 12, "BOTTOMRIGHT", 2, 0)
		end
		local total = put(child(box, "Button", "CalendarClassTotalsButton", 20, 10), "TOPLEFT", env.CalendarClassButton9, "BOTTOMLEFT", 0, -12)
		for _, key in ipairs({ "Middle", "Top", "Bottom" }) do region(total, "CalendarClassTotalsButtonBackground" .. key, "SkillLineTab", "BACKGROUND", 26, 11) end
		label(total, "CalendarClassTotalsText", "45", { 0.1, 1, 0.1 }, 10, "CENTER")
	end

	local function loadCalendar()
		local from = #client.widgets + 1
		local w = child(env.UIParent, "Frame", "CalendarFrame", 659, 624)
		w:SetPoint("TOPLEFT", 15, -80); w:SetFrameLevel(10); w:Hide()
		for _, part in ipairs({ "TopLeft", "TopMiddle", "TopRight", "LeftTop", "RightTop", "BottomLeft", "BottomRight" }) do region(w, "CalendarFrame" .. part .. "Texture", "CalendarFrame", "BORDER") end
		local names = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
		for i = 1, 7 do
			local b = region(w, "CalendarWeekday" .. i .. "Background", "CalendarBackground", "BACKGROUND", 91, 28, "TOPLEFT", w, "TOPLEFT", 12 + (i - 1) * 91, -46)
			label(w, "CalendarWeekday" .. i .. "Name", names[i], { 1, 1, 0.604 }, 12, "CENTER", b, "CENTER")
		end
		region(w, "CalendarMonthBackground", "CalendarBackground", "OVERLAY", 142, 36, "TOP", -3, -1)
		label(w, "CalendarMonthName", "June", WHITE, 16, "CENTER", env.CalendarMonthBackground, "CENTER")
		region(w, "CalendarYearBackground", "CalendarBackground", nil, 47, 24, "TOP", env.CalendarMonthBackground, "BOTTOM", -2, 13)
		label(w, "CalendarYearName", "2026", GOLD, 10, "CENTER", env.CalendarYearBackground, "CENTER", 0, -1)
		region(w, "CalendarLastDayDarkTexture", "CalendarShadows", nil, 3, 3); region(w, "CalendarWeekdaySelectedTexture", "Highlights", nil, 85, 21)
		put(press(w, "CalendarPrevMonthButton", 32, 32), "RIGHT", env.CalendarMonthBackground, "LEFT", 0, -1); put(press(w, "CalendarNextMonthButton", 32, 32), "LEFT", env.CalendarMonthBackground, "RIGHT", 0, -1)
		local filter = put(M.dropdown(w, "Filter"), "TOPRIGHT", -27, -20)
		filter.Arrow:SetTexture(nil); filter.Arrow = nil; filter:SetSize(106, 18); put(filter.Text, "TOP")
		filter.ResetButton = put(press(filter, nil, 23, 23), "CENTER", filter, "TOPRIGHT", -3, 0); filter.ResetButton:Hide()
		w.FilterButton = filter
		put(press(w, "CalendarCloseButton", 24, 24), "TOPRIGHT", 1, -17)
		local today = put(child(w, "Frame", "CalendarTodayFrame", 145, 140), "CENTER"); today:Hide()
		region(today, "CalendarTodayTextureGlow", "CurrentDay", "OVERLAY", 112, 130); region(today, "CalendarTodayTexture", "CurrentDay", "BORDER", 145, 140)
		for i = 1, 42 do day(w, i) end
		local veil = between(child(w, "Frame", "CalendarFrameModalOverlay"), 0, 0, 0, 0, env.CalendarDayButton1); veil:SetPoint("BOTTOMRIGHT", env.CalendarDayButton42, "BOTTOMRIGHT"); veil:SetFrameLevel(30); veil:Hide()
		atlas(veil, "Black", "BACKGROUND")
		eventWindows()

		function env.CalendarFrame_SetSelectedDay(b)
			local last = w.selectedDayButton
			if last then last:UnlockHighlight(); last:GetHighlightTexture():SetAlpha(0.5) end
			b:LockHighlight(); b:GetHighlightTexture():SetAlpha(1); w.selectedDayButton = b
		end
		function env.CalendarFrame_SetToday(b) today:SetParent(b); put(today, "CENTER", b, "CENTER"); today:Show() end
		function env.CalendarFrame_UpdateDay(i, number, month, isSelected, _, isToday, darkTop)
			local name = "CalendarDayButton" .. i
			env[name .. "DateFrameDate"]:SetText(tostring(number)); env[name .. "DarkFrame"]:SetShown(darkTop ~= nil)
			env[name].monthOffset = month
			if isSelected then env.CalendarFrame_SetSelectedDay(env[name]) else env[name]:UnlockHighlight() end
			if isToday then env.CalendarFrame_SetToday(env[name]) end
		end
		loaded("Blizzard_Calendar", from)
	end
	-- month = { first = weekday of the first, count, today, selected, events = { [day] = { { text, color } } }, art = { [day] = icon } }
	function client:calendar(month)
		if not env.CalendarFrame then loadCalendar() end
		month = month or { first = 2, count = 30, today = 18, selected = 19, events = {}, art = {} }
		env.CalendarTodayFrame:Hide()
		for i = 1, 42 do
			local number, offset = i - month.first + 1, 0
			if number < 1 then number, offset = number + 31, -1 elseif number > month.count then number, offset = number - month.count, 1 end
			local mine, name = offset == 0, "CalendarDayButton" .. i
			env.CalendarFrame_UpdateDay(i, number, offset, mine and number == month.selected, false, mine and number == month.today, not mine and 1 or nil)
			local events, art = mine and month.events[number] or {}, mine and month.art[number]
			env[name .. "EventTexture"]:SetShown(art ~= nil and art ~= false); env[name .. "EventTexture"]:SetTexture(art or nil)
			env[name .. "EventBackgroundTexture"]:SetShown(#events > 0); env[name .. "MoreEventsButton"]:SetShown(#events > 4)
			for n = 1, 4 do
				local e = env[name .. "EventButton" .. n]
				e:SetShown(events[n] ~= nil)
				if events[n] then env[name .. "EventButton" .. n .. "Text1"]:SetText(events[n][1]); env[name .. "EventButton" .. n .. "Text1"]:SetTextColor(unpack(events[n][2])) end
			end
		end
		env.CalendarFrame:Show()
		self:settle()
		return env.CalendarFrame
	end
	function client:calendarWindow(name, count)
		if not env.CalendarFrame then self:calendar() end
		local w = env[name]
		local box = name == "CalendarViewEventFrame" and env.CalendarViewEventInviteList or name == "CalendarCreateEventFrame" and env.CalendarCreateEventInviteList or w.ScrollBox and w
		if box then
			local rows = {}
			for i = 1, count or 4 do
				rows[i] = box == w and { new = choice, fill = function(row) row.Title:SetText("Raid night " .. i) end }
					or { new = invited, fill = function(row) row.Name:SetText("Kaelin"); row.Name:SetTextColor(0.96, 0.55, 0.73); row.Class:SetText("Paladin"); row.Class:SetTextColor(0.96, 0.55, 0.73); row.ModIcon:SetShown(i == 1) end }
			end
			self:rows(box.ScrollBox, rows)
			if box ~= w then local c = env.CalendarClassButtonContainer; c:SetParent(w); put(c, "TOPLEFT", w, "TOPRIGHT", -4, -30); c:Show() end
		end
		w:Show()
		self:settle()
		return w, box and box.ScrollBox.rows
	end

	-- ------------------------------------------------------------- channels
	local from, seen = #client.widgets + 1, false
	local w = M.window("ChannelFrame", 402, 423)
	w.TitleContainer.TitleText:SetText("Chat Channels")
	w.Icon = put(atlas(w, "Icon5", "OVERLAY", 60, 60), "TOPLEFT", -5, 7)
	between(inset(w, "Inset"), 4, -60, -6, 26)
	w.NewButton, w.SettingsButton = put(button(w, nil, "Add", 80), "BOTTOMLEFT", 1, 4), put(button(w, nil, "Settings", 136), "BOTTOMRIGHT", -4, 4)
	local channels = child(w, "ScrollFrame", nil, 178, 1)
	w.ChannelList = channels
	put(channels, "TOPLEFT", 7, -67); channels:SetPoint("BOTTOMLEFT", 7, 28)
	channels.ScrollBar = bar(channels, channels, 3)
	channels.Child = put(child(channels, "Frame", nil, 175, 1), "TOPLEFT")
	between(inset(w, "LeftInset"), -5, 7, 0, -2, channels)
	local roster = child(w)
	w.ChannelRoster = roster
	put(roster, "TOPLEFT", w.LeftInset, "TOPRIGHT"); roster:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -26, 28)
	roster.ChannelName, roster.ChannelCount = words(roster, "General", GOLD, 10), words(roster, "", GOLD, 10)
	put(roster.ChannelName, "TOPLEFT", 2, 17); roster.ChannelName:SetJustifyH("LEFT")
	put(roster.ChannelCount, "LEFT", roster.ChannelName, "RIGHT")
	list(roster, 3, -3, -3, 3, 7)
	put(inset(w, "RightInset"), "TOPLEFT", roster, "TOPLEFT"); w.RightInset:SetSize(191, 300)
	-- There is no table of rows before the first Update, as in ChannelList.lua:31.
	local kept, selected = {}, nil
	local function channel(i, head)
		local b = press(channels.Child, nil, head and 173 or 175, head and 20 or 27)
		b.NormalTexture, b.HighlightTexture, b.Text = b:GetNormalTexture(), b:GetHighlightTexture(), b.words
		b.NormalTexture:SetAtlas("voicechat-channellist-row-background")
		put(b.Text, "LEFT", 6, 0); b.Text:SetPoint("RIGHT", -6, 0); b.Text:SetJustifyH("LEFT")
		if head then put(named(b, "Collapsed", "voicechat-channellist-category-minus", nil, 9, 9), "TOPRIGHT", -8, -6) end
		function b:SetIsSelectedChannel(on)
			self.HighlightTexture:SetAtlas(on and "voicechat-channellist-row-selected" or "voicechat-channellist-row-highlight")
			if on then self:LockHighlight() else self:UnlockHighlight() end
		end
		function b:Update() self.NormalTexture:SetAlpha(1); if not head then self:SetIsSelectedChannel(i == selected) end end
		return b
	end
	local LIST = { { "Channels", true }, { "1. General" }, { "2. Trade" }, { "4. LookingForGroup" }, { "Custom", true, true } }
	function channels:Update()
		self.buttons = {}
		for i, data in ipairs(LIST) do
			local b = kept[i] or channel(i, data[2])
			kept[i], self.buttons[i] = b, b
			b:SetText(data[1])
			put(b, "TOPLEFT", i == 1 and self.Child or self.buttons[i - 1], i == 1 and "TOPLEFT" or "BOTTOMLEFT", 0, i == 1 and 0 or -2)
			if data[2] then b.Collapsed:SetAtlas(data[3] and "voicechat-channellist-category-plus" or "voicechat-channellist-category-minus") end
			b:Update()
		end
	end
	function channels:GetSelectedChannelButton() return self.buttons and self.buttons[selected] end
	function channels:SetSelectedChannel(b) for i, row in ipairs(self.buttons) do if row == b then selected = i end end; for i, row in ipairs(self.buttons) do if not LIST[i][2] then row:SetIsSelectedChannel(row == b) end end end
	local function member(box)
		local b = press(box, nil, 160, 22)
		b.NormalTexture, b.HighlightTexture = b:GetNormalTexture(), b:GetHighlightTexture()
		b.Name = put(words(b, "Kaelin", { 0.96, 0.55, 0.73 }, 10), "LEFT", 8, 0)
		put(named(b, "Rank", "Leader", "BORDER", 12, 12), "LEFT", b.Name, "RIGHT")
		return b
	end
	function client:channels(which)
		selected = which or 2
		channels:Update()
		self:rows(roster.ScrollBox, { { new = member, fill = function() end }, { new = member, fill = function() end } })
		w:Show()
		self:settle()
		return w
	end
	local popup = child(env.UIParent, "Frame", "CreateChannelPopup", 212, 200)
	put(popup, "TOPLEFT", 460, -116); popup:SetFrameLevel(10); popup:Hide()
	header(popup, "New Channel")
	popup.BG = child(popup); popup.BG:SetAllPoints(popup); atlas(popup.BG, "DialogBorder")
	popup.Name, popup.Password = put(field(popup, nil, 170, 16), "TOPLEFT", 23, -60), nil
	popup.Password = put(field(popup, nil, 170, 16), "TOPLEFT", popup.Name, "BOTTOMLEFT", 0, -30)
	for key, text in pairs({ Name = "Channel Name", Password = "Password" }) do popup[key].Label = put(words(popup[key], text), "BOTTOMLEFT", popup[key], "TOPLEFT", 0, 5) end
	popup.CloseButton = put(press(popup, nil, 24, 24), "TOPRIGHT", -2, -2)
	popup.OKButton = put(button(popup, nil, "Okay", 96), "BOTTOMLEFT", 10, 12)
	popup.CancelButton = put(button(popup, nil, "Cancel", 96), "LEFT", popup.OKButton, "RIGHT", 1, 0)
	-- These two are dressed at login, before anyone has seen them.
	late(from, function() seen = seen or w:IsShown() or popup:IsShown(); return seen end)
	function client:newChannel() popup:Show(); self:settle(); return popup end

	-- ------------------------------------------------------------- ranks
	local function square(parent) local b = press(parent, nil, 26, 26); named(b, "icon", "Arrow"); return b end
	local function rank(page, i)
		local r = child(page, "Frame", "GuildControlUIRankOrderFrameRank" .. i, 295, 24)
		if i == 1 then put(r, "TOPRIGHT", -9, -10) else put(r, "TOP", env["GuildControlUIRankOrderFrameRank" .. i - 1], "BOTTOM", 0, -7) end
		r.nameBox = put(field(r, nil, 132, 32), "LEFT", 65, 0)
		r.deleteButton = put(square(r), "RIGHT"); r.downButton = put(square(r), "RIGHT", r.deleteButton, "LEFT", -16, 0); r.upButton = put(square(r), "RIGHT", r.downButton, "LEFT", -3, 0)
		r.rankLabel = put(words(r, "Rank " .. i .. ":"), "RIGHT", r.nameBox, "LEFT", -12, 0)
		return r
	end
	local function permission(parent, name, text) local c = check(parent, name, "text", text); c:SetSize(20, 20); c.text.fontSize = 10; c.text:SetTextColor(1, 1, 1); return c end
	local function bankTab(page, i)
		local t = child(page.inset.scrollFrame.Child, "Frame", "GuildControlBankTab" .. i, 268, 74)
		if i == 1 then put(t, "TOPLEFT") else put(t, "TOPLEFT", env["GuildControlBankTab" .. i - 1], "BOTTOMLEFT", 0, -4) end
		atlas(t, "Color", "BACKGROUND")
		local o, b = child(t), child(t)
		o:SetAllPoints(t); b:SetAllPoints(t); t.owned, t.buy = o, b
		o.tabIcon = put(atlas(o, "Icon" .. i, "OVERLAY", 20, 20), "TOPLEFT", 3, -3)
		o.tabName = put(words(o, "Consumables", GOLD, 10), "BOTTOMLEFT", o.tabIcon, "BOTTOMRIGHT", 4, 3); o.tabName:SetSize(120, 12); o.tabName:SetJustifyH("LEFT")
		o.viewCB = put(permission(o, nil, "View Tab"), "TOPRIGHT", -95, -3); o.depositCB = put(permission(o, nil, "Deposit Items"), "TOP", o.viewCB, "BOTTOM", 0, -3)
		o.editBox = put(field(o, nil, 80, 20), "BOTTOMLEFT", 15, 3)
		local l = put(words(o.editBox, "Withdraw stacks/day", WHITE, 10), "BOTTOMLEFT", o.editBox, "TOPLEFT", 0, 7); l:SetSize(150, 12); l:SetJustifyH("LEFT")
		b.text = put(words(b, "Purchase a tab?", WHITE), "TOP", 0, -15)
		b.money = put(money(b), "LEFT", 0, -10); b.button = put(button(b, nil, "Purchase", 124, 21), "LEFT", b.money, "RIGHT", 6, 0)
		return t
	end
	local function loadRanks()
		local from = #client.widgets + 1
		local g = child(env.UIParent, "Frame", "GuildControlUI", 338, 444)
		g:SetPoint("TOPLEFT", 16, -116); g:SetFrameLevel(10); g:Hide()
		atlas(g, "TranslucentFrame", "BACKGROUND"); region(g, "GuildControlUITopBg", "Rock", "BACKGROUND")
		label(g, "GuildControlUITitle", "Guild Control", GOLD, 12, "TOPLEFT", 24, -27)
		local line = put(child(g, "Frame", "GuildControlUIHbar", 320, 3), "TOPLEFT", 9, -54); atlas(line, "Bar")
		g.CloseButton = put(press(g, nil, 24, 24), "TOPRIGHT", -7, -7)
		g.dropdown = put(M.dropdown(g, "Guild Ranks"), "LEFT", env.GuildControlUITitle, "RIGHT", 10, 0); g.dropdown:SetWidth(159)
		local function page(key, name) local p = child(g, "Frame", name); put(p, "TOPLEFT", line, "BOTTOMLEFT", 5, -3); p:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", -12, 12); p:Hide(); g[key] = p; return p end
		local function choose(p, x, y, text) local d = put(M.dropdown(p, "Member"), "TOPLEFT", x, y); d:SetWidth(180); put(words(d, text), "RIGHT", d, "LEFT", -6, 2); return d end

		local order = page("orderFrame", "GuildControlUIRankOrderFrame")
		order.newButton, order.dupButton = put(button(order, nil, "Add Rank", 110), "BOTTOMLEFT", 7, 7), put(button(order, nil, "Copy", 110), "BOTTOMRIGHT", -7, 7)
		order.dupButton:Hide()
		rank(order, 1)

		local name = "GuildControlUIRankSettingsFrame"
		local perm = page("rankPermFrame", name)
		region(perm, name .. "OfficerBg", "Color", "BACKGROUND", 290, 160, "TOP", 0, -58); region(perm, name .. "RosterBg", "Color", "BACKGROUND", 290, 65, "TOP", env[name .. "OfficerBg"], "BOTTOM", 0, -6); region(perm, name .. "BankBg", "Color", "BACKGROUND", 290, 64, "TOP", env[name .. "RosterBg"], "BOTTOM", 0, -6)
		perm.OfficerPermissions = put(words(perm, "Access officer chat|nEdit notes|nEdit the message of the day"), "TOPLEFT", env[name .. "OfficerBg"], "TOPLEFT", 22, -20)
		perm.OfficerPermissions:SetWidth(288); perm.OfficerPermissions:SetJustifyH("LEFT")
		label(perm, name .. "BankLabel", "Guild Bank", GOLD, 12, "TOPLEFT", env[name .. "BankBg"], "TOPLEFT", 7, -7)
		perm.dropdown = choose(perm, 120, -6, "Select a rank:")
		perm.OfficerCheckbox = put(permission(perm, name .. "OfficerCheckbox", "Has officer privileges"), "TOPLEFT", env[name .. "OfficerBg"], "TOPLEFT", 0, -3)
		for _, c in ipairs({ { 5, "TOPLEFT", "RosterBg", "TOPLEFT", 7, -2 }, { 7, "TOPLEFT", "Checkbox5", "BOTTOMLEFT", 0, -1 }, { 6, "LEFT", "Checkbox5", "RIGHT", 128, 0 }, { 8, "TOPLEFT", "Checkbox6", "BOTTOMLEFT", 0, -1 }, { 2, "TOPLEFT", "Checkbox7", "BOTTOMLEFT", 0, -1 },
			{ 21, "LEFT", "Checkbox2", "RIGHT", 128, 0 }, { 15, "TOPLEFT", "BankLabel", "BOTTOMLEFT", 0, -3 }, { 19, "LEFT", "Checkbox15", "RIGHT", 128, 0 }, { 16, "TOPLEFT", "Checkbox15", "BOTTOMLEFT", 0, 1 }, { 18, "BOTTOMLEFT", "OfficerBg", "TOPLEFT", 0, 3 } }) do
			put(permission(perm, name .. "Checkbox" .. c[1], "Right " .. c[1]), c[2], env[name .. c[3]], c[4], c[5], c[6])
		end
		perm.goldBox = put(field(perm, nil, 60, 28), "LEFT", env[name .. "Checkbox16"], "RIGHT", 120, 0)
		put(words(perm.goldBox, "gold per day", GOLD, 10), "LEFT", perm.goldBox, "RIGHT", 4, 0)

		local bank = page("bankTabFrame", "GuildControlUIRankBankFrame")
		bank.dropdown = choose(bank, 120, -10, "Select a rank:")
		bank.inset = put(child(bank, "Frame", nil, 290, 310), "TOP", 0, -45); atlas(bank.inset, "InsetFrame2")
		local scroll = between(child(bank.inset, "ScrollFrame"), 8, -8, -24, 8)
		bank.inset.scrollFrame, scroll.ScrollBar, scroll.Child = scroll, bar(scroll, scroll, 8), put(child(scroll, "Frame", nil, 10, 10), "TOPLEFT")

		local discord = page("discordFrame", "GuildControlUIRankDiscordFrame")
		discord.serverDropdown, discord.channelDropdown = choose(discord, 117, -80, "Server:"), choose(discord, 117, -180, "Channel:")
		discord.channelButton = put(button(discord, nil, "Link Channel", 285), "TOPLEFT", 7, -210)
		discord.channelListTitle = put(words(discord, "Channels", WHITE), "TOPLEFT", 7, -160)

		function env.GuildControlUI_RankOrder_Update(self) for i = 1, self.count or 3 do local r = env["GuildControlUIRankOrderFrameRank" .. i] or rank(self, i); r.nameBox:SetText("Rank name " .. i); if i == 1 then r.deleteButton:Disable(); r.upButton:Disable(); r.downButton:Disable() end end end
		function env.GuildControlUI_RankPermissions_Update() local c = env[name .. "Checkbox18"]; c.text:SetFont("Fonts\\FRIZQT__.TTF", 10, ""); c.text:SetTextColor(unpack(GREY)); c.text.shadow = { 1, -1 }; c:Disable() end
		function env.GuildControlUI_BankTabPermissions_Update(self) for i = 1, 3 do local t = env["GuildControlBankTab" .. i] or bankTab(self, i); t.owned:SetShown(i < 3); t.buy:SetShown(i == 3) end end
		function env.GuildControlUI_Discord_Update() end
		-- The game keeps the functions as they are when it is loaded.
		local first = env.GuildControlUI_RankOrder_Update
		g:SetScript("OnEvent", function() first(order) end)
		loaded("Blizzard_GuildControlUI", from)
	end
	function client:ranks(page)
		if not env.GuildControlUI then loadRanks() end
		local g = env.GuildControlUI
		for key, fn in pairs({ orderFrame = "RankOrder", rankPermFrame = "RankPermissions", bankTabFrame = "BankTabPermissions", discordFrame = "Discord" }) do
			g[key]:SetShown(key == page)
			if key == page then env["GuildControlUI_" .. fn .. "_Update"](g[key]) end
		end
		g:Show()
		self:settle()
		return g
	end
end
