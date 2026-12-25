-- The game's Edit Mode, built like Blizzard_EditMode/Shared, and the parts that fake_gamesettings.lua
-- shares with it: client.steps (a slider with steps), client.styled (a dropdown menu) and client.fontOf.
-- client:editMode(advanced): opens the window. client:selectPart(i): the player clicks a part.
-- client:ask(which): "new", "import", "delete" or "unsaved". client.selections: the boxes over the parts.
-- client:grown(): the frames that measure what lies on them, and got something of ours all the same.
return function(Fake, client, env)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local GRAY, GOLD, WHITE = { 0.5, 0.5, 0.5 }, B.GOLD, B.WHITE
	local FACE = "Fonts\\FRIZQT__.TTF"
	local before = #client.widgets

	-- The game's font objects, which its code names.
	local FONTS = { GameFontNormal = { FACE, 12, GOLD }, GameFontNormalSmall = { FACE, 10, GOLD }, GameFontNormalLarge = { FACE, 16, GOLD }, GameFontHighlight = { FACE, 12, WHITE }, GameFontHighlightSmall = { FACE, 10, WHITE },
		GameFontHighlightMedium = { FACE, 14, WHITE }, GameFontHighlightLarge = { FACE, 16, WHITE }, GameFontHighlightHuge = { FACE, 20, WHITE }, GameFontDisableMed2 = { FACE, 14, GRAY } }
	client.gameFonts = FONTS
	local function text(frame, font, says) return words(frame, says, FONTS[font][3], FONTS[font][2]) end
	client.fontOf = text

	-- Frames that measure their children and pictures, as LayoutFrame.lua does. ignore: what it leaves out.
	local measured = {}
	local function measure(frame) measured[frame] = #frame.children; return frame end
	function client:grown()
		local found = {}
		for frame, count in pairs(measured) do
			if #frame.children ~= count then found[#found + 1] = frame.frameName or frame.what or frame.kind end
		end
		return found
	end
	client.measure = measure

	local function plain(parent, name, width, height, kind)
		local b = client.windowButton(parent, name, width, height, kind)
		b.words:SetText("")
		return b
	end
	client.plainButton = plain
	local function border(parent)
		local b = child(parent); b:SetAllPoints(parent)
		b.Bg = pic(b, "DialogBG", "BACKGROUND"); b.TopEdge = pic(b, "DialogEdge", "BORDER")
		return b
	end
	local function red(parent, says, width, height) local b = B.button(parent, nil, says, width, height); return b end
	client.redButton = red

	-- MainHelpPlateButton. pulse: the game draws attention to it.
	function client.helpButton(parent)
		local b = child(parent, "Button", nil, 64, 64)
		b.I, b.Ring = at(pic(b, "help-i", "BACKGROUND", 46, 46), "CENTER"), at(pic(b, "TrackingBorder", "BORDER", 64, 64), "CENTER", 12, -13)
		b.BigIPulse, b.RingPulse = pic(b, "help-i", "OVERLAY", 46, 46), pic(b, "minimap-glow", "OVERLAY", 52, 52)
		b.BigIPulse:Hide(); b.RingPulse:Hide()
		at(pic(b, "ZoomButton-Highlight", "HIGHLIGHT", 46, 46), "CENTER", -1, 1)
		function b:pulse() for _, key in ipairs({ "BigIPulse", "RingPulse" }) do self[key]:Show(); self[key]:SetAlpha(0.75) end end
		return b
	end

	-- WowStyle1DropdownTemplate and WowStyle2DropdownTemplate: both color their words with their state.
	function client.styled(parent, says, second)
		local d = plain(parent, nil, 120, 25)
		d.Background, d.Arrow = pic(d, "common-dropdown", "BACKGROUND"), pic(d, "common-arrow", "OVERLAY", 18, 18)
		at(d.Arrow, "RIGHT")
		d.Text = text(d, second and "GameFontNormal" or "GameFontHighlight", says)
		d.Text:SetWordWrap(false)
		if second then at(d.Text, "LEFT", 13, 0); at(d.Text, "RIGHT", -13, 0); d.Text:SetJustifyH("CENTER") else at(d.Text, "TOPLEFT", 8, -8); at(d.Text, "TOPRIGHT", d.Arrow, "LEFT") end
		function d:OnButtonStateChanged()
			self.Text:SetTextColor(unpack(self:IsEnabled() and (second and GOLD or WHITE) or GRAY))
			self.Background:SetAtlas(self:IsEnabled() and "common-dropdown-c-button" or "common-dropdown-c-button-disabled")
		end
		for _, script in ipairs({ "OnEnable", "OnDisable", "OnEnter", "OnLeave" }) do d:SetScript(script, function(self) self:OnButtonStateChanged() end) end
		return d
	end

	-- MinimalSliderWithSteppersTemplate. share: how far the handle is, from 0 to 1.
	function client.steps(parent, width, height)
		local s = child(parent, nil, nil, width or 250, height or 40)
		s.Slider = child(s, "Slider"); at(s.Slider, "TOPLEFT", 19, 0); at(s.Slider, "BOTTOMRIGHT", -19, 0)
		for _, key in ipairs({ "Left", "Right", "Middle", "Thumb" }) do s.Slider[key] = pic(s.Slider, "Minimal_SliderBar_" .. key, "ARTWORK", 20, 19) end
		s.Back, s.Forward = at(child(s, "Button", nil, 11, 19), "RIGHT", s.Slider, "LEFT", -4, 0), at(child(s, "Button", nil, 9, 18), "LEFT", s.Slider, "RIGHT", 4, 0)
		pic(s.Back, "Minimal_SliderBar_Button_Left", "BACKGROUND"); pic(s.Forward, "Minimal_SliderBar_Button_Right", "BACKGROUND")
		for key, point in pairs({ LeftText = { "RIGHT", s.Slider, "LEFT", -25, 0 }, RightText = { "LEFT", s.Slider, "RIGHT", 25, 0 }, TopText = { "BOTTOM", s.Slider, "TOP", 0, -9 }, MinText = { "TOP", s.Slider, "BOTTOMLEFT", 0, 6 }, MaxText = { "TOP", s.Slider, "BOTTOMRIGHT", 0, 6 } }) do
			s[key] = at(text(s, "GameFontNormal"), unpack(point)); s[key]:Hide()
		end
		local function stepper(button, on)
			if button.enabled ~= on then
				button.enabled = on
				local fn = button.scripts[on and "OnEnable" or "OnDisable"]
				if fn then fn(button) end
			end
			button:SetAlpha(on and 1 or 0.5)
		end
		s.share = 0
		function s:Init(share, says)
			self.share = share
			local width = self.Slider:GetWidth() - self.Slider.Thumb:GetWidth()
			self.Slider.Thumb:ClearAllPoints(); self.Slider.Thumb:SetPoint("LEFT", share * width, 0)
			if says then self.RightText:SetText(says); self.RightText:Show() end
			stepper(self.Back, share > 0); stepper(self.Forward, share < 1)
		end
		function s:SetEnabled(on)
			self.Slider.Thumb:SetAlpha(on and 1 or 0.7)
			for _, key in ipairs({ "LeftText", "RightText", "TopText", "MinText", "MaxText" }) do self[key]:SetVertexColor(unpack(on and GOLD or GRAY)) end
			self.Slider.enabled = on
			stepper(self.Back, on and self.share > 0); stepper(self.Forward, on and self.share < 1)
		end
		return s
	end

	-- EditModeCheckButtonTemplate.
	local function check(parent, says, width, labelWidth)
		local c = child(parent, nil, nil, width or 230, 32)
		c.Button = at(plain(c, nil, 32, 32, "CheckButton"), "LEFT")
		c.Label = at(text(c, "GameFontHighlightMedium", says), "LEFT", c.Button, "RIGHT", 5, 0)
		c.Label:SetWordWrap(false); c.Label:SetWidth(labelWidth or (width or 230) - 37)
		c.usable = true
		function c:UpdateDisplay()
			self.Button:SetEnabled(self.usable)
			self.Label:SetFontObject(FONTS[self.usable and "GameFontHighlightMedium" or "GameFontDisableMed2"])
		end
		c:SetScript("OnShow", function(self) self:UpdateDisplay() end)
		return measure(c)
	end

	-- ---------------------------------------------------------------- the window
	local old = env.EditModeManagerFrame
	local w = at(child(env.UIParent, "Frame", "EditModeManagerFrame", 510, 600), "TOP", 0, -100)
	for key, value in pairs(old) do w[key] = value end
	w:SetFrameStrata("DIALOG"); w:SetFrameLevel(20); w:Hide()
	w.Title = at(text(w, "GameFontHighlightLarge", "HUD Edit Mode"), "TOP", 0, -15)
	w.LayoutLabel = at(text(w, "GameFontNormal", "Layout:"), "TOPLEFT", 25, -30); w.LayoutLabel:SetSize(96, 20)
	w.Border = border(w)
	w.Tutorial = at(client.helpButton(w), "TOPLEFT", -20, 20)
	w.CloseButton = at(plain(w, nil, 24, 24), "TOPRIGHT")
	w.LayoutDropdown = at(client.styled(w, "Modern (Preset)"), "TOPLEFT", 25, -52); w.LayoutDropdown:SetWidth(220)
	w.ShowGridCheckButton = at(check(w, "Show Grid", 130, 96), "TOPLEFT", 20, -85)
	w.GridSpacingSlider = at(child(w, nil, nil, 300, 32), "LEFT", w.ShowGridCheckButton, "RIGHT")
	w.GridSpacingSlider.Slider = at(client.steps(w.GridSpacingSlider, 300, 32), "LEFT")
	w.GridSpacingSlider.Slider:Init(0.4, "100")
	measure(w.GridSpacingSlider)
	w.EnableSnapCheckButton = at(check(w, "Snap To Elements"), "TOPLEFT", 20, -120)
	w.EnableAdvancedOptionsCheckButton = at(check(w, "Advanced Options"), "TOPLEFT", w, "TOP", 0, -120)

	local a = at(child(w, nil, nil, 470, 380), "TOP", 0, -160); w.AccountSettings = a
	local box = at(child(a, "ScrollFrame", nil, 470, 325), "TOP"); a.SettingsContainer = box
	box.ScrollBar = B.bar(box); at(box.ScrollBar, "TOPRIGHT", -7, -5); box.ScrollBar:SetHeight(315)
	at(box.ScrollBar.Track, "TOPLEFT"); at(box.ScrollBar.Track, "BOTTOMRIGHT"); at(box.ScrollBar.Track.Thumb, "TOP")
	box.ScrollChild = child(box, nil, nil, 450, 700); box:SetScrollChild(box.ScrollChild)
	box.BorderArt = child(box); at(box.BorderArt, "TOPLEFT", -16, 15); at(box.BorderArt, "BOTTOMRIGHT", 16, -15)
	box.BorderArt.Center = pic(box.BorderArt, "OptionsFrame-NineSlice-Center")
	-- The real one is clipped only where it scrolls.
	box.clips = false
	local scroll = box.ScrollChild
	scroll.BasicOptionsContainer = at(child(scroll, nil, nil, 450, 160), "TOPLEFT")
	local advanced = at(child(scroll, nil, nil, 450, 700), "TOPLEFT"); scroll.AdvancedOptionsContainer = advanced
	local y = 0
	a.settingsCheckButtons = {}
	local KINDS = { { "Frames", { { "TargetAndFocus", "Target and Focus", basic = true }, { "PetFrame", "Pet Frame" }, { "PartyFrames", "Party Frames", basic = true }, { "BossFrames", "Boss Frames", basic = true } } },
		{ "Combat", { { "CastBar", "Cast Bar", basic = true }, { "StanceBar", "Stance Bar" }, { "CooldownViewer", "Cooldown Manager", usable = false } } }, { "Misc", { { "HudTooltip", "HUD Tooltip" }, { "TimerBars", "Duration Bars" } } } }
	for _, kind in ipairs(KINDS) do
		local title = at(child(advanced, nil, nil, 225, 32), "TOPLEFT", 0, -y); advanced[kind[1] .. "Title"] = title
		title.Title = at(text(title, "GameFontNormalLarge", kind[1]), "LEFT", 5, 0)
		y = y + 32
		for i, def in ipairs(kind[2]) do
			local c = check(box, def[2], 225)
			c.usable, c.place, c.basic = def.usable ~= false, { ((i - 1) % 2) * 225, -y - math.floor((i - 1) / 2) * 32 }, def.basic
			c.Button:SetChecked(i % 2 == 1)
			box[def[1]], a.settingsCheckButtons[def[1]] = c, c
		end
		y = y + math.ceil(#kind[2] / 2) * 32
	end
	function a:LayoutSettings(all)
		local n = 0
		for _, kind in ipairs(KINDS) do
			for _, def in ipairs(kind[2]) do
				local c = self.settingsCheckButtons[def[1]]
				c:ClearAllPoints()
				c:SetParent(all and advanced or scroll.BasicOptionsContainer)
				if all then c:SetPoint("TOPLEFT", unpack(c.place)) elseif c.basic then c:SetPoint("TOPLEFT", (n % 2) * 225, -math.floor(n / 2) * 32); n = n + 1 end
				c:SetShown(all or c.basic or false)
			end
		end
		advanced:SetShown(all); scroll.BasicOptionsContainer:SetShown(not all)
	end
	a.Expander = at(child(a, nil, nil, 330, 45), "TOP", box, "BOTTOM", 0, 5)
	a.Expander.Divider = at(pic(a.Expander, "OnlineDivider", "ARTWORK", 330, 16), "TOP")
	a.Expander.Label = at(text(a.Expander, "GameFontHighlightMedium", "Collapse Options"), "TOP", a.Expander.Divider, "BOTTOM", 0, 5)
	function a:SetExpandedState(open)
		self.Expander.Label:SetText(open and "Collapse Options" or "Expand Options")
		self.SettingsContainer:SetShown(open)
		self.Expander:ClearAllPoints()
		self.Expander:SetPoint("TOP", self.SettingsContainer, open and "BOTTOM" or "TOP", 0, open and 5 or 0)
	end
	w.SaveChangesButton = at(red(w, "Save", 220, 28), "BOTTOMRIGHT", -15, 16)
	w.RevertAllChangesButton = at(red(w, "Revert All Changes", 220, 28), "BOTTOMLEFT", 15, 16)
	w.SaveChangesButton:SetEnabled(false)
	measure(a.Expander)

	-- ---------------------------------------------------------------- the boxes over the parts
	local PIECES = { "TopRightCorner", "TopLeftCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "Center" }
	-- NineSliceUtil.ApplyLayout makes a piece when it is missing.
	local function slice(frame, kit)
		for _, key in ipairs(PIECES) do
			frame[key] = frame[key] or pic(frame, kit)
			frame[key]:SetAtlas(kit .. "-NineSlice-" .. key); frame[key]:Show()
		end
	end
	w.registeredSystemFrames, client.selections = {}, {}
	function w:RegisterSystemFrame(part) self.registeredSystemFrames[#self.registeredSystemFrames + 1] = part end
	function client:addPart(name, width, height, x, y, both)
		local part = at(child(env.UIParent, nil, nil, width, height), "CENTER", x, y)
		local s = child(part); s:SetAllPoints(part); s:Hide(); part.Selection = s
		s:SetFrameLevel(1000)
		-- Each part has its own scale, and its settings can change it.
		function s:GetEffectiveScale() return part:GetScale() end
		function part:UpdateSystemSetting(_, scale) self:SetScale(scale) end
		s.MouseOverHighlight = child(s); s.MouseOverHighlight:SetAllPoints(s); s.MouseOverHighlight:SetAlpha(0.4); s.MouseOverHighlight:Hide()
		slice(s.MouseOverHighlight, "editmode-actionbar-highlight")
		for _, key in ipairs(both and { "HorizontalLabel", "VerticalLabel" } or { "Label" }) do s[key] = at(text(s, "GameFontHighlightLarge", ""), "CENTER"); s[key]:Hide() end
		function s:UpdateLabelVisibility()
			for _, key in ipairs({ "Label", "HorizontalLabel" }) do
				if self[key] then self[key]:SetFontObject(FONTS.GameFontHighlightLarge); self[key]:SetText(self.isSelected and name or "Click to edit"); self[key]:SetShown(self.isSelected or self.instructionsShown or false) end
			end
		end
		function s:ShowHighlighted() if self.textureShown ~= "highlight" then slice(self, "editmode-actionbar-highlight"); self.textureShown = "highlight" end self.isSelected = false; self:UpdateLabelVisibility(); self:Show() end
		function s:ShowSelected() if self.textureShown ~= "selected" then slice(self, "editmode-actionbar-selected"); self.textureShown = "selected" end self.isSelected = true; self:UpdateLabelVisibility(); self:Show() end
		s:SetScript("OnEnter", function(self) self.instructionsShown = true; self.MouseOverHighlight:Show(); self:UpdateLabelVisibility() end)
		s:SetScript("OnLeave", function(self) self.instructionsShown = false; self.MouseOverHighlight:Hide(); self:UpdateLabelVisibility() end)
		-- What the game writes itself while it runs.
		s.textureShown, s.isSelected, s.instructionsShown = "none", false, false
		for _, key in ipairs(PIECES) do s[key] = false end
		w:RegisterSystemFrame(part)
		client.selections[#client.selections + 1] = s
		return part
	end
	client:addPart("Player Frame", 232, 100, -560, -60, true)
	client:addPart("Cast Bar", 208, 40, 460, -200)
	client:addPart("Pet Bar", 330, 36, 430, -300, true)

	-- ---------------------------------------------------------------- the settings of one part
	local d = at(child(env.UIParent, "Frame", "EditModeSystemSettingsDialog", 420, 350), "TOPLEFT", 60, -180)
	d:SetFrameStrata("DIALOG"); d:SetFrameLevel(200); d:Hide()
	d.Title = at(text(d, "GameFontHighlightLarge", ""), "TOP", 0, -15)
	d.Border = border(d)
	d.CloseButton = at(plain(d, nil, 24, 24), "TOPRIGHT")
	d.Settings = at(child(d, nil, nil, 343, 1), "TOP", d.Title, "BOTTOM", 0, -12)
	d.Buttons = child(d, nil, nil, 330, 60)
	d.Buttons.RevertChangesButton = at(red(d.Buttons, "Revert Changes", 180, 28), "TOPLEFT")
	d.Buttons.Divider = at(pic(d.Buttons, "OnlineDivider", "ARTWORK", 330, 16), "TOPLEFT", 0, -30); d.Buttons.Divider:Hide()
	measure(d)
	local make, pools = {}, { dropdown = {}, slider = {}, check = {}, button = {} }
	function make.dropdown()
		local r = child(d.Settings, nil, nil, 330, 32); r.what = "dropdown row"
		r.Label = at(text(r, "GameFontHighlightMedium"), "LEFT"); r.Label:SetWidth(100)
		r.Dropdown = at(client.styled(r, ""), "LEFT", r.Label, "RIGHT", 5, 0); r.Dropdown:SetWidth(225)
		function r:SetupSetting(s) self.Label:SetText(s[2]); self.Dropdown.Text:SetText(s[3]) end
		return measure(r)
	end
	function make.slider()
		local r = child(d.Settings, nil, nil, 343, 32); r.what = "slider row"
		r.Label = at(text(r, "GameFontHighlightMedium"), "LEFT"); r.Label:SetWidth(100)
		r.Slider = at(client.steps(r, 200, 32), "LEFT", r.Label, "RIGHT", 5, 0)
		function r:SetupSetting(s) self.Label:SetText(s[2]); self.Slider:Init(s[3], s[4]) end
		return r
	end
	function make.check()
		local r = child(d.Settings, nil, nil, 332, 32); r.what = "check row"
		r.Button = at(plain(r, nil, 32, 32, "CheckButton"), "LEFT", -5, 0)
		r.Label = at(text(r, "GameFontHighlightMedium"), "LEFT", r.Button, "RIGHT", 5, 0); r.Label:SetWidth(300)
		function r:SetupSetting(s)
			self.Label:SetText(s[2]); self.Label:SetFontObject(FONTS[s.disabled and "GameFontDisableMed2" or "GameFontHighlightMedium"])
			self.Button:SetChecked(s[3]); self.Button:SetEnabled(not s.disabled)
		end
		return measure(r)
	end
	function make.button() local r = red(d.Buttons, "", 330, 28); function r:SetupSetting(s) self:SetText(s[2]) end return r end
	local function acquire(kind, used)
		used[kind] = (used[kind] or 0) + 1
		local first = #client.widgets
		local r = pools[kind][used[kind]] or make[kind]()
		if not pools[kind][used[kind]] then pools[kind][used[kind]] = r; client:remember(first) end
		r:ClearAllPoints(); r:Show()
		return r
	end
	local function release(kind) for _, r in ipairs(pools[kind]) do r:Hide() end end
	function d:UpdateSettings(part)
		release("dropdown"); release("slider"); release("check")
		local used, top = {}, 0
		for _, s in ipairs(part.settings) do
			local r = at(acquire(s[1], used), "TOPLEFT", 0, -top)
			r:SetupSetting(s); top = top + 34
		end
		self.Settings:SetHeight(top)
		self.Buttons:ClearAllPoints(); self.Buttons:SetPoint("TOPLEFT", self.Settings, "BOTTOMLEFT", 0, -12)
		self.high = 60 + top
		if measured[self.Settings] then measured[self.Settings] = #pools.dropdown + #pools.slider + #pools.check end
	end
	function d:UpdateExtraButtons(part)
		release("button")
		local used, top = {}, 48
		for _, s in ipairs(part.buttons or {}) do local r = at(acquire("button", used), "TOPLEFT", 0, -top); r:SetupSetting({ "button", s }); top = top + 30 end
		self.Buttons.Divider:SetShown(top > 48)
		measured[self.Buttons] = 2 + #pools.button
		self.high = self.high + (top > 48 and top or 30)
	end
	function d:UpdateDialog(part)
		self:UpdateSettings(part); self.Buttons.RevertChangesButton:SetEnabled(part.changed or false); self:UpdateExtraButtons(part)
		self:SetHeight(self.high + 20)
	end
	measured[d.Settings] = 0
	d.high = 0

	-- ---------------------------------------------------------------- its questions
	local function dialog(name, width, height, top)
		local q = at(child(env.UIParent, "Frame", name, width, height), "CENTER")
		q:SetFrameStrata("DIALOG"); q:SetFrameLevel(100); q:Hide()
		q.Title = at(text(q, "GameFontHighlight", ""), "TOP", 0, top); q.Title:SetWidth(width - 60); q.Title:SetJustifyH("CENTER")
		q.Border = border(q)
		return q
	end
	local function field(q)
		local e = child(q, "EditBox", nil, 260, 32)
		e.font, e.fontSize = FACE, 12
		e.Left, e.Middle, e.Right = pic(e, "search-left"), pic(e, "search-middle"), pic(e, "search-right")
		return e
	end
	local function named(q)
		q.LayoutNameEditBox = field(q)
		q.CharacterSpecificLayoutCheckButton = at(check(q, "Character Specific Layout", 260), "TOP", q.LayoutNameEditBox, "BOTTOM", 0, -2)
		q.AcceptButton, q.CancelButton = at(red(q, "Save", 130), "BOTTOMLEFT", 25, 25), at(red(q, "Cancel", 130), "BOTTOMRIGHT", -25, 25)
	end
	local layout = dialog("EditModeLayoutDialog", 320, 150, -20); named(layout); at(layout.LayoutNameEditBox, "TOP", 0, -40)
	local import = dialog("EditModeImportLayoutDialog", 320, 370, -20)
	import.EditBoxLabel, import.NameEditBoxLabel = at(text(import, "GameFontNormal", "Import Text:"), "TOPLEFT", 22, -40), at(text(import, "GameFontNormal", "New Layout Name:"), "TOPLEFT", 22, -250)
	local s = at(child(import, "ScrollFrame", nil, 270, 175), "TOP", 0, -60); import.ImportBox = s
	for _, key in ipairs({ "TopLeftTex", "TopRightTex", "TopTex", "BottomLeftTex", "BottomRightTex", "BottomTex", "LeftTex", "RightTex", "MiddleTex" }) do s[key] = pic(s, "Common-Input-Border") end
	s.CharCount = text(s, "GameFontHighlight", ""); s.CharCount:Hide()
	s.ScrollBar = B.bar(s); s.ScrollBar:Hide()
	s.EditBox = child(s, "EditBox", nil, 250, 170); s.EditBox.font, s.EditBox.fontSize = FACE, 10; s:SetScrollChild(s.EditBox)
	s.EditBox.Instructions = at(text(s.EditBox, "GameFontNormalSmall", "Paste layout text here"), "TOPLEFT"); s.EditBox.Instructions:SetTextColor(0.35, 0.35, 0.35)
	named(import); at(import.LayoutNameEditBox, "TOPLEFT", s, "BOTTOMLEFT", 0, -24)
	local unsaved = dialog("EditModeUnsavedChangesDialog", 450, 130, -25)
	unsaved.Title:SetText("You have unsaved changes. Are you sure you want to exit?")
	unsaved.SaveAndProceedButton, unsaved.ProceedButton, unsaved.CancelButton = at(red(unsaved, "Save and Exit", 160), "BOTTOMLEFT", 25, 25), at(red(unsaved, "Exit", 115), "BOTTOM", 22, 25), at(red(unsaved, "Cancel", 115), "BOTTOMRIGHT", -25, 25)

	measure(w)
	client:remember(before)

	-- ---------------------------------------------------------------- what a player does
	function client:editMode(all)
		self.editing = true
		for _, part in ipairs(w.registeredSystemFrames) do part.Selection:ShowHighlighted() end
		a:LayoutSettings(all or false); a:SetExpandedState(true)
		w:Show(); self:settle()
		return w
	end
	function client:selectPart(i, settings, buttons)
		local part = w.registeredSystemFrames[i]
		for _, other in ipairs(w.registeredSystemFrames) do if other ~= part then other.Selection:ShowHighlighted() end end
		part.Selection:ShowSelected()
		d.Title:SetText(part.Selection.Label and "Cast Bar" or "Player Frame")
		d:UpdateDialog({ settings = settings, buttons = buttons, changed = true })
		d:Show(); self:settle()
		return d
	end
	function client:ask(which)
		if which == "unsaved" then unsaved:Show() return unsaved end
		local q = which == "import" and import or layout
		q.Title:SetText(which == "import" and "Import Layout" or which == "delete" and "Are you sure you want to delete the layout \"Raid\"?" or "Name the New Layout")
		q.LayoutNameEditBox:SetShown(which ~= "delete"); q.CharacterSpecificLayoutCheckButton:SetShown(which ~= "delete")
		q:SetHeight(which == "import" and 370 or which == "delete" and 120 or 150)
		q:Show(); self:settle()
		return q
	end
end
