local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } or nil })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	T.Window.Open("about")
	client:settle()
	return T, client
end
local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function sky(client) return client.env.TonalUIEgg end
local function tap(client, times, pause)
	for _ = 1, times do client:click(client:button("Version " .. client.env.C_AddOns.GetAddOnMetadata("TonalUI", "Version"))) client:update(pause) end
end
-- The buttons on it: the logo, or the bubbles.
local function shown(client)
	local list = {}
	for _, w in ipairs({ sky(client).panel:GetChildren() }) do
		if w.kind == "Button" and w:IsVisible() then list[#list + 1] = w end
	end
	return list
end
local function hold(client, seconds)
	local logo = shown(client)[1]
	logo.scripts.OnMouseDown(logo, "LeftButton")
	for _ = 1, seconds * 30 do client:update(1 / 30) end
	return logo
end

test("three quick clicks on the version open the surprise, slow ones do not", function()
	local _, client = start()
	tap(client, 4, 0.7)
	equal(sky(client), nil)
	client:update(2)
	tap(client, 3, 0.2)
	-- Who clicks on does not close it again.
	client:click(sky(client))
	equal(sky(client):IsShown(), true)
	equal(#shown(client), 1)
	noErrors(client)
end)

test("the logo held to the end sets the classes free, let go early it does not", function()
	local T, client = start()
	T.Egg.Open()
	local logo = hold(client, 3)
	logo.scripts.OnMouseUp(logo, "LeftButton")
	client:settle()
	client:settle()
	equal(#shown(client), 1)
	equal(shown(client)[1], logo)
	hold(client, 5.2)
	client:settle()
	equal(#shown(client), 9)
	local w = sky(client)
	for _, bubble in ipairs(shown(client)) do
		assert(bubble:GetLeft() >= w:GetLeft() and bubble:GetRight() <= w:GetRight() and bubble:GetTop() <= w:GetTop() and bubble:GetBottom() >= w:GetBottom(), "a bubble left the window")
	end
	for _, bubble in ipairs(shown(client)) do client:click(bubble) client:click(bubble) end
	client:settle()
	equal(#shown(client), 1, "back to the logo")
	noErrors(client)
end)

test("the surprise closes with a click beside it or with the window, and then nothing moves", function()
	local T, client = start()
	T.Egg.Open()
	hold(client, 2)
	client:click(sky(client))
	equal(sky(client):IsShown(), false)
	client:settle()
	equal(T.Tween.Active(), 0)
	equal(client.env.TonalUIWindow:IsShown(), true)
	T.Egg.Open()
	client.env.TonalUIWindow:Hide()
	client:settle()
	equal(T.Tween.Active(), 0)
	T.Window.Open("about")
	equal(sky(client):IsShown(), false)
	T.Egg.Open()
	T.Window.Setup()
	equal(sky(client):IsShown(), false, "the setup lies on top")
	noErrors(client)
end)

test("stars stay inside the window and never stop", function()
	local T, client = start()
	T.Egg.Open()
	hold(client, 4)
	local w = sky(client)
	local function lines() local list = {} for _, line in ipairs(client.widgets) do if line.kind == "Line" then list[#list + 1] = line end end return list end
	equal(#lines(), 34)
	for _, line in ipairs(lines()) do
		if line.alpha > 0 then assert(math.abs(line.to[1]) < w:GetWidth() / 2 and math.abs(line.to[2]) < w:GetHeight() / 2) end
	end
	-- Past the end of the clock behind them.
	for _ = 1, 700 do client:update(1 / 30) end
	assert(T.Tween.Active() > 0)
	noErrors(client)
end)

test("with less motion the logo leads straight to the end and nothing moves", function()
	local T, client = start({ ["motion.reduce"] = true })
	T.Egg.Open()
	local logo = shown(client)[1]
	logo.scripts.OnMouseDown(logo, "LeftButton")
	logo.scripts.OnMouseUp(logo, "LeftButton")
	equal(#shown(client), 9)
	equal(T.Tween.Active(), 0)
	noErrors(client)
end)
