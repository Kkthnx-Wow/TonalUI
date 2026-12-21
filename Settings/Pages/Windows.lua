--[[-----------------------------------------------------------------------------
	Page for the game's own windows.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

T.Pages.Register({
	id = "windows",
	order = 68,
	icon = "account_circle",
	title = L["Windows"],
	desc = L["The game's windows in our look"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show our look on"], { "character.on", "bags.on", "bank.on", "inspect.on", "gamemenu.on" })
		Layout.Reload(page, column)
	end,
	refresh = Layout.RefreshReload,
})
