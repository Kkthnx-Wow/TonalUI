--[[-----------------------------------------------------------------------------
	Appearance page: color, dark theme, motion and size.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, Layout, L = T.Controls, T.Layout, T.L

local function build(page, column)
	column:Add(Layout.Header(column, L["Color"]))
	local card = column:Add(Layout.Card(column, 16, 16, 16))
	page.choice = card:Add(Controls.Choice(card, {
		{ "class", L["Class color"] },
		{ "custom", L["Custom"] },
	}, function(value)
		T.Settings.Set("theme.seed", value)
	end))
	page.swatches = card:Add(Controls.Swatches(card, T.Theme.UseColor))
	page.picker = card:Add(Controls.ColorPicker(card, "surfaceContainerHigh", T.Theme.UseColor))

	-- Search results for either color option lead to this card.
	local glow = Controls.Shape(card, "primary", 12, "BORDER")
	glow:SetAlpha(0)
	local mark = T.Tween.New("mark", 0, function(value)
		glow:SetAlpha(value)
	end)
	card.Flash = function()
		mark:Snap(0.3)
		mark:To(0)
	end
	page.rows["theme.seed"] = card
	page.rows["theme.color"] = card

	column:Add(Layout.Header(column, L["Display"]), 16)
	local display = column:Add(Layout.Card(column, 0, 4, 0))
	Layout.Option(page, display, "theme.dark")
	Layout.Option(page, display, "theme.contrast")
	Layout.Option(page, display, "motion.reduce")
	Layout.Option(page, display, "size.scale")
end

local function refresh(page)
	local seed, color = T.Settings.Get("theme.seed"), T.Settings.Get("theme.color")
	local custom = seed == "custom"
	page.choice:Set(seed)
	page.swatches:Set(custom and color or T.Theme.ClassColor())
	page.picker.off = not custom
	page.picker:Set(color)
end

T.Pages.Register({
	id = "appearance",
	order = 10,
	icon = "palette",
	title = L["Appearance"],
	desc = L["Color, dark theme and size"],
	build = build,
	refresh = refresh,
})
