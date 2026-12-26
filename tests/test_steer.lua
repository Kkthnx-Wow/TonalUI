-- Our own windows with a controller (Controls/Pad.lua). The game's part of it is in tests/fake_steer.lua.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ gamepad = true, saved = { version = 1, profiles = { Default = set or {} } } })
	require("fake_steer")(client, client.env)
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	return client.ns, client, client.env
end
local function noErrors(client)
	equal(#client.errors, 0, tostring(client.errors[1]))
	equal(client.refused, 0, "refused by the game")
end
local function open(page, set)
	local T, client, env = start(set)
	T.Settings.Set("dev.gallery", true)
	T.Window.Open(page)
	client:settle()
	return T, client, env, env.TonalUIWindow
end
-- Every button that the d-pad reaches from here.
local function walk(client)
	local seen, order = {}, {}
	local function go()
		local here = client:padAt()
		if not here or seen[here] then return end
		seen[here] = true
		order[#order + 1] = here
	end
	go()
	for _ = 1, 400 do if not client:pad("down") then break end go() end
	return seen, order
end

test("a window of ours gets the controller, and gives it back when it closes", function()
	local _, client, _, window = open("appearance")
	equal(client:padIn(), window)
	assert(client:padAt(), "nothing is chosen")
	client:pad("b")
	equal(window:IsShown(), false)
	equal(client:padIn(), nil)
	noErrors(client)
end)

test("the d-pad reaches the last option of every page, and the page follows", function()
	local T, client, _, window = open("appearance")
	for _, page in ipairs({ "appearance", "frames", "groups", "castbars", "windows", "chat" }) do
		T.Window.Open(page)
		client:settle()
		-- From the list of pages into the page.
		for _ = 1, 4 do client:pad("right") end
		for _ = 1, 60 do client:pad("up") end
		walk(client)
		local scroll = window.scroll
		local most = math.max(0, scroll.content:GetHeight() - scroll:GetHeight())
		assert((scroll.scroll or 0) > most - T.dp(200), page .. ": stops at " .. (scroll.scroll or 0) .. " of " .. most)
		near(scroll.glide.value, scroll.scroll or 0, 1, page .. ": our bar")
	end
	noErrors(client)
end)

test("A presses a switch, left and right move a slider", function()
	local T, client, _, window = open("appearance")
	local function to(test)
		for _, w in ipairs(client.widgets) do if w:IsVisible() and test(w) then return w end end
	end
	local slider = to(function(w) return w.onDone and w.low end)
	assert(slider, "no slider")
	window.scroll:Reveal(slider)
	client:settle()
	local target
	for _ = 1, 4 do client:pad("right") end
	for _ = 1, 60 do client:pad("up") end
	for _ = 1, 100 do if client:padAt() == slider then target = true break end if not client:pad("down") then break end end
	assert(target, "the slider is not reached")
	local before = slider.value
	client:pad("right")
	assert(slider.value > before, "right makes it more")
	equal(client:padAt(), slider)
	client:pad("left")
	near(slider.value, before, 1e-6)
	client:pad("a")
	equal(slider.dragging or false, false)
	client:settle()
	noErrors(client)
end)

test("every slider goes from one end to the other", function()
	local T, client = open("gallery")
	for _, page in ipairs({ "appearance", "hud", "frames", "groups", "castbars", "bars", "plates" }) do
		T.Window.Open(page)
		client:settle()
	end
	local count = 0
	for i = 1, #client.widgets do
		local w = client.widgets[i]
		if w.onDone and w.low and w.usable then
			count = count + 1
			local own = w.onDone
			w.onDone, w.onMove = function() end, function() end
			local last
			for _ = 1, 300 do last = w.value; client.steer(w, 1); if w.value == last then break end end
			near(w.value, w.high, (w.high - w.low) / 10, "the upper end")
			w.onDone = own
		end
	end
	assert(count > 5, "too few sliders: " .. count)
end)

test("a menu and a dialog get the controller, B closes them one by one", function()
	local T, client, env, window = open("gallery")
	T.Controls.OpenMenu(window.close, { { 1, "One" }, { 2, "Two" } }, 1, T.Nothing)
	client:settle()
	equal(client:padIn(), env.TonalUIMenu)
	client:pad("b")
	equal(env.TonalUIMenu:IsShown(), false)
	equal(client:padIn(), window)
	local answer
	T.Controls.OpenDialog({ title = "Name", yes = "OK", field = "abc", onConfirm = function(text) answer = text end })
	client:settle()
	equal(client:padIn(), env.TonalUIDialog)
	local box = client:padAt()
	equal(box.kind, "EditBox")
	equal(box:HasFocus() or false, false, "it waits for A")
	client:pad("a")
	equal(box:HasFocus(), true)
	client:pad("b")
	equal(box:HasFocus() or false, false, "B ends writing first")
	equal(env.TonalUIDialog:IsShown(), true)
	client:pad("down"); client:pad("right")
	client:pad("a")
	equal(answer, "abc")
	equal(client:padIn(), window)
	noErrors(client)
end)

test("a pick in a menu runs, and the controller goes back to the same button", function()
	local T, client, _, window = open("gallery")
	local before, picked = client:padAt(), nil
	T.Controls.OpenMenu(window.close, { { 1, "One" }, { 2, "Two" } }, nil, function(value) picked = value end)
	client:settle()
	client:pad("down")
	client:pad("a")
	client:settle()
	equal(picked, 2)
	equal(client:padAt(), before)
	noErrors(client)
end)

test("a fight takes the controller from all windows, and they still open and close", function()
	local T, client, env, window = open("gallery")
	T.Controls.OpenMenu(window.close, { { 1, "One" } }, nil, T.Nothing)
	client:settle()
	client:restrict(true)
	equal(client:padIn(), nil)
	equal(window:IsShown(), true, "it stays for the mouse")
	-- New rows and pages in a fight.
	T.Window.Open("frames")
	T.Window.Open("bars")
	client:settle()
	window:Hide()
	T.Window.Open("hud")
	client:settle()
	equal(client:padIn(), nil)
	window:Hide()
	T.Window.Open()
	client:settle()
	client:restrict(false)
	client:settle()
	equal(client:padIn(), nil, "nothing takes the controller by itself after a fight")
	T.Window.Open()
	client:settle()
	equal(client:padIn(), window)
	noErrors(client)
	equal(env.TonalUIMenu:IsShown(), false)
end)

test("what a window does when it closes still happens after it had the controller", function()
	local T, client, env = start()
	local skipped
	T.Window.Setup({ steps = { "appearance" }, next = function() return "Done" end, done = function(was) skipped = was end })
	client:settle()
	equal(client:padIn(), env.TonalUIWindow)
	client:pad("b")
	equal(skipped, true)
	noErrors(client)
end)

test("a page is built without the game looking for buttons at every frame", function()
	local T, client = open("appearance")
	client.looks = 0
	T.Window.Open("frames")
	client:settle()
	assert(client.looks < 5, "looked " .. client.looks .. " times")
	noErrors(client)
end)

test("the ring lies around the chosen control and goes with the controller", function()
	local T, client, _, window = open("appearance")
	client:pad("right"); client:pad("down")
	local ring
	for _, w in ipairs(client.widgets) do if w.isFrame and type(w.line) == "table" and w.line.line == 3 and w:IsVisible() then ring = w end end
	assert(ring, "no ring")
	local around = client:padAt().ringAround or client:padAt()
	equal(ring:GetParent(), around)
	local red = T.Theme.Color("secondary")
	near(ring.line:GetVertexColor(), red, 1e-6)
	window:Hide()
	equal(ring:IsVisible(), false)
	noErrors(client)
end)

test("move mode: A chooses a part and the arrows move it", function()
	local T, client, env = start()
	T.HUD.MoveMode()
	client:settle()
	equal(client:padIn(), env.TonalUIMoveMode)
	local box
	for _, w in ipairs(client.widgets) do if w.mover and w.OnSmartNavClick and w:IsVisible() then box = w break end end
	box.OnSmartNavClick(box)
	client:settle()
	-- To the arrows and one step to the right.
	local seen = {}
	local function reach()
		for _, way in ipairs({ "up", "left", "down", "right" }) do
			for _ = 1, 80 do
				if not client:pad(way) then break end
				local here = client:padAt()
				if here then seen[here] = true end
			end
		end
	end
	reach(); reach()
	local arrow
	for _, w in ipairs(client.widgets) do if w.kind == "Button" and w:IsVisible() and w.label == nil and w.glyph and w.glyph.icon == "arrow_forward" then arrow = w end end
	assert(arrow, "no arrow")
	local left = T.HUD.Rect(box.mover)
	client:click(arrow)
	near(T.HUD.Rect(box.mover), left + 1, 1e-6)
	client:pad("b")
	client:settle()
	equal(env.TonalUIMoveMode:IsShown(), false)
	noErrors(client)
end)

test("Messages: conversations, B closes, and the field waits for A", function()
	local T, client, env = start({ ["messages.on"] = true })
	T.Messages.Window.Open()
	client:settle()
	local window = env.TonalUIMessages
	equal(client:padIn(), window)
	walk(client)
	-- From a folder B goes back to the list first.
	T.Messages.Select.Open("trash")
	client:settle()
	client:pad("b")
	equal(T.Messages.Select.folder, "inbox")
	equal(window:IsShown(), true)
	client:pad("b")
	equal(window:IsShown(), false)
	noErrors(client)
end)

test("the right stick never chooses what is on another page", function()
	local T, client, _, window = open("frames")
	for _, page in ipairs({ "groups", "castbars", "frames", "appearance", "groups" }) do
		T.Window.Open(page)
		client:settle()
	end
	for offset = 0, window.scroll.content:GetHeight() - window.scroll:GetHeight(), 60 do
		client:padRight(offset)
		assert(client:padAt() and client:padAt():IsVisible(), "chose something hidden at " .. offset)
	end
	noErrors(client)
end)

test("LT from a question to its window closes the question", function()
	local T, client, env, window = open("gallery")
	T.Controls.OpenDialog({ title = "Name", yes = "OK", onConfirm = T.Nothing })
	client:settle()
	equal(client:padIn(), env.TonalUIDialog)
	client:padPage(-1)
	equal(env.TonalUIDialog:IsShown(), false)
	equal(client:padIn(), window)
	noErrors(client)
end)

test("a question from a fight gets the controller after it, not the window below", function()
	local T, client, env = open("gallery")
	T.Controls.OpenDialog({ title = "One", yes = "OK", onConfirm = T.Nothing })
	client:settle()
	client:restrict(true)
	equal(env.TonalUIDialog:IsShown(), false, "one that had the controller closes")
	T.Controls.OpenDialog({ title = "Two", yes = "OK", onConfirm = T.Nothing })
	client:settle()
	client:restrict(false)
	T.Window.Open()
	client:settle()
	equal(client:padIn(), env.TonalUIDialog)
	noErrors(client)
end)

test("with a mouse nothing of this happens", function()
	local client = Fake.new({})
	require("fake_steer")(client, client.env)
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client.ns.Window.Open("appearance")
	client:settle()
	equal(client:padIn(), nil)
	client:restrict(true); client:restrict(false)
	noErrors(client)
end)

test("a window that stays open while the player changes to the mouse and back", function()
	local T, client, env, window = open("gallery")
	local function rings()
		local n = 0
		for _, w in ipairs(client.widgets) do if type(w.line) == "table" and w.line.radius and w.kind == "Frame" and w:IsVisible() and w:GetParent() == client.ringOn then n = n + 1 end end
		return n
	end
	client.ringOn = client:padAt().ringAround or client:padAt()
	equal(rings(), 1, "a ring to begin with")
	client:steerSwitch(false)
	equal(rings(), 0, "the ring went")
	client:steerSwitch(true)
	equal(client:padIn(), window)
	assert(client:padAt(), "nothing is chosen")
	-- One that was opened with the mouse.
	client:pad("b")
	client:steerSwitch(false)
	T.Window.Open("gallery")
	T.Controls.OpenDialog({ title = "Name", yes = "OK", onConfirm = T.Nothing })
	client:settle()
	client:steerSwitch(true)
	equal(client:padIn(), env.TonalUIDialog)
	client:pad("b")
	equal(client:padIn(), window)
	noErrors(client)
end)
