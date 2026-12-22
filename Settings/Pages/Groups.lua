--[[-----------------------------------------------------------------------------
	Party and raid page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

local function build(page, column)
	Layout.Options(page, column, L["Show"], { "group.party", "group.raid", "boss.on" })
	Layout.Reload(page, column)
	Layout.Options(page, column, L["Display"], {
		"group.self",
		"group.stack",
		"group.health",
		"group.portrait",
		"group.class",
		"group.fade",
		"group.sort",
	})
	Layout.Options(page, column, L["Healing"], { "group.dispel", "group.hots", "group.defensive" })
end

T.Pages.Register({
	id = "groups",
	order = 40,
	icon = "group",
	title = L["Party and raid"],
	desc = L["Cards for your group"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = build,
	refresh = Layout.RefreshReload,
})
