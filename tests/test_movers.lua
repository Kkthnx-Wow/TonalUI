local Fake = require("fake")

-- set: what the saved profile holds before login. The game's bags with a controller are not looked at here.
local function start(options)
	if options and options.set then
		if options.gamepad then options.set["bags.on"] = false end
		options.saved = { version = 1, profiles = { Default = options.set } }
	end
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	return T, client
end

local function noErrors(client)
	equal(client.errors[1], nil, "errors")
end

local function mover(T, id)
	for _, m in ipairs(T.HUD.Movers) do if m.id == id then return m end end
end

local function boxOf(client, m)
	for _, w in ipairs(client.widgets) do if w.mover == m and w.kind == "Button" and w.tag then return w end end
end

local function middle(T, m)
	local l, b, w, h = T.HUD.Rect(m)
	return l + w / 2, b + h / 2
end

-- Drags a box so that its middle moves by x and y pixels.
local function drag(client, box, x, y, keep)
	local l, b, r, t = box:rect()
	client.cursorX, client.cursorY = (l + r) / 2, (b + t) / 2
	client.mouseDown = true
	box.scripts.OnMouseDown(box, "LeftButton")
	client.cursorX, client.cursorY = client.cursorX + x, client.cursorY + y
	client:update(0.02)
	if not keep then
		client.mouseDown = false
		client:update(0.02)
	end
end

test("parts stand where the design says, at every size and resolution", function()
	for _, height in ipairs({ 720, 1080, 1440, 2160 }) do
		for _, scale in ipairs({ 0.8, 1, 1.4 }) do
			local T, client = start({ height = height })
			T.Settings.Set("size.scale", scale)
			for _, m in ipairs(T.HUD.Movers) do
				local l, b, w, h = T.HUD.Rect(m)
				local fl, fb, fr, ft = m.frame:rect()
				near(fl, l, 0.01, m.id .. " left")
				near(fb, b, 0.01, m.id .. " bottom")
				near(fr - fl, w, 0.01, m.id .. " width")
				near(ft - fb, h, 0.01, m.id .. " height")
				equal(l % 1, 0, m.id .. " is on whole pixels")
				equal(b % 1, 0, m.id .. " is on whole pixels")
			end
			noErrors(client)
		end
	end
end)

test("the default places do not cover each other", function()
	local T = start()
	for i, a in ipairs(T.HUD.Movers) do
		for j = i + 1, #T.HUD.Movers do
			local c = T.HUD.Movers[j]
			local al, ab, aw, ah = T.HUD.Rect(a)
			local cl, cb, cw, ch = T.HUD.Rect(c)
			-- Never both at once: a party and a raid. The block of a raid has room for its largest cards.
			local either = a.id == "party" and c.id == "raid"
			assert(either or al + aw <= cl or cl + cw <= al or ab + ah <= cb or cb + ch <= ab, a.id .. " covers " .. c.id)
		end
	end
end)

test("dragging moves the part, and a click does not", function()
	local T, client = start()
	client.env.SlashCmdList.TONALUI("move")
	local m = mover(T, "player")
	local box = boxOf(client, m)
	T.Settings.Set("move.snap", false)
	local x, y = middle(T, m)
	drag(client, box, 2, 1)
	equal(T.Settings.Position("player"), nil, "a shaky click")
	drag(client, box, -301, 203)
	local newX, newY = middle(T, m)
	equal(newX, x - 301)
	equal(newY, y + 203)
	local l = m.frame:rect()
	equal(l, (T.HUD.Rect(m)))
	local bl = box:rect()
	equal(bl, l)
	noErrors(client)
end)

test("a part stays on the screen and keeps to its side when the screen changes", function()
	local T, client = start()
	client.env.SlashCmdList.TONALUI("move")
	local m = mover(T, "pet")
	drag(client, boxOf(client, m), -5000, 5000)
	local point, x, y = T.Settings.Position("pet")
	equal(point, "TOPLEFT")
	equal(x, 0)
	equal(y, 0)
	T.Settings.Set("size.scale", 1.4)
	local l, _, _, t = m.frame:rect()
	equal(l, 0)
	equal(t, client.height)
	noErrors(client)
end)

