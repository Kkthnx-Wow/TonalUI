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
	desc = L["Yours, and what you lack"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show"], { "buffs.on" })
		Layout.Reload(page, column)
		Layout.Options(page, column, L["Icons"], { "buffs.size", "buffs.row" })
		Layout.Options(page, column, L["Reminders"], { "remind.on" })
		Layout.Options(page, column, nil, { "remind.buffs", "remind.weapons", "remind.pet" }, "remind.on")
	end,
	refresh = Layout.RefreshReload,
})
