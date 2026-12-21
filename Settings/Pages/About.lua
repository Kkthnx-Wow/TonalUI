--[[-----------------------------------------------------------------------------
	About page: version, commands and licenses.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L
local format = string.format

local function block(column, title, ...)
	column:Add(Layout.Header(column, title), 16)
	local card = column:Add(Layout.Card(column, 8, 16, 16))
	for i = 1, select("#", ...) do
		card:Add(Layout.Text(card, "bodyMedium", "onSurface", (select(i, ...))))
	end
end

local function build(_, column)
	local version = C_AddOns.GetAddOnMetadata("TonalUI", "Version")
	column:Add(Layout.Text(column, "bodyLarge", "onSurface", format(L["Version %s"], version or "?")))
	block(column, L["Commands"], "/tonal   " .. L["Open or close this window"], "/tonal setup   " .. L["Run this setup again"], "/tonal gallery   " .. L["Show or hide the controls gallery"])
	local flow = column:Add(Layout.Flow(column), 16)
	flow:Add(T.Controls.Button(flow, "tonal", L["Run setup again"], function()
		T.Setup.Start()
	end, "restart_alt"))
	block(
		column,
		L["Licenses"],
		"Roboto: The Roboto Project Authors, SIL Open Font License 1.1",
		"Material Symbols: Google LLC, Apache License 2.0",
		"material-color-utilities: Google LLC, Apache License 2.0",
		L["The full texts are in the folder TonalUI/Media/Licenses."]
	)
end

T.Pages.Register({
	id = "about",
	order = 100,
	icon = "info",
	title = L["About"],
	desc = L["Version and licenses"],
	build = build,
})