test("dragging snaps to the middle, to other parts and to the grid", function()
	local T, client = start()
	client.env.SlashCmdList.TONALUI("move")
	local m, target = mover(T, "player"), mover(T, "target")
	local box = boxOf(client, m)
	local castbar = mover(T, "castbar")
	drag(client, boxOf(client, castbar), 1, 100)
	equal((middle(T, castbar)), client.width / 2, "the middle")
	-- 5 pixels off the right side of the target.
	local tl, tb, tw = T.HUD.Rect(target)
	local l, b = T.HUD.Rect(m)
	drag(client, box, tl + tw + 8 + 5 - l, tb - b + 3)
	l, b = T.HUD.Rect(m)
	equal(l, tl + tw + 8, "next to the target")
	equal(b, tb, "level with the target")
	client.shift = true
	drag(client, box, 11, 0)
	equal((T.HUD.Rect(m)), l + 11, "Shift turns it off")
	noErrors(client)
end)

test("arrows move by one, and resets bring parts back", function()
	local T, client = start()
	client.env.SlashCmdList.TONALUI("move")
	local m = mover(T, "castbar")
	local box = boxOf(client, m)
	drag(client, box, 0, 0)
	local x, y = middle(T, m)
	for _, w in ipairs(client.widgets) do
		if w.glyph and w:IsVisible() and (w.glyph.icon == "arrow_back" or w.glyph.icon == "arrow_upward") then client:click(w) end
	end
	local newX, newY = middle(T, m)
	equal(newX, x - 1)
	equal(newY, y + 1)
	client:click(client:button("Reset"))
	equal((middle(T, m)), x)
	equal(T.Settings.Position("castbar"), nil)
	drag(client, box, 300, 300)
	drag(client, boxOf(client, mover(T, "focus")), 300, 300)
	local reset = client:button("Reset all")
	reset.scripts.OnClick(reset)
	assert(T.Settings.Position("castbar"), "it asks first")
	reset.scripts.OnClick(client:button("Reset everything?"))
	equal(T.Settings.Position("castbar"), nil)
	equal(T.Settings.Position("focus"), nil)
	equal((m.frame:rect()), (T.HUD.Rect(m)))
	noErrors(client)
end)

test("combat ends move mode, keeps a drag, and touches nothing afterwards", function()
	local T, client = start()
	T.Window.Open("hud")
	client:click(client:button("Move frames"))
	equal(T.Window.IsOpen(), false)
	local overlay, m = client.env.TonalUIMoveMode, mover(T, "target")
	equal(overlay:IsVisible(), true)
	drag(client, boxOf(client, m), 0, 320, true)
	local kept = { T.Settings.Position("target") }
	assert(kept[1])
	client:event("PLAYER_REGEN_DISABLED")
	client.combat = true
	equal(overlay:IsVisible(), false)
	client.cursorY = client.cursorY + 100
	client:settle()
	local _, _, y = T.Settings.Position("target")
	equal(y, kept[3])
	equal(T.Window.IsOpen(), false, "no window in combat")

	client.env.SlashCmdList.TONALUI("move")
	equal(client.printed[1], "TonalUI: Move mode opens when combat ends.")
	equal(overlay:IsVisible(), false)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(overlay:IsVisible(), true)
	noErrors(client)
end)

test("the settings come back after Done", function()
	local T, client = start()
	T.Window.Open("hud")
	client:click(client:button("Move frames"))
	client:click(client:button("Done"))
	client:settle()
	equal(T.Window.IsOpen(), true)
	noErrors(client)
end)

test("places belong to the profile", function()
	local T, client = start()
	T.HUD.MoveTo(mover(T, "player"), 10, 10)
	T.Settings.Create("Raid", "Default")
	T.Settings.Switch("Raid")
	equal((mover(T, "player").frame:rect()), 10, "copied")
	T.Settings.Reset()
	assert((mover(T, "player").frame:rect()) > 100)
	T.Settings.Switch("Default")
	equal((mover(T, "player").frame:rect()), 10, "the copy did not change the original")
	noErrors(client)
end)

test("a broken saved place falls back to the default", function()
	for _, bad in ipairs({ "MIDDLE 1 2", "CENTER x y", 12, "", "CENTER 1" }) do
		local T, client = start({ saved = { profiles = { Default = { ["place.player"] = bad } } } })
		near(middle(T, mover(T, "player")), client.width / 2 - 268, 0.6)
		noErrors(client)
	end
end)

