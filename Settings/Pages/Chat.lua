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

local function askForget()
	T.Controls.OpenDialog({
		title = L["Delete kept messages?"],
		text = L["The saved messages of this character are removed. What the chat shows now stays until the next reload and is not saved. The game keeps a copy of its last save, so they are gone from this computer only after the second reload or logout."],
		yes = L["Delete"],
		danger = true,
		onConfirm = function()
			T.Chat.Forget()
			T.Controls.Snack(L["Kept messages deleted"])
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
		Layout.Options(page, column, L["Messages"], { "game.showTimestamps", "game.chatClassColorOverride", "chat.short", "chat.hover", "chat.arrows", "bubbles.on" })
		Layout.Options(page, column, L["Earlier messages"], { "chat.keep" })
		local kept = column:Add(Layout.Flow(column), 8)
		page.forget = kept:Add(T.Controls.Button(kept, "outlined", L["Delete kept messages"], askForget, "delete"))
		Layout.Options(page, column, L["Your name and words"], { "chat.mention" })
		Layout.Options(page, column, nil, { "chat.words", "chat.mentionSound" }, "chat.mention")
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
		page.forget:SetUsable(T.Settings.Get("chat.keep"))
		page.clear:SetUsable(T.Messages.IsOn() and T.Messages.History:Count() > 0)
	end,
})
