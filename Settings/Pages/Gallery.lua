--[[-----------------------------------------------------------------------------
	Controls gallery: every control in every state, for checking the look in the
	game. Hidden until /tonal gallery. A developer page, so its texts stay English.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, Layout, dp = T.Controls, T.Layout, T.dp
local ipairs, floor = ipairs, math.floor

T.Options.Register({ key = "dev.gallery", type = "toggle", default = false, name = "Controls gallery", desc = "" })

local function section(column, title, gap)
	column:Add(Layout.Header(column, title), 16)
	return column:Add(Layout.Card(column, gap or 12, 16, 16))
end

local function buttons(card, change)
	local flow = card:Add(Layout.Flow(card))
	for _, kind in ipairs({ "filled", "tonal", "outlined", "text", "danger" }) do
		change(flow:Add(Controls.Button(flow, kind, kind, T.Nothing)))
	end
	change(flow:Add(Controls.IconButton(flow, "settings", T.Nothing, "A tooltip")))
end

local function slider(card, usable)
	local holder = card:Add(CreateFrame("Frame", nil, card))
	local control = Controls.Slider(holder, {
		min = 0,
		max = 100,
		clean = function(value)
			return floor(value + 0.5)
		end,
		show = tostring,
	})
	control:Set(40)
	control:SetUsable(usable)
	control:SetPoint("TOPLEFT")
	holder.Arrange = function(_, width)
		control:SetWidth(width)
		return T.dpEven(44)
	end
end

local function field(card, label, hint, change)
	local control = card:Add(Controls.TextField(card, { label = label, hint = hint, surface = "surfaceContainerHigh" }))
	change(control)
end

local function swatch(flow, role, on)
	local box = flow:Add(CreateFrame("Frame", nil, flow))
	T.Size.Bind(box, function(self)
		self:SetSize(dp(150), dp(48))
	end)
	Controls.Shape(box, role, 8)
	local label = Controls.Label(box, "labelSmall", on, role)
	label:SetPoint("CENTER")
end

local LEVELS = { "Level 1", "Level 2", "Level 3" }

local function levels(card)
	local flow = card:Add(Layout.Flow(card))
	for i, words in ipairs(LEVELS) do
		local box = flow:Add(CreateFrame("Frame", nil, flow))
		T.Size.Bind(box, function(self)
			self:SetSize(dp(120), dp(64))
		end)
		Controls.Shape(box, "surfaceContainerHigh", 12)
		Controls.Elevate(box, i, 12)
		Controls.Label(box, "labelLarge", "onSurface", words):SetPoint("CENTER")
	end
end

local function build(_, column)
	local card = section(column, "Buttons: normal, focused, disabled")
	buttons(card, T.Nothing)
	buttons(card, function(button)
		button:SetFocused(true)
	end)
	buttons(card, function(button)
		button:SetUsable(false)
	end)

	card = section(column, "Buttons with an icon, and held states")
	local held = card:Add(Layout.Flow(card))
	for _, kind in ipairs({ "filled", "tonal", "outlined", "text" }) do
		held:Add(Controls.Button(held, kind, kind, T.Nothing, "check"))
	end
	-- Hover, press and drag as they look at rest, without the pointer.
	for _, state in ipairs({ { "hover", Controls.Hover }, { "pressed", Controls.Pressed } }) do
		local button = held:Add(Controls.Button(held, "tonal", state[1], T.Nothing))
		Controls.Shape(button, "onSecondaryContainer", 20, "BORDER"):SetAlpha(state[2])
	end

	card = section(column, "Switches: off, on, off disabled, on disabled")
	local flow = card:Add(Layout.Flow(card))
	for i = 1, 4 do
		local switch = flow:Add(Controls.Switch(flow, T.Nothing))
		switch:Set(i % 2 == 0, true)
		switch:SetUsable(i <= 2)
	end

	card = section(column, "Sliders: normal, disabled")
	slider(card, true)
	slider(card, false)

	card = section(column, "Chips")
	local chips = card:Add(Controls.Choice(card, { { 1, "First" }, { 2, "Second" }, { 3, "Third" } }, T.Nothing))
	chips:Set(1)

	card = section(column, "Text fields: empty, filled, error, disabled")
	field(card, "Label", "Supporting text", T.Nothing)
	field(card, "Label", "Supporting text", function(control)
		control:SetText("Some text")
	end)
	field(card, "Label", "Supporting text", function(control)
		control:SetText("Some text")
		control:SetProblem("What went wrong")
	end)
	field(card, "Label", "Supporting text", function(control)
		control:SetText("Some text")
		control:SetUsable(false)
	end)

	card = section(column, "List items: normal, selected, disabled", 4)
	for i = 1, 3 do
		local item = card:Add(Controls.ListItem(card, { icon = "palette", title = "Title", desc = "Description", onClick = T.Nothing }))
		item:SetSelected(i == 2)
		item:SetUsable(i ~= 3)
	end

	card = section(column, "Menu, dialog, snackbar")
	flow = card:Add(Layout.Flow(card))
	local chosen = 2
	flow:Add(Controls.Button(flow, "tonal", "Open menu", function(self)
		Controls.OpenMenu(self, { { 1, "First item" }, { 2, "Second item" }, { 3, "Third item" } }, chosen, function(value)
			chosen = value
		end)
	end))
	flow:Add(Controls.Button(flow, "tonal", "Open dialog", function()
		Controls.OpenDialog({ title = "Dialog title", text = "A dialog asks for a decision before something important happens.", yes = "OK", onConfirm = T.Nothing })
	end))
	flow:Add(Controls.Button(flow, "tonal", "Show snackbar", function()
		Controls.Snack("A short message about something that happened")
	end))

	-- Samples take no mouse, so hover and pressed show only in the inventory itself.
	card = section(column, "Inventory slots (no hover here)")
	flow = card:Add(Layout.Flow(card))
	-- The question mark icon of the game.
	local ICON = 134400
	for _, record in ipairs({
		{},
		{ key = "1", icon = ICON, quality = 1 },
		{ key = "1", icon = ICON, quality = 1, count = 20 },
		{ key = "1", icon = ICON, quality = 3 },
		{ key = "1", icon = ICON, quality = 4, quest = true },
		{ key = "1", icon = ICON, quality = 2, locked = true },
		{ key = "1", icon = ICON, quality = 1, new = true },
		{ key = "1", icon = ICON, quality = 1, quest = true, starts = true },
	}) do
		record.locked, record.new, record.quest, record.starts = record.locked or false, record.new or false, record.quest or false, record.starts or false
		flow:Add(T.Inventory.Slot.Sample(flow, record))
	end

	card = section(column, "Elevation", 16)
	levels(card)

	card = section(column, "Text styles", 4)
	for _, style in ipairs({ "displayLarge", "displayMedium", "displaySmall", "headlineLarge", "headlineMedium", "headlineSmall", "titleLarge", "titleMedium", "titleSmall", "bodyLarge", "bodyMedium", "bodySmall", "labelLarge", "labelMedium", "labelSmall" }) do
		card:Add(Layout.Text(card, style, "onSurface", style))
	end

	card = section(column, "Color roles")
	flow = card:Add(Layout.Flow(card))
	for _, pair in ipairs({
		{ "primary", "onPrimary" },
		{ "primaryContainer", "onPrimaryContainer" },
		{ "secondary", "onSecondary" },
		{ "secondaryContainer", "onSecondaryContainer" },
		{ "tertiary", "onTertiary" },
		{ "tertiaryContainer", "onTertiaryContainer" },
		{ "error", "onError" },
		{ "errorContainer", "onErrorContainer" },
		{ "surface", "onSurface" },
		{ "surfaceContainerLowest", "onSurface" },
		{ "surfaceContainerLow", "onSurface" },
		{ "surfaceContainer", "onSurface" },
		{ "surfaceContainerHigh", "onSurfaceVariant" },
		{ "surfaceContainerHighest", "onSurface" },
		{ "inverseSurface", "inverseOnSurface" },
		{ "night", "onNight" },
		{ "nightRaised", "onNightVariant" },
		{ "nightContainer", "onNight" },
		{ "nightPrimary", "night" },
	}) do
		swatch(flow, pair[1], pair[2])
	end
end

T.Pages.Register({
	id = "gallery",
	order = 90,
	icon = "grid_view",
	title = "Controls gallery",
	desc = "Every control and state",
	shown = function()
		return T.Settings.Get("dev.gallery")
	end,
	build = build,
})
