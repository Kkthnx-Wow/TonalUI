-- Sizes, states and movement of our controls, against the numbers of Compose Material3 1.3.2.
local Fake = require("fake")

local function start(options)
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	T.Window.Open("about")
	client:settle()
	return T, client, client.env.TonalUIWindow
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function width(label) return math.ceil(label:GetStringWidth()) end

test("buttons have Material's room at their ends", function()
	local T, client, window = start()
	local dp, Button = T.dp, T.Controls.Button
	for _, case in ipairs({ { "filled", nil, 24, 24 }, { "outlined", nil, 24, 24 }, { "text", nil, 12, 12 }, { "tonal", "check", 16 + 18 + 8, 24 }, { "text", "check", 12 + 18 + 8, 12 } }) do
		local button = Button(window, case[1], "Words", T.Nothing, case[2])
		equal(button:GetHeight(), T.dpEven(40))
		equal(button:GetWidth(), dp(1) * (case[3] + case[4]) + width(button.label), case[1])
	end
	noErrors(client)
end)

test("a button that cannot be used fades as a whole", function()
	local T, _, window = start()
	local button = T.Controls.Button(window, "outlined", "Words", T.Nothing)
	equal(button.outline.role, "outline")
	button:SetUsable(false)
	equal(button.outline.role, "onSurface"); near(button.outline.alpha, 0.12, 0.001); near(button.label.alpha, 0.38, 0.001)
	button:SetUsable(true)
	equal(button.outline.role, "outline"); equal(button.outline.alpha, 1)
end)

test("a short click shows the whole ripple, then it goes", function()
	local T, client, window = start()
	local button = T.Controls.Button(window, "filled", "Words", T.Nothing)
	button:SetPoint("CENTER")
	local state = button.state
	local function run(name) button:GetScript(name)(button, "LeftButton") end
	run("OnMouseDown"); client:update(0.01); run("OnMouseUp")
	client:update(0.08)
	near(state.ripple.alpha, 0.1, 0.0001, "in full after 75 ms, though let go")
	client:update(0.2)
	assert(state.over == false)
	client:update(0.16)
	equal(state.ripple.alpha, 0)
	-- Held, it stays until it is let go, and hiding ends it at once.
	run("OnMouseDown"); client:update(1)
	near(state.ripple.alpha, 0.1, 0.0001)
	button:Hide()
	equal(state.ripple.alpha, 0); equal(T.Tween.Active(), 0)
	button:Show(); run("OnMouseDown"); client:update(0.01)
	button:SetUsable(false); client:update(0.3); client:update(0.2)
	equal(state.ripple.alpha, 0, "switched off while held")
	noErrors(client)
end)

test("an icon stands in the middle of its box, whatever its shape", function()
	local T, client, window = start()
	local text = window:CreateFontString()
	for _, size in ipairs({ 16, 24 }) do
		T.Media.Icon(text, "close", size)
		equal(text:GetWidth(), T.dp(size))
		equal(text.justify, "LEFT")
	end
	noErrors(client)
end)

test("the handle of a switch takes Material's colors", function()
	local T, client, window = start()
	local switch = T.Controls.Switch(window, T.Nothing)
	switch:SetPoint("CENTER")
	switch:Set(true, true)
	equal(switch.onDot.role, "onPrimary"); equal(switch.check.role, "checkOnHandle")
	-- Material's color for it, until there is more contrast.
	equal(T.Color.ToHex(T.Theme.Color("checkOnHandle")), T.Color.ToHex(T.Theme.Color("onPrimaryContainer")))
	switch:Hover(true); client:update(0.02)
	equal(switch.onDot.role, "primaryContainer"); equal(switch.halo.role, "primary"); near(switch.halo.alpha, 0.08, 0.0001)
	switch:Hold(true); client:update(0.02)
	near(switch.halo.alpha, 0.1, 0.0001)
	switch:Hold(false); switch:Hover(false); client:update(0.02)
	equal(switch.halo.alpha, 0); equal(switch.onDot.role, "onPrimary")
	switch:SetUsable(false)
	equal(switch.onDot.role, "surface")
	switch:Set(false, true)
	near(switch.base.alpha, 0.12, 0.001); near(switch.outline.alpha, 0.12, 0.001)
	noErrors(client)
end)