test("pet, focus and the target's target have cards", function()
	local T, client = start()
	local F = T.HUD.Frames
	equal(F.pet:IsVisible(), false)
	local wolf = { name = "Ashpaw", class = "WARRIOR", level = 60, health = 40, most = 100, power = 10, mostPower = 100, kind = "FOCUS", reaction = 5 }
	client.units.pet, client.units.focus = wolf, wolf
	client:watch()
	equal(F.pet:IsVisible(), true)
	equal(F.pet.nameText.text, "Ashpaw")
	near(F.pet.Health.value / F.pet.Health.most, 0.4, 0.001)
	equal(F.focus.healthText.text, "40%")
	client.units.targettarget = client.units.player
	client:target(wolf)
	equal(F.targettarget:IsVisible(), true)
	equal(F.targettarget.nameText.text, "Tester Realm")
	client.units.targettarget = wolf
	client:event("UNIT_TARGET", "target")
	equal(F.targettarget.nameText.text, "Ashpaw")
	client.units.targettarget.dead = true
	client:update(0.6)
	equal(F.targettarget.Health.over.alpha, 0)
	noErrors(client)
end)

test("card opacity reaches every card and no text", function()
	local T, client = start()
	T.Settings.Set("hud.opacity", 0.6)
	local card = T.HUD.Frames.player
	local found
	for _, part in ipairs(card.children) do
		if part.kind == "Texture" and part.role == "surfaceContainer" then found = part.alpha end
	end
	near(found, 0.6, 0.001)
	equal(card.nameText.alpha, 1)
	noErrors(client)
end)

test("arrows and snapping are exact where a dp is not a pixel", function()
	for _, size in ipairs({ { 1080, 0.8 }, { 720, 1 }, { 1440, 1 }, { 2160, 1.15 } }) do
		local T, client = start({ height = size[1] })
		T.Settings.Set("size.scale", size[2])
		for _, id in ipairs({ "player", "target", "castbar" }) do
			local m = mover(T, id)
			local l, b = T.HUD.Rect(m)
			for _ = 1, 40 do T.HUD.Nudge(m, 1, -1) end
			local nl, nb = T.HUD.Rect(m)
			equal(nl, l + 40 * T.dp(1), id)
			equal(nb, b - 40 * T.dp(1), id)
			for x = 300, 340 do
				T.HUD.MoveTo(m, x, x)
				equal((T.HUD.Rect(m)), x, id)
				equal((m.frame:rect()), x, id)
			end
		end
		noErrors(client)
	end
end)

test("move mode follows a profile switch, and stays away in a new fight", function()
	local T, client = start()
	T.Settings.Create("Raid")
	T.Settings.Set("move.snap", false)
	client.env.SlashCmdList.TONALUI("move")
	local switch
	for _, w in ipairs(client.widgets) do if w.key == "move.snap" then switch = w end end
	equal(switch.on, false)
	T.Settings.Switch("Raid")
	equal(switch.on, true)

	local overlay = client.env.TonalUIMoveMode
	overlay:Hide()
	client.combat = true
	overlay:Show()
	equal(overlay:IsShown(), false)
	noErrors(client)
end)

test("the panel goes away with a part that was switched off", function()
	local T, client = start()
	T.HUD.MoveMode()
	local bar = mover(T, "bar3")
	local box = boxOf(client, bar)
	drag(client, box, 0, 60)
	local panel
	for _, w in ipairs(client.widgets) do if w.arrows then panel = w end end
	equal(panel:IsVisible(), true)
	client:click(client:button("Done"))
	T.Settings.Set("bar3.on", false)
	client:settle()
	T.HUD.MoveMode()
	equal(panel:IsVisible(), false)
	noErrors(client)
end)

