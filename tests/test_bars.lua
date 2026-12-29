local Fake = require("fake")

local function start(options)
	options = options or {}
	options.keys = options.keys or { ACTIONBUTTON1 = { "1" }, ACTIONBUTTON2 = { "2", "SHIFT-MOUSEWHEELUP" }, MULTIACTIONBAR1BUTTON3 = { "CTRL-NUMPAD4" } }
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	return T, client
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function slot(T, bar, i) return T.Bars.Kit:GetSlot(T.Bars.List[bar].buttons[i]) end
local function spell(changes)
	local a = { icon = 136243 }
	for k, v in pairs(changes or {}) do a[k] = v end
	return a
end

test("the stand-in client refuses attributes of protected frames in a fight", function()
	local _, client = start()
	local env = client.env
	local frame = env.CreateFrame("Button", nil, env.UIParent, "SecureActionButtonTemplate")
	frame:SetAttribute("type", "spell")
	client.combat = true
	local ok, why = pcall(frame.SetAttribute, frame, "type", "item")
	assert(not ok and tostring(why):find("blocked in combat: SetAttribute", 1, true), tostring(why))
	-- What the game does itself goes on, and afterwards the client is as strict as before.
	client:asGame(function() frame:SetAttribute("type", "item") end)
	equal(pcall(frame.SetAttribute, frame, "type", "macro"), false)
end)