test("a dialog is as wide as its words, from 280 to 560", function()
	local T, client, window = start({ height = 1440 })
	local function open(title, text)
		T.Controls.OpenDialog({ title = title, text = text, yes = "OK", onConfirm = T.Nothing })
		client:settle()
		local panel = client.env.TonalUIDialog.panel
		local size = panel:GetWidth()
		assert(size <= window:GetWidth() - 2 * T.dp(24))
		client.env.TonalUIDialog:Hide()
		return size
	end
	equal(open("Short", "Yes?"), T.dp(280))
	equal(open("Short", ("many words "):rep(40)), math.min(T.dp(560), window:GetWidth() - 2 * T.dp(24)))
	noErrors(client)
end)

test("a message fades away and the next one starts whole", function()
	local T, client = start()
	T.Controls.Snack("First")
	local snack
	for _, w in ipairs(client.widgets) do if w.rise and w.label and w.label.text == "First" then snack = w end end
	client:update(0.2)
	equal(snack.alpha, 1)
	client:update(3.9); client:update(0.03)
	assert(snack:IsShown() and snack.alpha < 1, "on its way out")
	T.Controls.Snack("Second")
	client:update(0.2)
	equal(snack:IsShown(), true); equal(snack.alpha, 1)
	client:update(4); client:update(0.1)
	equal(snack:IsShown(), false)
	noErrors(client)
end)

test("every radius is on Material's scale, or half of a height", function()
	local T, client = start()
	T.Settings.Set("dev.gallery", true)
	T.Window.Open("gallery"); client:settle()
	client:join("party", { { name = "A", class = "MAGE", level = 60, health = 900, most = 1000, power = 1, mostPower = 1, kind = "MANA" } })
	client:settle()
	local scale, seen = { [4] = true, [8] = true, [12] = true, [16] = true, [28] = true }, 0
	-- 2: bars of 4, and the ends of a slider at its handle (Slider.kt). 5 and 3: they follow the corners of the game's pictures.
	local pictures = { [2] = true, [3] = true, [5] = true }
	for _, w in ipairs(client.widgets) do
		if w.radius and w.role and w.kind == "Texture" and w:IsVisible() then
			seen = seen + 1
			local left, bottom, right, top = w.parent:rect()
			local full = left and math.min(right - left, top - bottom) <= 2 * T.dp(w.radius) + 1
			-- A line beside the edge of a card runs parallel to it, so it is the corner of the card that counts.
			local corner = w.radius - (w.parent.card and w.parent.out or 0)
			assert(scale[corner] or pictures[w.radius] or full, w.role .. ": " .. w.radius)
		end
	end
	assert(seen > 100, seen)
	noErrors(client)
end)

test("the lines around a card are as round as the card, on the player and in a raid", function()
	local T, client = start()
	local members = {}
	for i = 1, 10 do members[i] = { name = "M" .. i, class = "MAGE", level = 60, health = 900, most = 1000, power = 1, mostPower = 1, kind = "MANA" } end
	client:join("raid", members)
	client:settle()
	local seen = 0
	for _, w in ipairs(client.widgets) do
		if w.threat and w.threat.radius then
			seen = seen + 1
			local ground
			for _, part in ipairs(client.widgets) do
				if part.kind == "Texture" and part.parent == w and part.role == "surfaceContainer" and part.radius then ground = part.radius end
			end
			assert(ground, "a ground")
			-- A line that stands further out has the larger corner that belongs there.
			equal(w.threat.radius, ground + (w.threat.parent.out or 0))
		end
	end
	assert(seen > 10, seen)
	noErrors(client)
end)

test("a shadow is as round as its window, and a short message comes back after its window was away", function()
	local T, client, frame = start()
	equal(T.Controls.Elevate(frame, 3, 28).size, 1)
	equal(T.Controls.Elevate(frame, 2, 4).size, 0.5)
	T.Size.Root:Hide()
	T.Controls.Snack("One")
	client:update(5)
	client:settle()
	T.Size.Root:Show()
	T.Controls.Snack("Two")
	client:settle()
	local shown
	for _, w in ipairs(client.widgets) do
		if w.GetText and w:GetText() == "Two" and w:IsVisible() then shown = w end
	end
	assert(shown, "the second message shows")
	noErrors(client)
end)
