--[[-----------------------------------------------------------------------------
	Page for the inventory.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

T.Pages.Register({
	id = "inventory",
	order = 67.5,
	icon = "backpack",
	title = L["Inventory"],
	desc = L["All your bags in one window"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show"], { "inventory.on" })
		Layout.Reload(page, column)
		Layout.Options(page, column, L["Bags"], { "inventory.view", "inventory.columns" })
		column:Add(Layout.Text(column, "bodyMedium", "onSurfaceVariant", L["Alt-click an item to make it a favorite, again to mark it as junk, and once more to clear the mark. Marked junk is never sold by TonalUI."]))
	end,
	refresh = Layout.RefreshReload,
})
