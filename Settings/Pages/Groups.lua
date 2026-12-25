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
		"group.role",
		"group.fade",
		"group.target",
	})
	Layout.Options(page, column, L["Raid"], { "group.sort", "raid.flow", "raid.numbers", "raid.power", "raid.fit" })
	Layout.Options(page, column, nil, { "raid.width", "raid.height" })
	page.size = column.items[#column.items]
	page.rows["raid.width"].instead, page.rows["raid.height"].instead = "raid.fit", "raid.fit"
	Layout.Options(page, column, L["Healing"], { "group.dispel", "group.hots", "group.defensive", "group.watch", "group.missing" })
end

-- Cards that fit themselves to the raid need no size.
local function refresh(page)
	page.size.off = T.Settings.Get("raid.fit")
	Layout.RefreshReload(page)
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
	refresh = refresh,
})
