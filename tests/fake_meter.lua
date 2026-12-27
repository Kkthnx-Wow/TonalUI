-- The game's damage meter, built like Blizzard_DamageMeter: client:meter(rows, style) fills the first window with
-- { "Name", "1,234 (5.6)", part of the bar, class color }, client:fold(on), client:source(rows) opens the list of spells.
return function(_, client, env)
	local M = client.parts
	local at, child = M.at, M.child
	local button = client.windowButton
	rawset(env.Enum, "DamageMeterStyle", { Default = 0, Bordered = 1, FullBackground = 2, Thin = 3 })
	local Style = env.Enum.DamageMeterStyle
	local function atlas(frame, name, layer) local t = frame:CreateTexture(nil, layer or "ARTWORK"); t:SetAtlas(name); t:SetAllPoints(frame); return t end
	local function words(frame) local f = frame:CreateFontString(nil, "OVERLAY"); f.font, f.fontSize = "Game", 12; f:SetTextColor(1, 0.82, 0); return f end

	local function entry(parent)
		local row = child(parent, "Button", nil, 100, 24)
		row.Icon = child(row, nil, nil, 24, 24); at(row.Icon, "LEFT")
		row.Icon.Icon = atlas(row.Icon, "GameClass")
		local bar = child(row, "StatusBar"); row.StatusBar = bar
		bar:SetStatusBarTexture("GameBar")
		bar.Background, bar.BackgroundEdge = atlas(bar, "GameShadow", "BACKGROUND"), atlas(bar, "GameEdge", "OVERLAY")
		bar.Name, bar.Value = words(bar), words(bar)
		-- DamageMeterEntry.lua:43-68, 533-551 and 664-687: the specialization first, then the class, then the spell.
		function row:UpdateIcon()
			local class = self.GetSpellID and self.unitClassFilename or not self.GetSpellID and self.classFilename
			if self.specIconID then row.Icon.Icon:SetTexture(self.specIconID)
			elseif class and class ~= "" then row.Icon.Icon:SetAtlas("classicon-" .. class)
			elseif self.GetSpellID then row.Icon.Icon:SetTexture("Spell") end
		end
		function row:UpdateBackground() bar.Background:SetAlpha(1); bar.BackgroundEdge:SetAlpha(1) end
		function row:UpdateStyle()
			for _, part in ipairs({ bar, bar.Name, bar.Value }) do part:ClearAllPoints() end
			if self.style == Style.Thin then
				bar.Name:SetPoint("TOP", self, "TOP"); bar.Name:SetPoint("LEFT", self.Icon.Icon, "RIGHT", 5, 0); bar.Name:SetPoint("RIGHT", bar.Value, "LEFT", -25, 0)
				bar.Value:SetPoint("TOP", self, "TOP"); bar.Value:SetPoint("RIGHT", self, "RIGHT", -3, 0)
				bar:SetPoint("LEFT", self.Icon.Icon, "RIGHT", 5, 0); bar:SetPoint("TOP", bar.Name, "BOTTOM"); bar:SetPoint("BOTTOMRIGHT", 0, 1)
			else
				bar:SetPoint("LEFT", self.Icon.Icon, "RIGHT"); bar:SetPoint("TOP", 0, -1); bar:SetPoint("BOTTOMRIGHT", -4, 1)
				bar.Name:SetPoint("LEFT", 2, 0); bar.Name:SetPoint("RIGHT", bar.Value, "LEFT", -25, 0)
				bar.Value:SetPoint("RIGHT", -3, 0)
			end
		end
		function row:SetStatusBarColor(color) self.statusBarColor = color; bar:GetStatusBarTexture():SetVertexColor(color:GetRGB()) end
		function row:SetStyle(style) self.style = style; self:UpdateBackground(); self:UpdateStyle() end
		row:SetStyle(Style.Default)
		return row
	end
	local function resize(parent)
		local b = button(parent, nil, 60, 60); b:SetPoint("BOTTOMRIGHT", 9, -8); b:SetAlpha(0)
		return b
	end
	local function fill(pane, rows, style)
		local makers = {}
		for i, data in ipairs(rows) do
			makers[i] = { new = entry, fill = function(row)
				row.StatusBar.Name:SetText(i .. ". " .. data[1]); row.StatusBar.Value:SetText(data[2])
				row.StatusBar:SetMinMaxValues(0, 1); row.StatusBar:SetValue(data[3])
				row.classFilename = data[5]; row:UpdateIcon()
				row:SetStyle(style or Style.Default)
				local c = data[4]
				row:SetStatusBarColor({ GetRGB = function() return c[1], c[2], c[3] end })
			end }
		end
		client:rows(pane.ScrollBox, makers)
	end

	local function newWindow(index)
		local w = child(env.DamageMeter, "Frame", "DamageMeterSessionWindow" .. index, 300, 160)
		w:SetFrameLevel(index)
		w.Header = w:CreateTexture(nil, "BACKGROUND"); w.Header:SetAtlas("ui-damagemeters-header-bar"); w.Header:SetHeight(32)
		at(w.Header, "TOPLEFT"); at(w.Header, "TOPRIGHT")
		w.SessionTimer = at(words(w), "TOPLEFT", w.Header, "TOPLEFT", 1, -9)
		w.MinimizeButton = at(button(w, nil, 18, 19), "TOPRIGHT", w.Header, "TOPRIGHT", -3, -5)
		w.SettingsDropdown = at(child(w, "Button", nil, 27, 27), "RIGHT", w.MinimizeButton, "LEFT", -2, -2)
		w.SettingsDropdown.Icon = atlas(w.SettingsDropdown, "common-dropdown-a-button-settings-shadowless")
		w.SessionDropdown = at(child(w, "Button", nil, 18, 18), "RIGHT", w.SettingsDropdown, "LEFT", -2, 3)
		w.SessionDropdown.Background = atlas(w.SessionDropdown, "GameDropdown")
		w.SessionDropdown.SessionName = words(w.SessionDropdown); w.SessionDropdown.SessionName:SetAllPoints(w.SessionDropdown); w.SessionDropdown.SessionName:SetText("O"); w.SessionDropdown.SessionName:SetJustifyH("CENTER")
		w.DamageMeterTypeDropdown = at(child(w, "Button", nil, 27, 27), "TOPLEFT", w.SessionTimer, "TOPRIGHT", 0, 6)
		local kind = w.DamageMeterTypeDropdown
		kind.Arrow = atlas(kind, "GameArrow")
		kind.TypeName = words(kind); at(kind.TypeName, "LEFT", kind.Arrow, "RIGHT", 0, 3); kind.TypeName:SetText("Damage Done")
		local body = child(w); body:SetAllPoints(w); body:SetFrameLevel(index); w.MinimizeContainer = body
		body.Background = atlas(body, "damagemeters-background", "BACKGROUND")
		body.NotActive = words(body); at(body.NotActive, "CENTER")
		client.meterList(body, 5, -34, -1, 6)
		body.LocalPlayerEntry = entry(body); body.LocalPlayerEntry:Hide()
		body.ResizeButton = resize(body)
		local source = child(body, "Frame", nil, 300, 160); body.SourceWindow = source
		at(source, "TOPRIGHT", w, "TOPLEFT"); source:SetFrameStrata("HIGH"); source:Hide()
		source.Background = atlas(source, "common-dropdown-bg", "BACKGROUND")
		client.meterList(source, 20, -15, -22, 17)
		source.ResizeButton = resize(source)
		source.CloseButton = at(button(source, nil, 32, 32), "TOPRIGHT")
		function w:UpdateBackground() body.Background:SetAlpha(0.5) end
		function w:ShowLocalPlayerEntry(above)
			local own, box = body.LocalPlayerEntry, body.ScrollBox
			own:ClearAllPoints()
			own:SetPoint(above and "TOPLEFT" or "BOTTOMLEFT", box, above and "TOPLEFT" or "BOTTOMLEFT", 0, above and 4 or -4)
			own:SetPoint(above and "TOPRIGHT" or "BOTTOMRIGHT", box, above and "TOPRIGHT" or "BOTTOMRIGHT", 0, above and 4 or -4)
			own:Show()
		end
		function w:SetMinimized(on) self.isMinimized = on; body:SetShown(not on) end
		w:UpdateBackground()
		return w
	end
	local meter = child(env.UIParent, "Frame", "DamageMeter", 300, 160)
	env.DamageMeter = meter
	at(meter, "BOTTOMRIGHT", -400, 300)
	function meter:SetupSessionWindow(index, data)
		data.sessionWindow = data.sessionWindow or newWindow(index)
		data.sessionWindow:ClearAllPoints()
		if index == 1 then data.sessionWindow:SetAllPoints(self) else data.sessionWindow:SetPoint("TOPLEFT", 40, -40) end
		data.sessionWindow:Show()
	end
	local first = {}
	meter:SetupSessionWindow(1, first)
	meter:Hide()
	function client:meter(rows, style) meter:Show(); fill(first.sessionWindow.MinimizeContainer, rows, style); return first.sessionWindow end
	function client:source(rows) local s = first.sessionWindow.MinimizeContainer.SourceWindow; s:Show(); fill(s, rows); return s end
end