test("moving one upright bar puts the others where they belong", function()
	local T, client = start()
	for _, row in ipairs({ 4, 5 }) do T.Settings.Set("bar" .. row .. ".on", true) end
	T.Settings.Set("map.size", 280)
	local function right(what)
		for row = 4, 6 do
			local bar = T.Bars.List[row]
			if bar then
				local x, y = bar:rect()
				local wantX, wantY = T.HUD.Rect(bar.mover)
				near(x, wantX, 1, what .. " x of " .. row)
				near(y, wantY, 1, what .. " y of " .. row)
			end
		end
	end
	T.Settings.Set("bar6.size", 48)
	T.Settings.Set("bar6.on", true)
	client:settle()
	right("a new bar")
	T.HUD.MoveTo(T.Bars.List[6].mover, 300, 300)
	client:settle()
	right("a moved bar")
	T.HUD.ResetPlace(T.Bars.List[6].mover)
	client:settle()
	right("a bar put back")
	noErrors(client)
end)

test("in move mode an upright bar shows its number, the others their name", function()
	local T, client = start()
	T.Settings.Set("bar4.on", true)
	T.HUD.MoveMode()
	client:settle()
	equal(boxOf(client, mover(T, "bar4")).label.text, "4")
	equal(boxOf(client, mover(T, "bar1")).label.text, "Action bar 1")
	noErrors(client)
end)

test("bind mode and move mode do not stand open together", function()
	local T, client = start()
	T.Bars.BindMode()
	assert(client:button("Save"):IsVisible())
	T.HUD.MoveMode()
	equal((pcall(client.button, client, "Save")), false, "bind mode is gone")
	assert(client:button("Done"):IsVisible())
	noErrors(client)
end)

test("another scale of the game's interface is told, the same one is not", function()
	local T, client = start()
	local told = 0
	T.Listen("SizeChanged", function() told = told + 1 end)
	client:event("UI_SCALE_CHANGED")
	equal(told, 0)
	client.env.UIParent.GetEffectiveScale = function() return 0.64 end
	client:event("UI_SCALE_CHANGED")
	client:event("UI_SCALE_CHANGED")
	equal(told, 1)
	noErrors(client)
end)

test("moving a part does not lay out every bar on every frame", function()
	local client = Fake.new()
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	local count, bar = 0, nil
	for row = 4, 8 do bar = bar or T.Bars.List[row] end
	local update = bar.mover.update
	bar.mover.update = function(...) count = count + 1; return update(...) end
	for i = 1, 20 do T.HUD.MoveTo(mover(T, "player"), 200 + i, 200) end
	equal(count, 0)
	client:update(0.2)
	equal(count, 1)
	equal(client.errors[1], nil)
end)

test("the cards never lie on the chat, and stay where they are when there is room", function()
	local function cards(height, scale, set)
		local values = { ["size.scale"] = scale }
		for k, v in pairs(set or {}) do values[k] = v end
		local client = Fake.new({ height = height, saved = { version = 1, profiles = { Default = values } } })
		local T = client:loadAll()
		client:event("PLAYER_LOGIN")
		client:event("PLAYER_ENTERING_WORLD")
		client:settle()
		return client, T
	end
	local function clear(T)
		local cl, cb, cw, ch = T.HUD.Rect(mover(T, "chat"))
		for _, unit in ipairs({ "player", "pet" }) do
			local l, b, w, h = T.HUD.Rect(T.HUD.Frames[unit].mover)
			equal(l < cl + cw and l + w > cl and b < cb + ch and b + h > cb, false, unit .. " on the chat")
		end
	end
	local _, T = cards(1080, 1)
	equal(T.HUD.Frames.player.mover.upwards(), -136)
	clear(T)
	for _, height in ipairs({ 1080, 1440, 2160 }) do
		for _, scale in ipairs({ 0.8, 1.2, 1.4 }) do
			local client, at = cards(height, scale)
			clear(at)
			equal(at.HUD.Frames.player.mover.upwards(), at.HUD.Frames.target.mover.upwards(), "side by side")
			equal(client.errors[1], nil)
		end
	end
end)

-- ---------------------------------------------------------------------------
-- Places of their own for the controller
-- ---------------------------------------------------------------------------

