--[[-----------------------------------------------------------------------------
	Status bar page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

T.Pages.Register({
	id = "status",
	order = 63,
	icon = "toolbar",
	title = L["Status bar"],
	desc = L["Time, place, money and quick settings"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show"], { "status.on" })
		Layout.Reload(page, column)
		Layout.Options(page, column, L["On the left"], { "status.clock", "status.date", "status.zone", "status.coords" })
		Layout.Options(page, column, L["On the right"], { "status.mail", "status.messages", "status.friends", "status.guild", "status.money", "status.bags", "status.armor", "status.latency", "status.fps" })
		Layout.Options(page, column, L["Clock"], { "game.timeMgrUseMilitaryTime", "game.timeMgrUseLocalTime" })
	end,
	refresh = Layout.RefreshReload,
})
