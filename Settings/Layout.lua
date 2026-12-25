--[[-----------------------------------------------------------------------------
	What settings pages are built from. Every item answers Arrange(width) with the
	height it needs, so a page is laid out again by arranging its column.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, L, dp = T.Controls, T.L, T.dp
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
		if item.off then
			-- See Window.Open: hidden is not enough with a controller.
			item:ClearAllPoints()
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
	Controls.Shape(card, "surfaceContainerHigh", 12)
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
-- cvar -> what was chosen in combat, when the game does not take it yet.
local chosen = {}

local function setToggle(def, on)
	if def.cvar then
		if InCombatLockdown() then
			chosen[def.cvar] = on
			Controls.Snack(L["Applies when combat ends"])
		end
		T.HUD.WhenSafe(function()
			if chosen[def.cvar] ~= nil then
				on, chosen[def.cvar] = chosen[def.cvar], nil
			end
			if def.bit then
				C_CVar.SetCVarBitfield(def.cvar, def.bit, on)
			else
				C_CVar.SetCVar(def.cvar, def.write and def.write(on) or on and "1" or "0")
			end
		end)
	else
		T.Settings.Set(def.key, on)
	end
end

local function isToggled(def)
	if def.cvar and chosen[def.cvar] ~= nil then
		return chosen[def.cvar]
	elseif def.bit then
		return C_CVar.GetCVarBitfield(def.cvar, def.bit) or false
	elseif def.isOn then
		return def.isOn(C_CVar.GetCVar(def.cvar))
	elseif def.cvar then
		return C_CVar.GetCVarBool(def.cvar) and true or false
	end
	return T.Settings.Get(def.key)
end

local function hold(parent, beside, switch)
	local holder = CreateFrame("Frame", nil, parent)
	for _, part in ipairs({ beside, switch }) do
		part:SetParent(holder)
		part:SetFrameLevel(holder:GetFrameLevel() + 1)
	end
	beside:SetPoint("LEFT")
	switch:SetPoint("RIGHT")
	T.Size.Bind(holder, function(self)
		self:SetSize(beside:GetWidth() + dp(8) + switch:GetWidth(), max(beside:GetHeight(), switch:GetHeight()))
	end)
	return holder
end

-- beside: a frame that stands before the switch and has its own clicks.
local function toggleRow(parent, def, beside)
	local row
	local switch = Controls.Switch(parent, function(on)
		setToggle(def, on)
	end)
	row = Controls.ListItem(parent, {
		title = def.name,
		desc = def.desc,
		trailing = beside and hold(parent, beside, switch) or switch,
		onClick = function()
			switch:Toggle()
		end,
	})
	row.trailing:SetParent(row)
	row.trailing:SetFrameLevel(row:GetFrameLevel() + 2)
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
	T.Steer.Skip(switch)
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
	Controls.AddFlash(row, 12)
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
	Controls.AddFlash(row, 12)
	row.Refresh = function(self)
		self.choice:Set(T.Settings.Get(def.key))
	end
	row.Arrange = arrangeChoice
	return row
end

-- For words the player types. They count on Enter or when the cursor leaves the field.
local function arrangeWords(self, width)
	local pad = dp(16)
	self.field:SetPoint("TOPLEFT", pad, -dp(8))
	self.field:SetWidth(width - 2 * pad)
	local height = self.field:Arrange(width - 2 * pad)
	self.field:SetHeight(height)
	return dp(8) + height + dp(12)
end

local function wordsRow(parent, def)
	local row = CreateFrame("Frame", nil, parent)
	local function keep(words)
		if T.Options.Clean(def, words) == nil then
			row.field:SetProblem(T.L["Only letters, digits, spaces and commas"])
		else
			T.Settings.Set(def.key, words)
		end
	end
	row.field = Controls.TextField(row, {
		label = def.name,
		hint = def.desc,
		letters = 100,
		surface = "surfaceContainerHigh",
		onLeave = keep,
		onCommit = function()
			row.field.box:ClearFocus()
		end,
	})
	Controls.AddFlash(row, 12)
	row.Refresh = function(self)
		local focus = self.field.box:HasFocus()
		if issecretvalue(focus) or not focus and not self.field.problem then
			self.field:SetText(T.Settings.Get(def.key))
		end
	end
	row.Arrange = arrangeWords
	return row
end

Layout.Toggle = toggleRow

local BUILDERS = { toggle = toggleRow, range = rangeRow, choice = choiceRow, words = wordsRow }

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

-- A heading (or nil) and a card with these options. needs: the option without which they do
-- nothing. They are only there while it is on.
function Layout.Options(page, column, words, keys, needs)
	local header = words and column:Add(Layout.Header(column, words), #column.items > 0 and 16 or nil)
	local card = column:Add(Layout.Card(column, 0, 4, 0), not words and 8 or nil)
	for _, key in ipairs(keys) do
		Layout.Option(page, card, key).needs = needs
	end
	if needs then
		page.waiting = page.waiting or {}
		page.waiting[#page.waiting + 1] = { needs, header, card }
	end
end

-- A button that is only there while something waits for a reload. name: where the page keeps it, for a
-- second one that the page shows and hides itself.
function Layout.Reload(page, column, name)
	local flow = column:Add(Layout.Flow(column), 16)
	flow:Add(Controls.Button(flow, "filled", T.L["Reload to apply"], function()
		ReloadUI()
	end))
	page[name or "reload"] = flow
end

function Layout.RefreshReload(page)
	page.reload.off = not T.HUD.NeedsReload()
	for _, wait in ipairs(page.waiting or {}) do
		local off = not T.Settings.Get(wait[1])
		wait[3].off = off
		if wait[2] then
			wait[2].off = off
		end
	end
end
