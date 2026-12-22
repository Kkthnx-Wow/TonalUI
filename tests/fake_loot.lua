-- The game's loot windows, built like Blizzard_UIPanels_Game/Mainline (LootFrame, GroupLootFrame) and
-- Blizzard_FrameXML/Mainline/LootHistory. client:lootWindow(slots): { { name, icon, color, quality = "Rare", count, quest, starts, locked, money } }.
-- client:roll(i, item): { name, icon, color, count, need = false, greed = false, transmog, left }. client:master(item, names).
-- client:history(drops, share): { { name, icon, color, winner, leader, passed, rolled } or { header = true } or { spacer = true } }.
return function(_, client, env)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets

	-- What the shared stand-in lacks. As in the game, three colors also make a picture opaque.
	local function lines(text) function text:SetMaxLines(n) assert(n > 0); self.most = n end return text end
	local function tint(picture, c) picture:SetVertexColor(c[1], c[2], c[3], 1) end
	local function atlas(frame, name, layer, w, h, level) local t = pic(frame, nil, layer, w, h, level); t:SetAtlas(name); return t end
	local function shut(parent)
		local b = at(client.windowButton(parent, nil, 28, 28), "TOPRIGHT", 0, 3)
		b:SetFrameLevel(510)
		return b
	end
	local function panel(name, width, height, flat)
		local w = child(env.UIParent, "Frame", name, width, height)
		w:SetFrameStrata("HIGH"); w:SetFrameLevel(10); w:Hide()
		w.NineSlice = child(w); w.NineSlice:SetAllPoints(w); pic(w.NineSlice, "Metal")
		if flat then
			w.Bg = child(w); w.Bg:SetFrameLevel(0)
			at(w.Bg, "TOPLEFT", 6, -3); at(w.Bg, "BOTTOMRIGHT", -3, 3); pic(w.Bg, "Flat", "BACKGROUND")
		else
			w.Bg, w.TopTileStreaks = pic(w, "Rock", "BACKGROUND"), pic(w, "Streaks", "BACKGROUND")
		end
		w.TitleContainer = child(w, nil, nil, 1, 20); w.TitleContainer:SetFrameLevel(510)
		at(w.TitleContainer, "TOPLEFT", 30, -1); at(w.TitleContainer, "TOPRIGHT", -24, -1)
		w.TitleContainer.TitleText = at(words(w.TitleContainer, "", B.GOLD), "TOP", 0, -5)
		return w
	end
	local function item(parent, size)
		local b = B.item(parent); b:SetSize(size, size)
		b.Count:SetPoint("BOTTOMRIGHT", -5, 2); b.Count:Hide()
		return b
	end

	-- ------------------------------------------------------------------ loot
	local loot = panel("LootFrame", 220, 290, true)
	at(loot, "TOPLEFT", 60, -120)
	loot.TitleContainer.TitleText:SetText("Items")
	loot.ClosePanelButton = shut(loot)
	client.meterList(loot, 4, -22, -2, 4)
	local box, bar = loot.ScrollBox, loot.ScrollBar
	box.pad = { 6, 6, 6, 2 }; box:SetWidth(214); box:ClearAllPoints()
	at(box, "TOPLEFT", 4, -22); at(box, "BOTTOM", 0, 4)
	bar:ClearAllPoints(); at(bar, "TOPLEFT", loot, "TOPRIGHT", -16, -28); at(bar, "BOTTOMLEFT", loot, "BOTTOMRIGHT", -16, 6)
	local slots = {}
	env.GetLootSlotInfo = function(i)
		local s = slots[i]
		if s then return s[2], s[1], s.count or 1, nil, 1, s.locked or false, s.quest or false, s.starts and 7 or nil, false, s.money or false end
	end
	local function lootRow(money)
		return function(parent)
			local row = child(parent, "Frame", nil, 157, 46)
			row.Item = at(item(row, 37), "TOPLEFT", 5, -4); row.Item:SetFrameLevel(row:GetFrameLevel())
			row.NameFrame, row.BorderFrame = atlas(row, "looting_itemcard_bg", "BACKGROUND"), atlas(row, "looting_itemcard_stroke_normal", "BORDER")
			row.IconQuestTexture = at(pic(row, "Bang", "OVERLAY", 37, 38), "TOP", row.Item, "TOP")
			for _, key in ipairs({ "HighlightNameFrame", "PushedNameFrame" }) do row[key] = atlas(row, "looting_itemcard_stroke_clickstate", "OVERLAY"); row[key]:Hide() end
			row.Item:SetScript("OnEnter", function() row.HighlightNameFrame:Show() end)
			row.Item:SetScript("OnLeave", function() row.HighlightNameFrame:Hide() end)
			row.Item:SetScript("OnMouseDown", function() row.PushedNameFrame:Show() end)
			row.Item:SetScript("OnMouseUp", function() row.PushedNameFrame:Hide() end)
			row.Text = lines(words(row))
			if money then
				row.Text:SetSize(93, 38); at(row.Text, "LEFT", row.Item, "RIGHT", 8, 0)
			else
				row.QualityStripe = at(atlas(row, "looting_raritytag_frame", "BACKGROUND", 100, 13), "TOPRIGHT")
				row.QualityText = at(words(row, "", B.WHITE, 8), "TOPRIGHT", -4, -2)
				row.Text:SetSize(150, 30); at(row.Text, "TOPLEFT", row.Item, "TOPRIGHT", 8, -8)
			end
			function row:GetSlotIndex() return self.slot end
			function row:Init()
				local s = slots[self.slot]
				local color = s[3] or B.WHITE
				self.Text:SetText(s[1]); tint(self.Text, color); tint(self.NameFrame, color)
				self.IconQuestTexture:SetShown(s.quest or s.starts or false)
				self.IconQuestTexture:SetTexture(s.starts and "Bang" or "QuestBorder")
				local v = s.locked and { 0.9, 0, 0 } or B.WHITE
				tint(self.Item.icon, v); tint(self.Item:GetNormalTexture(), v)
				env.SetItemButtonQuality(self.Item, color)
				self.Item.icon:SetTexture(s[2])
				self.Item.Count:SetText(s.count or ""); self.Item.Count:SetShown((s.count or 1) > 1)
				if self.QualityText then self.QualityText:SetText(s.quality or "Common") end
			end
			client.lootKeys(row)
			return row
		end
	end
	local keep = {}
	-- Keys of a row, taken before it is dressed.
	function client.lootKeys(row) local k = {}; for key in pairs(row) do k[key] = true end keep[row] = k end
	function client:strayRows()
		local own = {}
		for key in ("points width height alpha scale level strata shown parent children l b r t version slot enabled measuring scripts"):gmatch("%S+") do own[key] = true end
		for row, k in pairs(keep) do for key in pairs(row) do if not k[key] and not own[key] then return tostring(key) end end end
	end
	function client:lootWindow(list)
		slots = list
		local makers = {}
		for i, s in ipairs(list) do
			makers[i] = { new = s.none and function(parent) return child(parent, "Frame", nil, 157, 46) end or lootRow(s.money), fill = function(row) row.slot = i; if row.Init then row:Init() end end }
		end
		local high = #list * 48 - 2 + 46
		loot:SetHeight(math.min(high, 290)); loot:SetWidth(high > 290 and 236 or 220); box:SetWidth(214)
		bar:SetShown(high > 290)
		loot:Show(); self:rows(box, makers)
		return loot
	end

	-- --------------------------------------------------------------- rolling
	local rolls = {}
	env.GroupLootFrame_OnShow = function(self)
		local d = rolls[self]
		self.IconFrame.Icon:SetTexture(d[2]); self.IconFrame.Border:SetAtlas("loottoast-itemborder-blue")
		self.Name:SetText(d[1]); tint(self.Name, d[3]); tint(self.Border, d[3])
		self.IconFrame.Count:SetText(d.count or ""); self.IconFrame.Count:SetShown((d.count or 1) > 1)
		local c = self.LootButtonContainer
		for button, on in pairs({ [c.NeedButton] = d.need ~= false, [c.GreedButton] = d.greed ~= false }) do
			button:SetEnabled(on); button:SetAlpha(on and 1 or 0.35); button:GetNormalTexture():SetDesaturated(not on)
		end
		c.TransmogButton:SetShown(d.transmog or false); c.GreedButton:SetShown(not d.transmog)
		self.Timer:SetFrameLevel(self:GetFrameLevel() - 1)
	end
	local function announced(status)
		for method, script in pairs({ SetValue = "OnValueChanged", SetMinMaxValues = "OnMinMaxChanged" }) do
			local real = status[method]
			status[method] = function(self, ...) real(self, ...); if self.scripts[script] then self.scripts[script](self, ...) end end
		end
		function status:GetMinMaxValues() return self.least, self.most end
		function status:GetValue() return self.value end
	end
	for i = 1, 4 do
		local f = child(env.UIParent, "Frame", "GroupLootFrame" .. i, 277, 67)
		at(f, "BOTTOM", 0, 100 + 77 * i); f:SetFrameStrata("DIALOG"); f:SetFrameLevel(10); f:Hide()
		f.Background, f.Border = pic(f, "LootToast", "BACKGROUND"), at(pic(f, "LootToast", "BORDER", 286, 76), "CENTER")
		f.Name = lines(at(words(f), "TOPLEFT", f.Background, "TOPLEFT", 60, -15)); f.Name:SetSize(125, 30)
		local icon = at(client.windowButton(f, nil, 34, 34), "TOPLEFT", f.Background, "TOPLEFT", 10, -11); f.IconFrame = icon
		icon:GetNormalTexture():Hide()
		icon.Icon = at(pic(icon, nil, "ARTWORK", 34, 34), "TOPLEFT")
		icon.Count = at(words(icon, "", B.WHITE), "BOTTOMRIGHT", -5, 0)
		icon.Border = at(atlas(icon, "loottoast-itemborder-green", "OVERLAY", 42, 42), "CENTER", 0, -2)
		local timer = at(child(f, "StatusBar", nil, 190, 8), "BOTTOMLEFT", 3, 2); f.Timer = timer
		timer:SetStatusBarTexture("Skills"); timer.Background = pic(timer, "Black", "BACKGROUND"); timer.Bar = timer:GetStatusBarTexture()
		announced(timer)
		local c = child(f); f.LootButtonContainer = c; c:SetFrameLevel(10)
		at(c, "LEFT", f.Name, "RIGHT", 3, 0); at(c, "TOP"); at(c, "BOTTOMRIGHT")
		c.LootButtons = {}
		for n, key in ipairs({ "NeedButton", "PassButton", "GreedButton", "TransmogButton" }) do
			c[key] = client.windowButton(c, nil, 32, 32); c.LootButtons[n] = c[key]
		end
		at(c.NeedButton, "TOPLEFT", 14, -7); at(c.PassButton, "LEFT", c.NeedButton, "RIGHT", 6, 2)
		at(c.GreedButton, "TOP", c.NeedButton, "BOTTOM", 0, 5); at(c.TransmogButton, "CENTER", c.GreedButton, "CENTER")
		local anim = at(child(f, "Frame", nil, 128, 128), "CENTER", c.NeedButton, "CENTER", 5, 0); f.NeedRollAnim = anim; anim:Hide()
		anim.RollNumber = at(words(anim, "", B.WHITE, 32), "CENTER", 13, -13)
		f:SetScript("OnShow", function(self) env.GroupLootFrame_OnShow(self) end)
	end
	function client:roll(i, d)
		local f = env["GroupLootFrame" .. i]
		f:Hide(); rolls[f] = d
		f.Timer:SetMinMaxValues(0, 60000); f:Show(); f.Timer:SetValue(d.left or 45000)
		return f
	end
	-- What GroupLootFrame_StartNeedAnimation does.
	function client:rolled(i, number)
		local f = env["GroupLootFrame" .. i]
		f.Timer:SetValue(0)
		for _, b in ipairs(f.LootButtonContainer.LootButtons) do b:Hide() end
		f.NeedRollAnim:Show(); f.NeedRollAnim.RollNumber:SetText(number); f.NeedRollAnim.RollNumber:SetTextColor(0.1, 1, 0.1)
	end

	-- --------------------------------------------------------- master looter
	local master = panel("MasterLooterFrame", 10, 10)
	at(master, "CENTER"); master:SetFrameStrata("DIALOG"); master.TitleContainer.TitleText:SetText("Assign Loot To")
	master.CloseButton = shut(master)
	local thing = child(master, "Frame", nil, 0, 28); master.Item = thing
	at(thing, "TOPLEFT", master.TitleContainer, "BOTTOMLEFT", -9, -8); at(thing, "RIGHT", -30, 0)
	thing.Icon = at(pic(thing, nil, "BACKGROUND", 28, 28), "TOPLEFT", 23, 0)
	thing.NameBorderLeft = at(pic(thing, "LootToast", "BACKGROUND", 16, 32), "LEFT", thing.Icon, "RIGHT", 3, 0)
	thing.NameBorderRight = at(pic(thing, "LootToast", "BACKGROUND", 16, 32), "RIGHT")
	thing.NameBorderMid = pic(thing, "LootToast", "BACKGROUND", 16, 32)
	at(thing.NameBorderMid, "TOPLEFT", thing.NameBorderLeft, "TOPRIGHT"); at(thing.NameBorderMid, "BOTTOMRIGHT", thing.NameBorderRight, "BOTTOMLEFT")
	thing.IconBorder = at(pic(thing, "LootToast", "ARTWORK", 30, 30), "CENTER", thing.Icon, "CENTER")
	thing.ItemName = lines(words(thing, "", B.GOLD, 10))
	at(thing.ItemName, "TOPLEFT", thing.NameBorderLeft, "TOPLEFT", 2, -2); at(thing.ItemName, "BOTTOMRIGHT", thing.NameBorderRight, "BOTTOMRIGHT", -2, 2)
	local function player()
		local b = client.windowButton(master, nil, 98, 23); b:GetNormalTexture():Hide()
		b.Bg, b.Highlight = pic(b, "Color", "BACKGROUND"), pic(b, "TitleHighlight", "BORDER"); b.Highlight:Hide()
		b.Name = at(words(b), "LEFT", 10, 0); b.Name:SetSize(78, 12); b.Name:SetWordWrap(false)
		return b
	end
	master.player1 = at(player(), "TOPLEFT", 8, -62)
	-- The game writes these later, which must not count as written by us.
	for n = 2, 40 do master["player" .. n] = false end
	local names = {}
	env.MasterLooterFrame_UpdatePlayers = function()
		local columns = math.max(2, math.ceil(#names / 10))
		local rows = math.ceil(#names / columns)
		for i, who in ipairs(names) do
			local column, row = math.floor((i - 1) / rows), (i - 1) % rows + 1
			local n = column * 10 + row
			local b = master["player" .. n]
			if not b then
				b = player(); master["player" .. n] = b
				if row == 1 then b:SetPoint("LEFT", master["player" .. n - 10], "RIGHT", 4, 0) else b:SetPoint("TOP", master["player" .. n - 1], "BOTTOM") end
			end
			b.Name:SetText(who[1]); b.Name:SetTextColor(unpack(who[2])); b:Show()
		end
		master:SetSize(columns * 102 + 12, rows * 23 + 63)
	end
	function client:master(d, list)
		names = list
		thing.ItemName:SetText(d[1]); thing.Icon:SetTexture(d[2]); tint(thing.IconBorder, d[3]); tint(thing.ItemName, d[3])
		master:Show(); env.MasterLooterFrame_UpdatePlayers()
		return master
	end

	-- --------------------------------------------------------------- history
	local past = panel("GroupLootHistoryFrame", 261, 590, true)
	at(past, "TOPLEFT", 150, -150); past.TitleContainer.TitleText:SetText("Loot Rolls")
	past.ClosePanelButton = shut(past)
	client.meterList(past, 6, -90, 238 - 261, 4)
	past.ScrollBox.pad = { 7, 7, 7, 8 }
	past.ScrollBar:ClearAllPoints(); at(past.ScrollBar, "TOPLEFT", past.ScrollBox, "TOPRIGHT", 3, 2); at(past.ScrollBar, "BOTTOMLEFT", past.ScrollBox, "BOTTOMRIGHT", 0, 3)
	local drop = at(client.windowButton(past, nil, 223, 25), "TOP", 1, -32); past.EncounterDropdown = drop
	drop.Background, drop.Arrow = atlas(drop, "common-dropdown-textholder", "BACKGROUND"), at(atlas(drop, "common-dropdown-a-button", "OVERLAY", 27, 26), "RIGHT", 1, -3)
	drop.Text = words(drop, "Onyxia", B.WHITE); at(drop.Text, "TOPLEFT", 8, -8)
	local clock = at(child(past, "Frame", nil, 238, 13), "TOP", drop, "BOTTOM"); past.Timer = clock
	clock.Background, clock.Border = atlas(clock, "lootroll-timer-background", "BACKGROUND"), atlas(clock, "lootroll-timer-border", "OVERLAY")
	clock.Fill = at(atlas(clock, "lootroll-timer-fill", "ARTWORK", 234, 9), "LEFT", 2, 0)
	past.ResizeButton = at(client.windowButton(past, nil, 32, 12), "TOP", past, "BOTTOM", 0, 3); atlas(past.ResizeButton, "lootroll-resizehandle", "OVERLAY")
	past.NoInfoString = at(words(past, "Loot rolls appear here.", { 0.5, 0.5, 0.5 }), "TOP", 0, -42); past.NoInfoString:SetWidth(200)
	local ROLLED = { need = "lootroll-rollicon-yourolled-need", greed = "lootroll-rollicon-yourolled-greed", transmog = "lootroll-rollicon-yourolled-transmog" }
	local function dropRow(parent)
		local row = child(parent, "Frame", nil, 218, 58); row:SetFrameLevel(500)
		row.Item = at(item(row, 48), "LEFT", 6, 0)
		row.Item:GetNormalTexture():SetTexture(nil); row.Item.GetNormalTexture = function() end
		local art = child(row); art:SetAllPoints(row); art:SetFrameLevel(400); row.BackgroundArtFrame = art
		art.NameFrame, art.BorderFrame = atlas(art, "looting_itemcard_bg", "BACKGROUND"), atlas(art, "lootroll-itementry-background", "BORDER")
		local function info(key) local f = at(child(row), "BOTTOMRIGHT", -7, 14); row[key] = f; return f end
		local won, wait, none = info("WinningRollInfo"), info("PendingRollInfo"), info("AllPassedInfo")
		won.WinningRoll = at(words(won), "RIGHT"); won.Check = at(atlas(won, "lootroll-icon-checkmark", nil, 15, 13), "RIGHT", won.WinningRoll, "LEFT", -4, 0)
		wait.CurrentWinnerText = at(words(wait, "", { 0.5, 0.5, 0.5 }), "RIGHT", -2, 0)
		wait.WaitDot1 = at(atlas(wait, "lootroll-pendingdot", nil, 5, 5), "RIGHT", wait.CurrentWinnerText, "LEFT", -4, -1)
		wait.WaitDot2 = at(atlas(wait, "lootroll-pendingdot", nil, 5, 5), "RIGHT", wait.WaitDot1, "LEFT", -3, 0)
		none.AllPassedText = at(words(none, "Everyone passed", { 1, 0.13, 0.13 }), "RIGHT"); none.Icon = at(atlas(none, "lootroll-icon-checkmark", nil, 15, 13), "RIGHT", none.AllPassedText, "LEFT", -4, 0)
		row.PlayerRoll = at(child(row, "Frame", nil, 37, 33), "CENTER", row.Item, "TOPLEFT", 5, -4); row.PlayerRoll:SetFrameLevel(550)
		row.PlayerRoll.PlayerRollIcon = pic(row.PlayerRoll, nil, "OVERLAY")
		row.ItemName = at(words(row), "TOPLEFT", row.Item, "TOPRIGHT", 6, -2); row.ItemName:SetSize(150, 32)
		function row:Init(d)
			self.ItemName:SetText(d[1]); tint(self.ItemName, d[3])
			env.SetItemButtonQuality(self.Item, d[3]); self.Item.icon:SetTexture(d[2])
			won:SetShown(d.winner ~= nil); none:SetShown(d.passed or false); wait:SetShown(not d.winner and not d.passed)
			if d.winner then won.WinningRoll:SetText(d.winner[1]); won.WinningRoll:SetTextColor(unpack(d.winner[2])) end
			wait.CurrentWinnerText:SetText(d.leader or "")
			self.PlayerRoll:SetShown(d.rolled ~= nil)
			if d.rolled then self.PlayerRoll.PlayerRollIcon:SetAtlas(ROLLED[d.rolled]) end
		end
		client.lootKeys(row)
		return row
	end
	past.PerfectAnimFrame = at(dropRow(past), "CENTER"); past.PerfectAnimFrame:Hide()
	function client:history(drops, share)
		for _, key in ipairs({ "ScrollBox", "ScrollBar", "EncounterDropdown", "Timer" }) do past[key]:SetShown(#drops > 0) end
		past.NoInfoString:SetShown(#drops == 0)
		local makers = {}
		for i, d in ipairs(drops) do
			makers[i] = { new = d.header and function(parent) local f = child(parent, "Frame", nil, 218, 12); at(words(f, "Passed", B.WHITE, 14), "TOPLEFT", 3, 0); return f end
				or d.spacer and function(parent) return child(parent, "Frame", nil, 218, 14) end or dropRow, fill = function(row) if row.Init then row:Init(d) end end }
		end
		if share then clock.Fill:Show(); clock.Fill:SetWidth(234 * share) else clock.Fill:Hide() end
		past:Show(); self:rows(past.ScrollBox, makers)
		return past
	end
	client:remember(before)
end
