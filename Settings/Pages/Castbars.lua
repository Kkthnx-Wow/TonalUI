--[[-----------------------------------------------------------------------------
	Castbars page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

local function build(page, column)
	Layout.Options(page, column, L["Show"], { "cast.player", "cast.target", "cast.focus" })
	Layout.Reload(page, column)
	Layout.Options(page, column, L["Display"], {
		"cast.icon",
		"cast.time",
		"cast.latency",
		"cast.alert",
	})
end

T.Pages.Register({
	id = "castbars",
	order = 50,
	icon = "hourglass_top",
	title = L["Castbars"],
	desc = L["Casts of you, your target and focus"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = build,
	refresh = Layout.RefreshReload,
})
