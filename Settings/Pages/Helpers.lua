--[[-----------------------------------------------------------------------------
	Page for what TonalUI does by itself. All of it is off until the player wants it.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

T.Pages.Register({
	id = "helpers",
	order = 70,
	icon = "handshake",
	title = L["Helpers"],
	desc = L["Merchants, quests, flights and invitations"],
	build = function(page, column)
		Layout.Options(page, column, L["At a merchant"], { "auto.repair", "auto.junk" })
		Layout.Options(page, column, L["With others and in combat"], { "auto.invite", "auto.summon", "auto.revive", "auto.quiet" })
		Layout.Options(page, column, L["Quests"], { "auto.accept", "auto.finish" })
		Layout.Options(page, column, L["On the way"], { "flight.on" })
		Layout.Reload(page, column)
	end,
	refresh = Layout.RefreshReload,
})
