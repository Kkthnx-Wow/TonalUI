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
		"frame.manaRule",
		"frame.threat",
	})
	-- The look counts on nameplates too, the rest only with the player's card.
	Layout.Options(page, column, L["Combo points"], { "combo.shape", "combo.gap", "combo.colors", "combo.shine" })
	Layout.Options(page, column, nil, { "combo.height", "combo.own" }, "frame.player")
	Layout.Options(page, column, nil, { "combo.width" }, "combo.own")
	page.width = column.items[#column.items]
	page.rows["combo.width"].instead = "combo.shape"
end

-- Dots are as wide as they are high.
local function refresh(page)
	Layout.RefreshReload(page)
	if T.Settings.Get("combo.shape") == "dots" or not T.Settings.Get("frame.player") then
		page.width.off = true
	end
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
	refresh = refresh,
})
