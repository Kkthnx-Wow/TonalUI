-- The first-run setup: when it opens, its steps, the chat setup, skipping, and that it fits.
local Fake = require("fake")

local function start(options)
	options = options or {}
	if options.firstRun == nil then options.firstRun = true end
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD", true, false)
	return T, client, client.env
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function wait(client, seconds)
	for _ = 1, seconds * 10 do client:update(0.1) end
end

local function shown(env) return env.TonalUIWindow ~= nil and env.TonalUIWindow:IsShown() end

local function titles(env)
	local list = {}
	for _, frame in ipairs(env.FCFDock_GetChatFrames(env.GENERAL_CHAT_DOCK)) do list[#list + 1] = frame.title end
	return table.concat(list, ", ")
end

local function has(list, value)
	for _, v in ipairs(list) do if v == value then return true end end
	return false
end

test("the setup opens once, a few seconds after the first login, and waits out a fight", function()
	local T, client, env = start()
	wait(client, 1)
	equal(shown(env), false, "not at once")
	client.combat = true
	wait(client, 3)
	equal(shown(env), false, "not in a fight")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	equal(shown(env), true)
	equal(T.Window.InSetup(), true)
	-- A later login of the same character does not open it again.
	client:click(client:button("Skip"))
	equal(shown(env), false)
	equal(T.Settings.IsSetupDone(), true)
	assert(client.printed[#client.printed]:find("/tonal setup", 1, true), "tells how to open it again")
	local saved = env.TonalUIDB
	local again = Fake.new({ saved = saved, firstRun = true })
	again:loadAll()
	again:event("PLAYER_LOGIN")
	again:event("PLAYER_ENTERING_WORLD", true, false)
	wait(again, 5)
	equal(shown(again.env), false)
	noErrors(client)
end)

test("the steps go forward and back, and the chat setup asks before it makes five tabs", function()
	local T, client, env = start()
	env.ChatFrame1.channelList = { "General", "Trade", "Mages" }
	env.ChatFrame2.channelList = { "TradeLocal" }
	client.missingGroups = { GUILD_DISCORD = true }
	wait(client, 4)
	equal(shown(env), true)
	local back = client:button("Back")
	equal(back.state.usable, false, "nothing before the first step")
	-- The color applies at once.
	T.Settings.Set("theme.dark", false)
	client:click(client:button("Next"))
	client:click(client:button("Back"))
	client:click(client:button("Next"))
	client:click(client:button("Next"))
	-- Parts: turning one off asks for a reload at the end.
	T.Settings.Set("bags.on", false)
	client:click(client:button("Next"))
	-- Chat: Next asks first, and nothing changes before the answer.
	client:click(client:button("Next"))
	equal(client.chatReset, nil)
	client:click(client:button("Set up"))
	equal(client.chatReset, 1)
	equal(titles(env), "General, Combat Log, Whispers, Trade, Loot")
	local general, trade = env.ChatFrame1, env.ChatFrame4
	equal(table.concat(general.channelList, ","), "General,Mages", "joined channels stay")
	equal(table.concat(trade.channelList, ","), "Trade,TradeLocal", "trade channels move")
	assert(has(env.ChatFrame3.messageTypeList, "WHISPER") and not has(general.messageTypeList, "WHISPER"), "whispers in their own tab")
	assert(has(env.ChatFrame5.messageTypeList, "LOOT") and not has(general.messageTypeList, "LOOT"), "loot in its own tab")
	assert(not has(general.messageTypeList, "GUILD_DISCORD"), "a group the client lacks is skipped")
	-- Game settings show the game's values.
	client.cvars.autoLootDefault = "1"
	client:click(client:button("Next"))
	client:click(client:button("Back"))
	client:click(client:button("Next"))
	-- The last step reloads, because a part was turned off.
	local reloads = client.reloads
	client:click(client:button("Reload now"))
	equal(client.reloads, reloads + 1)
	equal(shown(env), false)
	equal(T.Settings.IsSetupDone(), true)
	noErrors(client)
end)

test("the chat setup can be left out, and the setup can run again", function()
	local T, client, env = start()
	wait(client, 4)
	for _ = 1, 3 do client:click(client:button("Next")) end
	T.Settings.Set("setup.chat", false)
	client:click(client:button("Next"))
	equal(client.chatReset, nil)
	client:click(client:button("Next"))
	client:click(client:button("Done"))
	equal(shown(env), false)
	equal(client.reloads, 0)
	env.SlashCmdList.TONALUI("setup")
	equal(shown(env), true)
	equal(T.Window.InSetup(), true)
	-- Closing the window ends it as skipped; the window opens as usual afterwards.
	env.TonalUIWindow:Hide()
	equal(T.Window.InSetup(), false)
	env.SlashCmdList.TONALUI("")
	equal(env.TonalUIWindow.search:IsShown(), true)
	noErrors(client)
end)

test("every step fits its window in every language and size", function()
	for _, locale in ipairs({ "enUS", "deDE", "ruRU", "koKR" }) do
		for _, scale in ipairs({ 0.8, 1.4 }) do
			local T, client, env = start({ locale = locale, height = 768 })
			T.Settings.Set("size.scale", scale)
			T.Setup.Start()
			for step = 1, 6 do
				T.Window.Step(step)
				client:settle()
				local window = env.TonalUIWindow
				local wl, wb, wr, wt = window:rect()
				local bar = window.main
				for _, w in ipairs(client.widgets) do
					if w.kind == "FontString" and w:IsVisible() and (w.text or "") ~= "" then
						-- What scrolls may stand below the window; only its width counts.
						local at, scrolls = w, false
						while at and at ~= window do
							scrolls = scrolls or at == window.scroll
							at = at.parent
						end
						if at then
							local l, b, _, t = w:rect()
							local wide = w:GetStringWidth()
							assert(l >= wl - 0.5 and l + wide <= wr + 0.5 and (scrolls or (b >= wb - 0.5 and t <= wt + 0.5)),
								("%s %.1f step %d: %q leaves the window (%d..%d of %d..%d, %d..%d of %d..%d)"):format(locale, scale, step, w.text, l, l + wide, wl, wr, b, t, wb, wt))
						end
					end
				end
				-- The buttons do not overlap.
				local back, skip, nextButton = bar and window.bar.back, window.bar.skip, window.bar.next
				local _, _, br = back:rect()
				local nl = nextButton:rect()
				if skip:IsShown() then
					local sl, _, sr = skip:rect()
					assert(br <= sl and sr <= nl, locale .. ": buttons overlap")
				else
					assert(br <= nl, locale .. ": buttons overlap")
				end
			end
			noErrors(client)
		end
	end
end)

test("after the setup the window opens on the settings, not on its last step", function()
	for _, last in ipairs({ "Skip", "Done" }) do
		local T, client, env = start({ firstRun = false })
		T.Setup.Start()
		T.Settings.Set("setup.chat", false)
		for _ = 1, last == "Skip" and 1 or 5 do client:click(client:button("Next")) end
		client:click(client:button(last))
		client:settle()
		env.SlashCmdList.TONALUI("")
		equal(env.TonalUIWindow.heading.text, "Appearance", last)
		equal(env.TonalUIWindow.bar:IsShown(), false)
		noErrors(client)
	end
end)

test("a setup opened by hand in a fight is not started over when the fight ends", function()
	local _, client, env = start()
	client.combat = true
	wait(client, 4)
	env.SlashCmdList.TONALUI("setup")
	client:click(client:button("Next"))
	client:click(client:button("Next"))
	local step, lines = env.TonalUIWindow.heading.text, #client.printed
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	equal(env.TonalUIWindow.heading.text, step)
	equal(#client.printed, lines)
	noErrors(client)
end)

test("the setup waits for the answer to which interface should run", function()
	local T, client, env = start({ addons = { KkthnxUI = true } })
	wait(client, 5)
	equal(env.TonalUIConflict:IsShown(), true)
	equal(T.Window.InSetup(), false)
	client:click(client:button("Keep KkthnxUI"))
	client:settle()
	equal(env.TonalUIConflict:IsShown(), false)
	equal(T.Window.InSetup(), true)
	noErrors(client)
end)

-- HasFocus() can answer with a hidden value, and with a controller the game tests it while it changes its windows.
test("with a controller the chat setup changes nothing while the focus is hidden, and is followed by the reload", function()
	local T, client, env = start({ gamepad = true })
	wait(client, 4)
	local function chatStep()
		for _ = 1, 4 do client:click(client:button("Next")) end
		client:click(client:button("Next"))
		client:click(client:button("Set up"))
	end
	local box = env.ChatFrame2.editBox
	local real = box.HasFocus
	box.HasFocus = function() return Fake.hide(false) end
	chatStep()
	equal(client.chatReset, nil)
	equal(T.Window.InSetup(), true)
	noErrors(client)
	box.HasFocus = real
	T.Setup.Start()
	chatStep()
	equal(client.chatReset, 1)
	local reloads = client.reloads
	client:click(client:button("Reload now"))
	equal(client.reloads, reloads + 1)
	noErrors(client)
end)

test("the setup stays at its step while the game hides everything, and a chat setup alone asks for a reload", function()
	local T, client, env = start()
	wait(client, 4)
	client:click(client:button("Next"))
	env.UIParent:Hide()
	env.UIParent:Show()
	equal(T.Window.InSetup(), true)
	equal(T.Settings.IsSetupDone(), false)
	client:click(client:button("Next")); client:click(client:button("Next")); client:click(client:button("Next"))
	client:click(client:button("Set up"))
	client:click(client:button("Next"))
	assert(client:button("Reload now"), "the game's chat windows are clean only after a reload")
	noErrors(client)
end)

test("the setup offers our action bars only with a mouse", function()
	for _, pad in ipairs({ false, true }) do
		local T, client = start({ gamepad = pad, saved = { version = 1, profiles = { Default = { ["bags.on"] = false } } } })
		wait(client, 4)
		T.Window.Step(3)
		client:settle()
		local seen = {}
		for _, w in ipairs(client.widgets) do if w.kind == "FontString" and w.text and w:IsVisible() then seen[w.text] = true end end
		equal(seen["TonalUI's action bars"] or false, not pad)
		equal(seen["Status bar"], true, "the others stay")
		noErrors(client)
	end
end)
