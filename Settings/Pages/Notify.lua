--[[-----------------------------------------------------------------------------
	Notifications page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

T.Pages.Register({
	id = "notify",
	order = 64,
	icon = "notifications",
	title = L["Notifications"],
	desc = L["Cards for messages, mail and what the game tells you"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show"], { "notify.on", "notify.toasts" })
		Layout.Reload(page, column)
		Layout.Options(page, column, L["Cards"], { "notify.place", "notify.time" })
		Layout.Options(page, column, L["What to tell"], { "notify.whisper", "notify.mail", "notify.ready", "notify.invite", "notify.queue", "notify.level", "notify.armor", "notify.bags", "notify.waits", "notify.reload" })
	end,
	refresh = Layout.RefreshReload,
})
