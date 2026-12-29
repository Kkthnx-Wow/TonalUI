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
		Layout.Options(page, column, L["Bags"], { "inventory.view", "inventory.columns" }, "inventory.on")
		Layout.Options(page, column, L["Your characters"], { "records.on", "records.tip" })
		local flow = column:Add(Layout.Flow(column), 16)
		flow:Add(T.Controls.Button(flow, "tonal", L["Look through all items"], function()
			T.Window.Toggle()
			T.Inventory.Browse.Open()
		end))
		column:Add(Layout.Text(column, "bodyMedium", "onSurfaceVariant", L["Alt-click an item to make it a favorite, again to mark it as junk, and once more to clear the mark. The junk mark only sorts an item, it does not sell it."]))
	end,
	refresh = Layout.RefreshReload,
})
