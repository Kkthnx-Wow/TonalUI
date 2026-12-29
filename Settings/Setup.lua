--[[-----------------------------------------------------------------------------
	First-run setup: six steps in the settings window. Every choice is an ordinary option, so
	it applies at once and can be changed later on its own page. Only the chat setup is more:
	it replaces the chat windows, so it asks first. It runs once for each character.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, Layout, L, dp = T.Controls, T.Layout, T.L, T.dp
local ipairs, InCombatLockdown = ipairs, InCombatLockdown
local add = T.Options.Register

-- Only used here. Developer options and these have no page, so the search does not find them.
add({ key = "setup.chat", type = "toggle", default = true, name = L["Set up chat windows"], desc = L["General, Log, Whispers, Trade and Loot. Channels you joined stay"] })

-- Game options shown in the setup. The game keeps them, for all profiles.
add({
	key = "game.autoLootDefault",
	type = "toggle",
	cvar = "autoLootDefault",
	default = false,
	name = L["Auto loot"],
	desc = L["Takes everything with a click. Hold Shift for the other way"],
})
-- 2 is the end of the game's own slider on this client. Off gives the game's default back.
add({
	key = "game.cameraDistanceMaxZoomFactor",
	type = "toggle",
	cvar = "cameraDistanceMaxZoomFactor",
	default = false,
	name = L["Camera further away"],
	desc = L["As far as the game's own slider goes"],
	isOn = function(value)
		return (tonumber(value) or 0) >= 2
	end,
	write = function(on)
		return on and "2" or C_CVar.GetCVarDefault("cameraDistanceMaxZoomFactor")
	end,
})

local Setup = {}
T.Setup = Setup

-- Whether the chat setup ran in this round, for the last step.
local chatDone = false

local function text(column, words)
	return column:Add(Layout.Text(column, "bodyLarge", "onSurfaceVariant", words))
end

-- ---------------------------------------------------------------------------
-- Steps
-- ---------------------------------------------------------------------------

T.Pages.Register({
	id = "setup.welcome",
	hidden = true,
	order = 0,
	icon = "palette",
	title = L["Welcome to TonalUI"],
	desc = L["Color and theme"],
	build = function(page, column)
		text(column, L["A few questions, and your interface is ready. Everything can be changed later in these settings."])
		column:Add(Layout.Header(column, L["Color"]), 16)
		local card = column:Add(Layout.Card(column, 16, 16, 16))
		text(card, L["Every color of TonalUI is made from one. Pick your class color or any other."])
		page.choice = card:Add(Controls.Choice(card, {
			{ "class", L["Class color"] },
			{ "custom", L["Custom"] },
		}, function(value)
			T.Settings.Set("theme.seed", value)
		end))
		page.swatches = card:Add(Controls.Swatches(card, T.Theme.UseColor))
		Layout.Options(page, column, L["Display"], { "theme.dark" })
	end,
	refresh = function(page)
		local seed = T.Settings.Get("theme.seed")
		page.choice:Set(seed)
		page.swatches:Set(seed == "custom" and T.Settings.Get("theme.color") or T.Theme.ClassColor())
	end,
})

T.Pages.Register({
	id = "setup.size",
	hidden = true,
	order = 0,
	icon = "zoom_in",
	title = L["Size"],
	desc = L["How large everything is"],
	build = function(page, column)
		text(column, L["This window, your frames, bars and cards all change with it. Let go of the slider to see it."])
		Layout.Options(page, column, L["Size"], { "size.scale" })
	end,
})

-- What is always there, what opens for the character, for other people, for trade, and the rest.
local PARTS = {
	{ L["On the screen"], { "bars.on", "status.on", "map.on", "chat.on", "tip.on", "buffs.on", "tracker.on", "plate.on", "notify.on", "boss.on", "meter.on", "loot.on", "notices.on", "toasts.on", "cooldowns.on" } },
	{ L["Your character"], { "character.on", "bags.on", "bank.on", "spells.on", "professions.on", "collections.on", "legacy.on", "worldmap.on" } },
	{ L["Other players"], { "friends.on", "guild.on", "vault.on", "finder.on", "inspect.on", "manager.on", "scoreboard.on", "recruit.on" } },
	{ L["In towns"], { "talk.on", "merchant.on", "mail.on", "trainer.on", "auction.on" } },
	{ L["Menus and small windows"], { "gamemenu.on", "menus.on", "popups.on", "films.on", "dialogs.on", "tools.on", "binding.on", "chatsettings.on", "help.on", "editmode.on", "settings.on", "layerweaver.on", "callboard.on" } },
}

T.Pages.Register({
	id = "setup.parts",
	hidden = true,
	order = 0,
	icon = "grid_view",
	title = L["Parts"],
	desc = L["What TonalUI takes over"],
	build = function(page, column)
		text(column, L["Turn off what you would rather keep in the game's look or leave to another addon. These need a reload, which comes at the end."])
		for _, part in ipairs(PARTS) do
			local keys = {}
			for _, key in ipairs(part[2]) do
				-- With a controller the game's own buttons are used.
				if key ~= "bars.on" or not T.Pad.On() then
					keys[#keys + 1] = key
				end
			end
			Layout.Options(page, column, part[1], keys)
		end
	end,
})

-- The tabs the chat setup makes, as a row of small cards. Not in the colors of a button or a
-- chosen chip, since they only show.
local function tabs(column)
	local flow = column:Add(Layout.Flow(column))
	for _, words in ipairs({ L["General"], L["Log"], L["Whispers"], L["Trade"], L["Loot"] }) do
		local chip = CreateFrame("Frame", nil, flow)
		Controls.Shape(chip, "surfaceContainerHighest", 8)
		chip.label = Controls.Label(chip, "labelLarge", "onSurface", words)
		chip.label:SetPoint("CENTER")
		T.Size.Bind(chip, function(self)
			self:SetSize(math.ceil(self.label:GetStringWidth()) + 2 * dp(12), T.dpEven(32))
		end)
		flow:Add(chip)
	end
end

T.Pages.Register({
	id = "setup.chat",
	hidden = true,
	order = 0,
	icon = "chat",
	title = L["Chat"],
	desc = L["Tabs, names and time"],
	build = function(page, column)
		text(column, L["Your chat gets these tabs. Whispers, trade and loot each have their own, so the first tab stays readable."])
		local card = column:Add(Layout.Card(column, 16, 16, 16))
		tabs(card)
		Layout.Options(page, column, L["Chat"], { "setup.chat", "messages.on", "game.chatClassColorOverride", "game.showTimestamps" })
	end,
})

T.Pages.Register({
	id = "setup.game",
	hidden = true,
	order = 0,
	icon = "tune",
	title = L["Game settings"],
	desc = L["A few the game leaves off"],
	build = function(page, column)
		text(column, L["Options of the game itself, for all your characters. They show how the game has them now."])
		Layout.Options(page, column, L["Game settings"], { "game.autoLootDefault", "game.ActionButtonUseKeyDown", "game.cameraDistanceMaxZoomFactor" })
		Layout.Options(page, column, L["Nameplates"], { "game.nameplateShowEnemies" })
	end,
})

T.Pages.Register({
	id = "setup.done",
	hidden = true,
	order = 0,
	icon = "check",
	title = L["Ready"],
	desc = L["What comes next"],
	build = function(page, column)
		page.summary = text(column, "")
		column:Add(Layout.Header(column, L["Good to know"]), 16)
		local card = column:Add(Layout.Card(column, 8, 16, 16))
		for _, words in ipairs({
			"/tonal   " .. L["Open or close this window"],
			"/tonal move   " .. L["Move parts of the screen"],
			"/tonal bind   " .. L["Set keys by pointing at buttons"],
			"/tonal setup   " .. L["Run this setup again"],
		}) do
			card:Add(Layout.Text(card, "bodyMedium", "onSurface", words))
		end
	end,
	refresh = function(page)
		local words = (chatDone or T.HUD.NeedsReload()) and L["Some of your choices need a reload. The button below does it."] or L["Everything is in place."]
		if chatDone then
			words = L["Your chat windows are set up."] .. " " .. words
		end
		page.summary.label:SetText(words)
	end,
})

local STEPS = { "setup.welcome", "setup.size", "setup.parts", "setup.chat", "setup.game", "setup.done" }
-- With a controller the chat may not open in a fight between its setup and the reload, so the step
-- with the reload comes right after it.
local PAD_STEPS = { "setup.welcome", "setup.size", "setup.parts", "setup.game", "setup.chat", "setup.done" }

-- ---------------------------------------------------------------------------
-- Running it
-- ---------------------------------------------------------------------------

-- The chat setup changes tables of the game's chat windows. Until a reload the game would take
-- them for ours, which can stop it from showing lines it keeps secret.
local function needsReload()
	return chatDone or T.HUD.NeedsReload()
end

local function last(at)
	return at == #STEPS
end

local function chatThenOn()
	local done, hidden = T.Chat.Setup()
	if hidden then
		Controls.Snack(L["The game keeps the chat to itself right now. Nothing was changed, run /tonal setup again later"])
	elseif not done then
		Controls.Snack(L["Chat setup waits until the fight is over. Run /tonal setup again then"])
	end
	return done
end

function Setup.Start()
	chatDone = false
	local steps = T.Pad.On() and PAD_STEPS or STEPS
	T.Window.Setup({
		steps = steps,
		next = function(at)
			if last(at) then
				return needsReload() and L["Reload now"] or L["Done"]
			end
			return L["Next"]
		end,
		-- Leaving the chat step with its switch on replaces the windows, after a question.
		leave = function(at)
			if steps[at] ~= "setup.chat" or not T.Settings.Get("setup.chat") or not T.Chat or not T.Chat.Setup then
				return true
			end
			Controls.OpenDialog({
				title = L["Set up chat windows?"],
				text = L["Your chat windows are replaced by the five tabs. Channels you joined stay."],
				yes = L["Set up"],
				onConfirm = function()
					chatDone = chatThenOn()
					T.Window.Step(at + 1)
				end,
			})
			return false
		end,
		done = function(skipped)
			T.Settings.SetSetupDone()
			if skipped then
				-- The chat was set up on an earlier step.
				print("TonalUI: " .. (needsReload() and L["Setup closed. What you changed takes effect after /reload. /tonal setup opens it again"] or L["Setup closed. /tonal setup opens it again"]))
			elseif needsReload() then
				ReloadUI()
			end
		end,
	})
end

-- Once for each character, a few seconds after the world appears, never in a fight or a film.
local waiting, postponed = false, false

local function startWhenCalm()
	if T.Settings.IsSetupDone() or T.Window.InSetup() then
		return
	end
	if InCinematic and InCinematic() then
		waiting = true
		return
	end
	-- One question at a time: which interface should run comes first.
	if T.HUD.IsAsking() then
		postponed = true
		return
	end
	-- After the fight everything above is asked again: the player may have opened it by hand.
	if InCombatLockdown() then
		T.HUD.WhenSafe(startWhenCalm)
		return
	end
	Setup.Start()
end

T.Listen("ConflictAnswered", function()
	if postponed then
		postponed = false
		startWhenCalm()
	end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("CINEMATIC_STOP")
events:SetScript("OnEvent", function(self, event, login, reload)
	if event == "CINEMATIC_STOP" then
		if waiting then
			waiting = false
			C_Timer.After(1, startWhenCalm)
		end
		return
	end
	if login or reload then
		self:UnregisterEvent("PLAYER_ENTERING_WORLD")
		C_Timer.After(3, startWhenCalm)
	end
end)
