--[[-----------------------------------------------------------------------------
	Tooltip page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

T.Pages.Register({
	id = "tooltip",
	order = 68,
	icon = "info",
	title = L["Tooltip"],
	desc = L["Where it stands and what it says"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show"], { "tip.on" })
		Layout.Reload(page, column)
		Layout.Options(page, column, L["Place"], { "tip.place" })
		Layout.Options(page, column, L["Contents"], { "tip.target", "tip.details", "tip.quality", "tip.calm" })
	end,
	refresh = Layout.RefreshReload,
})
