--[[-----------------------------------------------------------------------------
	Quest tracker page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

T.Pages.Register({
	id = "tracker",
	order = 66,
	icon = "assignment",
	title = L["Quest tracker"],
	desc = L["Your quests below the minimap"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show"], { "tracker.on", "tracker.own", "tracker.card", "tracker.height" })
		Layout.Reload(page, column)
	end,
	refresh = Layout.RefreshReload,
})
