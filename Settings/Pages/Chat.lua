--[[-----------------------------------------------------------------------------
	Chat page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

T.Pages.Register({
	id = "chat",
	order = 69,
	icon = "chat",
	title = L["Chat"],
	desc = L["Its windows, messages and speech bubbles"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show"], { "chat.on", "chat.fade" })
		Layout.Reload(page, column)
		Layout.Options(page, column, L["Size"], { "chat.width", "chat.height" })
		Layout.Options(page, column, L["Messages"], { "game.showTimestamps", "game.chatClassColorOverride", "bubbles.on" })
		Layout.Options(page, column, L["Whispers"], { "messages.on", "messages.sound", "messages.tone", "messages.flash" })
		local note = T.Messages.MissiveNote()
		if note then
			column:Add(Layout.Text(column, "bodyMedium", "onSurfaceVariant", note), 8)
		end
	end,
	refresh = Layout.RefreshReload,
})
