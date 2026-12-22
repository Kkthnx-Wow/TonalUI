--[[-----------------------------------------------------------------------------
	Player and target page: which cards there are and what is on them.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

local function build(page, column)
	Layout.Options(page, column, L["Show"], { "frame.player", "frame.target", "frame.targettarget", "frame.pet", "frame.focus" })
	Layout.Reload(page, column)
	Layout.Options(page, column, L["Display"], {
		"frame.health",
		"frame.healthTarget",
		"frame.power",
		"frame.portrait",
		"frame.class",
		"class.style",
		"frame.auras",
		"frame.totems",
		"frame.mana",
	})
end

T.Pages.Register({
	id = "frames",
	order = 30,
	icon = "account_circle",
	title = L["Player and target"],
	desc = L["Cards for you and who you fight"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = build,
	refresh = Layout.RefreshReload,
})
