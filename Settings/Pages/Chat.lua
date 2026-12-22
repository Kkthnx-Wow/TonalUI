--[[-----------------------------------------------------------------------------
	Chat page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

local function askClear()
	T.Controls.OpenDialog({
		title = L["Delete all conversations?"],
		text = L["Every saved whisper of this character is removed. This cannot be undone."],
		yes = L["Delete"],
		danger = true,
		onConfirm = function()
			T.Messages.History:Clear()
			T.Window.Rearrange()
		end,
	})
end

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
		Layout.Options(page, column, L["Whispers"], { "messages.on" })
		Layout.Options(page, column, nil, { "messages.sound", "messages.tone", "messages.flash" }, "messages.on")
		local buttons = column:Add(Layout.Flow(column), 8)
		page.clear = buttons:Add(T.Controls.Button(buttons, "outlined", L["Delete all conversations"], askClear, "delete"))
		local note = T.Messages.MissiveNote()
		if note then
			column:Add(Layout.Text(column, "bodyMedium", "onSurfaceVariant", note), 8)
		end
	end,
	refresh = function(page)
		Layout.RefreshReload(page)
		page.clear:SetUsable(T.Messages.IsOn() and T.Messages.History:Count() > 0)
	end,
})
