--[[-----------------------------------------------------------------------------
	Appearance page: color, dark theme, motion and size.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, Layout, L = T.Controls, T.Layout, T.L

local function classColor()
	local _, class = UnitClass("player")
	local color = RAID_CLASS_COLORS[class]
	return color and T.Color.ToHex(color.r, color.g, color.b)
end

local function useColor(hex)
	-- The color first, so the theme does not pass through the old custom color.
	T.Settings.Set("theme.color", hex)
	T.Settings.Set("theme.seed", "custom")
end

local function build(page, column)
	column:Add(Layout.Header(column, L["Color"]))
	local card = column:Add(Layout.Card(column, 16, 16, 16))
	page.choice = card:Add(Controls.Choice(card, {
		{ "class", L["Class color"] },
		{ "custom", L["Custom"] },
	}, function(value)
		T.Settings.Set("theme.seed", value)
	end))
	page.swatches = card:Add(Controls.Swatches(card, useColor))
	page.picker = card:Add(Controls.ColorPicker(card, "surfaceContainerHigh", useColor))

	-- Search results for either color option lead to this card.
	local glow = Controls.Shape(card, "primary", 16, "BORDER")
	glow:SetAlpha(0)
	local mark = T.Spring.New("effectsSlow", 0, function(value)
		glow:SetAlpha(value)
	end)
	mark.stiffness = 12
	card.Flash = function()
		mark:Snap(0.3)
		mark:To(0)
	end
	page.rows["theme.seed"] = card
	page.rows["theme.color"] = card

	column:Add(Layout.Header(column, L["Display"]), 16)
	local display = column:Add(Layout.Card(column, 0, 4, 0))
	Layout.Option(page, display, "theme.dark")
	Layout.Option(page, display, "motion.reduce")
	Layout.Option(page, display, "size.scale")
end

local function refresh(page)
	local seed, color = T.Settings.Get("theme.seed"), T.Settings.Get("theme.color")
	local custom = seed == "custom"
	page.choice:Set(seed)
	page.swatches:Set(custom and color or classColor())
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
