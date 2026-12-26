-- The two windows with the scores of a battleground, built like Blizzard_PVPMatch/Camelot with the
-- table of Blizzard_SharedXML/TableBuilder.lua, and the map of Blizzard_BattlefieldMap/Mainline.
-- client:scores(players, hidden) opens the window during a match, client:results(players) the one at
-- the end. players = { { name, faction, class, numbers ... } }, faction 0 Horde, 1 Alliance.
-- client:battlefieldMap(alpha) loads the map the first time and opens it.
return function(Fake, client, env)
	local M = client.parts
	local child, atlas, words = M.child, M.atlas, M.words
	local WHITE = { 1, 1, 1 }
	-- Stand-ins: the real ones are in the game's data.
	local ROW, CELL = { [0] = { 0.52, 0.08, 0.18 }, { 0.11, 0.26, 0.51 } }, { [0] = { 1, 0.3, 0.25 }, { 0.35, 0.7, 1 } }
	local HEADS = { "Name", "Killing Blows", "Kills", "Deaths", "Damage Done", "Healing Done", "Flag Captures", "Flag Returns", "Honor Gained" }

	local function put(w, ...) w:ClearAllPoints(); w:SetPoint(...); return w end
	local function named(frame, key, ...) frame[key] = atlas(frame, ...); return frame[key] end
	local function press(parent, width, height) return client.windowButton(parent, nil, width, height) end

	-- ------------------------------------------------------------- the table
	local free = { icon = {}, class = {}, name = {}, number = {} }
	client.scoreCells = 0
	local function cell(kind)
		local c = table.remove(free[kind])
		if c then return c end
		client.scoreCells = client.scoreCells + 1
		c = child(env.UIParent, kind == "name" and "Button" or "Frame")
		c.kindOf = kind
		if kind == "icon" or kind == "class" then
			named(c, "icon", "Icon" .. (kind == "class" and 3 or 5), "BACKGROUND", 16, 16)
			put(c.icon, "LEFT")
			if kind == "icon" then function c:GetIconAtlas() end end
			function c:Populate(data) if kind == "class" then self.icon:SetTexCoord(0, 0.25, 0, 0.25); self.icon:SetTexture("Interface\\WorldStateFrame\\Icons-Classes") end end
		else
			c.text = words(c, "", WHITE)
			c.text:SetAllPoints(c)
			c.text:SetJustifyH(kind == "name" and "LEFT" or "CENTER")
			function c.text:SetVertexColor(r, g, b) self.painted = { Fake.reveal(r), Fake.reveal(g), Fake.reveal(b) } end
		end
		return c
	end
	local function builder(container, width)
		local b = { rows = {}, columns = {} }
		function b:Arrange()
			for _, header in ipairs(self.headers or {}) do header:Hide() end
			self.headers = self.headers or {}
			self.columns = { { "icon", 16, 0 }, { "class", 16, 2 }, { "name", 0, 4 } }
			for i = 2, #HEADS do self.columns[i + 2] = { "number", 0, 15 } end
			for i, column in ipairs(self.columns) do
				local header = self.headers[i]
				if not header then
					header = child(container, "Button")
					self.headers[i] = header
					if i < 3 then
						put(named(header, "icon", "Icon" .. i, "BACKGROUND", 16, 16), "LEFT")
					else
						header.text = words(header, HEADS[i - 2], WHITE)
						header.text:SetJustifyH(i == 3 and "LEFT" or "CENTER")
					end
				end
				-- As wide as its words, or 85 with more lines.
				if i > 3 then column[2] = math.min(header.text:GetUnboundedStringWidth(), 85) end
			end
			local taken = 16 + 18 + 4 + 10
			for i = 4, #self.columns do taken = taken + self.columns[i][2] + 15 end
			self.columns[3][2] = width - taken
			for i, column in ipairs(self.columns) do
				local header = self.headers[i]
				if header.text then header.text:SetAllPoints(header) end
				local before = self.headers[i - 1]
				header:ClearAllPoints()
				header:SetPoint("TOPLEFT", before or container, before and "TOPRIGHT" or "TOPLEFT", before and column[3] or 5, 0)
				header:SetPoint("BOTTOMLEFT", before or container, before and "BOTTOMRIGHT" or "BOTTOMLEFT", before and column[3] or 5, 0)
				header:SetWidth(column[2])
				header:Show()
			end
		end
		function b:ArrangeCells(row)
			for i, c in ipairs(row.cells) do
				local before, column = row.cells[i - 1], self.columns[i]
				c:SetParent(row); c:SetHeight(16); c:ClearAllPoints()
				c:SetPoint("TOPLEFT", before or row, before and "TOPRIGHT" or "TOPLEFT", before and column[3] or 5, 0)
				c:SetPoint("BOTTOMLEFT", before or row, before and "BOTTOMRIGHT" or "BOTTOMLEFT", before and column[3] or 5, 0)
				c:SetWidth(column[2])
			end
		end
		function b:AddRow(row, data)
			self.rows[#self.rows + 1] = row
			for _, picture in ipairs(row.Backgrounds) do picture:SetVertexColor(unpack(data.row)) end
			row.cells = {}
			for i, column in ipairs(self.columns) do
				local c = cell(column[1])
				c.rowData = { classToken = data.class or "MAGE" }
				if c.Populate then c:Populate(c.rowData) end
				if c.text then c.text:SetText(data[i - 2]); c.text:SetVertexColor(unpack(data.color)) end
				c:Show()
				row.cells[i] = c
			end
			self:ArrangeCells(row)
		end
		function b:Clear()
			for _, row in ipairs(self.rows) do
				for _, c in ipairs(row.cells) do c:Hide(); table.insert(free[c.kindOf], c) end
			end
			self.rows = {}
		end
		return b
	end

	local function fill(window, box, players, hidden)
		local hide = hidden and Fake.hide or function(value) return value end
		window.tableBuilder:Clear()
		for _, row in ipairs(box.rows) do row:Hide() end
		for i, player in ipairs(players) do
			local row = box.rows[i]
			if not row then
				row = child(box)
				row:SetHeight(16)
				row:SetPoint("TOPLEFT", 0, -(i - 1) * 16); row:SetPoint("RIGHT")
				row.Backgrounds = {}
				for j, key in ipairs({ "backgroundLeft", "backgroundRight", "backgroundCenter" }) do
					row[key] = atlas(row, "WorldStateFinalScore-Highlight", "BACKGROUND")
					row.Backgrounds[j] = row[key]
				end
				box.rows[i] = row
			end
			row:Show()
			local data = { row = {}, color = {} }
			for j = 1, 3 do
				data.row[j], data.color[j] = hide(ROW[player[2]][j]), hide(player.me and 1 or CELL[player[2]][j])
			end
			data[1] = hide(player[1])
			for j = 2, #HEADS do data[j] = hide(player[j + 1] or 0) end
			window.tableBuilder:AddRow(row, data)
		end
	end

	-- ------------------------------------------------------------- the windows
	local function tab(parent, text)
		local t = M.button(parent, text, 90)
		t:SetHeight(32)
		t.Text = t.words
		for _, key in ipairs({ "LeftActive", "MiddleActive", "RightActive" }) do named(t, key, "TabActive"):Hide() end
		function t:Enable() self:SetEnabled(true) end
		function t:Disable() self:SetEnabled(false) end
		return t
	end
	local function window(name, height, closeKey, contentKey, keys, foot)
		local w = child(env.UIParent, "Frame", name, 1024, height)
		w:SetPoint("CENTER"); w:SetFrameLevel(10); w:Hide()
		w[closeKey] = put(press(w, 24, 24), "TOPRIGHT")
		w.HeaderContainer = put(child(w, "Frame", nil, 400, 20), "TOP", 0, -1)
		w.HeaderContainer.Text = words(w.HeaderContainer, "")
		w.NineSlice = child(w); w.NineSlice:SetAllPoints(w); atlas(w.NineSlice, "UI-Frame-Metal")
		local content = child(w)
		w[contentKey] = content
		put(content, "TOPLEFT", 8, -23); content:SetPoint("BOTTOMRIGHT", 0, foot)
		atlas(content, "UI-Character-Info-Stat-BG", "BACKGROUND")
		local heads = child(content)
		content[keys[1]] = heads
		put(heads, "TOPLEFT", 3, -3); heads:SetPoint("TOPRIGHT", -30, -3); heads:SetHeight(50)
		atlas(heads, "UI-Character-Info-Stat-StoneBG3")
		local box = child(content)
		content[keys[2]] = box
		put(box, "TOPLEFT", heads, "BOTTOMLEFT"); box:SetPoint("TOPRIGHT", heads, "BOTTOMRIGHT"); box:SetPoint("BOTTOM")
		box.rows, box.clips = {}, true
		local bar = M.scrollBar(content)
		content[keys[3]] = bar
		bar.Background:SetTexture(nil); bar.Background = nil
		put(bar, "TOPLEFT", content, "TOPRIGHT", -20, -60); bar:SetPoint("BOTTOMLEFT", content, "BOTTOMRIGHT", -20, 5)
		w.Tabs = { tab(w, "All"), tab(w, "Alliance (10)"), tab(w, "Horde (10)") }
		for i, t in ipairs(w.Tabs) do put(t, "TOPLEFT", i == 1 and w or w.Tabs[i - 1], i == 1 and "BOTTOMLEFT" or "TOPRIGHT", i == 1 and 18 or 3, 0) end
		w.tableBuilder = builder(heads, 983)
		function w:open(id)
			for i, t in ipairs(self.Tabs) do env[i == id and "PanelTemplates_SelectTab" or "PanelTemplates_DeselectTab"](t) end
		end
		return w
	end
	local during = window("PVPMatchScoreboard", 420, "ClosePanelButton", "Content", { "ScrollCategories", "ScrollBox", "ScrollBar" }, 5)
	local after = window("PVPMatchResults", 520, "CloseButton", "content", { "scrollCategories", "scrollBox", "scrollBar" }, 55)
	after.buttonContainer = put(child(after, "Frame", nil, 1, 40), "TOP", after.content, "BOTTOM", 0, -8)
	local leave = put(press(after.buttonContainer, 200, 30), "CENTER")
	leave.Left, leave.Center, leave.Right = atlas(leave, "128-RedButton-Left"), atlas(leave, "_128-RedButton-Center"), atlas(leave, "128-RedButton-Right")
	after.buttonContainer.leaveButton = leave

	local function show(w, box, title, players, hidden)
		w.HeaderContainer.Text:SetText(title)
		-- The game makes the columns once for each match.
		if not w.ready then w.ready = true; w.tableBuilder:Arrange() end
		fill(w, box, players, hidden)
		w:open(1)
		w:Show()
		client:settle()
		return w
	end
	function client:scores(players, hidden) return show(during, during.Content.ScrollBox, "Warsong Gulch", players, hidden) end
	function client:results(players)
		leave:SetText("Leave Battleground (2m)")
		return show(after, after.content.scrollBox, "Alliance wins", players)
	end

	-- ------------------------------------------------------------- the map
	local waiting = {}
	local before = env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if name ~= "Blizzard_BattlefieldMap" then return before(name, fn) end
		waiting[#waiting + 1] = fn
	end
	local function loadMap()
		local t = client.windowButton(env.UIParent, "BattlefieldMapTab", 90, 32)
		put(t, "BOTTOMRIGHT", -440, 320)
		for _, key in ipairs({ "Left", "Middle", "Right" }) do named(t, key, "ChatFrameTab", "BACKGROUND") end
		t.Text = t.words
		t:SetText("Zone Map")
		local map = child(env.UIParent, "Frame", "BattlefieldMapFrame", 300, 200)
		put(map, "TOPLEFT", t, "BOTTOMLEFT", 0, -5); map:SetFrameLevel(10); map:Hide()
		map.ScrollContainer = child(map, "ScrollFrame")
		put(map.ScrollContainer, "TOPLEFT", 0, 2); map.ScrollContainer:SetPoint("BOTTOMRIGHT", -2, 3)
		atlas(map.ScrollContainer, "Icon6")
		local border = child(map)
		border:SetAllPoints(map)
		map.BorderFrame = border
		function border:GetAlpha() return self.alpha end
		for _, key in ipairs({ "TopLeft", "TopRight", "BottomLeft", "BottomRight", "Top", "Bottom", "Left", "Right" }) do named(border, key, "battlefieldminimap-border") end
		border.CloseButton = put(press(border, 24, 24), "TOPRIGHT", 2, 6)
		function map:RefreshAlpha() border:SetAlpha(self.strength or 1) end
		for _, fn in ipairs(waiting) do fn() end
	end
	function client:battlefieldMap(alpha)
		if not env.BattlefieldMapFrame then loadMap() end
		local map = env.BattlefieldMapFrame
		map.strength = alpha
		map:RefreshAlpha()
		map:Show()
		self:settle()
		return map
	end
end
