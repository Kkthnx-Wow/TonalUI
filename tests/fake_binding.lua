-- The game's windows for keys, built like Blizzard_QuickKeybind/QuickKeybind.xml and Blizzard_ClickBindingUI.xml.
-- client:quickKeybind(says), client:clickBinding(lines, lesson), which loads the second one as the game does.
-- lines: { { name, icon, button, modifiers, kind = 2 to 5, unbound } }, or a word for a heading.
return function(Fake, client, env, options)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets
	local GREEN = { 0.1, 1, 0.1 }
	local waiting, wait = nil, env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if name == "Blizzard_ClickBindingUI" then waiting = fn else wait(name, fn) end
	end
	local function check(parent, size, text, key)
		local c = client.windowButton(parent, nil, size, size, "CheckButton")
		c[key] = at(words(c, text, B.WHITE), "LEFT", c, "RIGHT")
		return c
	end

	-- ------------------------------------------------------------ QuickKeybind
	local q = at(child(env.UIParent, "Button", "QuickKeybindFrame", 450, 250), "CENTER", 0, 150)
	q:SetFrameStrata("DIALOG"); q:SetFrameLevel(20); q:Hide()
	q.BG = child(q); q.BG:SetAllPoints(q); pic(q.BG, "DialogBG", "BACKGROUND")
	q.Header = at(child(q, nil, nil, 200, 39), "TOP", 0, 12); pic(q.Header, "DialogHeader")
	q.Header.Text = at(words(q.Header, "Quick Keybind Mode"), "TOP", 0, -14)
	q.InstructionText = at(words(q, "You are in Quick Keybind Mode. Mouse over a button and press the desired key to set the binding for that button.", B.WHITE), "TOP", 0, -20); q.InstructionText:SetSize(400, 50)
	q.CancelDescriptionText = at(words(q, "Canceling will remove you from Quick Keybind Mode.", B.WHITE), "CENTER", q.InstructionText, "CENTER", 0, -50); q.CancelDescriptionText:SetSize(400, 50)
	q.OutputText = at(words(q, "", B.WHITE), "CENTER", q.CancelDescriptionText, "CENTER", 0, -50)
	for _, key in ipairs({ "InstructionText", "CancelDescriptionText" }) do q[key]:SetJustifyH("CENTER") end
	q.UseCharacterBindingsButton = at(check(q, 32, "Character Specific Key Bindings", "Text"), "CENTER", -82, -65)
	q.DefaultsButton = at(B.button(q, nil, "Reset To Default", 128), "CENTER", 0, -95)
	q.CancelButton = at(B.button(q, nil, "Cancel", 96), "BOTTOMLEFT", q.DefaultsButton, "BOTTOMRIGHT", 25, 0)
	q.OkayButton = at(B.button(q, nil, "Okay", 96), "BOTTOMRIGHT", q.DefaultsButton, "BOTTOMLEFT", -25, 0)
	function client:quickKeybind(says) q.OutputText:SetText(says or ""); q:Show(); return q end

	-- ------------------------------------------------------------ ClickBinding
	local function line(host)
		local l = child(host, "Button", nil, 450, 46)
		l.Background, l.Icon = pic(l, "ClickCastList-ButtonBackground", "BACKGROUND", 393, 46), at(pic(l, nil, "ARTWORK", 35, 35), "LEFT")
		l.Name = at(words(l), "LEFT", l.Icon, "RIGHT", 5, 7); l.BindingText = at(words(l, "", B.WHITE, 10), "LEFT", l.Name, "LEFT", 0, -15)
		for _, key in ipairs({ "Name", "BindingText" }) do l[key]:SetWidth(430); l[key]:SetJustifyH("LEFT") end
		l.NewOutline, l.IconHighlight = pic(l, "ClickCastList-ButtonNew", "OVERLAY", 393, 46), at(pic(l, "clickcast-highlight-binding", "OVERLAY", 39, 39), "CENTER", l.Icon, "CENTER")
		l.NewOutline:Hide(); l.IconHighlight:Hide()
		l.FrameHighlight, l.EmptySlotIconHighlight = pic(l, "ClickCastList-ButtonHighlight", "HIGHLIGHT", 393, 46), pic(l, "clickcast-icon-add", "HIGHLIGHT", 35, 35)
		l.DeleteButton = at(client.windowButton(l, nil, 24, 22), "CENTER", l, "RIGHT", -12, 8); l.DeleteButton.Icon = pic(l.DeleteButton, "groupfinder-icon-redx"); l.DeleteButton:Hide()
		function l:Init(data)
			self.BindingText:SetText(data.says)
			if data.says:find("^Click") then self.BindingText:SetTextColor(unpack(GREEN)) end
			self.Name:SetText(data.name)
			if data.icon then self.Icon:SetTexture(data.icon) else self.Icon:SetAtlas("clickcast-icon-add") end
			self.NewOutline:SetShown(data.elementType == 5 and data.bindingInfo ~= nil)
			self.EmptySlotIconHighlight:SetShown(data.elementType == 5 and not data.bindingInfo)
		end
		return l
	end
	local function heading(host) local h = child(host, nil, nil, 450, 20); h.Name = at(words(h, "", B.WHITE, 10), "LEFT"); return h end
	local function source(parent)
		local b = child(parent, "Button", nil, 31, 31)
		b.Portrait, b.Frame, b.UnselectedFrame = pic(b, "Portrait"), pic(b, "Transmog-nav-slot-selected", "OVERLAY", 40, 40), pic(b, "Transmog-nav-slot-selected", "OVERLAY", 40, 40)
		b.Highlight = pic(b, "bags-roundhighlight", "HIGHLIGHT", 31, 31)
		function b:SetSelectedState(on) self.UnselectedFrame:SetShown(not on) end
		b:SetSelectedState(false)
		return b
	end
	local function load()
		local from = #client.widgets
		local w = B.window("ClickBindingFrame", 440, 620); w.Inset:Hide(); w.Inset = nil
		w:SetTitle("Click Bindings")
		local ground = at(child(w), "TOPLEFT", w, "BOTTOMLEFT", 4, 535); at(ground, "BOTTOMRIGHT", -31, 50); ground:SetFrameLevel(12)
		ground.NineSlice = child(ground); ground.NineSlice:SetAllPoints(ground); pic(ground.NineSlice, "Tooltip"); w.ScrollBoxBackground = ground
		client.meterList(w, 5, -5, -5, 5, ground); w.ScrollBox:SetFrameLevel(13); w.ScrollBox.pad = { 7, 7, 7, 4 }
		w.SaveButton = at(B.button(w, nil, "Save", 90, 23), "BOTTOMRIGHT", -6, 5)
		w.AddBindingButton = at(B.button(w, nil, "Add Binding", 130, 23), "RIGHT", w.SaveButton, "LEFT")
		w.ResetButton = at(B.button(w, nil, "Reset To Default", 165, 23), "BOTTOMLEFT", 4, 5)
		w.EnableMouseoverCastCheckbox = at(check(w, 26, "Enable Mouseover Cast", "Label"), "TOPLEFT", 60, -30)
		w.MouseoverCastKeyDropdown = at(client.styled(w, "None"), "TOPLEFT", w.EnableMouseoverCastCheckbox, "BOTTOMLEFT", 4, -15); w.MouseoverCastKeyDropdown:SetWidth(130)
		w.MouseoverCastKeyDropdown.Label = at(words(w.MouseoverCastKeyDropdown, "Mouseover Cast Key"), "BOTTOMLEFT", w.MouseoverCastKeyDropdown, "TOPLEFT", 3, 3)
		w.PlayerSpellsPortrait = at(source(w), "TOPRIGHT", -40, -40); w.MacrosPortrait = at(source(w), "RIGHT", w.PlayerSpellsPortrait, "LEFT", -5, 0)
		w.TutorialButton = at(client.helpButton(w), "TOPLEFT", 39, 20)
		w.UnboundText = at(words(w, "", { 1, 0.1, 0.1 }), "CENTER", w, "BOTTOM", 0, 40)
		local t = B.window("ClickBindingLesson", 496, 253); t.Inset:Hide(); t.Inset = nil t:SetTitle("About Click Casting")
		t:SetFrameStrata("DIALOG"); t:ClearAllPoints(); at(t, "TOPLEFT", w.ScrollBox, "TOPLEFT", 300, 0)
		t.Tutorial = at(pic(t, "clickcast-background-tutorial", "BACKGROUND", 487, 228), "BOTTOM", 2, 3)
		t.SummaryText = at(words(t, "Cast spells directly on unit frames", B.WHITE, 16), "CENTER", 0, 70)
		t.InfoText = at(words(t, "Click casting lets you bind a mouse button to a spell or macro. Click a unit frame to cast it on that unit."), "LEFT", t, "CENTER", 25, 0); at(t.InfoText, "RIGHT", -25, 0); t.InfoText:SetJustifyH("LEFT")
		t.AlternateText = at(words(t, "You can also bind keys and use mouseover casting.", B.WHITE), "CENTER", 0, -80)
		t.ThrallName = at(words(t, "Thrall", nil, 10), "CENTER", -124, 11)
		w.TutorialFrame = t
		client:remember(from)
	end
	function client:clickBinding(lines, lesson)
		if not env.ClickBindingFrame then load(); if waiting then waiting() end end
		local w, rows, data = env.ClickBindingFrame, {}, {}
		for i, l in ipairs(lines) do
			local head = type(l) == "string"
			data[i] = head and { elementType = 1 } or { name = l[1], icon = l[2], says = l[3], elementType = l.kind or 4, bindingInfo = l[2] and {} or nil }
			rows[i] = { new = head and heading or line, fill = function(row) if head then row.Name:SetText(l) else row:Init(data[i]) end end }
		end
		-- The list tells a row with what the game filled it with.
		local told = w.ScrollBox.told
		w.ScrollBox.told = {}
		client:rows(w.ScrollBox, rows)
		w.ScrollBox.told, w.ScrollBox.data = told, data
		for i, row in ipairs(w.ScrollBox.rows) do for _, fn in ipairs(told) do fn(row, data[i]) end end
		w:Show(); w.PlayerSpellsPortrait:SetSelectedState(true)
		w.TutorialFrame:SetShown(lesson or false)
		return w
	end
	client:remember(before)
	if options.clicksLoaded then load() end
end
