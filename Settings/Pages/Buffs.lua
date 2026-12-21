--[[-----------------------------------------------------------------------------
	Buffs page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

T.Pages.Register({
	id = "buffs",
	order = 67,
	icon = "shield",
	title = L["Buffs"],
	desc = L["Yours, beside the minimap"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show"], { "buffs.on" })
		Layout.Reload(page, column)
		Layout.Options(page, column, L["Icons"], { "buffs.size", "buffs.row" })
	end,
	refresh = Layout.RefreshReload,
})
