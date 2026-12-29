--[[-----------------------------------------------------------------------------
	Page for the game's own windows.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L

T.Pages.Register({
	id = "windows",
	order = 68,
	icon = "account_circle",
	title = L["Windows"],
	desc = L["The game's windows in our look"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show our look on"], { "character.on", "bags.on", "bank.on", "inspect.on", "friends.on", "guild.on", "spells.on", "professions.on", "worldmap.on", "talk.on", "merchant.on", "mail.on", "finder.on", "gamemenu.on", "menus.on", "popups.on", "meter.on", "loot.on", "notices.on", "trainer.on", "auction.on", "tools.on", "binding.on", "dialogs.on", "vault.on", "legacy.on", "collections.on", "manager.on", "chatsettings.on", "scoreboard.on", "toasts.on", "films.on", "recruit.on", "cooldowns.on", "help.on", "editmode.on", "settings.on", "layerweaver.on", "callboard.on" })
		Layout.Options(page, column, L["Inside them"], { "gear.levels", "gear.room", "worldmap.coords", "worldmap.size" })
		Layout.Reload(page, column)
	end,
	refresh = Layout.RefreshReload,
})
