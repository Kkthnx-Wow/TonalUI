--[[-----------------------------------------------------------------------------
	What settings pages are built from. Every item answers Arrange(width) with the
	height it needs, so a page is laid out again by arranging its column.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, dp = T.Controls, T.dp
local ipairs, ceil, floor, max = ipairs, math.ceil, math.floor, math.max

local Layout = {}
T.Layout = Layout

-- ---------------------------------------------------------------------------
-- Column and card
-- ---------------------------------------------------------------------------

local function arrangeColumn(self, width)
	local side, y = dp(self.side), dp(self.ends)
	local first = true
	for _, item in ipairs(self.items) do
		if not item.off then
			if not first then
				y = y + dp(item.space or self.between)
			end
			first = false
			local room = width - 2 * side
			local height = item:Arrange(room)
			item:ClearAllPoints()
			item:SetPoint("TOPLEFT", side, -y)
			item:SetSize(room, height)
			y = y + height
		end
		item:SetShown(not item.off)
	end
	return y + dp(self.ends)
end

local function add(self, item, gap)
	item.space = gap
	self.items[#self.items + 1] = item
	return item
end

-- gap: space between items. ends: above and below. side: left and right. All in dp.
function Layout.Column(parent, gap, ends, side)
	local column = CreateFrame("Frame", nil, parent)
	column.items, column.between, column.ends, column.side = {}, gap or 0, ends or 0, side or 0
	column.Arrange, column.Add = arrangeColumn, add
	return column
end

function Layout.Card(parent, gap, ends, side)
	local card = Layout.Column(parent, gap, ends, side)
	Controls.Shape(card, "surfaceContainerHigh", 16)
	return card
end

-- ---------------------------------------------------------------------------
-- Text and lines
-- ---------------------------------------------------------------------------

local function arrangeText(self, width)
	self.label:SetWidth(width)
	self.label:SetPoint("TOPLEFT")
	return ceil(self.label:GetStringHeight())
end

function Layout.Text(parent, style, role, words)
	local holder = CreateFrame("Frame", nil, parent)
	holder.label = Controls.Label(holder, style, role, words)
	holder.Arrange = arrangeText
	return holder
end

function Layout.Header(parent, words)
	return Layout.Text(parent, "titleSmall", "primary", words)
end

local function arrangeDivider(self, width)
	self.line:SetSize(width - 2 * dp(16), dp(1))
	self.line:SetPoint("TOP")
	return dp(1)
end

function Layout.Divider(parent)
	local holder = CreateFrame("Frame", nil, parent)
	holder.line = Controls.Line(holder, "outlineVariant")
	holder.Arrange = arrangeDivider
	return holder
end

-- ---------------------------------------------------------------------------
-- Controls next to each other, on a new line when one does not fit
-- ---------------------------------------------------------------------------

local function arrangeFlow(self, width)
	local gap = dp(8)
	local x, y, line = 0, 0, 0
	for _, item in ipairs(self.items) do
		if item:IsShown() then
			local wide, high = item:GetWidth(), item:GetHeight()
			if x > 0 and x + wide > width then
				x, y, line = 0, y + line + gap, 0
			end
			item:ClearAllPoints()
			item:SetPoint("TOPLEFT", x, -y)
			x, line = x + wide + gap, max(line, high)
		end
	end
	return y + line
end

function Layout.Flow(parent)
	local flow = CreateFrame("Frame", nil, parent)
	flow.items, flow.Arrange, flow.Add = {}, arrangeFlow, add
	return flow
end

-- ---------------------------------------------------------------------------
-- A row for one option, built from its entry in T.Options
-- ---------------------------------------------------------------------------

-- An option with a cvar belongs to the game, which keeps the value.
local function setToggle(def, on)
	if def.cvar then
		T.HUD.WhenSafe(function()
			C_CVar.SetCVar(def.cvar, def.write and def.write(on) or on and "1" or "0")
		end)
	else
		T.Settings.Set(def.key, on)
	end
end

local function isToggled(def)
	if def.isOn then
		return def.isOn(C_CVar.GetCVar(def.cvar))
	elseif def.cvar then
		return C_CVar.GetCVarBool(def.cvar) and true or false
	end
	return T.Settings.Get(def.key)
end

local function toggleRow(parent, def)
	local row
	local switch = Controls.Switch(parent, function(on)
		setToggle(def, on)
	end)
	row = Controls.ListItem(parent, {
		title = def.name,
		desc = def.desc,
		trailing = switch,
		onClick = function()
			switch:Toggle()
		end,
	})
	switch:SetParent(row)
	switch:SetFrameLevel(row:GetFrameLevel() + 2)
	-- The whole row works the switch, so the switch reacts to the whole row.
	row:HookScript("OnEnter", function()
		switch:Hover(true)
	end)
	row:HookScript("OnLeave", function()
		switch:Hover(false)
	end)
	row:HookScript("OnMouseDown", function()
		switch:Hold(true)
	end)
	row:HookScript("OnMouseUp", function()
		switch:Hold(false)
	end)
	switch:EnableMouse(false)
	row.Refresh = function(_, instant)
		switch:Set(isToggled(def), instant)
	end
	return row
end

local function percent(value)
	return floor(value * 100 + 0.5) .. "%"
end

local function arrangeRange(self, width)
	local pad = dp(16)
	self.title:SetPoint("TOPLEFT", pad, -dp(10))
	self.number:ClearAllPoints()
	self.number:SetPoint("TOPRIGHT", -pad, -dp(10))
	local room = width - 2 * pad
	self.title:SetWidth(room - dp(64))
	self.desc:SetWidth(room)
	self.desc:SetPoint("TOPLEFT", self.title, "BOTTOMLEFT", 0, -dp(2))
	local y = dp(10) + ceil(self.title:GetStringHeight()) + dp(2) + ceil(self.desc:GetStringHeight()) + dp(8)
	self.slider:SetPoint("TOPLEFT", pad, -y)
	self.slider:SetWidth(room)
	return y + T.dpEven(44) + dp(8)
end

-- Lets a row light up for a moment, to show the player where a search result is.
local function addFlash(row)
	local glow = Controls.Shape(row, "primary", 16, "BORDER")
	glow:SetAlpha(0)
	local mark = T.Spring.New("effectsSlow", 0, function(value)
		glow:SetAlpha(value)
	end)
	mark.stiffness = 12
	row.Flash = function()
		mark:Snap(0.3)
		mark:To(0)
	end
end

local function rangeRow(parent, def)
	local row = CreateFrame("Frame", nil, parent)
	row.title = Controls.Label(row, "bodyLarge", "onSurface", def.name)
	row.desc = Controls.Label(row, "bodyMedium", "onSurfaceVariant", def.desc)
	row.number = Controls.Label(row, "bodyLarge", "onSurfaceVariant")
	row.slider = Controls.Slider(row, {
		min = def.min,
		max = def.max,
		show = def.show or percent,
		clean = function(value)
			return T.Options.Clean(def, value)
		end,
		onMove = function(value)
			if not def.late then
				T.Settings.Set(def.key, value)
			end
		end,
		onDone = function(value)
			T.Settings.Set(def.key, value)
		end,
	})
	addFlash(row)
	row.Refresh = function(self)
		local value = T.Settings.Get(def.key)
		self.number:SetText((def.show or percent)(value))
		if not self.slider.dragging then
			self.slider:Set(value)
		end
	end
	row.Arrange = arrangeRange
	return row
end

local function arrangeChoice(self, width)
	local pad = dp(16)
	local room = width - 2 * pad
	self.title:SetPoint("TOPLEFT", pad, -dp(10))
	self.title:SetWidth(room)
	self.desc:SetWidth(room)
	self.desc:SetPoint("TOPLEFT", self.title, "BOTTOMLEFT", 0, -dp(2))
	local y = dp(10) + ceil(self.title:GetStringHeight()) + dp(2) + ceil(self.desc:GetStringHeight()) + dp(10)
	local height = self.choice:Arrange(room)
	self.choice:SetPoint("TOPLEFT", pad, -y)
	self.choice:SetSize(room, height)
	return y + height + dp(14)
end

local function choiceRow(parent, def)
	local row = CreateFrame("Frame", nil, parent)
	row.title = Controls.Label(row, "bodyLarge", "onSurface", def.name)
	row.desc = Controls.Label(row, "bodyMedium", "onSurfaceVariant", def.desc)
	local items = {}
	for i, value in ipairs(def.values) do
		items[i] = { value, def.labels[i] }
	end
	row.choice = Controls.Choice(row, items, function(value)
		T.Settings.Set(def.key, value)
	end)
	addFlash(row)
	row.Refresh = function(self)
		self.choice:Set(T.Settings.Get(def.key))
	end
	row.Arrange = arrangeChoice
	return row
end

local BUILDERS = { toggle = toggleRow, range = rangeRow, choice = choiceRow }

-- Adds a row for an option to a card, and tells the page about it.
function Layout.Option(page, card, key)
	local def = T.Options.Get(key)
	if #card.items > 0 then
		card:Add(Layout.Divider(card))
	end
	local row = card:Add(BUILDERS[def.type](card, def))
	page.rows[key] = row
	return row
end

-- A heading and a card with these options.
function Layout.Options(page, column, words, keys)
	column:Add(Layout.Header(column, words), #column.items > 0 and 16 or nil)
	local card = column:Add(Layout.Card(column, 0, 4, 0))
	for _, key in ipairs(keys) do
		Layout.Option(page, card, key)
	end
end

-- A button that is only there while something waits for a reload.
function Layout.Reload(page, column)
	local flow = column:Add(Layout.Flow(column), 16)
	flow:Add(Controls.Button(flow, "filled", T.L["Reload to apply"], function()
		ReloadUI()
	end))
	page.reload = flow
end

function Layout.RefreshReload(page)
	page.reload.off = not T.HUD.NeedsReload()
end
