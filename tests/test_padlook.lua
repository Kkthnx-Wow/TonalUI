-- The look of the game's controller buttons (Bars/Pad.lua), without the hooks: every test asks for it itself.
local Fake = require("fake")

local BARS = { "topBar", "leftBar", "rightBar", "bottomBar" }

local function start(options)
	options = options or {}
	options.gamepad = true
	options.set = options.set or {}
	options.set["pad.on"] = false
	options.saved = { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	if options.before then options.before(client.env) end
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	return client.ns, client
end

local function each(client, fn)
	for _, name in ipairs(BARS) do
		for i, button in ipairs(client:padBar(name).actionButtons) do fn(button, i > 4 and "round" or nil, (i - 1) % 4 + 1, name) end
	end
end

local function dressed(options)
	local T, client = start(options)
	each(client, function(button, shape, index) T.Pad.Dress(button, shape, index) end)
	return T, client
end

local function noErrors(client) equal(#client.errors, 0, tostring(client.errors[1])) end

-- How far a part stays inside a button: left, bottom, right, top.
local function margins(part, button)
	local l, b, r, t = part:rect()
	local bl, bb, br, bt = button:rect()
	return l - bl, b - bb, br - r, bt - t
end
local function evenly(part, button, inside, what)
	for _, margin in ipairs({ margins(part, button) }) do near(margin, inside, 1e-6, what) end
end

local GLYPHS = {
	Generic = { "X", "Y", "B", "A" }, Letters = { "X", "Y", "B", "A" },
	Reverse = { "Y", "X", "A", "B" }, Shapes = { "square", "change_history", "circle", "close" },
}
test("empty slots show the sign of the controller", function()
	local T, client = dressed()
	for set, wanted in pairs(GLYPHS) do
		for index = 1, 4 do equal(select(2, T.Pad.Glyph(index, "round", set)), wanted[index], set .. index) end
	end
	for index, icon in ipairs({ "arrow_back", "arrow_upward", "arrow_forward", "arrow_downward" }) do
		equal(select(2, T.Pad.Glyph(index, nil, "Letters")), icon)
	end
	local button = client:padBar("topBar").Right.ActionButton1
	local other = client:padBar("leftBar").Right.ActionButton4
	equal(T.Pad.Look(other).glyph:GetText(), "A")
	client:padDevice("Shapes")
	T.Pad.Refresh(other)
	T.Pad.Refresh(button)
	equal(T.Pad.Look(other).glyph:GetText(), T.IconData.close)
	equal(T.Pad.Look(other).sign.words:GetText(), T.IconData.close)
	client:padDevice("Reverse")
	T.Pad.Refresh(other)
	equal(T.Pad.Look(other).glyph:GetText(), "B")
	equal(T.Pad.Look(button).glyph:IsShown(), false, "fixed actions have a picture of their own")
	noErrors(client)
end)

local COLORS = {
	A = "nightGreen", B = "nightRed", X = "nightBlue", Y = "nightYellow",
	change_history = "nightTeal", circle = "nightRed", close = "nightBlue", square = "nightPink",
}
local function dyed(T, text, role, what)
	local want = { T.Theme.Color(role) }
	for i = 1, 3 do near(text.painted[i], want[i], 1e-9, what .. " " .. role) end
end

test("letters and shapes take the colors of the controller only when the player wants them", function()
	local T, client = dressed()
	equal(T.Options.Get("pad.colors").default, false)
	-- wanted: letter or shape -> its role.
	local function check(wanted, what)
		for _, side in ipairs({ "Left", "Right" }) do
			for index = 1, 4 do
				local look = T.Pad.Look(client:padBar("leftBar")[side]["ActionButton" .. index])
				local value = look.glyph.icon
				if side == "Left" then equal(value:find("^arrow_") ~= nil, true) end
				dyed(T, look.glyph, wanted[value] or "onNightVariant", what .. value)
				dyed(T, look.sign.words, wanted[value] or "onNight", what .. value .. " on the sign")
			end
		end
	end
	local function device(set)
		client:padDevice(set)
		each(client, T.Pad.Refresh)
	end
	for _, set in ipairs({ "Generic", "Letters", "Reverse", "Shapes" }) do
		device(set)
		check({}, "off, " .. set .. " ")
		equal(T.Pad.SignRole("A"), nil)
		T.Settings.Set("pad.colors", true)
		check(COLORS, "on, " .. set .. " ")
		T.Settings.Set("theme.seed", "custom")
		T.Settings.Set("theme.color", set == "Letters" and "#00FF00" or "#FF0000")
		check(COLORS, "another theme, " .. set .. " ")
		T.Settings.Set("pad.colors", false)
		check({}, "off again, " .. set .. " ")
	end
	noErrors(client)
end)

test("other parts can ask for the color of a letter", function()
	local T = start()
	T.Settings.Set("pad.colors", true)
	for value, role in pairs(COLORS) do
		equal(T.Pad.SignRole(value), role)
		T.Theme.Color(role)
	end
	for _, value in ipairs({ "arrow_back", "my_location", "LB", "" }) do equal(T.Pad.SignRole(value), nil, value) end
	equal(T.Pad.SignRole(nil), nil)
end)

test("a name stays inside its button and shows only on the active cluster", function()
	local T, client = dressed({ set = { ["bars.names"] = true } })
	for _, side in ipairs({ "Left", "Right" }) do
		local button = client:padBar("rightBar")[side].ActionButton4
		client:padAction(button, { icon = "Icon1", macro = "Kick" })
		T.Pad.Fit(button, false)
		local name = T.Pad.Look(button).name
		equal(name:IsShown(), false)
		client:trigger("right")
		T.Pad.Fit(button, true)
		equal(name:IsShown(), true)
		equal(name:GetText(), "Kick")
		equal(name:GetWidth() <= button:GetWidth() * (side == "Right" and 0.7 or 1), true)
		equal(button.Name:GetAlpha(), 0)
	end
	noErrors(client)
end)

test("names stay away unless the player wants them", function()
	local T, client = dressed()
	local button = client:padBar("rightBar").Right.ActionButton4
	client:padAction(button, { icon = "Icon1", macro = "Kick" })
	client:trigger("right")
	T.Pad.Fit(button, true)
	equal(T.Pad.Look(button).name:IsShown(), false)
	T.Settings.Set("bars.names", true)
	equal(T.Pad.Look(button).name:IsShown(), true)
end)

test("ground, icon and light leave a unit on each side, small and large", function()
	local T, client = dressed()
	for _, which in ipairs({ "none", "left" }) do
		client:trigger(which ~= "none" and which or nil)
		for _, side in ipairs({ "Left", "Right" }) do
			local button = client:padBar("leftBar")[side].ActionButton1
			T.Pad.Refresh(button)
			T.Pad.Fit(button, which == "left")
			local look = T.Pad.Look(button)
			near(look.ground:GetWidth(), button:GetWidth() - 2, 0.01)
			for i, part in ipairs({ look.ground, button.icon, look.mask, look.edge, look.shade, look.wash, button.Flash, button:GetHighlightTexture(), button:GetPushedTexture(), button.cooldown }) do
				evenly(part, button, 1, side .. i)
			end
			-- The rings run inside the dark edge, also the one the game moved outside.
			for i, part in ipairs({ look.ring, look.lead, look.shine, look.aimRing, button.SpellHighlightTexture }) do evenly(part, button, 2, side .. " ring " .. i) end
			evenly(look.leadLine, button, 3, "line of the active cluster")
			evenly(look.ringLine, button, 4, "line of the ring")
		end
	end
	noErrors(client)
end)

test("round buttons are round in every part, square ones in none", function()
	local T, client = dressed()
	for _, side in ipairs({ "Left", "Right" }) do
		local button = client:padBar("topBar")[side].ActionButton1
		T.Pad.Refresh(button)
		local look, round = T.Pad.Look(button), side == "Right"
		for i, part in ipairs({ look.ground, look.mask, look.shade, look.wash, button.Flash, button:GetHighlightTexture(), button:GetPushedTexture() }) do
			equal(part:GetTexture():find("Circle") ~= nil, round, side .. i)
		end
		for _, key in ipairs({ "cooldown", "chargeCooldown", "lossOfControlCooldown" }) do equal(button[key].swipe:find("Circle") ~= nil, round, key) end
		-- A whole circle has a radius of half its size.
		for i, part in ipairs({ look.ring, look.edge, look.shine, look.lead, look.leadLine, look.ringLine }) do
			local radius = (part.slice + 1) * part.scale
			equal(math.abs(radius - part:GetWidth() / 2) < 0.01, round, side .. " ring " .. i)
		end
	end
end)

test("nothing of the game's art is left on a button once it was dressed again", function()
	local T, client = dressed()
	local function again()
		each(client, function(button, _, _, name)
			T.Pad.Refresh(button)
			T.Pad.Fit(button, client:padBar(name) == client.env.GamepadMainActionBarFrame.PageUnit:GetActiveBar())
		end)
	end
	for _, which in ipairs({ "left", "both", "none" }) do
		client:trigger(which ~= "none" and which or nil)
		again()
		for _, name in ipairs(client:padArt()) do
			local bar, side = name:match("^(%a+)%.(%a+)")
			assert(side ~= "Left" and side ~= "Right" or not name:find("^%a+%.%a+%.ActionButton") or bar ~= "topBar" and bar ~= "leftBar" and bar ~= "rightBar" and bar ~= "bottomBar", name)
		end
	end
	noErrors(client)
end)

test("repeating the look in a fight makes nothing and calls nothing that is guarded", function()
	local T, client = dressed()
	client.combat = true
	-- The game makes its own glows at the first pull.
	client:trigger("both")
	client:trigger("left")
	local parts, buttons = #client.widgets, {}
	each(client, function(button) buttons[#buttons + 1] = button end)
	for round = 1, 3 do
		client:trigger(round % 2 == 0 and "left" or "both")
		for _, button in ipairs(buttons) do
			T.Pad.Refresh(button)
			T.Pad.Fit(button, round % 2 == 0)
			T.Pad.Glow(button, round % 2 == 0)
			T.Pad.Tint(button, "mana")
			T.Pad.Tint(button)
		end
	end
	equal(#client.widgets, parts)
	noErrors(client)
end)

test("the sign reaches at most two pixels out, and dims with the game's own", function()
	for _, which in ipairs({ "none", "left" }) do
		local T, client = dressed({ pad = { prompts = true } })
		client:trigger(which ~= "none" and which or nil)
		for _, side in ipairs({ "Left", "Right" }) do
			local button = client:padBar("leftBar")[side].ActionButton2
			T.Pad.Fit(button, which == "left")
			local sign = T.Pad.Look(button).sign
			equal(sign:GetWidth(), which == "left" and 14 or 12)
			local _, _, right, top = margins(sign, button)
			equal(right >= -2 and top >= -2, true, side .. right .. " " .. top)
			equal(sign:IsVisible(), which == "left")
			client:padAction(button, { icon = "Icon1", range = false })
			T.Pad.Refresh(button)
			near(sign.words:GetAlpha(), 0.38, 1e-6)
			client:padAction(button, { icon = "Icon1", range = true })
			T.Pad.Refresh(button)
			equal(sign.words:GetAlpha(), 1)
		end
		noErrors(client)
	end
end)

test("the active cluster has a thin ring only with the game's highlight on", function()
	for _, on in ipairs({ true, false }) do
		local T, client = dressed({ pad = { highlight = on } })
		local button = client:padBar("topBar").Left.ActionButton1
		T.Pad.Fit(button, true)
		equal(T.Pad.Look(button).lead:IsShown(), on)
		T.Pad.Refresh(button)
		equal(T.Pad.Look(button).lead:IsShown(), on, "a refresh changes nothing about it")
		T.Pad.Fit(button, false)
		equal(T.Pad.Look(button).lead:IsShown(), false)
	end
end)

test("letters are readable on their ground in both themes", function()
	local function light(c) return c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
	local function luminance(r, g, b) return 0.2126 * light(r) + 0.7152 * light(g) + 0.0722 * light(b) end
	for _, dark in ipairs({ true, false }) do
		for _, class in ipairs({ "MAGE", "PRIEST", "ROGUE", "SHAMAN" }) do
			local T = start({ class = class, set = { ["theme.dark"] = dark } })
			local ground = luminance(T.Theme.Color("nightRaised"))
			for _, role in ipairs({ "onNightVariant", "onNight" }) do
				local ratio = (luminance(T.Theme.Color(role)) + 0.05) / (ground + 0.05)
				equal(ratio >= 4.5, true, class .. role .. ratio)
			end
		end
	end
end)

test("tints are those of our own bars", function()
	local T, client = dressed()
	local button = client:padBar("leftBar").Left.ActionButton1
	for state, tint in pairs(T.Bars.Options.colors) do
		T.Pad.Tint(button, state)
		equal(button.icon.painted[1], tint[1], state)
	end
	T.Pad.Tint(button)
	equal(button.icon.painted[1], 1)
end)

test("a name shows only whole, and never beside a number", function()
	local asked = {}
	local T, client = dressed({ set = { ["bars.names"] = true }, before = function(env)
		local real = env.issecretvalue
		env.issecretvalue = function(value) if value ~= nil then asked[value] = true end return real(value) end
	end })
	client:trigger("right")
	local button = client:padBar("rightBar").Left.ActionButton1
	local name = T.Pad.Look(button).name
	local function shows(action)
		client:padAction(button, action)
		T.Pad.Fit(button, true)
		return name:IsShown()
	end
	equal(shows({ icon = "Icon1", macro = "Kick" }), true)
	equal(shows({ icon = "Icon1", macro = "Obliterate them all" }), false)
	local corner = { button.Count:rect() }
	equal(shows({ icon = "Icon1", macro = "Kick", count = 20 }), false)
	local _, low = button.Count:rect()
	near(low, corner[2], 1e-6)
	-- In a fight the game may hide the number. Then it counts as one.
	client:padAction(button, { icon = "Icon1", macro = "Kick" })
	local three = Fake.hide("3")
	rawset(button.Count, "GetText", function() return three end)
	T.Pad.Fit(button, true)
	equal(name:IsShown(), false)
	-- The game refuses to compare a hidden value with a text. Lua 5.1 lets nobody forbid that for two
	-- different types, so here it only counts that the value was asked about.
	equal(asked[three], true, "a hidden number was compared")
	T.Settings.Set("bars.counts", false)
	equal(name:IsShown(), true)
	noErrors(client)
end)

test("a round mask with an inset takes the disc for the size it has", function()
	local T, client = start()
	local button = client:padBar("leftBar").Right.ActionButton1
	local seen = 0
	for size = 24, 48 do
		rawset(button, "GetWidth", function() return size end)
		local whole, inner = T.Media.DiscFile(size), T.Media.DiscFile(size - 2)
		local mask = T.Bars.Picture(button, "round", 1)
		equal(mask:GetTexture(), inner, "size " .. size)
		if whole ~= inner then seen = seen + 1 end
	end
	assert(seen > 0, "no size where the two files differ")
end)

-- ---------------------------------------------------------------------------
-- What has to follow something else
-- ---------------------------------------------------------------------------

local function isRole(T, part, role, what)
	local want = { T.Theme.Color(role) }
	for i = 1, 3 do near(part.painted[i], want[i], 1e-6, what .. " " .. role) end
end

test("every part has its color, also after another theme", function()
	local T, client = dressed()
	local button = client:padBar("leftBar").Right.ActionButton1
	local look = T.Pad.Look(button)
	local before = { T.Theme.Color("pictureGlow") }
	local function check(when)
		for role, parts in pairs({
			nightRaised = { look.ground, look.sign.disc, look.far.disc },
			scrim = { look.edge, look.leadLine, look.ringLine, look.shade, look.sign.edge },
			pictureRing = { look.ring, look.aimRing, look.aim.words },
			pictureGlow = { look.shine, look.wash, button.NewActionTexture, button.SpellHighlightTexture },
			onNightVariant = { look.glyph, look.lead },
			onNight = { look.sign.words },
			nightDanger = { look.far.words },
		}) do
			for i, part in ipairs(parts) do isRole(T, part, role, when .. " " .. i) end
		end
	end
	check("at first")
	-- The game puts its own art on the button.
	client:trigger("left")
	T.Pad.Refresh(button)
	check("after the game")
	T.Settings.Set("theme.seed", "custom")
	T.Settings.Set("theme.color", "#1B8A3A")
	client:settle()
	assert(math.abs(before[1] - T.Theme.Color("pictureGlow")) > 0.02, "the theme is the same")
	check("after")
	noErrors(client)
end)

test("texts and rings follow the scale of the button and of the screen", function()
	local T, client = dressed({ pad = { prompts = true } })
	client:trigger("left")
	local button = client:padBar("leftBar").Right.ActionButton1
	local look, numbers = T.Pad.Look(button), button.cooldown:GetCountdownFontString()
	local dp = T.dp
	T.Pad.Fit(button, true)
	equal(numbers.fontSize, dp(14))
	equal(button.Count.fontSize, dp(11))
	local function radius() return (look.edge.slice + 1) * look.edge.scale end
	near(radius(), 18, 1e-6)
	-- The same button at a larger scale of the interface: two pixels for each unit.
	local scaled = T.Bars.Scaled
	T.Bars.Scaled = function() return 2 end
	T.Pad.Fit(button)
	near(numbers.fontSize, dp(14) / 2, 1e-6)
	near(button.Count.fontSize, dp(11) / 2, 1e-6)
	near(look.glyph.fontSize, button:GetWidth() / 2, 1e-6)
	near(radius(), 36, 1e-6)
	T.Bars.Scaled = scaled
	T.Pad.Fit(button)
	equal(button.Count.fontSize, dp(11))
	-- Another screen or option changes no button, only what is written on it. HUD.Bind calls us then.
	button.Count:SetFont("other", 99, "")
	T.Pad.Fit(button)
	equal(button.Count.fontSize, 99, "nothing changed, so nothing is written")
	T.Settings.Set("bars.names", true)
	equal(button.Count.fontSize, dp(11), "an option writes again")
	noErrors(client)
end)

test("a changed option can hide the numbers", function()
	local T, client = dressed()
	local button = client:padBar("leftBar").Left.ActionButton1
	T.Pad.Fit(button)
	equal(button.Count:GetAlpha(), 1)
	T.Settings.Set("bars.counts", false)
	equal(button.Count:GetAlpha(), 0)
end)

test("a highlighted spell gets a ring and light over its icon, also without movement", function()
	for _, still in ipairs({ false, true }) do
		local T, client = dressed({ set = { ["motion.reduce"] = still } })
		for _, side in ipairs({ "Left", "Right" }) do
			local button = client:padBar("leftBar")[side].ActionButton1
			local look = T.Pad.Look(button)
			equal(look.wash:IsVisible(), false)
			T.Pad.Glow(button, true)
			equal(look.wash:IsVisible() and look.shine:IsVisible(), true)
			near(look.wash:GetAlpha(), 0.24, 1e-6)
			equal(look.glow.breath.playing == true, not still)
			T.Pad.Glow(button, false)
			equal(look.wash:IsVisible(), false)
			equal(look.glow.breath.playing, false)
		end
	end
end)

test("waiting for a place shows the target sign", function()
	local T, client = dressed()
	local button = client:padBar("leftBar").Left.ActionButton1
	T.Pad.Fit(button)
	local aim = T.Pad.Look(button).aim
	equal(aim:IsVisible(), false)
	client:padAim(button, true)
	equal(aim:IsVisible(), true)
	equal(aim.words:GetText(), T.IconData.my_location)
	equal(aim.words.fontSize > 0, true)
	client:padAim(button, false)
	equal(aim:IsVisible(), false)
end)

test("lines and glow lie above the cooldown, ground and sign of an empty slot below the icon", function()
	local T, client = dressed()
	local button = client:padBar("leftBar").Left.ActionButton1
	local look, level = T.Pad.Look(button), button.cooldown:GetFrameLevel()
	for i, part in ipairs({ look.edge, look.lead, look.leadLine, look.ringLine, look.shine, look.wash, look.aimRing, look.sign.disc, look.far.disc }) do
		equal(part:GetParent():GetFrameLevel() > level, true, i)
	end
	equal(look.ground:GetParent():GetFrameLevel() < level, true)
	equal(look.sign:GetFrameLevel() > look.glow:GetFrameLevel(), true)
	equal(button.TextOverlayContainer:GetFrameLevel() > look.sign:GetFrameLevel(), true)
end)

test("the flash of the interact button is as large as the button", function()
	local T, client = dressed()
	local button = client:padBar("topBar").Right.ActionButton1
	equal(button.Flash:GetScale(), 1)
	evenly(button.Flash, button, 1, "flash")
	equal(T.Pad.Look(button).ring:GetAlpha(), 0)
end)

test("the ring of the active cluster gives way to that of an action in use", function()
	local T, client = dressed()
	client:trigger("left")
	local button = client:padBar("leftBar").Left.ActionButton1
	local look = T.Pad.Look(button)
	local function state(lead, line, what)
		equal(look.lead:IsShown(), lead, what)
		equal(look.leadLine:IsShown(), lead, what)
		equal(look.ringLine:IsShown(), line, what)
	end
	client:padAction(button, { icon = "Icon1" })
	T.Pad.Fit(button, true)
	state(true, false, "active")
	client:padAction(button, { icon = "Icon1", current = true })
	T.Pad.Check(button)
	state(false, true, "in use")
	client:padAction(button, { icon = "Icon1" })
	T.Pad.Refresh(button)
	state(true, false, "active again")
	-- Its ring is never seen, so neither is the line in it.
	local interact = client:padBar("topBar").Right.ActionButton1
	interact:SetChecked(true)
	T.Pad.Check(interact)
	equal(T.Pad.Look(interact).ringLine:IsShown(), false)
	noErrors(client)
end)

test("out of range has a mark of its own, apart from sign and number", function()
	for _, which in ipairs({ "none", "left" }) do
		local T, client = dressed({ pad = { prompts = true } })
		client:trigger(which ~= "none" and which or nil)
		for _, side in ipairs({ "Left", "Right" }) do
			local button = client:padBar("leftBar")[side].ActionButton1
			T.Pad.Fit(button, which == "left")
			local look = T.Pad.Look(button)
			for _, state in ipairs({ "mana", "unusable" }) do T.Pad.Tint(button, state); equal(look.far:IsShown(), false, state) end
			T.Pad.Tint(button, "range")
			equal(look.far:IsShown(), true)
			equal(look.far.words:GetText(), T.IconData.do_not_disturb_on)
			local left, _, _, top = margins(look.far, button)
			equal(left >= -2 and top >= -2, true)
			local _, _, right = look.far:rect()
			equal(look.sign:rect() - right >= 2, true, "too close to the sign")
			T.Pad.Tint(button)
			equal(look.far:IsShown(), false)
		end
		noErrors(client)
	end
end)

test("a refresh during a cast leaves the shade away", function()
	local T, client = dressed()
	local button = client:padBar("leftBar").Right.ActionButton1
	client:padAction(button, { icon = "Icon1", spell = 1 })
	T.Pad.Refresh(button)
	near(button.cooldown.swipeAlpha, 0.65, 1e-6)
	for _, kind in ipairs({ "cast", "channel" }) do
		client:padCast(button, kind)
		T.Pad.Refresh(button)
		T.Pad.Fit(button)
		equal(button.cooldown.swipeAlpha, 0, kind)
		equal(button.cooldown.swipe:find("Circle") ~= nil, true)
		client:padCast(button, "interrupt")
		T.Pad.Refresh(button)
		near(button.cooldown.swipeAlpha, 0.65, 1e-6)
	end
end)

test("nothing is worked out again when nothing changed", function()
	local T, client = dressed()
	client:trigger("left")
	each(client, function(button, _, _, name) T.Pad.Fit(button, name == "leftBar") end)
	local calls = 0
	for _, name in ipairs({ "Ring", "RoundRing", "Icon", "Font", "Text" }) do
		local real = T.Media[name]
		T.Media[name] = function(...) calls = calls + 1; return real(...) end
	end
	client:event("ACTIONBAR_SLOT_CHANGED", 0)
	calls = 0
	each(client, function(button, _, _, name) T.Pad.Refresh(button); T.Pad.Fit(button, name == "leftBar") end)
	equal(calls, 0)
	client:padDevice("Shapes")
	calls = 0
	T.Pad.Refresh(client:padBar("leftBar").Right.ActionButton1)
	assert(calls > 0, "another controller changed nothing")
end)

test("the magnifier lies whole in its disc, the other pictures stay where they are", function()
	local T, client = dressed()
	local right = client:padBar("topBar").Right
	for _, button in ipairs({ right.ActionButton1, right.ActionButton3, right.ActionButton4 }) do
		local old = { button.SpecialActionIcon:rect() }
		T.Pad.Refresh(button)
		for i, value in ipairs({ button.SpecialActionIcon:rect() }) do near(value, old[i], 1e-6) end
	end
	local button = right.ActionButton2
	T.Pad.Refresh(button)
	for _, margin in ipairs({ margins(button.SpecialActionIcon, button) }) do equal(margin > 4 and margin < 6, true, margin) end
end)

test("a button of a spell wheel can be dressed, though it has fewer parts", function()
	local T, client = start()
	local button = client:padBar("leftBar").Left.ActionButton1
	for _, key in ipairs({ "SpecialActionIcon", "RangeIndicator", "ButtonIcon" }) do getmetatable(button).__index[key] = nil end
	T.Pad.Dress(button)
	T.Pad.Refresh(button)
	T.Pad.Fit(button, true)
	T.Pad.Tint(button, "range")
	equal(T.Pad.Look(button).sign, nil)
	noErrors(client)
end)

test("a button that failed halfway counts as not dressed", function()
	local T, client = start()
	local button = client:padBar("leftBar").Left.ActionButton1
	local picture = T.Bars.Picture
	T.Bars.Picture = function() error("broken") end
	equal(pcall(T.Pad.Dress, button, nil, 1), false)
	equal(T.Pad.Look(button), nil)
	T.Pad.Refresh(button)
	T.Pad.Fit(button, true)
	T.Bars.Picture = picture
	T.Pad.Dress(button, nil, 1)
	T.Pad.Fit(button, true)
	assert(T.Pad.Look(button))
end)

test("the cooldown number leaves room for a sign, a name and the number of items", function()
	local T, client = dressed({ set = { ["bars.names"] = true }, pad = { prompts = true } })
	local button = client:padBar("leftBar").Right.ActionButton1
	local numbers = button.cooldown:GetCountdownFontString()
	local function size(sign, across, macro, count)
		button.ButtonIcon:SetShown(sign)
		client:padAction(button, { icon = "Icon1", macro = macro, count = count })
		button.ButtonIcon:SetShown(sign)
		rawset(button, "GetWidth", function() return across end)
		T.Pad.Fit(button, macro ~= nil)
		return numbers.fontSize
	end
	equal(size(false, 27), T.dp(11))
	equal(size(true, 27), T.dp(11), "a sign alone")
	equal(numbers.points.CENTER.y < 0, true, "it goes down, away from the sign")
	equal(size(true, 27, nil, 20), T.dp(9), "between a sign and a number")
	equal(numbers.points.CENTER.y > 0, true, "it goes up, away from the number")
	equal(size(false, 27, nil, 20), T.dp(11), "a number alone")
	T.Settings.Set("bars.counts", false)
	equal(size(true, 27, nil, 20), T.dp(11), "a number that is switched off")
	T.Settings.Set("bars.counts", true)
	equal(T.Pad.Look(button).far:GetWidth(), T.dpEven(10), "the mark leaves room as well")
	equal(size(true, 34), T.dp(11))
	equal(T.Pad.Look(button).far:GetWidth(), T.dpEven(12))
	equal(size(false, 34), T.dp(14))
	equal(size(true, 38), T.dp(14))
	equal(size(false, 36, "Up"), T.dp(11), "beside a name")
	equal(T.Pad.Look(button).name:IsShown(), true)
	noErrors(client)
end)

test("a press on a large button brings the game's rings back, and a refresh takes them away", function()
	local T, client = dressed()
	client:trigger("left")
	for _, side in ipairs({ "Left", "Right" }) do
		local button = client:padBar("leftBar")[side].ActionButton1
		T.Pad.Refresh(button)
		T.Pad.Fit(button, true)
		local look, parts = T.Pad.Look(button), {}
		for i, part in ipairs({ look.ring, button.NewActionTexture, button.SpellHighlightTexture }) do
			parts[i] = { part, part:GetTexture(), part.slice, part:GetScale(), { margins(part, button) } }
		end
		local size = button:GetWidth()
		client:padPress(button, true)
		client:padPress(button, false)
		equal(button:GetWidth(), size)
		-- And whatever else the game does to them at the same size.
		for _, old in ipairs(parts) do
			old[1]:SetAtlas("game-art")
			old[1]:SetScale(3)
			old[1]:SetAllPoints(client.env.UIParent)
		end
		T.Pad.Refresh(button)
		for i, old in ipairs(parts) do
			local part, what = old[1], side .. " " .. i
			equal(part:GetTexture(), old[2], what)
			equal(part.slice, old[3], what)
			near(part:GetScale(), old[4], 1e-9, what)
			for k, margin in ipairs({ margins(part, button) }) do near(margin, old[5][k], 1e-6, what) end
		end
	end
	noErrors(client)
end)

test("a refresh before the first fit is no error", function()
	local T, client = start()
	local button, bind = client:padBar("leftBar").Right.ActionButton1, T.HUD.Bind
	-- As long as the HUD has no size, nobody calls Fit.
	T.HUD.Bind = function() end
	T.Pad.Dress(button, "round", 1)
	T.HUD.Bind = bind
	T.Pad.Refresh(button)
	equal(T.Pad.Look(button).glyph:GetText(), "X")
	equal(button.Count.fontSize, T.dp(11))
	noErrors(client)
end)

test("the glow of a round button is as wide as that of a square one", function()
	local T, client = dressed()
	client:trigger("left")
	local wide = {}
	for i, side in ipairs({ "Left", "Right" }) do
		local button = client:padBar("leftBar")[side].ActionButton1
		T.Pad.Refresh(button)
		T.Pad.Fit(button, true)
		for k, part in ipairs({ T.Pad.Look(button).shine, button.SpellHighlightTexture }) do
			local drawn, line = part:GetTexture():match("Ring(%d+)%-(%d+)")
			local pixels = line * (part.slice + 1) / drawn * part:GetScale() * (k == 2 and T.Bars.Scaled(button) or 1)
			wide[k] = wide[k] or pixels
			near(pixels, wide[k], 0.4, side .. k)
		end
	end
end)

test("pulling the triggers over known sizes makes nothing, not even a text", function()
	local T, client = dressed({ pad = { prompts = true }, set = { ["bars.names"] = true } })
	local buttons, sizes = {}, {}
	each(client, function(button, _, _, name)
		if name == "leftBar" or name == "rightBar" then buttons[#buttons + 1] = button end
	end)
	for pull, which in ipairs({ "left", "right" }) do
		client:trigger(which)
		for _, button in ipairs(buttons) do
			T.Pad.Refresh(button)
			T.Pad.Fit(button)
			sizes[button] = sizes[button] or {}
			sizes[button][pull] = button:GetWidth()
		end
	end
	assert(sizes[buttons[1]][1] ~= sizes[buttons[1]][2], "a trigger changes no size")
	-- The stand-in makes tables of its own whenever a part gets a place or a color, or a text is measured. So here every part
	-- takes what it is told and does nothing, and what is left is ours.
	local pull, calls = 1, 0
	local function nothing() calls = calls + 1 end
	for _, widget in ipairs(client.widgets) do
		for _, key in ipairs({ "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight", "SetScale", "SetAlpha", "SetShown", "Show", "Hide", "SetTexture", "SetTextureSliceMargins", "SetTexCoord",
			"SetBlendMode", "SetVertexColor", "SetTextColor", "SetFont", "SetFontHeight", "SetText", "SetJustifyH", "SetDrawSwipe", "SetSwipeTexture", "SetDrawEdge", "SetDrawBling" }) do
			if widget[key] then rawset(widget, key, nothing) end
		end
		for _, key in ipairs({ "GetStringWidth", "GetUnboundedStringWidth" }) do
			if widget[key] then rawset(widget, key, function() return 10 end) end
		end
	end
	for _, button in ipairs(buttons) do
		rawset(button, "GetWidth", function() return sizes[button][pull] end)
	end
	local function turn(times)
		for i = 1, times do
			pull = i % 2 + 1
			for _, button in ipairs(buttons) do
				T.Pad.Refresh(button)
				T.Pad.Fit(button, pull == 1)
			end
		end
	end
	local compiled = jit and jit.status()
	if compiled then jit.off() end
	turn(4)
	calls = 0
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	turn(2)
	local made = (collectgarbage("count") - before) * 1024
	collectgarbage("restart")
	if compiled then jit.on() end
	assert(calls > 1000, "nothing was drawn: " .. calls)
	equal(made, 0, "bytes")
	noErrors(client)
end)
