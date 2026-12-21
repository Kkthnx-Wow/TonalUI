--[[-----------------------------------------------------------------------------
	HUD page: move mode and what all cards share.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, Layout, L = T.Controls, T.Layout, T.L

local function build(page, column)
	page.off = column:Add(Layout.Text(column, "bodyMedium", "onSurfaceVariant", L["TonalUI's frames are off because another addon shows its own."]))
	page.choose = column:Add(Layout.Flow(column), 16)
	page.choose:Add(Controls.Button(page.choose, "filled", L["Choose again"], function()
		T.Window.Toggle()
		T.HUD.Choose()
	end))
	page.text = column:Add(Layout.Text(column, "bodyMedium", "onSurfaceVariant", L["Drag the parts of your interface to where you want them. Each profile keeps its own places."]))
	page.move = column:Add(Layout.Flow(column), 16)
	page.move:Add(Controls.Button(page.move, "filled", L["Move frames"], function()
		local answer = T.HUD.MoveMode()
		if answer then
			Controls.Snack(answer)
		end
	end, "open_with"))
	column:Add(Layout.Header(column, L["Display"]), 16)
	Layout.Option(page, column:Add(Layout.Card(column, 0, 4, 0)), "hud.opacity")
end

local function refresh(page)
	local on = T.HUD.IsOn()
	page.off.off, page.choose.off = on, on
	page.text.off, page.move.off = not on, not on
end

T.Pages.Register({
	id = "hud",
	order = 20,
	icon = "grid_view",
	title = L["HUD"],
	desc = L["Unit frames, castbar and their places"],
	build = build,
	refresh = refresh,
})
