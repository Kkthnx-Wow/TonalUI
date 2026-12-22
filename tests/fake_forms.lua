-- Windows with something to fill in, built like Blizzard_ReportFrameShared and the loadout dialogs of Blizzard_PlayerSpells/ClassTalents.
-- client:report(name, reasons) opens a report and chooses its first reason. client:loadout("Create", "Edit" or "Import") loads the talents as the game does.
return function(_, client, env)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets
	local build
	local waiting, wait = {}, env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if name == "Blizzard_PlayerSpells" and not env.ClassTalentLoadoutEditDialog then waiting[#waiting + 1] = fn end
		return wait(name, name == "Blizzard_PlayerSpells" and function() build(); fn() end or fn)
	end
	local function border(w) w.Border = child(w); w.Border:SetAllPoints(w); for _ = 1, 9 do pic(w.Border, "DiamondMetal") end end
	-- Only a box to tick has a picture for its tick.
	local function plain(b) b.GetCheckedTexture, b.GetDisabledCheckedTexture = nil, nil; return b end
	local function paper(parent)
		local s = child(parent, "ScrollFrame")
		for _, key in ipairs({ "TopLeftTex", "TopRightTex", "TopTex", "BottomLeftTex", "BottomRightTex", "BottomTex", "LeftTex", "RightTex", "MiddleTex" }) do s[key] = pic(s, "Common-Input-Border", "BACKGROUND") end
		s.EditBox = child(s, "EditBox", nil, 330, 20); at(s.EditBox, "TOPLEFT")
		s.EditBox.Instructions = at(words(s.EditBox, "Paste it here"), "TOPLEFT")
		return s
	end

	-- ------------------------------------------------------------ reports
	local r = at(child(env.UIParent, "Frame", "ReportFrame", 400, 190), "TOP", 0, -70)
	r:SetFrameStrata("DIALOG"); r:SetFrameLevel(20); r:Hide(); border(r)
	r.TopInset, r.BottomInset = pic(r, "Rock", "BACKGROUND"), pic(r, "Rock", "BACKGROUND")
	r.TitleText = at(words(r, "Report", B.GOLD, 16), "TOP", 0, -10); r.TitleText:SetSize(350, 25)
	r.ReportString = at(words(r, "", B.WHITE, 16), "TOP", r.TitleText, "BOTTOM", 0, -10); r.ReportString:SetSize(350, 25)
	local d = at(client.windowButton(r, nil, 200, 25), "TOP", r.ReportString, "BOTTOM", -75, -20); r.ReportingMajorCategoryDropdown = d
	d.Arrow, d.Text, d.Label = pic(d, "Arrow"), at(words(d, "Make a Selection"), "LEFT", 8, 0), at(words(d, "Select a Reason", B.GOLD), "TOPLEFT", 0, 15)
	r.MinorReportDescription = at(words(r, "Provide Details", B.GOLD), "TOP", d, "BOTTOM", 75, 0); r.MinorReportDescription:SetSize(350, 25)
	r.ReportButton = at(plain(B.button(r, nil, "Report", 140, 21)), "BOTTOM", 0, 15)
	r.CloseButton = at(plain(client.windowButton(r, nil, 24, 24)), "TOPRIGHT", -8, -8)
	r.Comment = paper(r); r.Comment:SetSize(350, 46)
	local used, free = {}, {}
	r.MinorCategoryButtonPool = { EnumerateActive = function() return pairs(used) end }
	function r:MajorTypeSelected(reasons)
		for row in pairs(used) do row:Hide(); free[#free + 1] = row; used[row] = nil end
		local last = self.MinorReportDescription
		for _, text in ipairs(reasons) do
			local row = table.remove(free)
			if not row then
				row = client.windowButton(self, nil, 350, 41, "CheckButton"); row.words:SetText("")
				row.Text = at(words(row, "", B.WHITE), "CENTER"); row.Text:SetWidth(200)
				row:SetCheckedTexture("Select")
			end
			used[row] = true
			row.Text:SetText(text); row:SetChecked(text == reasons[2]); row:ClearAllPoints(); at(row, "TOP", last, "BOTTOM", 0, -3); row:Show(); last = row
		end
		self.Comment:ClearAllPoints(); at(self.Comment, "TOP", last, "BOTTOM", 0, -10)
		self:SetHeight(self:GetTop() - self.Comment:GetBottom() + 60)
	end
	function client:report(name, reasons)
		r.ReportString:SetText("Report " .. name); r:Show(); r:MajorTypeSelected(reasons)
		return r, used
	end

	-- ------------------------------------------------------------ loadouts
	local function dialog(kind, height)
		local w = at(child(env.UIParent, "Frame", "ClassTalentLoadout" .. kind .. "Dialog", 460, height), "CENTER")
		w:SetFrameStrata("DIALOG"); w:SetFrameLevel(100); w:Hide(); border(w)
		w.Title = at(words(w, kind .. " Loadout", B.WHITE), "TOP", 0, -20)
		w.ContentArea = child(w); at(w.ContentArea, "TOPLEFT", 40, -40); at(w.ContentArea, "BOTTOMRIGHT", -40, 25)
		local n = child(w, "Frame", nil, 260, 50); w.NameControl = n
		n.Label = at(words(n, "Loadout Name", B.GOLD), "TOPLEFT")
		n.EditBox = child(n, "EditBox", nil, 260, 32); n.EditBox.Left, n.EditBox.Middle, n.EditBox.Right = pic(n.EditBox, "Input"), pic(n.EditBox, "Input"), pic(n.EditBox, "Input")
		at(n.EditBox, "TOPLEFT", n.Label, "BOTTOMLEFT", 0, 10); at(n.EditBox, "RIGHT"); at(n.EditBox, "BOTTOM")
		w.AcceptButton, w.CancelButton = plain(B.button(w, nil, "Save", 120)), plain(B.button(w, nil, "Cancel", 120))
		at(w.AcceptButton, "BOTTOMRIGHT", w.ContentArea, "BOTTOM", -5, 0); at(w.CancelButton, "BOTTOMLEFT", w.ContentArea, "BOTTOM", 5, 0)
		return w, n
	end
	function build()
		if not env.ClassTalentLoadoutEditDialog then
			local first = #client.widgets
			local w, n = dialog("Create", 150); at(n, "TOPLEFT", w.ContentArea, "TOPLEFT"); at(n, "RIGHT", w.ContentArea, "RIGHT")
			w, n = dialog("Edit", 200); at(n, "TOPLEFT", w.ContentArea, "TOPLEFT"); at(n, "RIGHT", w.ContentArea, "RIGHT")
			local s = child(w, "Button", nil, 340, 30); w.UsesSharedActionBars = s; at(s, "TOPLEFT", w.ContentArea, "TOPLEFT", 20, -55)
			s.CheckButton = at(client.windowButton(s, nil, 30, 29, "CheckButton"), "TOPLEFT"); s.CheckButton.words:SetText("")
			s.CheckButton:SetCheckedTexture("Tick"); s.CheckButton:SetDisabledCheckedTexture("Tick"); s.CheckButton:SetChecked(true)
			s.Label = at(words(s, "Use Shared Action Bars", B.GOLD), "LEFT", s.CheckButton, "RIGHT", 10, 0)
			w.DeleteButton = at(plain(B.button(w, nil, "Delete", 120)), "BOTTOM", w.ContentArea, "BOTTOM")
			w.AcceptButton:ClearAllPoints(); at(w.AcceptButton, "BOTTOMLEFT", w.ContentArea, "BOTTOMLEFT")
			w.CancelButton:ClearAllPoints(); at(w.CancelButton, "BOTTOMRIGHT", w.ContentArea, "BOTTOMRIGHT")
			w, n = dialog("Import", 275)
			local c = child(w, "Frame", nil, 380, 100); w.ImportControl = c; at(c, "TOPLEFT", w.ContentArea, "TOPLEFT")
			c.Label = at(words(c, "Import Text", B.GOLD), "TOPLEFT")
			c.InputContainer = paper(c); at(c.InputContainer, "TOPLEFT", c.Label, "BOTTOMLEFT", 0, -10); at(c.InputContainer, "RIGHT"); at(c.InputContainer, "BOTTOM")
			at(n, "TOPLEFT", c, "BOTTOMLEFT", 0, -25); n:SetWidth(380)
			client:remember(first)
		end
	end
	function client:loadout(kind)
		if not env.ClassTalentLoadoutEditDialog then
			build()
			for _, fn in ipairs(waiting) do fn() end
		end
		local w = env["ClassTalentLoadout" .. kind .. "Dialog"]; w:Show()
		return w
	end
	client:remember(before)
end
