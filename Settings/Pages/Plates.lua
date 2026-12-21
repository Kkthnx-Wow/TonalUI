--[[-----------------------------------------------------------------------------
	Nameplates page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

T.Pages.Register({
	id = "plates",
	order = 55,
	icon = "location_on",
	title = L["Nameplates"],
	desc = L["Cards and names over units"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show"], { "plate.on", "game.nameplateShowEnemies", "game.nameplateShowFriendlyPlayers", "game.nameplateShowFriendlyNpcs", "game.nameplateShowAll" })
		Layout.Reload(page, column)
		Layout.Options(page, column, L["Display"], { "plate.width", "plate.health", "plate.names", "plate.guild", "plate.class", "plate.auras", "plate.cast" })
		Layout.Options(page, column, L["Attention"], { "plate.threat", "plate.dim" })
	end,
	refresh = Layout.RefreshReload,
})
