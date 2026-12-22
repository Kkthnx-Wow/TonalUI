-- The game's tools, built like their XML: Blizzard_MacroUI with its icon window, Blizzard_AddOnList, Blizzard_TimeManager (Mainline) and
-- Blizzard_ColorPickerFrame (Mainline). client:macroWindow(list, open), client:macroNaming(), client:addonList(list), client:clock(time, set),
-- client:stopwatch(playing), client:colorPicker(alpha). The macros and the clock load when they are first opened, or at once with toolsLoaded.
return function(Fake, client, env, options)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets
	env.CREATE_MACROS, env.TIMEMANAGER_TITLE = "Create Macros", "Clock"

	local waiting, wait = { Blizzard_MacroUI = {}, Blizzard_TimeManager = {} }, env.EventUtil.ContinueOnAddOnLoaded
	local shown = { Blizzard_MacroUI = "MacroFrame", Blizzard_TimeManager = "TimeManagerFrame" }
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if not waiting[name] then return wait(name, fn) end
		if env[shown[name]] then fn() else table.insert(waiting[name], fn) end
	end
	local function loadOnce(name, build)
		if env[shown[name]] then return end
		local first = #client.widgets
		build()
		client:remember(first)
		for _, fn in ipairs(waiting[name]) do fn() end
	end
	local function atlas(frame, name, layer, width, height) local t = pic(frame, name, layer, width, height); t:SetAtlas(name); return t end
	local function icon(parent, name, width, height, kind) local b = client.windowButton(parent, name, width, height or width, kind); b:SetText(""); return b end
	local function own(w) w.TitleContainer.TitleText:SetText(""); w.PortraitContainer.portrait:SetTexture(nil) end
	-- UICheckButtonTemplate and MinimalCheckboxArtTemplate.
	local function check(parent, name, width, height)
		local c = icon(parent, name, width, height, "CheckButton")
		c:SetNormalAtlas("checkbox-minimal"); c:SetCheckedAtlas("checkmark-minimal"); c:SetChecked(false)
		return c
	end
	-- WowStyle1DropdownTemplate.
	local function dropdown(parent, text, width)
		local d = child(parent, "Button", nil, width, 25)
		d.Background, d.Arrow = atlas(d, "common-dropdown-textholder", "BACKGROUND"), at(atlas(d, "common-dropdown-a-button", nil, 24, 24), "RIGHT")
		d.Text = at(words(d, text, B.WHITE, 10), "LEFT", 9, 0)
		return d
	end
	-- InputBoxTemplate.
	local function input(parent, name, width, height)
		local e = child(parent, "EditBox", name, width, height)
		e.Left, e.Middle, e.Right = pic(e, "Common-Input-Border", "BACKGROUND"), pic(e, "Common-Input-Border", "BACKGROUND"), pic(e, "Common-Input-Border", "BACKGROUND")
		e:SetFont("Game", 12, "")
		return e
	end
	local function lay(box, buttons, stride, step)
		for i, b in ipairs(buttons) do b:ClearAllPoints(); at(b, "TOPLEFT", box, "TOPLEFT", 5 + (i - 1) % stride * step, -5 - math.floor((i - 1) / stride) * step) end
	end

	-- ---------------------------------------------------------------- macros
	local macros
	local function selector(parent, width, height)
		local s = child(parent, "Frame", nil, width, height)
		s:SetFrameStrata("HIGH"); s.ready = false
		client.meterList(s, 0, 0, -13, 0)
		s.ScrollBar:ClearAllPoints(); at(s.ScrollBar, "TOPRIGHT", 5, -5); at(s.ScrollBar, "BOTTOMRIGHT", 5, 5)
		s.ScrollBox.ForEachFrame = function(self, fn) assert(s.ready, "the list is not made yet"); for i, b in ipairs(self.rows) do fn(b, self.data[i]) end end
		s:SetScript("OnShow", function(self) if not self.ready then self.ready = true; self:Fill() end end)
		return s
	end
	local function pick(parent, name, named)
		local b = icon(parent, name, 36, 36, "CheckButton")
		for _, state in ipairs({ "Pushed", "Checked", "DisabledChecked" }) do b["Get" .. state .. "Texture"]():SetTexture(nil) end
		at(pic(b, "UI-EmptySlot-Disabled", "BACKGROUND", 45, 45), "CENTER", 0, -1)
		b.Icon = b:GetNormalTexture()
		b.SelectedTexture = pic(b, "CheckButtonHilight", "OVERLAY"); b.SelectedTexture:Hide()
		if named then b.Name = at(words(b, "", B.WHITE, 10), "BOTTOM", 0, 2); b.Name:SetSize(36, 10); b.Name.noWrap = true; b.Name:SetJustifyH("CENTER") end
		return b
	end
	local function buildMacros()
		local w = B.window("MacroFrame", 338, 424); own(w)
		env.MacroFramePortrait = at(pic(w, "MacroFrame-Icon", "OVERLAY", 58, 58), "TOPLEFT", -5, 5); env.MacroFramePortrait:SetVertexColor(0.6, 0.5, 0.4)
		at(words(w, env.CREATE_MACROS), "TOP", w, "TOP", 0, -5)
		env.MacroHorizontalBarLeft = at(pic(w, "HorizontalBar", "ARTWORK", 256, 16), "TOPLEFT", 2, -210); at(pic(w, "HorizontalBar", "ARTWORK", 75, 16), "LEFT", env.MacroHorizontalBarLeft, "RIGHT")
		local ground = at(pic(w, "UI-EmptySlot", "ARTWORK", 64, 64), "TOPLEFT", 5, -218); env.MacroFrameSelectedMacroBackground = ground
		at(words(w, "", B.GOLD, 16, "MacroFrameSelectedMacroName"), "TOPLEFT", ground, "TOPRIGHT", -4, -10); env.MacroFrameSelectedMacroName:SetSize(256, 16); env.MacroFrameSelectedMacroName:SetJustifyH("LEFT")
		at(words(w, "Enter Macro Commands:", B.WHITE, 10, "MacroFrameEnterMacroText"), "TOPLEFT", ground, "BOTTOMLEFT", 8, 3)
		at(words(w, "", B.WHITE, 10, "MacroFrameCharLimitText"), "BOTTOM", -15, 30); env.MacroFrameCharLimitText:SetHeight(10)
		w.SelectedMacroButton = at(pick(w, "MacroFrameSelectedMacroButton", true), "TOPLEFT", ground, "TOPLEFT", 14, -14); w.SelectedMacroButton:SetFrameStrata("HIGH")
		w.MacroSelector = at(selector(w, 319, 146), "TOPLEFT", 12, -66); w.MacroSelector.ScrollBar:SetPoint("TOPRIGHT", -14, -5); w.MacroSelector.ScrollBar:SetPoint("BOTTOMRIGHT", -14, 5)
		at(B.button(w, "MacroEditButton", "Change Name/Icon", 170), "TOPLEFT", ground, "TOPLEFT", 55, -30)
		local scroll = at(child(w, "ScrollFrame", "MacroFrameScrollFrame", 286, 85), "TOPLEFT", ground, "BOTTOMLEFT", 11, -13)
		scroll.ScrollBar = B.bar(scroll); at(scroll.ScrollBar, "TOPLEFT", scroll, "TOPRIGHT", 6, 0); at(scroll.ScrollBar, "BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, 0)
		local text = child(scroll, "EditBox", "MacroFrameText", 286, 85); scroll:SetScrollChild(text); text:SetFont("Game", 10, "")
		at(child(w, "Button", "MacroFrameTextButton", 286, 85), "TOPLEFT", text, "TOPLEFT")
		at(B.button(w, "MacroCancelButton", "Cancel", 80), "BOTTOMRIGHT", scroll, "TOPRIGHT", 25, 10); at(B.button(w, "MacroSaveButton", "Save", 80), "BOTTOM", env.MacroCancelButton, "TOP", 0, 15)
		local back = at(child(w, "Frame", "MacroFrameTextBackground", 322, 95), "TOPLEFT", 6, -289)
		back.NineSlice = child(back); back.NineSlice:SetAllPoints(back); pic(back.NineSlice, "Tooltip")
		at(B.tab(w, "MacroFrameTab1", "General Macros"), "TOPLEFT", 51, -28); at(B.tab(w, "MacroFrameTab2", "Seriane Specific Macros"), "LEFT", env.MacroFrameTab1, "RIGHT")
		env.MacroFrameTab1:SetWidth(115); env.MacroFrameTab2:SetWidth(140); env.MacroFrameTab2.Text:SetWidth(125); env.MacroFrameTab2.Text.noWrap = true
		at(B.button(w, "MacroDeleteButton", "Delete", 80), "BOTTOMLEFT", 4, 4); at(B.button(w, "MacroNewButton", "New", 80), "BOTTOMRIGHT", -82, 4); at(B.button(w, "MacroExitButton", "Exit", 80), "BOTTOMRIGHT", -5, 4)
		function w.MacroSelector:Fill()
			local box, made = self.ScrollBox, {}
			for i = 1, 18 do
				local macro = macros[i]
				made[i] = { new = function(host) return pick(host, nil, true) end, fill = function(b)
					b.Icon:SetTexture(macro and macro[2]); b.Name:SetText(macro and macro[1] or ""); b.SelectedTexture:SetShown(i == macros.open); b:SetEnabled(macro ~= nil)
				end }
			end
			client:rows(box, made); lay(box, box.rows, 6, 49)
		end

		client.iconNaming(w, "MacroPopupFrame", "Enter Macro Name (Max 16 Characters):"):SetFrameStrata("HIGH")
	end
	-- IconSelectorPopupFrameTemplate, also for the tabs of the guild bank.
	function client.iconNaming(w, name, text)
		local p = child(w, "Frame", name, 525, 495); p:SetFrameLevel(50); p:Hide(); at(p, "TOPLEFT", w, "TOPRIGHT", 0, 5)
		p.BG = atlas(p, "black", "BACKGROUND")
		local box = child(p); box:SetAllPoints(p); p.BorderBox = box; atlas(box, "macropopup-topleft", "BORDER")
		box.EditBoxHeaderText, box.IconSelectionText = at(words(box, text, B.WHITE, 10), "TOPLEFT", 24, -21), at(words(box, "Choose an Icon:", B.WHITE, 10), "TOPLEFT", 24, -79)
		box.IconSelectorEditBox = at(input(box, nil, 182, 20), "TOPLEFT", 29, -35)
		box.IconTypeDropdown = at(dropdown(box, "All Icons", 150), "TOPRIGHT", -44, -68)
		box.CancelButton, box.OkayButton = at(B.button(box, nil, "Cancel", 78), "BOTTOMRIGHT", -11, 13), B.button(box, nil, "Okay", 78); at(box.OkayButton, "RIGHT", box.CancelButton, "LEFT", -2, 0)
		local area = at(child(box, nil, nil, 275, 45), "TOPRIGHT", -13, -13); box.SelectedIconArea = area
		area.SelectedIconButton = at(pick(area), "TOPRIGHT", -4.5, -3.5); area.SelectedIconButton.Icon:SetTexture("Icon3"); area.SelectedIconButton.SelectedTexture = nil
		area.SelectedIconText = at(child(area, nil, nil, 100, 24), "TOPRIGHT", -46, -10.5)
		area.SelectedIconText.SelectedIconHeader = at(words(area.SelectedIconText, "Current Icon", nil, 10), "TOPRIGHT")
		p.IconSelector = at(selector(p, 494, 361), "TOPLEFT", 21, -97); p.IconSelector:SetFrameLevel(60)
		function p.IconSelector:Fill()
			local made = {}
			for i = 1, 70 do made[i] = { new = pick, fill = function(b) b.Icon:SetTexture("Icon" .. i % 7 + 1); b.SelectedTexture:SetShown(i == 3) end } end
			client:rows(self.ScrollBox, made); lay(self.ScrollBox, self.ScrollBox.rows, 10, 46)
		end
		return p
	end
	-- list: { { name, icon, body } }; open: which one is chosen.
	function client:macroWindow(list, open)
		macros = list; macros.open = open
		loadOnce("Blizzard_MacroUI", buildMacros)
		local w, now = env.MacroFrame, list[open]
		if w.MacroSelector.ready then w.MacroSelector:Fill() end
		w:Show()
		for _, part in ipairs({ env.MacroEditButton, env.MacroFrameCharLimitText, env.MacroFrameText, env.MacroFrameSelectedMacroName, env.MacroFrameSelectedMacroBackground, w.SelectedMacroButton }) do part:SetShown(now ~= nil) end
		if now then
			env.MacroFrameSelectedMacroName:SetText(now[1]); env.MacroFrameText:SetText(now[3]); w.SelectedMacroButton.Icon:SetTexture(now[2])
			env.MacroFrameCharLimitText:SetText(#now[3] .. "/255 Characters Used")
		end
		env.MacroDeleteButton:SetEnabled(now ~= nil)
		B.setTab({ env.MacroFrameTab1, env.MacroFrameTab2 }, 1)
		return w
	end
	function client:macroNaming() env.MacroPopupFrame:Show(); return env.MacroPopupFrame end

	-- ---------------------------------------------------------------- addons
	local list = B.window("AddonList", 600, 550)
	list:ClearAllPoints(); at(list, "CENTER", 0, 24); list:SetFrameStrata("HIGH"); list:SetTitle("AddOn List"); list.PortraitContainer.portrait:Hide()
	list.Dropdown = at(dropdown(list, "All", 140), "TOPLEFT", 12, -30)
	list.ForceLoad = at(check(list, nil, 30, 29), "TOP", -80, -27); at(words(list.ForceLoad, "Load out of date AddOns", B.GOLD, 10), "LEFT", 36, 0)
	local search = at(input(list, nil, 160, 22), "TOPRIGHT", -10, -31); list.SearchBox = search
	search.searchIcon, search.Instructions, search.clearButton = at(pic(search, "magnify", "OVERLAY", 10, 10), "LEFT", 1, -1), at(words(search, "Search", { 0.35, 0.35, 0.35 }), "LEFT", 16, 0), icon(search, nil, 17)
	search.clearButton.Icon = search.clearButton:GetNormalTexture(); search.clearButton:Hide()
	local speed = child(list, "Frame", nil, 550, 55); at(speed, "TOPLEFT", 25, -65); list.Performance = speed
	speed.Header = at(words(speed, "AddOn CPU Usage"), "TOPLEFT", 0, -8)
	speed.Current, speed.Average, speed.Peak = at(words(speed, "Current: 1.2%", B.WHITE), "TOPLEFT", 0, -26), at(words(speed, "Average: 1.0%", B.WHITE), "TOP", 0, -26), at(words(speed, "Peak: 4.7%", B.WHITE), "TOPRIGHT", 0, -26)
	speed.Divider = atlas(speed, "Options_HorizontalDivider", "ARTWORK")
	list.CancelButton, list.OkayButton = at(B.button(list, nil, "Cancel", 80), "BOTTOMRIGHT", -4, 4), B.button(list, nil, "Okay", 80); at(list.OkayButton, "TOPRIGHT", list.CancelButton, "TOPLEFT")
	list.EnableAllButton, list.DisableAllButton = at(B.button(list, nil, "Enable All", 120), "BOTTOMLEFT", 4, 4), B.button(list, nil, "Disable All", 120); at(list.DisableAllButton, "TOPLEFT", list.EnableAllButton, "TOPRIGHT")
	client.meterList(list, 7, -120, -34, 28)
	local function rowBase() local row = child(list.ScrollBox, "Button", nil, 520, 16); row.HighlightTexture = pic(row, "search-highlight", "HIGHLIGHT"); return row end
	local function category()
		local row = rowBase()
		local arrow = at(icon(row, nil, 10, 16), "LEFT", 13, 0); row.CollapseExpand = arrow
		function arrow:UpdateState() self:GetNormalTexture():SetRotation(self.treeNode:IsCollapsed() and 0 or -1.57) end
		row.Title = at(words(row, ""), "LEFT", arrow, "RIGHT", 8, 0); row.Title:SetSize(220, 12); row.Title.noWrap = true
		return row
	end
	local function entry()
		local row = rowBase()
		row.Title, row.Status, row.Reload = at(words(row, ""), "LEFT", 32, 0), at(words(row, "", B.GOLD, 10), "RIGHT"), at(words(row, "Requires reload", { 1, 0.1, 0.1 }), "RIGHT")
		row.Title:SetSize(300, 12); row.Title.noWrap = true; row.Reload:SetSize(220, 12)
		row.Enabled = at(check(row, nil, 24, 24), "LEFT", 5, 0)
		local tick = row.Enabled:GetCheckedTexture()
		function tick:IsDesaturated() return self.gray or false end
		row.LoadAddonButton = at(B.button(row, nil, "Load AddOn", 100), "LEFT", row.Title, "RIGHT", 70, 0); row.LoadAddonButton:Hide()
		return row
	end
	local COLORS = { loads = { 1, 0.78, 0 }, broken = { 1, 0.1, 0.1 }, off = { 0.5, 0.5, 0.5 } }
	-- list: names of groups, and { name, kind, status, on = "all" or "some", reload, lod }.
	function client:addonList(data)
		local made = {}
		for i, e in ipairs(data) do
			if type(e) == "string" then
				made[i] = { header = true, new = category, fill = function(row)
					row.CollapseExpand.treeNode = { IsCollapsed = function() return row.folded or false end }
					row.Title:SetText(e); row.CollapseExpand:UpdateState()
				end }
			else
				made[i] = { new = entry, fill = function(row)
					row.Title:SetText(e[1]); row.Title:SetTextColor(unpack(COLORS[e[2]])); row.Status:SetText(e[3] or "")
					row.Enabled:SetChecked(e.on ~= nil)
					local tick = row.Enabled:GetCheckedTexture()
					if e.on == "all" then tick:SetVertexColor(1, 1, 1) end
					if e.on then tick:SetDesaturated(e.on == "some") end
					row.LoadAddonButton:SetShown(e.lod or false); row.Status:SetShown(not e.lod and not e.reload); row.Reload:SetShown(e.reload or false)
				end }
			end
		end
		list:Show()
		client:rows(list.ScrollBox, made)
		return list
	end

	-- ---------------------------------------------------------------- colors
	local colors = at(child(env.UIParent, "Frame", "ColorPickerFrame", 388, 210), "CENTER"); colors:SetFrameStrata("DIALOG"); colors:SetFrameLevel(20); colors:Hide()
	colors.Border = child(colors); colors.Border:SetAllPoints(colors); colors.Border:SetFrameLevel(20); for _ = 1, 9 do pic(colors.Border, "DiamondMetal") end
	colors.Header = at(child(colors, nil, nil, 160, 39), "TOP", 0, 12)
	for _, key in ipairs({ "LeftBG", "RightBG", "CenterBG" }) do colors.Header[key] = atlas(colors.Header, "UI-Frame-DiamondMetal-Header") end
	colors.Header.Text = at(words(colors.Header, "Color Picker"), "TOP", 0, -14)
	colors.DragBar = child(colors); colors.DragBar:SetAllPoints(colors.Header)
	local inner = child(colors); inner:SetAllPoints(colors); colors.Content = inner
	inner.ColorPicker = at(child(inner, "Frame", nil, 255, 142), "TOPLEFT", 23, -30)
	local function data(width, height, r, g, b, ...) local t = at(pic(inner.ColorPicker, "Data", "ARTWORK", width, height), ...); t:SetVertexColor(r, g, b); return t end
	inner.ColorPicker.Wheel = data(128, 128, 0.7, 0.4, 0.5, "TOPLEFT", 0, -7)
	inner.ColorPicker.Value = data(32, 128, 0.8, 0.8, 0.8, "LEFT", inner.ColorPicker.Wheel, "RIGHT", 24, 0)
	inner.ColorPicker.Alpha = data(32, 128, 0.5, 0.6, 0.9, "LEFT", inner.ColorPicker.Value, "RIGHT", 24, 0)
	inner.ColorSwatchCurrent = at(pic(inner, "Color", "ARTWORK", 47, 25), "TOPLEFT", inner, "TOPRIGHT", -100, -37); inner.ColorSwatchOriginal = at(pic(inner, "Color", "ARTWORK", 47, 25), "TOPLEFT", inner.ColorSwatchCurrent, "BOTTOMLEFT")
	inner.ColorSwatchCurrent:SetVertexColor(0.3, 0.7, 0.9); inner.ColorSwatchOriginal:SetVertexColor(0.9, 0.6, 0.2)
	local hex = at(input(inner, nil, 73, 22), "BOTTOMRIGHT", -23, 44); inner.HexBox = hex
	hex.Hash, hex.Instructions = at(words(hex, "#", { 0.6, 0.6, 0.6 }, 16), "LEFT"), at(words(hex, "", { 0.35, 0.35, 0.35 }), "LEFT", 16, 0); hex:SetTextInsets(16, 0, 0, 0)
	colors.Footer = at(child(colors, nil, nil, 331, 25), "BOTTOM", 0, 12)
	colors.Footer.CancelButton, colors.Footer.OkayButton = at(B.button(colors.Footer, nil, "Cancel", 154), "BOTTOMRIGHT", -11.5, 0), B.button(colors.Footer, nil, "Okay", 154)
	at(colors.Footer.OkayButton, "RIGHT", colors.Footer.CancelButton, "LEFT")
	function client:colorPicker(alpha)
		colors:SetWidth(alpha and 388 or 331); inner.ColorPicker:SetWidth(alpha and 255 or 200)
		inner.ColorPicker.Alpha:SetShown(alpha or false)
		hex:SetText("4DB3E6"); colors:Show()
		return colors
	end
	client:remember(before)

	-- ----------------------------------------------------------------- clock
	local function buildClock()
		local w = B.window("TimeManagerFrame", 220, 240); own(w)
		w:ClearAllPoints(); at(w, "TOPRIGHT", -10, -190); w:SetFrameStrata("DIALOG")
		env.TimeManagerGlobe = at(pic(w, "GlobeIcon", "OVERLAY", 64, 64), "TOPLEFT", -6, 9)
		at(words(w, "", B.WHITE, 16, "TimeManagerFrameTicker"), "CENTER", env.TimeManagerGlobe, "CENTER", -2, 0)
		at(words(w, env.TIMEMANAGER_TITLE, B.WHITE), "TOP", w, "TOP", 15, -5)
		local watch = at(child(w, "Frame", "TimeManagerStopwatchFrame", 160, 60), "TOPRIGHT", 10, -12)
		at(words(watch, "Show Stopwatch", B.GOLD, 10, "TimeManagerStopwatchFrameText"), "RIGHT", -48, 0); env.TimeManagerStopwatchFrameText:SetJustifyH("RIGHT")
		local c = at(icon(watch, "TimeManagerStopwatchCheck", 28, 28, "CheckButton"), "RIGHT", -17, 1); c:GetNormalTexture():SetTexture("Icon2"); c:GetPushedTexture():SetTexture(nil); c:SetChecked(false)
		local alarm = at(child(w, "Frame", "TimeManagerAlarmTimeFrame", 145, 52), "TOPLEFT", 12, -65); w.AlarmTimeFrame = alarm
		at(words(alarm, "Alarm Time", B.GOLD, 10, "TimeManagerAlarmTimeLabel"), "TOPLEFT")
		alarm.HourDropdown, alarm.MinuteDropdown, alarm.AMPMDropdown = dropdown(alarm, "8", 56), dropdown(alarm, "30", 56), dropdown(alarm, "AM", 64)
		at(alarm.HourDropdown, "TOPLEFT", env.TimeManagerAlarmTimeLabel, "BOTTOMLEFT", 0, -4); at(alarm.MinuteDropdown, "LEFT", alarm.HourDropdown, "RIGHT", 5, 0); at(alarm.AMPMDropdown, "LEFT", alarm.MinuteDropdown, "RIGHT", 5, 0)
		local message = at(child(w, "Frame", "TimeManagerAlarmMessageFrame", 160, 40), "TOPLEFT", alarm.HourDropdown, "BOTTOMLEFT", 0, -5)
		at(words(message, "Alarm Message", B.GOLD, 10, "TimeManagerAlarmMessageLabel"), "TOPLEFT")
		at(input(message, "TimeManagerAlarmMessageEditBox", 190, 20), "TOPLEFT", env.TimeManagerAlarmMessageLabel, "BOTTOMLEFT", 4, -4)
		for _, e in ipairs({ { "TimeManagerAlarmEnabledButton", "Alarm Enabled" }, { "TimeManagerMilitaryTimeCheck", "24 Hour Mode", true }, { "TimeManagerLocalTimeCheck", "Use Local Time", true } }) do
			local b = check(w, e[1], 24, 24)
			b.Text = words(b, e[2], e[3] and B.WHITE or B.GOLD, 10, e[1] .. "Text")
			if e[3] then at(b.Text, "RIGHT", b, "RIGHT", -24, 0) else at(b.Text, "LEFT", b, "RIGHT", -2, 0) end
		end
		at(env.TimeManagerAlarmEnabledButton, "LEFT", 12, -45); at(env.TimeManagerMilitaryTimeCheck, "TOPLEFT", 185, -190); at(env.TimeManagerLocalTimeCheck, "TOPRIGHT", env.TimeManagerMilitaryTimeCheck, "BOTTOMRIGHT", 0, 6)

		local s = at(child(env.UIParent, "Frame", "StopwatchFrame", 132, 44), "TOPRIGHT", -250, -300); s:SetFrameStrata("DIALOG"); s:SetFrameLevel(20); s:Hide()
		env.StopwatchFrameBackgroundLeft = at(pic(s, "TimerBackground", "BACKGROUND", 122, 29), "BOTTOMLEFT"); at(pic(s, "TimerBackground", "BACKGROUND", 10, 29), "LEFT", env.StopwatchFrameBackgroundLeft, "RIGHT")
		local digits = at(child(s, "Frame", "StopwatchTicker", 100, 20), "BOTTOMRIGHT", -49, 3)
		for _, e in ipairs({ { "02", 0, "StopwatchTickerSecond" }, { ":", -22 }, { "14", -27, "StopwatchTickerMinute" }, { ":", -49 }, { "00", -54, "StopwatchTickerHour" } }) do at(words(digits, e[1], B.WHITE, 16, e[3]), "TOPRIGHT", e[2], 0) end
		local tab = at(child(s, "Frame", "StopwatchTabFrame", 126, 16), "TOP")
		for _, part in ipairs({ "Left", "Middle", "Right" }) do env["StopwatchTabFrame" .. part] = pic(tab, "ChatFrameTab", "BACKGROUND") end
		at(words(tab, "Stopwatch", B.GOLD, 10, "StopwatchTitle"), "TOP", 0, -3); at(icon(tab, "StopwatchCloseButton", 20), "TOPRIGHT", 1, 1)
		local reset, play = at(icon(s, "StopwatchResetButton", 24), "BOTTOMRIGHT", -2, 3), icon(s, "StopwatchPlayPauseButton", 24); at(play, "RIGHT", reset, "LEFT", 5, 0)
		play.playing = false
		-- Another picture comes with its own strength in the stand-in, to show that the game's art stays away.
		local function set(on) play.playing = on; play:GetNormalTexture():SetTexture(on and "PauseButton" or "NextPage"); play:GetNormalTexture():SetAlpha(1) end
		env.Stopwatch_Play, env.Stopwatch_Pause, env.Stopwatch_Clear = function() set(true) end, function() set(false) end, function() set(false) end
		env.Stopwatch_IsPlaying = function() return play.playing end
	end
	function client:clock(time)
		loadOnce("Blizzard_TimeManager", buildClock)
		env.TimeManagerFrameTicker:SetText(time or "8:14"); env.TimeManagerAlarmEnabledButton:SetChecked(true); env.TimeManagerStopwatchCheck:SetChecked(true)
		env.TimeManagerAlarmMessageEditBox:SetText("Raid starts soon")
		env.TimeManagerFrame:Show()
		return env.TimeManagerFrame
	end
	function client:stopwatch(playing)
		loadOnce("Blizzard_TimeManager", buildClock)
		env.StopwatchFrame:Show()
		env[playing and "Stopwatch_Play" or "Stopwatch_Pause"]()
		return env.StopwatchFrame
	end
	if options.toolsLoaded then macros = {}; loadOnce("Blizzard_MacroUI", buildMacros); loadOnce("Blizzard_TimeManager", buildClock) end
end
