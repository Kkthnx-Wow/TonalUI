--[[-----------------------------------------------------------------------------
	Minimap page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

T.Pages.Register({
	id = "minimap",
	order = 66,
	icon = "map",
	title = L["Minimap"],
	desc = L["Its size and shape"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show"], { "map.on" })
		Layout.Reload(page, column)
		Layout.Options(page, column, L["Map"], { "map.size", "map.shape", "map.coords", "map.day" })
		Layout.Options(page, column, L["Buttons"], { "map.tray" })
	end,
	refresh = Layout.RefreshReload,
})
