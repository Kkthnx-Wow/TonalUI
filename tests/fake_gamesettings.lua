-- The game's settings window, built like Blizzard_Settings_Shared and Blizzard_SettingsDefinitions_*.
-- client:settings(rows, categories): opens it with these rows, see "make" below for their kinds. Rows of
-- a kind are kept and filled again. quiet: the row never says whether it can be used. broken: our look of its box fails. client:openCategory(i): the player opens another category.
-- client:settingRow(i): the row that shows entry i. Needs the parts of fake_editmode.lua.
return function(Fake, client, env)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local text, FONTS, plain, red = client.fontOf, client.gameFonts, client.plainButton, client.redButton
	local GRAY, GOLD, WHITE = { 0.5, 0.5, 0.5 }, B.GOLD, B.WHITE
	local before = #client.widgets

	local function atlas(texture, name, width, height) texture:SetAtlas(name); if width then texture:SetSize(width, height) end end
	-- MinimalTabTemplate.
	local function tab(parent, says)
		local t = child(parent, "Button", nil, 100, 37)
		t.Left, t.Right, t.Middle = pic(t, "", "ARTWORK", 10, 20), pic(t, "", "ARTWORK", 10, 20), pic(t, "", "ARTWORK", 80, 20)
		at(t.Left, "BOTTOMLEFT"); at(t.Right, "BOTTOMRIGHT"); at(t.Middle, "BOTTOM")
		t.Text = text(t, "GameFontNormal", says)
		t.selected, t.over = false, false
		function t:UpdateAtlas() for _, key in ipairs({ "Left", "Right", "Middle" }) do self[key]:SetAtlas("Options_Tab_" .. (self.selected and "Active_" or "") .. key) end end
		function t:OnSelected(on)
			self:UpdateAtlas()
			self.Text:SetPoint("BOTTOM", 0, on and 6 or 4)
			self.Text:SetFontObject(FONTS[(on or self.over) and "GameFontHighlightSmall" or "GameFontNormalSmall"])
		end
		function t:SetSelected(on) if on ~= self.selected then self.selected = on; self:OnSelected(on) end end
		t:SetScript("OnEnter", function(self) self.over = true; self:UpdateAtlas(); if not self.selected then self.Text:SetFontObject(FONTS.GameFontHighlightSmall) end end)
		t:SetScript("OnLeave", function(self) self.over = false; self:UpdateAtlas(); if not self.selected then self.Text:SetFontObject(FONTS.GameFontNormalSmall) end end)
		t:SetWidth(t.Text:GetStringWidth() + 40)
		t:OnSelected(false)
		return t
	end

	local w = at(child(env.UIParent, "Frame", "SettingsPanel", 920, 724), "CENTER")
	w:SetFrameStrata("HIGH"); w:SetFrameLevel(10); w:Hide()
	at(pic(w, "Options_InnerFrame", "OVERLAY", 886, 624), "TOPLEFT", 17, -64)
	w.OutputText = at(text(w, "GameFontHighlight", ""), "BOTTOM", 0, 24)
	w.Bg = child(w); at(w.Bg, "TOPLEFT", 7, -18); at(w.Bg, "BOTTOMRIGHT", -3, 3); w.Bg:SetFrameLevel(0)
	for _, key in ipairs({ "BottomLeft", "BottomRight", "BottomEdge", "TopSection" }) do w.Bg[key] = pic(w.Bg, "uiframebackground") end
	w.NineSlice = child(w); w.NineSlice:SetAllPoints(w); pic(w.NineSlice, "Metal")
	w.NineSlice.Text = text(w.NineSlice, "GameFontNormal", "Options"); at(w.NineSlice.Text, "TOP", 0, -5)
	w.ClosePanelButton = at(plain(w, nil, 24, 24), "TOPRIGHT")
	w.GameTab = at(tab(w, "Game"), "TOPLEFT", 32, -27)
	w.AddOnsTab = at(tab(w, "AddOns"), "TOPLEFT", w.GameTab, "TOPRIGHT", 5, 0)
	w.CloseButton = at(red(w, "Close", 96), "BOTTOMRIGHT", -16, 16)
	w.ApplyButton = at(red(w, "Apply", 96), "RIGHT", w.CloseButton, "LEFT", -2, 0); w.ApplyButton:Hide()
	local list = child(w, nil, nil, 199, 569); w.CategoryList = list
	-- The game's XML names 178 for the lower corner, against the width, but its list stands at 18.
	at(list, "TOPLEFT", 18, -76); at(list, "BOTTOMLEFT", 18, 46)
	client.meterList(list, -50, 0, 0, 0); list.ScrollBox.pad = { 0, 50, 0, 2 }
	w.Container = child(w); at(w.Container, "TOPLEFT", list, "TOPRIGHT", 16, 0); at(w.Container, "BOTTOMRIGHT", -22, 47)
	w.Container.SettingsCanvas = child(w.Container); w.Container.SettingsCanvas:SetAllPoints(w.Container)
	local s = child(w.Container); s:SetAllPoints(w.Container); w.Container.SettingsList = s
	s.Header = child(s, nil, nil, 1, 50); at(s.Header, "TOPLEFT"); at(s.Header, "TOPRIGHT")
	s.Header.Title = at(text(s.Header, "GameFontHighlightHuge", "Controls"), "TOPLEFT", 7, -22)
	at(pic(s.Header, "Options_HorizontalDivider", "ARTWORK", 640, 2), "TOP", 0, -50)
	s.Header.DefaultsButton = at(red(s.Header, "Defaults", 96), "TOPRIGHT", -36, -16)
	s.Header.TutorialButton = at(client.helpButton(s.Header), "LEFT", s.Header.Title, "RIGHT"); s.Header.TutorialButton:Hide()
	client.meterList(s, 0, -52, -20, 0); s.ScrollBox.pad = { 0, 0, 0, 9 }
	local search = at(child(w, "EditBox", nil, 350, 22), "BOTTOMRIGHT", w.Container, "TOPRIGHT", 4, 20); w.SearchBox = search
	search.font, search.fontSize = "Fonts\\FRIZQT__.TTF", 12
	for _, key in ipairs({ "Left", "Middle", "Right", "searchIcon" }) do search[key] = pic(search, key) end
	search.Instructions = at(text(search, "GameFontHighlightSmall", "Search"), "LEFT", 16, 0)
	search.clearButton = at(plain(search, nil, 17, 17), "RIGHT", -3, 0); search.clearButton.Icon = pic(search.clearButton, "clear"); search.clearButton:Hide()

	-- What the game writes into its rows when it fills them.
	local function known(row, keys) for _, key in ipairs(keys) do if row[key] == nil then row[key] = false end end return row end

	-- ---------------------------------------------------------------- categories
	local open = 1
	local function head(box) local r = child(box, nil, nil, 175, 30); r.Background = pic(r, "", "ARTWORK", 175, 30); r.Label = at(text(r, "GameFontHighlightMedium"), "LEFT", 20, -1); return r end
	local function button(box)
		local r = child(box, "Button", nil, 175, 20)
		r.Toggle = at(plain(r, nil, 22, 22), "LEFT", 9, 0)
		r.Texture = at(pic(r, "", "BACKGROUND", 175, 20), "CENTER"); r.Texture:Hide()
		r.Label = text(r, "GameFontNormal"); at(r.Label, "LEFT", 36, 1); at(r.Label, "RIGHT", 0, 1)
		r.over, r.sub, r.index = false, false, 0
		function r:UpdateStateInternal(selected)
			self.Label:SetFontObject(FONTS[(selected or self.sub) and "GameFontHighlight" or "GameFontNormal"])
			if selected then self.Texture:SetAtlas("Options_List_Active"); self.Texture:Show()
			elseif self.over then self.Texture:SetAtlas("Options_List_Hover"); self.Texture:Show()
			else self.Texture:Hide() end
		end
		function r:SetExpanded(on)
			self.category.expanded = on
			self.Toggle:SetNormalTexture(on and "common-button-dropdown-open" or "common-button-dropdown-closed")
		end
		r:SetScript("OnEnter", function(self) self.over = true; self:UpdateStateInternal(self.index == open) end)
		r:SetScript("OnLeave", function(self) self.over = false; self:UpdateStateInternal(self.index == open) end)
		return r
	end
	local function categories(defs)
		local rows, n = {}, 0
		for i, def in ipairs(defs) do
			if def.head then rows[i] = { new = head, fill = function(r) r.Label:SetText(def.head); atlas(r.Background, "Options_CategoryHeader_1", 175, 30) end }
			else
				n = n + 1
				local index = n
				rows[i] = { new = button, fill = function(r)
					r.index, r.sub = index, def.sub or false
					r.Label:SetText(def[1]); r.Toggle:SetShown(def.open ~= nil)
					local category = { expanded = def.open or false }
					r.category, list.ScrollBox.data[i].data = category, { category = category }
					r:SetExpanded(category.expanded)
					r:UpdateStateInternal(index == open)
				end }
			end
		end
		client:rows(list.ScrollBox, rows)
	end

	-- ---------------------------------------------------------------- rows
	local function hover(owner, row) local h = pic(owner, "Color", "BACKGROUND"); h:SetColorTexture(1, 1, 1); h:SetAlpha(0.1); h:Hide(); h:ClearAllPoints(); at(h, "TOPLEFT", row, "TOPLEFT", -10, 0); at(h, "BOTTOMRIGHT", row, "BOTTOMRIGHT", -5, 0); owner.HoverBackground = h end
	local function element(box, height)
		local r = child(box, nil, nil, 280, height or 26)
		r.Text = text(r, "GameFontNormal"); r.Text:SetWordWrap(false)
		r.Tooltip = child(r); at(r.Tooltip, "TOPLEFT"); at(r.Tooltip, "BOTTOMRIGHT", r, "BOTTOM", -80, 0); hover(r.Tooltip, r)
		function r:DisplayEnabled(on) self.Text:SetTextColor(unpack(on and GOLD or GRAY)) end
		function r:Init(d)
			self.Text:SetFontObject(FONTS[d.sub and "GameFontNormalSmall" or "GameFontNormal"])
			self.Text:SetText(d[2]); self.Text:SetPoint("LEFT", d.sub and 52 or 37, 0); self.Text:SetPoint("RIGHT", self, "CENTER", -85, 0)
		end
		return r
	end
	local function box(r)
		local c = at(plain(r, nil, 30, 29, "CheckButton"), "LEFT", r, "CENTER", -80, 0)
		-- SettingsCheckboxTemplate has no light of its own, unlike the boxes of Edit Mode.
		local none = c:GetHighlightTexture()
		for i, part in ipairs(c.children) do if part == none then table.remove(c.children, i) break end end
		none:Hide()
		function c:GetHighlightTexture() return nil end
		hover(c, r); r.Checkbox = c
	end
	local function menu(r, x)
		local c = at(child(r, nil, nil, 223, 38), "LEFT", r, "CENTER", x or -48, 3); r.Control = c
		c.Dropdown = at(client.styled(c, "", true), "CENTER"); c.Dropdown:SetWidth(220)
		c.Label = at(text(c, "GameFontHighlight", ""), "RIGHT", c.Dropdown, "LEFT", -65, 0)
		for key, place in pairs({ IncrementButton = { "LEFT", c.Dropdown, "RIGHT", 4, 0 }, DecrementButton = { "RIGHT", c.Dropdown, "LEFT", -5, 0 } }) do
			local b = at(plain(c, nil, 26, 25), unpack(place)); b.Background, b.Icon = pic(b, "common-dropdown-c-button", "BACKGROUND"), pic(b, "common-icon", "OVERLAY", 10, 10); c[key] = b
		end
	end
	local make = {}
	function make.check(b) local r = element(b); box(r); function r:Fill(d) self.Checkbox:SetChecked(d.on or false); self.Checkbox:SetEnabled(not d.off); if d.broken then self.Checkbox.GetNormalTexture = function() error("broken") end end end return r end
	function make.slider(b)
		local r = element(b); r.SliderWithSteppers = at(client.steps(r, 250, 40), "LEFT", r, "CENTER", -80, 3)
		function r:Fill(d) self.SliderWithSteppers:Init(d.at, d.says); self.SliderWithSteppers:SetEnabled(not d.off) end
		return r
	end
	function make.menu(b) local r = element(b); menu(r); function r:Fill(d) self.Control.Dropdown.Text:SetText(d.says); self.Control.Dropdown:SetEnabled(not d.off); self.Control.DecrementButton:SetEnabled(false); self.Control.IncrementButton:SetEnabled(not d.off) end return r end
	-- SettingsCheckboxSliderControlTemplate.
	function make.both(b) local r = make.check(b); r.SliderWithSteppers = at(client.steps(r, 160, 40), "LEFT", r.Checkbox, "RIGHT", 0, 3); return r end
	-- SettingsLanguageTemplate: the name of the language is a picture on the menu.
	function make.language(b) local r = make.menu(b); r.Control.Dropdown.Language = at(pic(r.Control.Dropdown, "Language", "OVERLAY", 80, 16), "LEFT", 7, -3); return r end
	-- STTTemplate and the like: small words beside the box.
	function make.note(b) local r = make.check(b); r.SubTextContainer = child(r); r.SubTextContainer:SetAllPoints(r); r.SubTextContainer.SubText = at(text(r.SubTextContainer, "GameFontNormal", "Small words"), "LEFT", r.Checkbox, "RIGHT", 8, 0); return r end
	-- CustomBindingButtonTemplate.
	local function bind(parent)
		local b = plain(parent, nil, 180, 22)
		for _, k in ipairs({ "TopLeft", "TopRight", "BottomLeft", "BottomRight", "TopMiddle", "MiddleLeft", "MiddleRight", "BottomMiddle", "MiddleMiddle" }) do b[k] = pic(b, "UI-Silver-Button-Up", "BACKGROUND") end
		b.selectedHighlight = pic(b, "UI-Silver-Button-Select", "OVERLAY"); b.selectedHighlight:Hide()
		b:SetText("Left Alt")
		return b
	end
	client.bindButton = bind
	-- VoicePushToTalkTemplate and VoiceTestMicrophoneTemplate, on the page for sound.
	function make.talk(b) local r = element(b); r.PushToTalkKeybindButton = false; function r:Fill() if not self.PushToTalkKeybindButton then self.PushToTalkKeybindButton = at(bind(self), "LEFT", self, "CENTER", -80, 0); self.PushToTalkKeybindButton:SetWidth(140) end end return r end
	function make.microphone(b)
		local r = element(b)
		r.ToggleTest = at(red(r, "", 26, 21), "LEFT", r, "CENTER", -82, 0)
		r.ToggleTest.Texture = at(pic(r.ToggleTest, "VoiceChat-Play", "OVERLAY", 10, 10), "CENTER")
		r.VUMeter = at(child(r, nil, nil, 100, 25), "LEFT", r.ToggleTest, "RIGHT", 3, 0); pic(r.VUMeter, "TooltipBorder", "BORDER")
		r.VUMeter.Status = child(r.VUMeter); at(r.VUMeter.Status, "TOPLEFT", 6, -6); at(r.VUMeter.Status, "BOTTOMRIGHT", -6, 6); pic(r.VUMeter.Status, "Color"):SetVertexColor(0, 1, 0)
		function r:Fill() end
		return r
	end
	function make.button(b) local r = element(b); r.Button = at(red(r, "", 200), "LEFT", r, "CENTER", -40, 0); function r:Fill(d) self.Button:SetText(d.says); self.Button:SetEnabled(not d.off) end return r end
	function make.color(b)
		local r = element(b); local c = at(child(r, "Button", nil, 16, 16), "LEFT", r, "CENTER", -73, 0); r.ColorSwatch = c
		c.SwatchBg, c.InnerBorder, c.Color = at(pic(c, "Color", "BACKGROUND", 14, 14, -3), "CENTER"), at(pic(c, "Color", "BACKGROUND", 12, 12, -2), "CENTER"), at(pic(c, "Color", "BACKGROUND", 10, 10, -1), "CENTER")
		c.SwatchBg:SetVertexColor(1, 1, 1); c.InnerBorder:SetVertexColor(0, 0, 0)
		function c:SetColor(color) self.Color:SetVertexColor(unpack(color)) end
		c:SetScript("OnEnter", function(self) self.SwatchBg:SetVertexColor(unpack(GOLD)) end)
		function r:Fill(d) self.ColorSwatch:SetColor(d.color) end
		return r
	end
	function make.head(b) local r = child(b, nil, nil, 280, 45); r.Title = at(text(r, "GameFontHighlightLarge"), "TOPLEFT", 7, -16); function r:Fill(d) self.Title:SetText(d[2]) end return r end
	-- A result of a search: the name of a category that can be clicked.
	function make.found(b) local r = child(b, "Button", nil, 280, 45); r.MouseoverOverlay = pic(r, "Color", "BACKGROUND"); r.MouseoverOverlay:Hide(); r.Title = at(text(r, "GameFontNormalLarge"), "TOPLEFT", 16, -16); function r:Fill(d) self.Title:SetText(d[2]) end return r end
	function make.gone(b) local r = child(b, nil, nil, 280, 30); r.Text = at(text(r, "GameFontNormal"), "TOPLEFT", 37, 0); r.Text:SetTextColor(1, 0.13, 0.13); function r:Fill() self.Text:SetText("This AddOn has been disabled") end return r end
	local function key(parent)
		local r = child(parent, nil, nil, 560, 25)
		r.Label = at(text(r, "GameFontNormal"), "LEFT", 37, 0); r.Label:SetWidth(170)
		r.Highlight = pic(r, "Color", "BACKGROUND"); r.Highlight:Hide()
		r.Buttons = {}
		for i = 1, 2 do
			local b = plain(r, nil, 160, 22); r["Button" .. i], r.Buttons[i] = b, b
			for _, k in ipairs({ "TopLeft", "TopRight", "BottomLeft", "BottomRight", "TopMiddle", "MiddleLeft", "MiddleRight", "BottomMiddle", "MiddleMiddle" }) do b[k] = pic(b, "UI-Silver-Button-Up", "BACKGROUND") end
			b.SelectedHighlight = pic(b, "UI-Silver-Button-Select", "OVERLAY"); b.SelectedHighlight:Hide()
			function b:SetSelected(on) self.SelectedHighlight:SetShown(on); self:GetHighlightTexture():SetAlpha(on and 0 or 1) end
		end
		at(r.Button1, "LEFT", r, "CENTER", -80, 0); at(r.Button2, "LEFT", r.Button1, "RIGHT")
		r.CustomButton = false
		function r:Init(d)
			self.CustomButton = d.custom or false
			if d.custom then d.custom:SetParent(self); d.custom:ClearAllPoints(); d.custom:SetAllPoints(self.Button1) end
			self.Label:SetText(d[1])
			for i, b in ipairs(self.Buttons) do b:SetText(d[i + 1] or "Not Bound"); b:SetAlpha(d[i + 1] and 1 or 0.8); b:SetSelected(d.wait == i) end
		end
		return r
	end
	function make.key(b) local r = key(b); function r:Fill(d) self:Init(d[2]) end return r end
	function make.keys(b)
		local r = child(b, nil, nil, 280, 30)
		local h = child(r, "Button", nil, 1, 30); at(h, "TOPLEFT"); at(h, "TOPRIGHT", -20, 0); r.Button = h
		h.Left, h.Right = at(pic(h, "Options_ListExpand_Left", "BACKGROUND", 12, 26), "TOPLEFT"), at(pic(h, "", "BACKGROUND", 30, 26), "TOPRIGHT"); pic(h, "_Options_ListExpand_Middle", "BACKGROUND")
		h.Text = at(text(h, "GameFontNormal"), "LEFT", 21, 2)
		r.Controls, r.pool = {}, {}
		function r:EvaluateVisibility(open)
			for _, c in ipairs(self.Controls) do c:SetShown(open) end
			self.Button.Right:SetAtlas(open and "Options_ListExpand_Right_Expanded" or "Options_ListExpand_Right")
			self:SetHeight(open and 45 + 25 * #self.Controls + 20 or 30)
		end
		function r:Fill(d)
			self.Button.Text:SetText(d[2]); self.Controls = {}
			for i, k in ipairs(d.keys) do
				local first = #client.widgets
				local c = self.pool[i] or key(self); if not self.pool[i] then self.pool[i] = c; client:remember(first) end
				c:Init(k); self.Controls[i] = c
				c:ClearAllPoints(); at(c, "TOPLEFT", 0, -45 - 25 * (i - 1)); at(c, "TOPRIGHT", 0, -45 - 25 * (i - 1))
			end
			self:EvaluateVisibility(d.open or false)
		end
		return r
	end
	-- SettingsAdvancedQualitySectionTemplate.
	function make.quality(b)
		local r = child(b, nil, nil, 280, 170)
		at(text(r, "GameFontHighlightLarge", "Graphics Quality"), "TOPLEFT")
		r.NineSlice = child(r); at(r.NineSlice, "TOPLEFT", -12, -14); at(r.NineSlice, "BOTTOMRIGHT", -6, -16); pic(r.NineSlice, "OptionsFrame")
		r.RaidTab = at(tab(r, "Raid and Battleground"), "TOPRIGHT", -30, 10); r.BaseTab = at(tab(r, "Base Settings"), "TOPRIGHT", r.RaidTab, "TOPLEFT")
		r.BaseTab:SetSelected(true)
		for _, which in ipairs({ "BaseQualityControls", "RaidQualityControls" }) do
			local page = child(r); page:SetAllPoints(r); page.Controls = {}; r[which] = page
			local function line(y, says, x) local c = child(page, nil, nil, 1, 26); at(c, "TOPLEFT", 4, y); at(c, "TOPRIGHT", -16, y); c.Text = at(text(c, "GameFontNormal", says), "LEFT", x, 0); page.Controls[#page.Controls + 1] = c; return c end
			local wide = line(-35, "Graphics Quality", 40); wide.SliderWithSteppers = at(client.steps(wide, 550, 40), "CENTER", -10, -25)
			local shadow = line(-100, "Shadow Quality", 67); menu(shadow, -40)
			local view = line(-136, "View Distance", 67); view.SliderWithSteppers = at(client.steps(view, 250, 40), "LEFT", view, "CENTER", -80, 3)
			if which == "RaidQualityControls" then box(wide); page:Hide() end
		end
		function r:Fill(d)
			if d.broken then self.NineSlice = nil end
			for _, page in ipairs({ self.BaseQualityControls, self.RaidQualityControls }) do
				page.Controls[1].SliderWithSteppers:Init(0.6, "7"); page.Controls[2].Control.Dropdown.Text:SetText("High"); page.Controls[3].SliderWithSteppers:Init(1, "10")
			end
		end
		return r
	end
	-- A preview that shows game content, and a row that another addon made by itself.
	function make.preview(b) local r = child(b, nil, nil, 280, 60); r.NamePlate = child(r, "Button"); r.Border = pic(r, "options_frame_child", "BACKGROUND"); r.Preview = text(r, "GameFontHighlightSmall", "Preview"); function r:Fill() end return r end
	function make.foreign(b) local r = child(b, nil, nil, 280, 30); r.Text = "a text, not a label"; r.Title = 7; r.picture = pic(r, "Foreign"); function r:Fill() end return r end

	client:remember(before)

	-- ---------------------------------------------------------------- what a player does
	local shown, current = {}, {}
	function client:fillSettings(rows)
		local scroll, y, used = s.ScrollBox, 0, {}
		for _, kinds in pairs(shown) do for _, r in ipairs(kinds) do r:Hide() end end
		scroll.rows, scroll.data, current = {}, {}, {}
		for i, d in ipairs(rows) do
			local kind = d[1]
			shown[kind], used[kind] = shown[kind] or {}, (used[kind] or 0) + 1
			local first = #self.widgets
			local r = shown[kind][used[kind]] or make[kind](scroll)
			if not shown[kind][used[kind]] then shown[kind][used[kind]] = r; client:remember(first) end
			r:Show()
			r:ClearAllPoints(); at(r, "TOPLEFT", 0, -y); at(r, "TOPRIGHT", 0, -y)
			if r.Init and r.DisplayEnabled then r:Init(d) end
			r:Fill(d)
			if r.DisplayEnabled and not d.quiet then r:DisplayEnabled(not d.off) end
			scroll.rows[i], scroll.data[i], current[i] = r, d, r
			y = y + r:GetHeight() + 9
			for _, fn in ipairs(scroll.told) do fn(r, d) end
		end
		self:settle()
	end
	local kept
	function client:settings(rows, defs)
		kept = defs or kept or { { head = "Gameplay" }, { "Controls" }, { "Interface" }, { "Action Bars", open = true }, { "Bar 1", sub = true }, { "Combat" }, { head = "Accessibility" }, { "General" } }
		w.GameTab:SetSelected(true); w:Show()
		categories(kept)
		self:fillSettings(rows)
		return w
	end
	function client:openCategory(i)
		open = i
		for _, r in ipairs(list.ScrollBox.rows) do if r.UpdateStateInternal then r:UpdateStateInternal(r.index == open) end end
	end
	function client:settingRow(i) return current[i] end
	function client:categoryRow(i) return list.ScrollBox.rows[i] end
end