test("bars 1 to 3 show the same slots as the game's bars", function()
	local T, client = start()
	equal(#T.Bars.List, 5)
	equal(slot(T, 1, 1), 1)
	equal(slot(T, 2, 1), 61)
	equal(slot(T, 3, 12), 60)
	noErrors(client)
end)

test("bar 1 turns the page with pages, forms and vehicles, also in combat", function()
	local T, client = start()
	client.combat = true
	client.form = 1
	client:drive()
	equal(slot(T, 1, 1), 73)
	client.page = 2
	client:drive()
	equal(slot(T, 1, 1), 13, "a page chosen by hand wins over a form")
	client.vehicle = true
	client:drive()
	equal(slot(T, 1, 1), 361)
	equal(T.Bars.List[2]:IsShown(), false)
	client.vehicle, client.page, client.form = false, 1, 0
	client:drive()
	equal(slot(T, 1, 1), 1)
	equal(T.Bars.List[2]:IsShown(), true)
	equal(slot(T, 2, 1), 61, "the other bars keep their page")
	noErrors(client)
end)

test("the game's keys press our buttons, every key of a button, and settle", function()
	local T, client = start()
	equal(client.overrides["1"].name, "TonalUIBar1Button1")
	equal(client.overrides["2"].name, "TonalUIBar1Button2")
	equal(client.overrides["SHIFT-MOUSEWHEELUP"].name, "TonalUIBar1Button2")
	equal(client.overrides["CTRL-NUMPAD4"].name, "TonalUIBar2Button3")
	local routes = client.routes
	client:event("UPDATE_BINDINGS")
	equal(client.routes, routes, "nothing changed")
	noErrors(client)
end)

test("a key changed in combat shows at once and works when combat ends", function()
	local T, client = start()
	client.combat = true
	client.keys.ACTIONBUTTON1 = { "F" }
	client:event("UPDATE_BINDINGS")
	equal(client.overrides["1"].name, "TonalUIBar1Button1")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(client.overrides["1"], nil)
	equal(client.overrides.F.name, "TonalUIBar1Button1")
	noErrors(client)
end)

test("keys are short enough for a corner", function()
	local T = start()
	for key, short in pairs({ ["1"] = "1", ["SHIFT-1"] = "S1", ["ALT-CTRL-SHIFT-F"] = "ACSF", ["SHIFT-MOUSEWHEELUP"] = "SWU", BUTTON4 = "M4", ["CTRL-NUMPAD4"] = "CN4",
		["-"] = "-", ["SHIFT--"] = "S-", F12 = "F12", NUMPADPLUS = "N+" }) do
		equal(T.Bars.ShortKey(key), short)
	end
end)

test("a button shows its icon, count and cooldown, though the game hides the numbers", function()
	local T, client = start({ actions = { [1] = spell({ count = 20, cooldown = { start = 990, stop = 1009 } }), [2] = spell({ range = false }), [3] = spell({ usable = false, noMana = true }) } })
	local b = T.Bars.List[1].buttons
	equal(b[1].icon.texture, 136243)
	equal(b[1].Count.text, "20")
	local shown
	for _, part in ipairs(b[1].TextOverlay.children) do shown = shown or part.text == "1" and part.painted and part:IsVisible() end
	equal(shown, true, "the key")
	equal(b[1].cooldown.numbers.text, "9")
	equal(b[2].icon.painted[1] > b[2].icon.painted[3], true, "too far is red")
	equal(b[3].icon.painted[3] > b[3].icon.painted[1], true, "no power is blue")
	equal(b[4].icon:IsShown(), false)
	equal(b[4].alpha, 1, "empty slots stay visible")
	noErrors(client)
end)

test("a highlighted spell glows, and is still with less motion", function()
	local T, client = start({ actions = { [1] = spell({ spell = 77 }) } })
	local function glow()
		for _, part in ipairs(T.Bars.List[1].buttons[1].children) do if part.breath then return part end end
	end
	equal(glow(), nil)
	client:event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 77)
	equal(glow():IsVisible(), true)
	equal(glow().breath.playing, true)
	T.Settings.Set("motion.reduce", true)
	equal(glow().breath.playing, false)
	client:event("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 77)
	equal(glow():IsVisible(), false)
	noErrors(client)
end)

-- The game's own experience bars, menu and map instead of ours.
local function stock(set)
	set = set or {}
	set["xp.on"], set["status.on"], set["map.on"] = false, false, false
	return set
end

-- Every mover and the game's bars beside ours, for overlaps.
local function boxes(T, client)
	local list = {}
	for _, id in ipairs({ "player", "target", "castbar", "targettarget", "bar1", "bar2", "bar3", "bar4", "bar5", "experience", "minimap" }) do
		for _, m in ipairs(T.HUD.Movers) do
			if m.id == id and T.HUD.IsUsed(m) then
				local l, b, w, h = T.HUD.Rect(m)
				list[#list + 1] = { id, l, b, l + w, b + h }
			end
		end
	end
	for _, name in ipairs({ "RightManagedFrameContainer", "PetActionBar", "StanceBar", "MicroMenuContainer", "BagsBar", "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer",
		"TonalUIStatusBar", "BuffFrame" }) do
		local f = client.env[name]
		if f and f:IsVisible() then list[#list + 1] = { name, f:rect() } end
	end
	return list
end

local function noOverlap(T, client, what, scale)
	local list = boxes(T, client)
	equal(#list >= 10, true)
	for i, a in ipairs(list) do
		assert(a[2] >= 0 and a[4] <= client.width, what .. ": " .. a[1] .. " leaves the screen")
		for k = i + 1, #list do
			local b = list[k]
			if math.min(a[4], b[4]) - math.max(a[2], b[2]) > 0.5 and math.min(a[5], b[5]) - math.max(a[3], b[3]) > 0.5 then
				-- A long quest list can reach that card at a large size.
				local long = scale > 1 and (a[1] .. b[1]):find("targettarget") and (a[1] .. b[1]):find("RightManaged")
				if not long then error(what .. ": " .. a[1] .. " lies on " .. b[1]) end
			end
		end
	end
end

test("nothing overlaps at the default places, with none, one or two experience bars", function()
	for _, height in ipairs({ 1080, 1440, 2160 }) do
		for _, scale in ipairs({ 0.8, 1, 1.15 }) do
			for experience = 0, 2 do
				local what = height .. " at " .. scale .. " with " .. experience
				local T, client = start({ height = height, experience = experience > 0 and experience or nil, set = stock({ ["size.scale"] = scale }) })
				noOverlap(T, client, what .. " of the game", scale)
				noErrors(client)
				T, client = start({ height = height, set = { ["size.scale"] = scale }, shell = { canLevel = experience > 0, honorShown = experience == 2 } })
				noOverlap(T, client, what, scale)
				noErrors(client)
			end
		end
	end
end)

test("the game's own bars are put away, the others keep their feed", function()
	local T, client = start({ set = stock() })
	local env = client.env
	for _, name in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBar7", "OverrideActionBar" }) do equal(env[name]:IsVisible(), false, name) end
	for _, name in ipairs({ "RightManagedFrameContainer", "PetActionBar", "StanceBar", "MicroMenuContainer", "BagsBar", "MainMenuBarVehicleLeaveButton" }) do equal(env[name]:IsVisible(), true, name) end
	equal(env.ActionBarController:IsEventRegistered("UPDATE_SHAPESHIFT_FORMS"), true)
	equal(env.ActionBarController:IsEventRegistered("ACTIONBAR_PAGE_CHANGED"), false)
	equal(env.ActionBarButtonEventsFrame:IsEventRegistered("ACTIONBAR_PAGE_CHANGED"), false)
	local _, shaman = start({ class = "SHAMAN" })
	equal(shaman.env.ActionBarButtonEventsFrame:IsEventRegistered("ACTIONBAR_PAGE_CHANGED"), true)
	noErrors(client)
end)

test("the game stacking its bars changes nothing, in and out of combat", function()
	for _, height in ipairs({ 1080, 1440 }) do
		for experience = 0, 2 do
			local T, client = start({ height = height, experience = experience > 0 and experience or nil, set = stock() })
			local before = boxes(T, client)
			for _, combat in ipairs({ false, true }) do
				client.combat = combat
				client:stack()
				client:update(0.01)
				for i, box in ipairs(boxes(T, client)) do
					for k = 2, 5 do near(box[k], before[i][k], 0.01, height .. " " .. box[1]) end
				end
			end
			noErrors(client)
		end
	end
end)

test("a pet called in combat gets its bar beside ours at once", function()
	local T, client = start({ pet = false, moved = { StanceBar = true } })
	client.combat = true
	client:show("PetActionBar", true)
	local _, bottom, right = client.env.PetActionBar:rect()
	local left, low = T.Bars.List[1]:rect()
	near(right, left - T.dp(8), 0.01)
	near(bottom, low, 0.01)
	noErrors(client)
end)

test("the bars sink when an experience bar goes, and rise when it comes", function()
	local T, client = start({ experience = 2, set = stock() })
	local function low() return select(2, T.Bars.List[1]:rect()) end
	local high = low()
	client.env.SecondaryStatusTrackingBarContainer:Hide()
	client:update(0.01)
	equal(low() < high, true)
	client.env.SecondaryStatusTrackingBarContainer:Show()
	client:update(0.01)
	equal(low(), high)
	noErrors(client)
end)

test("loot rolls and timers stand above our bars and the castbar", function()
	local T, client = start()
	local frame = client.env.BottomManagedFrameContainer
	local function clear()
		for _, list in ipairs(boxes(T, client)) do
			if list[1] == "castbar" or list[1] == "bar3" then assert(select(2, frame:rect()) >= list[5], list[1]) end
		end
		-- The buffs at the top work out their own height too, and once pushed all of it up there.
		assert(select(2, frame:rect()) < client.env.UIParent:GetHeight() / 2)
	end
	clear()
	client:stack()
	clear()
	noErrors(client)
end)

test("the range check of every slot we show is on", function()
	local _, client = start({ actions = { [1] = spell(), [61] = spell() } })
	equal(client.ranges[1], true)
	equal(client.ranges[61], true)
	noErrors(client)
end)

test("in Edit Mode the player moves things, and the rest returns afterwards", function()
	local T, client = start({ set = stock() })
	local env = client.env
	local pet = env.PetActionBar
	local home = pet:rect()
	client:edit(true)
	near(pet:rect(), home, 0.01, "shown where it will be")
	-- The game sets the place before it knows that it is no longer the default one.
	env.MicroMenuContainer:ClearAllPoints()
	env.MicroMenuContainer:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 300, 300)
	near(env.MicroMenuContainer:rect(), 300, 0.01)
	env.MicroMenuContainer.default = false
	client:edit(false)
	near(env.MicroMenuContainer:rect(), 300, 0.01)
	near(pet:rect(), home, 0.01)
	noErrors(client)
end)

-- Every card that tells of a reload.
local function reloads(T)
	local list = {}
	for _, entry in ipairs(T.Notify.List()) do if entry.kind == "reload" then list[#list + 1] = entry end end
	return list
end

test("switching between mouse and controller offers a reload, once a session", function()
	for _, pad in ipairs({ false, true }) do
		for _, bars in ipairs({ true, false }) do
			local options = { gamepad = pad, set = { ["bars.on"] = bars, ["bags.on"] = false } }
			local T, client = start(options)
			local said
			client.env.print = function(text) said = text end
			client:event("INPUT_DEVICE_INTERFACE_TRANSITION")
			equal(#reloads(T), 0, "the same interface as at login")
			options.gamepad = not pad
			client:event("INPUT_DEVICE_INTERFACE_TRANSITION")
			local card = reloads(T)[1]
			equal(#reloads(T), 1, "bars.on " .. tostring(bars))
			equal(card.title, pad and "Reload for mouse and keyboard" or "Reload for a controller")
			equal(card.text:find("/reload") ~= nil, true)
			equal(card.open, client.env.ReloadUI)
			client:event("INPUT_DEVICE_INTERFACE_TRANSITION")
			equal(#reloads(T), 1, "told again of the same one")
			options.gamepad = pad
			client:event("INPUT_DEVICE_INTERFACE_TRANSITION")
			equal(#reloads(T), 0, "back again, and there is nothing to reload for")
			options.gamepad = not pad
			client:event("INPUT_DEVICE_INTERFACE_TRANSITION")
			equal(#reloads(T), 0, "once a session")
			equal(said, nil, "a card, not a chat line")
			noErrors(client)
		end
	end
end)

test("the offer of a reload waits for the end of a fight, and goes when the player is back", function()
	for _, back in ipairs({ false, true }) do
		local options = {}
		local T, client = start(options)
		client.combat, options.gamepad = true, true
		client:event("INPUT_DEVICE_INTERFACE_TRANSITION")
		equal(#reloads(T), 0, "in a fight")
		if back then
			options.gamepad = false
			client:event("INPUT_DEVICE_INTERFACE_TRANSITION")
		end
		client.combat = false
		client:event("PLAYER_REGEN_ENABLED")
		equal(#reloads(T), back and 0 or 1)
		noErrors(client)
	end
end)

test("the card for a reload has room for its title in every language", function()
	for _, locale in ipairs({ "enUS", "deDE", "frFR", "koKR", "ruRU", "zhCN", "zhTW" }) do
		for _, pad in ipairs({ false, true }) do
			for _, height in ipairs({ 720, 1080, 1440 }) do
				local options = { gamepad = pad, locale = locale, height = height, set = { ["bags.on"] = false } }
				local T, client = start(options)
				options.gamepad = not pad
				client:event("INPUT_DEVICE_INTERFACE_TRANSITION")
				client:settle()
				local title
				for _, card in ipairs(T.Notify.Holder().children) do if card.entry and card.entry.kind == "reload" then title = card.title end end
				local room = title:GetWidth()
				title:SetWidth(0)
				local wide = title:GetStringWidth()
				assert(wide <= room, ("%s at %d: %s takes %d of %d"):format(locale, height, title.text, wide, room))
				noErrors(client)
			end
		end
	end
end)

test("our bars stay ours for the session when a controller comes later", function()
	local options = {}
	local T = start(options)
	options.gamepad = true
	equal(T.Bars.Wanted(), true)
end)

test("what the player moved in Edit Mode stays there", function()
	local _, client = start({ moved = { MicroMenuContainer = true } })
	equal((client.env.MicroMenuContainer:rect()), client.width / 2)
	noErrors(client)
end)

test("the bars step aside for the option, another bar addon and a controller", function()
	for _, options in ipairs({ { set = { ["bars.on"] = false } }, { addons = { Bartender4 = true } }, { gamepad = true } }) do
		local T, client = start(options)
		equal(#T.Bars.List, 0)
		equal(client.env.MainActionBar:IsVisible(), true)
		equal(next(client.overrides), nil)
		equal(T.HUD.Frames.player:IsVisible(), true)
		noErrors(client)
	end
end)

test("after a reload in combat the game's bars work until combat ends", function()
	local client = Fake.new()
	local T = client:loadAll()
	client.combat = true
	client:event("PLAYER_LOGIN")
	equal(client.env.MainActionBar:IsVisible(), true)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(#T.Bars.List, 5)
	equal(client.env.MainActionBar:IsVisible(), false)
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- Bars 4 to 8, and what can be changed
-- ---------------------------------------------------------------------------

test("every bar shows the slots and keys of the game's bar with its number", function()
	local on, keys = {}, {}
	for bar = 6, 8 do on["bar" .. bar .. ".on"] = true end
	for n = 1, 7 do keys["MULTIACTIONBAR" .. n .. "BUTTON2"] = { "F" .. n } end
	local T, client = start({ set = on, keys = keys })
	for bar, first in ipairs({ 1, 61, 49, 25, 37, 145, 157, 169 }) do
		equal(slot(T, bar, 1), first, "bar " .. bar)
		if bar > 1 then equal(client.overrides["F" .. bar - 1].name, "TonalUIBar" .. bar .. "Button2") end
	end
	noErrors(client)
end)

test("a bar is switched on and off without a reload, after combat if need be", function()
	local T, client = start({ keys = { MULTIACTIONBAR5BUTTON1 = { "F" }, MULTIACTIONBAR1BUTTON1 = { "G" } } })
	equal(T.Bars.List[6], nil)
	client.combat = true
	T.Settings.Set("bar6.on", true)
	T.Settings.Set("bar2.on", false)
	equal(T.Bars.List[6], nil)
	equal(T.Bars.List[2]:IsShown(), true)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(T.Bars.List[6]:IsShown(), true)
	equal(client.overrides.F.name, "TonalUIBar6Button1")
	equal(T.Bars.List[2]:IsShown(), false)
	equal(client.overrides.G, nil, "the game's hidden button has its key back")
	-- A page or vehicle does not bring it back.
	client.vehicle = true
	client:drive()
	client.vehicle = false
	client:drive()
	equal(T.Bars.List[2]:IsShown(), false)
	T.Settings.Set("bar2.on", true)
	equal(T.Bars.List[2]:IsShown(), true)
	equal(client.overrides.G.name, "TonalUIBar2Button1")
	equal(T.HUD.NeedsReload(), false)
	noErrors(client)
end)

test("bars close the gap of one that is off, also the castbar's and the tracker's", function()
	local T, client = start()
	local _, low2 = T.Bars.List[2]:rect()
	local function tracker() return select(3, client.env.RightManagedFrameContainer:rect()) end
	local before = tracker()
	T.Settings.Set("bar2.on", false)
	equal(select(2, T.Bars.List[3]:rect()), low2)
	T.Settings.Set("bar4.on", false)
	local _, _, right = T.Bars.List[5]:rect()
	equal(right, client.width - T.dp(6))
	assert(tracker() > before)
	T.Settings.Set("bar5.on", false)
	-- What the card of the tracker keeps from the edge, and what it is wider.
	near(tracker(), client.width - T.dp(16), 0.01)
	client:update(0.01)
	noErrors(client)
end)

test("buttons, rows and size change the bar at every size", function()
	for _, scale in ipairs({ 0.8, 1, 1.15, 1.4 }) do
		local T, client = start({ set = { ["size.scale"] = scale } })
		for _, want in ipairs({ { 12, 5, 36 }, { 7, 4, 24 }, { 1, 12, 48 }, { 10, 1, 30 } }) do
			T.Settings.Set("bar1.count", want[1])
			T.Settings.Set("bar1.columns", want[2])
			T.Settings.Set("bar1.size", want[3])
			local bar = T.Bars.List[1]
			local l, b, r, t = bar:rect()
			equal(l % 1, 0, "whole pixels")
			for i, button in ipairs(bar.buttons) do
				equal(button:IsShown(), i <= want[1])
				if i <= want[1] then
					local bl, bb, br, bt = button:rect()
					near(br - bl, T.dp(want[3]), 0.01)
					assert(bl >= l + T.dp(4) - 0.01 and br <= r - T.dp(4) + 0.01 and bb >= b + T.dp(4) - 0.01 and bt <= t - T.dp(4) + 0.01, "inside the card")
				end
			end
			assert(select(2, T.Bars.List[2]:rect()) >= t, "bar 2 stays above")
		end
		noErrors(client)
	end
end)

test("a key of a button that is left out still casts its slot of the right page", function()
	local T, client = start()
	T.Settings.Set("bar1.count", 1)
	equal(client.overrides["1"].name, "TonalUIBar1Button1")
	equal(client.overrides["2"].name, "TonalUIBar1Button2")
	noErrors(client)
end)

test("a glow survives a new button size", function()
	local T, client = start({ actions = { [1] = spell({ spell = 77 }) } })
	client:event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 77)
	T.Settings.Set("bar1.size", 48)
	local shown = 0
	for _, part in ipairs(T.Bars.List[1].buttons[1].children) do
		if part.breath and part:IsShown() then shown = shown + 1; equal(part.breath.playing, true) end
	end
	equal(shown, 1)
	client:event("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 77)
	for _, part in ipairs(T.Bars.List[1].buttons[1].children) do if part.breath then equal(part:IsShown(), false) end end
	noErrors(client)
end)

test("a bar fades in under the pointer, stays in its gaps, and nothing runs at rest", function()
	local T, client = start({ set = { ["bar2.show"] = "pointer" } })
	local bar, over = T.Bars.List[2], true
	bar.IsMouseOver = function() return over end
	equal(bar.alpha, 0)
	equal(bar:IsShown(), true, "still casts")
	client.combat = true
	client:event("PLAYER_REGEN_DISABLED")
	client:settle()
	equal(bar.alpha, 0)
	bar.buttons[1].scripts.OnEnter(bar.buttons[1])
	client:settle()
	equal(bar.alpha, 1)
	over = false
	client:settle()
	equal(bar.alpha, 0)
	local waiting = 0
	for _, timer in ipairs(client.timers) do if timer.fn then waiting = waiting + 1 end end
	client:settle()
	for _, timer in ipairs(client.timers) do if timer.fn then waiting = waiting - 1 end end
	equal(waiting, 0)
	equal(T.Tween.Active(), 0)
	client:event("ACTIONBAR_SHOWGRID")
	client:settle()
	equal(bar.alpha, 1, "while dragging a spell")
	client:event("ACTIONBAR_HIDEGRID")
	client:settle()
	equal(bar.alpha, 0)
	noErrors(client)
end)

test("a bar for combat comes and goes with it", function()
	local T, client = start({ set = { ["bar3.show"] = "combat" } })
	local bar = T.Bars.List[3]
	equal(bar.alpha, 0)
	client.combat = true
	client:event("PLAYER_REGEN_DISABLED")
	client:settle()
	equal(bar.alpha, 1)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	equal(bar.alpha, 0)
	T.Settings.Set("bar3.show", "always")
	client:settle()
	equal(bar.alpha, 1)
	noErrors(client)
end)

test("another profile brings its own bars", function()
	local T, client = start()
	T.Settings.Create("Other")
	T.Settings.Switch("Other")
	T.Settings.Set("bar7.on", true)
	T.Settings.Set("bar4.on", false)
	T.Settings.Switch("Default")
	equal(T.Bars.List[7]:IsShown(), false)
	equal(T.Bars.List[4]:IsShown(), true)
	noErrors(client)
end)

test("move mode offers only the bars that are on", function()
	local T, client = start()
	T.Settings.Set("bar6.on", true)
	T.Settings.Set("bar6.on", false)
	equal(T.HUD.IsUsed(T.Bars.List[6].mover), false)
	equal(T.HUD.IsUsed(T.Bars.List[5].mover), true)
	T.HUD.MoveMode()
	client:settle()
	noErrors(client)
end)

test("the page shows one bar at a time, and a found option opens bar 1", function()
	local T, client = start()
	T.Window.Open("bars")
	client:settle()
	local function has(words) return (pcall(client.button, client, words)) end
	equal(has("Use this bar"), false, "bar 1 cannot be switched off")
	client:click(client:button("4"))
	client:settle()
	client:click(client:button("Use this bar"))
	equal(T.Settings.Get("bar4.on"), false)
	equal(T.Bars.List[4]:IsShown(), false)
	T.Window.Open("bars", "bar1.size")
	client:settle()
	equal(has("Use this bar"), false)
	equal(#T.Options.Search("Button size"), 1)
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- The buttons that stay the game's: pet, stances, possession, totems, leaving
-- ---------------------------------------------------------------------------

-- The card behind one of the game's frames: a child of ours with a shape on it.
local function cardOf(parent)
	for _, child in ipairs(parent.children) do
		if child.isFrame and child.children[1] and child.children[1].radius then return child end
	end
end

local function gameArt(client)
	for _, w in ipairs(client.widgets) do
		if w.kind == "Texture" and w.alpha ~= 0 and w:IsVisible() and type(w.texture) == "string" and w.texture:find("^Game") and w.texture ~= "GameElement" then return w.texture end
	end
end

test("the game's pet, stance and possession buttons wear our look, its own art is gone", function()
	local T, client = start()
	local env = client.env
	for _, name in ipairs({ "PetActionButton1", "StanceButton3", "PossessButton2" }) do
		local b = env[name]
		equal(b.icon.mask.texture, T.Media.IconShape, name)
		equal(b:GetCheckedTexture().texture:find("Ring") ~= nil, true, name)
		equal(b:GetHighlightTexture().texture, T.Media.IconShape, name)
		equal(b.cooldown.swipe, T.Media.IconShape, name)
	end
	equal(gameArt(client), nil)
	noErrors(client)
end)

test("their cards lie around the buttons, come and go with them and do not touch each other", function()
	for _, scale in ipairs({ 0.8, 1, 1.4 }) do
		local T, client = start({ set = { ["size.scale"] = scale } })
		local env = client.env
		client:show("PetActionBar", true)
		client:update(0.01)
		local pet, stance = cardOf(env.PetActionBarButtonContainer1), cardOf(env.StanceBarButtonContainer1)
		local pl, pb, pr, pt = pet:rect()
		local l, b, r, t = env.PetActionBar:rect()
		assert(pl < l and pb < b and pr > r and pt > t)
		local _, sb, _, st = stance:rect()
		assert(sb >= pt or pb >= st, "cards overlap at " .. scale)
		local bl, _, br = T.Bars.List[1]:rect()
		assert(pr < bl or pl > br, "reaches bar 1")
		local cl, cb, cr, ct = env.TonalUIChat:rect()
		assert(pl >= cr or pr <= cl or pb >= ct or pt <= cb, "lies on the chat at " .. scale)
		assert(pet.level < env.PetActionButton1.level)
		equal(pet:IsVisible(), true)
		client.combat = true
		client:show("PetActionBar", false)
		equal(pet:IsVisible(), false)
		client:show("PetActionBar", true)
		equal(pet:IsVisible(), true)
		noErrors(client)
	end
end)

test("an empty pet slot shows its place", function()
	local T, client = start({ pets = 4 })
	local place = client.env.PetActionBarButtonContainer5
	equal(client.env.PetActionButton5:IsShown(), false)
	local tile
	for _, part in ipairs(place.children) do if part.texture == T.Media.IconShape then tile = part end end
	equal(tile:IsVisible(), true)
	noErrors(client)
end)

test("pet keys are as short as the others, also after a change", function()
	local T, client = start({ keys = { BONUSACTIONBUTTON1 = { "CTRL-NUMPAD4" }, BONUSACTIONBUTTON2 = nil } })
	local one, two = client.env.PetActionButton1, client.env.PetActionButton2
	equal(one.HotKey.text, "CN4")
	equal(two.HotKey.text, "")
	client.combat = true
	client.keys.BONUSACTIONBUTTON2 = { "SHIFT-MOUSEWHEELUP" }
	client:event("UPDATE_BINDINGS")
	equal(two.HotKey.text, "SWU")
	noErrors(client)
end)

test("nothing is written into the game's frames", function()
	local T, client = start({ class = "SHAMAN" })
	local env = client.env
	client:totems(4, true, true)
	env.MultiCastFlyoutFrame_ToggleFlyout(env.MultiCastFlyoutFrame, "slot", env.MultiCastSlotButton1)
	-- What the stand-in itself writes, and what a hook replaces.
	local own = { rect = true, version = true, l = true, b = true, r = true, t = true, protected = true, measuring = true, buttons = true, level = true, strata = true, scale = true }
	for name, had in pairs(client.guarded) do
		for key in pairs(env[name]) do assert(had[key] or own[key], name .. " got " .. tostring(key)) end
	end
	noErrors(client)
end)

test("a shaman's totems: the card fits what is learned, also in combat", function()
	local T, client = start({ class = "SHAMAN" })
	local env = client.env
	local card = cardOf(env.MultiCastActionBarFrame)
	equal(card:IsVisible(), false)
	client.combat = true
	for _, learned in ipairs({ { 1, false, false }, { 3, true, false }, { 4, true, true } }) do
		client:totems(unpack(learned))
		local first = learned[2] and env.MultiCastSummonSpellButton or env.MultiCastSlotButton1
		local last = learned[3] and env.MultiCastRecallSpellButton or env["MultiCastSlotButton" .. learned[1]]
		local l, _, r = card:rect()
		equal(l, (first:rect()) - 2)
		equal(r, select(3, last:rect()) + 2)
		equal(card:IsVisible(), true)
	end
	equal(gameArt(client), nil)
	-- Its list, made when it first opens.
	env.MultiCastFlyoutFrame_ToggleFlyout(env.MultiCastFlyoutFrame, "slot", env.MultiCastSlotButton1)
	equal(env.MultiCastFlyoutButton3.icon.mask.texture, T.Media.IconShape)
	equal(cardOf(env.MultiCastFlyoutFrame):IsVisible(), true)
	env.MultiCastFlyoutFrameOpenButton:Show()
	equal(gameArt(client), nil)
	noErrors(client)
end)

test("the button to leave keeps its look, and is faded once the landing is asked for", function()
	local T, client = start()
	local leave = client.env.MainMenuBarVehicleLeaveButton
	local glyph
	for _, w in ipairs(client.widgets) do if w.icon == "close" and w.parent.parent == leave then glyph = w end end
	client.combat = true
	leave:Update()
	equal(leave:GetHighlightTexture().texture, T.Media.IconShape)
	equal(glyph.alpha, 1)
	leave.scripts.OnClick(leave)
	equal(glyph.alpha < 0.5, true)
	leave:Update()
	equal(glyph.alpha, 1)
	noErrors(client)
end)

test("with the game's bars nothing of them is changed", function()
	local T, client = start({ class = "SHAMAN", set = { ["bars.on"] = false } })
	equal(client.env.PetActionButton1.SlotArt.texture, "GameSlotArt")
	equal(cardOf(client.env.PetActionBarButtonContainer1), nil)
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- Bind mode
-- ---------------------------------------------------------------------------

local function binding(options)
	local T, client = start(options)
	client:event("PLAYER_ENTERING_WORLD")
	client.env.SlashCmdList.TONALUI("bind")
	local m = { T = T, client = client }
	function m.box(command) for _, w in ipairs(client.widgets) do if w.command == command and w:IsVisible() then return w end end end
	m.overlay = m.box("ACTIONBUTTON1").parent
	function m.key(key) m.overlay.scripts.OnKeyDown(m.overlay, key) end
	function m.over(command) local b = m.box(command); b.scripts.OnEnter(b); return b end
	function m.off(command) local b = m.box(command); b.scripts.OnLeave(b) end
	return m
end

test("bind mode covers every button on the screen, and shows its keys", function()
	local m = binding({ set = { ["bar2.on"] = false, ["bar3.count"] = 5 } })
	equal(m.box("ACTIONBUTTON2").label.text, "2\nSWU")
	equal(m.box("MULTIACTIONBAR1BUTTON3"), nil, "a bar that is off")
	assert(m.box("MULTIACTIONBAR2BUTTON5"))
	equal(m.box("MULTIACTIONBAR2BUTTON6"), nil, "a button that is left out")
	assert(m.box("BONUSACTIONBUTTON10"), "an empty pet slot")
	assert(m.box("SHAPESHIFTBUTTON3"))
	equal(m.box("SHAPESHIFTBUTTON4"), nil)
	local l, b, r, t = m.box("ACTIONBUTTON1"):rect()
	local bl, bb, br, bt = m.T.Bars.List[1].buttons[1]:rect()
	equal(l .. b .. r .. t, bl .. bb .. br .. bt)
	noErrors(m.client)
end)

test("a key, a mouse button and the wheel go to the button under the pointer, at once", function()
	local m = binding()
	local client = m.client
	m.key("X")
	equal(client.env.GetBindingAction("X"), "", "no button under the pointer")
	local box = m.over("MULTIACTIONBAR1BUTTON1")
	client.held = "SHIFT-"
	m.key("LSHIFT")
	m.key("X")
	equal(client.overrides["SHIFT-X"].name, "TonalUIBar2Button1")
	equal(box.label.text, "SX")
	client.held = ""
	box.scripts.OnClick(box, "LeftButton")
	equal(#client.keys.MULTIACTIONBAR1BUTTON1, 1)
	box.scripts.OnClick(box, "Button4")
	equal(client.keys.MULTIACTIONBAR1BUTTON1[1], "BUTTON4")
	equal(#client.keys.MULTIACTIONBAR1BUTTON1, 1)
	box.scripts.OnMouseWheel(box, -1)
	equal(client.keys.MULTIACTIONBAR1BUTTON1[1], "MOUSEWHEELDOWN")
	m.off("MULTIACTIONBAR1BUTTON1")
	m.key("Y")
	equal(client.env.GetBindingAction("Y"), "")
	noErrors(client)
end)

test("the second key stays, and a key taken from elsewhere is named", function()
	local m = binding({ keys = { ACTIONBUTTON1 = { "1", "F1" }, OPENALLBAGS = { "B" }, SCREENSHOT = { "PRINTSCREEN" } } })
	local client = m.client
	m.over("ACTIONBUTTON1")
	m.key("B")
	equal(table.concat(client.keys.ACTIONBUTTON1, " "), "B F1")
	equal(#client.keys.OPENALLBAGS, 0)
	local said
	for _, w in ipairs(client.widgets) do if w.kind == "FontString" and w.text and w.text:find("<OPENALLBAGS>") then said = true end end
	equal(said, true)
	m.key("PRINTSCREEN")
	equal(client.keys.SCREENSHOT[1], "PRINTSCREEN")
	m.key("REFUSED")
	equal(table.concat(client.keys.ACTIONBUTTON1, " "), "B F1")
	m.key("DELETE")
	equal(#client.keys.ACTIONBUTTON1, 0)
	noErrors(client)
end)

test("Save keeps the keys, Cancel and two times Escape bring the old ones back", function()
	for _, way in ipairs({ "Save", "Cancel", "Escape" }) do
		local m = binding()
		local client = m.client
		m.over("ACTIONBUTTON1")
		m.key("X")
		if way == "Escape" then
			m.key("ESCAPE")
			equal(m.overlay:IsShown(), true)
			m.key("ESCAPE")
		else
			client:click(client:button(way))
		end
		equal(m.overlay:IsShown(), false)
		equal(client.keys.ACTIONBUTTON1[1], way == "Save" and "X" or "1", way)
		equal(client.kept.ACTIONBUTTON1[1], way == "Save" and "X" or "1", way)
		equal(client.overrides[way == "Save" and "X" or "1"].name, "TonalUIBar1Button1")
		noErrors(client)
	end
	local m = binding()
	m.key("ESCAPE")
	equal(m.overlay:IsShown(), false, "nothing changed, nothing asked")
end)

test("combat and hiding the interface end bind mode and keep the keys", function()
	local m = binding()
	m.over("ACTIONBUTTON1")
	m.key("X")
	m.client:event("PLAYER_REGEN_DISABLED")
	m.client.combat = true
	equal(m.overlay:IsShown(), false)
	equal(m.client.kept.ACTIONBUTTON1[1], "X")
	m.client:event("UPDATE_BINDINGS")
	m.T.Bars.BindMode()
	equal(m.overlay:IsShown(), false)
	m.client.combat = false
	m.client:event("PLAYER_REGEN_ENABLED")
	equal(m.overlay:IsShown(), true, "waits for the end of combat")
	noErrors(m.client)
end)

test("bind mode comes from the settings and goes back there, and says when the bars are off", function()
	local T, client = start()
	T.Window.Open("bars")
	client:settle()
	client:click(client:button("Bind keys"))
	equal(T.Window.IsOpen(), false)
	client:click(client:button("Save"))
	client:settle()
	equal(T.Window.IsOpen(), true)
	noErrors(client)
	local off = start({ set = { ["bars.on"] = false } })
	equal(off.Bars.BindMode(), "TonalUI's action bars are off.")
end)

-- ---------------------------------------------------------------------------
-- What buttons show, and options of the game
-- ---------------------------------------------------------------------------

test("every text on a button can be switched, and bars stay as they were otherwise", function()
	local T, client = start({ keys = { ACTIONBUTTON1 = { "1" }, BONUSACTIONBUTTON1 = { "CTRL-1" } } })
	client:event("PLAYER_ENTERING_WORLD")
	local button, pet = T.Bars.List[1].buttons[1], client.env.PetActionBar.actionButtons[1]
	local function key() for _, w in ipairs(client.widgets) do if w.kind == "FontString" and w.parent == button.TextOverlay and w ~= button.Count and w ~= button.Name and w.text == "1" then return true end end end
	local data = T.Bars.Kit.data[button]
	equal(key(), true)
	equal(pet.HotKey.text, "C1")
	equal(data.options.showMacroName, false)
	equal(data.options.showGrid, true)
	for option, set in pairs({ showMacroName = "bars.names", showCount = "bars.counts", showGrid = "bars.empty", countdownNumbers = "bars.seconds" }) do
		local before = data.options[option]
		T.Settings.Set(set, not before)
		client:settle()
		equal(data.options[option], not before, set)
	end
	T.Settings.Set("bars.keys", false)
	client:settle()
	equal(key(), nil)
	equal(pet.HotKey.text, "")
	client:event("UPDATE_BINDINGS")
	equal(key(), nil)
	assert(client.overrides["1"], "the key still works")
	T.Settings.Set("bars.keys", true)
	client:settle()
	equal(key(), true)
	equal(pet.HotKey.text, "C1")
	noErrors(client)
end)

test("the game's own options are read from the game and set there, after combat", function()
	local T, client = start()
	client.cvars.lockActionBars = true
	T.Window.Open("bars")
	client:settle()
	local row
	for _, w in ipairs(client.widgets) do if w.kind == "FontString" and w.text == "Lock the bars" then row = w.parent end end
	client:click(row)
	equal(client.cvars.lockActionBars, false)
	client:event("PLAYER_REGEN_DISABLED")
	client.combat = true
	client:click(row)
	equal(client.cvars.lockActionBars, false)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(client.cvars.lockActionBars, true)
	noErrors(client)
end)

test("the page says which other addon draws the bars", function()
	local T, client = start({ addons = { Dominos = true } })
	T.Window.Open("bars")
	client:settle()
	local said
	for _, w in ipairs(client.widgets) do if w.kind == "FontString" and w.text and w.text:find("because Dominos is running") and w:IsVisible() then said = true end end
	equal(said, true)
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- What follows the bars
-- ---------------------------------------------------------------------------

test("the pet bar and the leave button follow bar 1, and stay on the screen", function()
	local T, client = start()
	local env = client.env
	local bar = T.Bars.List[1]
	local wide, tall = T.HUD.Root:GetSize()
	local function settled()
		client:update(0.2)
		client:update(0.2)
		for _, name in ipairs({ "PetActionBar", "StanceBar" }) do
			local l, b, r, t = env[name]:rect()
			assert(l >= -0.01 and b >= -0.01 and r <= wide + 0.01 and t <= tall + 0.01, name .. " left the screen")
			local bl, _, br = bar:rect()
			assert(r <= bl + 0.01 or l >= br - 0.01, name .. " lies on bar 1")
		end
	end
	local home = env.PetActionBar:rect()
	for _, at in ipairs({ { 700, 400 }, { 0, 600 }, { 5000, 5000 } }) do
		T.HUD.MoveTo(bar.mover, at[1], at[2])
		settled()
	end
	T.HUD.MoveTo(bar.mover, 700, 400)
	settled()
	near((select(3, env.PetActionBar:rect())), bar:rect() - T.dp(8), 0.01)
	T.HUD.ResetPlaces()
	settled()
	near(env.PetActionBar:rect(), home, 0.01)
	noErrors(client)
end)

local function loose(T, id)
	for _, m in ipairs(T.HUD.Movers) do if m.id == id then return m end end
end

test("the pet and stance bars can be moved, and stay there when the game stacks its bars in a fight", function()
	for _, scale in ipairs({ 0.8, 1, 1.4 }) do
		for id, name in pairs({ petbar = "PetActionBar", stancebar = "StanceBar" }) do
			local T, client = start({ set = { ["size.scale"] = scale } })
			local env = client.env
			local bar, mover = env[name], loose(T, id)
			local first, second = bar.actionButtons[1], bar.actionButtons[2]
			-- The chat came after the bars, and they make room for it.
			client:show(name, true)
			client:update(0.2)
			local home, low = first:rect()
			local left, bottom, wide = T.HUD.Rect(mover)
			local pad = first:rect() - cardOf(first:GetParent()):rect()
			near(left, (bar:rect()), 1)
			near(bottom, (select(2, bar:rect())), 1)
			near(wide, bar:GetWidth(), 0.01)
			equal(bar.mouse, nil, "nothing changed yet")

			T.HUD.MoveTo(mover, 700, 500)
			local function there(what)
				near(first:rect(), 700, 1, what)
				near((select(2, first:rect())), 500, 1, what)
				near(second:rect() - first:rect(), 32, 0.01, what)
				local card = cardOf(first:GetParent())
				near(first:rect() - card:rect(), pad, 0.01, "as far from the edge as before")
				assert(card:rect() < 700 and select(3, card:rect()) > 700 + wide - 1, "its card came along")
			end
			there("at once")
			client:update(0.2)
			there("after a while")
			client.combat = true
			client:show(name, false)
			equal(first:IsVisible(), false)
			client:show(name, true)
			client:update(0.2)
			equal(first:IsVisible(), true)
			there("called in a fight")
			client.combat = false

			client:edit(true)
			near(first:rect(), (bar:rect()), 0.01, "at home in Edit Mode")
			client:edit(false)
			there("after Edit Mode")

			T.HUD.ResetPlace(mover)
			client:update(0.2)
			near(first:rect(), home, 0.01, "back")
			near((select(2, first:rect())), low, 0.01, "back")
			noErrors(client)
		end
	end
end)

test("a moved pet bar is there after login, also without a pet at first", function()
	local T, client = start({ pet = false, set = { ["place.petbar"] = "BOTTOMLEFT 500.00 400.00" } })
	equal(T.HUD.IsUsed(loose(T, "petbar")), true)
	client.combat = true
	client:show("PetActionBar", true)
	local left, bottom = client.env.PetActionButton1:rect()
	near(left, T.dp(500), 1)
	near(bottom, T.dp(400), 1)
	noErrors(client)
	local other = start({ pet = false })
	equal(other.HUD.IsUsed(loose(other, "petbar")), false, "no box for a bar that is not there")
end)

test("a second bar of the game that only counts as shown moves nothing in a fight", function()
	local T, client = start({ secondInCombat = true })
	local pet, stance = client.env.PetActionBar, client.env.StanceBar
	local _, petLow = pet:rect()
	local _, low = stance:rect()
	near(low, (select(2, T.Bars.List[1]:rect())), 0.01)
	client.combat = true
	client:stack()
	client:update(0.01)
	near(select(2, pet:rect()), petLow, 0.01)
	near(select(2, stance:rect()), low, 0.01)
	noErrors(client)
end)

test("after loading on a vehicle with its own bars the game hears when they end", function()
	for _, on in ipairs({ false, true }) do
		local _, client = start()
		client.overridden = on
		client:event("PLAYER_ENTERING_WORLD")
		client:update(0.01)
		equal(client.env.ActionBarController:IsEventRegistered("UPDATE_VEHICLE_ACTIONBAR") or false, on)
		equal(client.env.ActionBarController:IsEventRegistered("UPDATE_OVERRIDE_ACTIONBAR") or false, on)
		noErrors(client)
	end
end)

test("a bar for fights shows after a reload in a fight", function()
	for _, fighting in ipairs({ true, false }) do
		local options = { keys = {}, saved = { version = 1, profiles = { Default = { ["bar2.show"] = "combat" } } } }
		local client = Fake.new(options)
		local T = client:loadAll()
		client.env.UnitAffectingCombat = function() return fighting end
		client:event("PLAYER_LOGIN")
		client:settle()
		equal(T.Bars.List[2].alpha or 1, fighting and 1 or 0)
		noErrors(client)
	end
end)

-- ---------------------------------------------------------------------------
-- Shapes of the shared parts, for the game's round and square controller buttons
-- ---------------------------------------------------------------------------

-- A button from the game's ActionButtonTemplate that nobody has dressed yet.
local UNDRESSED = { set = { ["bars.on"] = false } }
local function newGameButton(client)
	return client.env.PetActionButton1
end

local function isDisc(path) return path:find("Circle") ~= nil end

test("a round button gets a disc for ground, hover, press and cooldown", function()
	local T, client = start(UNDRESSED)
	local button = newGameButton(client)
	local tile = T.Bars.Tile(button, "round", "nightRaised", 1)
	local mask = T.Bars.Picture(button, "round", 1)
	for _, texture in ipairs({ tile, mask, button.Flash, button:GetHighlightTexture(), button:GetPushedTexture() }) do
		equal(isDisc(texture:GetTexture()), true)
	end
	for _, key in ipairs({ "cooldown", "chargeCooldown", "lossOfControlCooldown" }) do equal(isDisc(button[key].swipe), true, key) end
	equal(button.icon.mask, mask)
	equal(tile.painted[1], (T.Theme.Color("nightRaised")))
	noErrors(client)
end)

test("the inset leaves the same edge around every part, also after the ring has its scale", function()
	for _, shape in ipairs({ "round", "square" }) do
		local T, client = start(UNDRESSED)
		local button = newGameButton(client)
		shape = shape == "round" and shape or nil
		local tile = T.Bars.Tile(button, shape, nil, 1)
		local mask = T.Bars.Picture(button, shape, 1)
		local checked = button:GetCheckedTexture()
		if shape then T.Bars.RoundRing(checked, 28, 2) else T.Bars.Ring(checked, 28, 2) end
		local l, b, r, t = button:rect()
		for i, part in ipairs({ tile, mask, button.icon, button.Flash, checked, button:GetHighlightTexture(), button:GetPushedTexture() }) do
			local pl, pb, pr, pt = part:rect()
			near(pl - l, 1, 1e-6, i) near(pb - b, 1, 1e-6, i) near(r - pr, 1, 1e-6, i) near(t - pt, 1, 1e-6, i)
		end
		equal(tile.painted[1], (T.Theme.Color("pictureSlot")), "no role")
		if not shape then
			equal(button:GetHighlightTexture():GetTexture(), T.Media.IconShape)
			equal(mask:GetTexture(), T.Media.IconShape)
			equal(button.cooldown.swipe, T.Media.IconShape)
		end
		noErrors(client)
	end
end)

test("what a hook repeats makes no parts, writes no fields and never calls the button's own setters", function()
	local T, client = start(UNDRESSED)
	local button = newGameButton(client)
	T.Bars.Picture(button, "round", 1)
	local parts, had = #client.widgets, {}
	for key in pairs(button) do had[key] = true end
	-- These may give the picture another parent, which the game can refuse in combat.
	for _, name in ipairs({ "SetHighlightTexture", "SetPushedTexture" }) do button[name] = function() error(name) end end
	button:GetHighlightTexture():SetAtlas("GameHighlight")
	client.combat = true
	for _, shape in ipairs({ "round", "square" }) do
		shape = shape == "round" and shape or nil
		T.Bars.Hover(button, shape, 1)
		T.Bars.Sweep(button.cooldown, shape, 0, 0, 0, 0.65)
		equal(isDisc(button:GetHighlightTexture():GetTexture()), shape ~= nil)
		equal(isDisc(button.cooldown.swipe), shape ~= nil)
	end
	T.Bars.RoundRing(button:GetCheckedTexture(), 28, 2)
	equal(#client.widgets, parts)
	local own = { rect = true, version = true, l = true, b = true, r = true, t = true, measuring = true }
	for key in pairs(button) do assert(had[key] or own[key], "new field " .. tostring(key)) end
	noErrors(client)
end)

test("the look of our own bars did not change", function()
	local T, client = start()
	local button = T.Bars.List[1].buttons[1]
	equal(button:GetHighlightTexture():GetTexture(), T.Media.IconShape)
	equal(button.cooldown.swipe, T.Media.IconShape)
	equal(button.icon.mask.texture, T.Media.IconShape)
	local l, b, r, t = button:rect()
	for _, part in ipairs({ button:GetHighlightTexture(), button:GetPushedTexture(), button:GetCheckedTexture(), button.Flash }) do
		local pl, pb, pr, pt = part:rect()
		near(pl, l, 1e-6) near(pb, b, 1e-6) near(pr, r, 1e-6) near(pt, t, 1e-6)
	end
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- Lists of spells
-- ---------------------------------------------------------------------------

-- The first button of every bar opens a list with three spells.
local function lists(set)
	local actions = {}
	for _, at in ipairs({ 1, 2, 25, 37, 61 }) do actions[at] = { icon = 136243, flyout = at == 2 and 2 or 1 } end
	local T, client = start({ actions = actions, flyouts = { { 101, 102, 103 }, { 104 } }, set = set })
	for id = 101, 104 do client.spells[id] = "Track " .. id end
	client:settle()
	return T, client, T.Bars.Kit.Flyout
end

test("the spells of a list are as large as the button that opens it, on our scale and with our look", function()
	local T, client, list = lists()
	client.combat = true
	client:openFlyout(T.Bars.List[1].buttons[1])
	equal(list.frame:IsVisible(), true)
	equal(list.frame.parent, T.HUD.Root, "or it has another scale")
	equal(list.frame.strata, "DIALOG", "above the other bars")
	equal(#list.buttons, 3)
	for _, button in ipairs(list.buttons) do
		equal(button:GetWidth(), T.Bars.List[1].buttons[1]:GetWidth())
		equal(button.icon.mask.texture, T.Media.IconShape)
		equal(button:GetHighlightTexture().texture, T.Media.IconShape)
		equal(button:GetPushedTexture().texture, T.Media.IconShape)
	end
	noErrors(client)
end)

test("the card of a list lies around the spells that show, wherever it opens", function()
	local T, client, list = lists()
	local card = T.Bars.FlyoutCard
	local pad = T.dp(4)
	local function check(button, count, words)
		client:openFlyout(button)
		client:settle()
		local l, b, r, t = math.huge, math.huge, 0, 0
		for i = 1, count do
			local x, y, xx, yy = list.buttons[i]:rect()
			l, b, r, t = math.min(l, x), math.min(b, y), math.max(r, xx), math.max(t, yy)
		end
		local x, y, xx, yy = card:rect()
		near(x, l - pad, 0.01, words); near(y, b - pad, 0.01, words); near(xx, r + pad, 0.01, words); near(yy, t + pad, 0.01, words)
		assert(card:GetFrameLevel() < list.buttons[1]:GetFrameLevel(), "behind the spells")
	end
	check(T.Bars.List[1].buttons[1], 3, "up")
	-- From one list straight to another: the game hides nothing in between.
	client.combat = true
	check(T.Bars.List[1].buttons[2], 1, "a shorter one")
	check(T.Bars.List[4].buttons[1], 3, "left")
	client.combat = false
	client:openFlyout(T.Bars.List[4].buttons[1])
	equal(card:IsVisible(), false)
	for _, way in ipairs({ "DOWN", "RIGHT" }) do
		T.Bars.Kit:SetFlyoutDirection(T.Bars.List[1], way)
		client:openFlyout(T.Bars.List[1].buttons[1]); client:openFlyout(T.Bars.List[1].buttons[1])
		check(T.Bars.List[1].buttons[1], 3, way)
		client:openFlyout(T.Bars.List[1].buttons[1])
	end
	noErrors(client)
end)

test("a list opens away from its bar and to the middle of the screen", function()
	local T, client = lists()
	local function way(bar) return T.Bars.List[bar]:GetAttribute("kit-flyoutdir") end
	equal(way(1), "UP"); equal(way(4), "LEFT"); equal(way(5), "LEFT")
	T.HUD.MoveTo(T.Bars.List[1].mover, 400, client.height - 100)
	T.HUD.MoveTo(T.Bars.List[4].mover, 10, 40)
	client:settle()
	equal(way(1), "DOWN", "at the top"); equal(way(4), "RIGHT", "at the left")
	T.Settings.Set("bar4.columns", 12)
	client:settle()
	equal(way(4), "UP", "no longer upright")
	-- In a fight nothing about it changes, and afterwards it does.
	client.combat = true
	T.HUD.MoveTo(T.Bars.List[1].mover, 400, 100)
	client:settle()
	equal(way(1), "DOWN")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	equal(way(1), "UP")
	noErrors(client)
end)

test("the arrow of a list is ours, and stands beside its button", function()
	local T, client = lists()
	for bar, turn in pairs({ [1] = 0, [4] = math.pi / 2 }) do
		local button = T.Bars.List[bar].buttons[1]
		local arrow = button.FlyoutArrow
		equal(arrow:IsShown(), true)
		assert(tostring(arrow.texture):find("Flyout%-"), "our picture")
		near(arrow.turn, turn, 0.001)
		local left, low, right, top = arrow:rect()
		local x, y = (left + right) / 2, (low + top) / 2
		local l, b, r, t = button:rect()
		-- Turned, it is as wide as it was high.
		local wide, high = arrow:GetWidth() / 2, arrow:GetHeight() / 2
		if bar == 4 then wide, high = high, wide end
		near(bar == 4 and x or y, bar == 4 and l - T.dp(5) or t + T.dp(5), 0.01, "clear of the icon")
		-- Up to the next bar there are the edges of both cards and the gap between them.
		assert(T.dp(5) + (bar == 4 and wide or high) <= 3 * T.dp(4), "it reaches onto the next button")
	end
	equal(T.Bars.List[1].buttons[3].FlyoutArrow:IsShown(), false)
	-- The list lies on it, so it goes while that is open.
	client:openFlyout(T.Bars.List[1].buttons[1])
	equal(T.Bars.List[1].buttons[1].FlyoutArrow.alpha, 0)
	client:openFlyout(T.Bars.List[1].buttons[2])
	equal(T.Bars.List[1].buttons[1].FlyoutArrow.alpha, 1)
	client:openFlyout(T.Bars.List[1].buttons[2])
	equal(T.Bars.List[1].buttons[2].FlyoutArrow.alpha, 1)
	noErrors(client)
end)

test("the pet bar keeps clear of the chat right after login on a low screen", function()
	local T, client = start({ height = 768, width = 1366 })
	client:settle()
	local l, b, r, t = client.env.PetActionBar:rect()
	local cl, cb, cr, ct = client.env.TonalUIChat:rect()
	assert(l >= cr or r <= cl or b >= ct or t <= cb, ("pet bar %d-%d on the chat %d-%d"):format(l, r, cl, cr))
	noErrors(client)
end)