-- Every part with its place on the screen, and where its frame is.
local function everywhere(T)
	local list = {}
	for _, m in ipairs(T.HUD.Movers) do
		local l, b, w, h = T.HUD.Rect(m)
		local fl, fb = m.frame:rect()
		list[#list + 1] = ("%s %d %d %d %d, %d %d"):format(m.id, l, b, w, h, fl + 0.5, fb + 0.5)
	end
	return table.concat(list, "\n")
end

-- A profile in which every part was moved, under this name for the set.
local function allMoved(T, set)
	local values = {}
	for i, m in ipairs(T.HUD.Movers) do values["place." .. set .. m.id] = ("CENTER %d.00 %d.00"):format(i * 7 - 60, 90 - i * 5) end
	return values
end

test("a part moved with a controller leaves the mouse place alone", function()
	local T, client = start({ gamepad = true, set = { ["place.player"] = "CENTER -300.00 -100.00" } })
	equal(T.Settings.Position("player"), nil)
	T.HUD.MoveTo(mover(T, "player"), 100, 700)
	equal(T.Settings.Position("player") ~= nil, true)
	equal((T.HUD.Rect(mover(T, "player"))), 100); equal((select(2, T.HUD.Rect(mover(T, "player")))), 700)
	local values = client.env.TonalUIDB.profiles.Default
	equal(values["place.player"], "CENTER -300.00 -100.00")
	equal(type(values["place.pad.player"]), "string")
	T.Settings.PlaceSet("")
	equal(select(2, T.Settings.Position("player")), -300)
	noErrors(client)
end)

test("a part moved with a mouse leaves the controller place alone", function()
	local T, client = start({ set = { ["place.pad.player"] = "CENTER -300.00 -100.00" } })
	equal(T.Settings.Position("player"), nil)
	T.HUD.MoveTo(mover(T, "player"), 100, 700)
	T.HUD.ResetPlace(mover(T, "player"))
	T.HUD.MoveTo(mover(T, "target"), 900, 700)
	T.HUD.ResetPlaces()
	local values = client.env.TonalUIDB.profiles.Default
	equal(values["place.pad.player"], "CENTER -300.00 -100.00")
	equal(values["place.player"], nil); equal(values["place.target"], nil)
	noErrors(client)
end)

test("reset all clears only the places of the present mode", function()
	local T, client = start({ gamepad = true, set = { ["place.player"] = "CENTER -300.00 -100.00", ["place.pad.player"] = "CENTER 0.00 0.00" } })
	equal((select(2, T.Settings.Position("player"))), 0)
	T.HUD.ResetPlaces()
	equal(T.Settings.Position("player"), nil)
	T.Settings.PlaceSet("")
	equal(select(2, T.Settings.Position("player")), -300)
	noErrors(client)
end)

test("what was moved in one mode moves nothing in the other, from the first moment on", function()
	for _, pad in ipairs({ true, false }) do
		local T = start({ gamepad = pad, set = {} })
		local before, moved = everywhere(T), allMoved(T, pad and "" or "pad.")
		local other, client = start({ gamepad = pad, set = moved })
		equal(everywhere(other), before, pad and "with a controller" or "with a mouse")
		noErrors(client)
	end
end)

test("a place chosen with a controller stays exactly there", function()
	local T, client = start({ gamepad = true, set = {} })
	-- In the middle of the buttons, where nothing of ours would go by itself.
	for i, id in ipairs({ "castbar", "player", "target", "chat" }) do
		local m = mover(T, id)
		T.HUD.MoveTo(m, 400 + i * 40, 60 + i * 20)
	end
	client:settle()
	client.env.EditModeManagerFrame:UpdateLayoutInfo()
	for i, id in ipairs({ "castbar", "player", "target", "chat" }) do
		local l, b = mover(T, id).frame:rect()
		near(l, 400 + i * 40, 0.01, id); near(b, 60 + i * 20, 0.01, id)
	end
	T.HUD.ResetPlaces()
	client:settle()
	local fresh, other = start({ gamepad = true, set = {} })
	other:settle()
	equal(everywhere(T), everywhere(fresh), "and back to where they stand by themselves")
	noErrors(client)
end)

test("a profile carries the places of both modes: copied, as text, and reset", function()
	local T, client = start({ gamepad = true, set = { ["place.player"] = "CENTER -300.00 -100.00", ["place.pad.player"] = "BOTTOMLEFT 12.00 -20.50" } })
	local function both(what)
		equal((T.Settings.Position("player")), "BOTTOMLEFT", what)
		T.Settings.PlaceSet("")
		equal((select(2, T.Settings.Position("player"))), -300, what)
		T.Settings.PlaceSet("pad.")
	end
	local text = T.Settings.Export()
	equal(T.Settings.Create("Raid", "Default"), true)
	equal(T.Settings.Import("Sent", text), true)
	for _, name in ipairs({ "Raid", "Sent" }) do
		T.Settings.Switch(name)
		both(name)
	end
	T.Settings.Reset()
	local values = client.env.TonalUIDB.profiles.Sent
	equal(values["place.player"], nil); equal(values["place.pad.player"], nil)
	T.Settings.Switch("Default")
	both("the first one")
	noErrors(client)
end)

test("move mode says when the places for the controller are the ones that change", function()
	local WORDS = "Places for the controller"
	local function shown(client)
		local found
		for _, w in ipairs(client.widgets) do
			if w.kind == "FontString" and w.text == WORDS and w:IsVisible() then found = w end
		end
		return found
	end
	local T, client = start({ set = {} })
	T.HUD.MoveMode()
	equal(shown(client), nil, "with a mouse")
	for _, locale in ipairs({ "enUS", "deDE", "ruRU" }) do
		for _, scale in ipairs({ 1, 1.4 }) do
			local T, client = start({ gamepad = true, locale = locale, set = { ["size.scale"] = scale } })
			WORDS = T.L["Places for the controller"]
			T.HUD.MoveMode()
			client:settle()
			local label = shown(client)
			assert(label, "with a controller")
			local bar = label:GetParent()
			local last = 0
			for i, part in ipairs(bar.parts) do
				if part:IsShown() then
					local l, _, r = part:rect()
					assert(l >= last, i .. " lies on the one before it")
					last = r
				end
			end
			local l, _, r = bar:rect()
			equal(l % 1, 0, "whole pixels, or the line turns soft")
			assert(l >= 0 and r <= client.width and last < r, ("the toolbar fits: %d to %d of %d, %s"):format(l, r, client.width, locale))
			noErrors(client)
		end
	end
end)

test("after a switch to the other interface move mode offers the reload", function()
	for _, pad in ipairs({ false, true }) do
		for _, locale in ipairs({ "enUS", "deDE", "ruRU" }) do
			local options = { gamepad = pad, height = 720, locale = locale, set = { ["size.scale"] = 1.4 } }
			local T, client = start(options)
			local words = T.L[pad and "Reload for mouse and keyboard" or "Reload for a controller"]
			T.HUD.MoveMode()
			client:settle()
			local bar
			for _, w in ipairs(client.widgets) do if w.switches and w.reload then bar = w end end
			local function there() return bar.reload:IsVisible() end
			equal(bar.reload.label.text, words)
			equal(there(), false, "nothing changed yet")
			-- Also while it is open.
			options.gamepad = not pad
			client:event("INPUT_DEVICE_INTERFACE_TRANSITION")
			equal(there(), true, words)
			equal(bar.words:IsShown(), false, "one or the other")
			local l, _, r = bar:rect()
			assert(l >= 0 and r <= client.width, ("the toolbar fits: %d to %d of %d, %s"):format(l, r, client.width, locale))
			local last = 0
			for i, part in ipairs(bar.parts) do
				if part:IsShown() then
					local pl, _, pr = part:rect()
					assert(pl >= last, i .. " lies on the one before it")
					last = pr
				end
			end
			-- What is hidden takes no room.
			local rl, _, rr = bar.reload:rect()
			near(rl, l + T.dp(12), 1, "the button starts the bar"); near((bar.line:rect()), rr + T.dp(24), 1, "the line follows it")
			client:click(bar.reload)
			equal(client.reloads, 1)
			options.gamepad = pad
			client:event("INPUT_DEVICE_INTERFACE_TRANSITION")
			equal(there(), false, "back again")
			equal(bar.words:IsShown(), pad)
			near((bar.parts[pad and 1 or 4]:rect()), (bar:rect()) + T.dp(24), 1, "the first words start the bar")
			noErrors(client)
		end
	end
end)

test("a part that is dragged but stays where it is tells nobody", function()
	local client = Fake.new()
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	local count = 0
	T.Listen("PlacesChanged", function() count = count + 1 end)
	for _ = 1, 10 do T.HUD.MoveTo(mover(T, "player"), 300, 300) end
	equal(count, 1)
	T.HUD.MoveTo(mover(T, "player"), 310, 300)
	equal(count, 2)
	equal(client.errors[1], nil)
end)
