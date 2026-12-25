-- The wheels of the controller and the screen for assigning spells (Bars/PadWheel.lua).
local Fake = require("fake")

local close = near
local function near(a, b, tolerance, what) close(a, b, tolerance or 1e-6, what) end

local function start(options)
	options = options or {}
	options.gamepad, options.wheels = true, options.wheels or { edit = false }
	options.saved = { version = 1, profiles = { Default = options.set or {} } }
	local client = Fake.new(options)
	if options.before then options.before(client.env, client) end
	client:loadAll()
	client.combat = options.combat or false
	client:event("PLAYER_LOGIN")
	client:settle()
	return client.ns, client
end

local function noErrors(client) equal(#client.errors, 0, tostring(client.errors[1])) end
local function bare(client, frame, what) equal(table.concat(client:padWheelArt(frame), " "), "", what) end
local function same(T, part, role, what)
	local red, green, blue = T.Theme.Color(role)
	local r, g, b
	if part.kind == "FontString" then r, g, b = part:GetTextColor() else r, g, b = part:GetVertexColor() end
	near(r, red, 1e-6, what); near(g, green, 1e-6, what); near(b, blue, 1e-6, what)
end
-- How far two roles lie apart, as in WCAG.
local function contrast(T, one, other)
	local function light(role)
		local total = 0
		for i, part in ipairs({ T.Theme.Color(role) }) do
			total = total + ({ 0.2126, 0.7152, 0.0722 })[i] * (part <= 0.04045 and part / 12.92 or ((part + 0.055) / 1.055) ^ 2.4)
		end
		return total + 0.05
	end
	local a, b = light(one), light(other)
	return math.max(a, b) / math.min(a, b)
end
local function round(file) return tostring(file):find("Circle") ~= nil end
local function middle(frame)
	local l, b, r, t = frame:rect()
	return (l + r) / 2, (b + t) / 2
end
local function inside(client, part, frame, what)
	local l, b, r, t = part:rect()
	local fl, fb, fr, ft = frame:rect()
	assert(l >= fl - 0.01 and r <= fr + 0.01 and b >= fb - 0.01 and t <= ft + 0.01, what .. " reaches out")
end

local function spells(count, first)
	local list = {}
	for i = 1, count or 5 do list[i] = { icon = "Icon" .. i + (first or 0) } end
	return list
end
local function square(client) return client:padBar("leftBar").Left.ActionButton1 end
local function disc(client) return client:padBar("leftBar").Right.ActionButton1 end
-- The buttons of a wheel with our ring for the chosen one.
local function chosen(T, wheel)
	local list = {}
	for _, button in ipairs(wheel.buttons) do
		local part = T.Pad.Parts(button)
		if part and part.chosen:IsShown() then list[#list + 1] = button.layoutIndex end
	end
	return table.concat(list, " ")
end

-- ---------------------------------------------------------------------------
-- Wheels of spells and pets
-- ---------------------------------------------------------------------------

test("a wheel opened from a square button has square buttons, from a round one round buttons", function()
	local T, client = start()
	local wheel = client:padWheelOf("spells")
	-- The same buttons serve every wheel, so they change their shape back and forth.
	for _, kind in ipairs({ "square", "round", "square", "round" }) do
		local from = kind == "square" and square(client) or disc(client)
		client:padSpells(from, spells())
		for _, button in ipairs(wheel.buttons) do
			local look = T.Pad.Look(button)
			equal(look.shape == "round", kind == "round", kind)
			for _, part in ipairs({ look.ground, look.mask, look.shade, look.wash, button.Flash, button.HighlightTexture, button.PushedTexture }) do
				equal(round(part:GetTexture()), kind == "round", kind .. " part: " .. tostring(part:GetTexture()))
			end
			equal(round(button.cooldown.swipe), kind == "round", "cooldown")
		end
		bare(client, wheel, kind)
		client:padSpells(from, spells())
		equal(wheel:IsShown(), false)
	end
	noErrors(client)
end)

test("the chosen spell has the ring, and only that one", function()
	local T, client = start()
	local wheel = client:padWheelOf("spells")
	client:padSpells(square(client), spells())
	equal(chosen(T, wheel), "")
	for _, place in ipairs({ 1, 3, 5, 2 }) do
		client:padChoose(place)
		equal(chosen(T, wheel), tostring(place))
		bare(client, wheel, "chosen " .. place)
	end
	same(T, T.Pad.Parts(wheel.buttons[2]).ring, "pictureRing")
	-- An empty place, and letting go.
	client:padChoose(8)
	equal(chosen(T, wheel), "")
	client:padChoose(2)
	client:padChoose(nil)
	equal(chosen(T, wheel), "")
	-- Closing it lets go as well.
	client:padChoose(2)
	client:padSpells(square(client), spells())
	client:padSpells(square(client), spells())
	equal(chosen(T, wheel), "")
	noErrors(client)
end)

test("a spell in use keeps a quiet ring, so that the chosen one stands out", function()
	local T, client = start()
	local wheel = client:padWheelOf("spells")
	local list = spells()
	list[2].active = true
	client:padSpells(square(client), list)
	client:padChoose(1)
	local button = wheel.buttons[2]
	equal(button.CheckedTexture:IsShown(), true)
	same(T, button.CheckedTexture, "nightFaint")
	equal(T.Pad.Look(button).ringLine:IsShown(), true)
	equal(chosen(T, wheel), "1")
	-- It ends and begins while the wheel is open.
	client:padAura(2, false)
	equal(T.Pad.Look(button).ringLine:IsShown(), false)
	client:padAura(3, true)
	equal(T.Pad.Look(wheel.buttons[3]).ringLine:IsShown(), true)
	bare(client, wheel)
	-- Not only another hue: half as wide, darker, and seen on the ground.
	local look = T.Pad.Look(button)
	equal(look.taken[1].width, 1)
	assert(button.CheckedTexture:GetTexture() ~= T.Pad.Parts(button).ring:GetTexture(), "both rings have the same line")
	-- Its dark line is solid and 2 wide, inside the ring and not on it, or it is lost on a bright icon.
	local line = look.ringLine
	near(line:GetAlpha(), 1)
	local l, _, r = line:rect()
	local cl, _, cr = button.CheckedTexture:rect()
	near(l - cl, 1, 0.01, "line"); near(cr - r, 1, 0.01, "line")
	assert(line:GetTexture() ~= T.Pad.Parts(button).chosen.line:GetTexture(), "as thin as the line of the chosen ring")
	assert(contrast(T, "pictureRing", "nightFaint") > 2.5 and contrast(T, "nightFaint", "night") >= 3 and contrast(T, "pictureRing", "night") >= 3)
	-- With another theme it stays quiet.
	T.Settings.Set("theme.dark", false)
	client:settle()
	same(T, button.CheckedTexture, "nightFaint")
	noErrors(client)
end)

test("a wheel button first made in combat raises no error, and is dressed when combat ends", function()
	local T, client = start()
	local wheel = client:padWheelOf("spells")
	client:padSpells(square(client), spells(2))
	client:padSpells(square(client), spells(2))
	client.combat = true
	client:padSpells(disc(client), spells(5))
	client:padChoose(5)
	noErrors(client)
	for i, button in ipairs(wheel.buttons) do equal(T.Pad.Look(button) ~= nil, i <= 2, "button " .. i) end
	-- The arrow points to it all the same.
	near(T.Pad.Parts(wheel).arrow:GetRotation(), math.pi / 2 - math.pi)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	noErrors(client)
	for i, button in ipairs(wheel.buttons) do
		equal(T.Pad.Look(button) ~= nil, true, "button " .. i)
		equal(T.Pad.Look(button).shape, "round")
	end
	equal(chosen(T, wheel), "5")
	bare(client, wheel)
end)

test("wheels that were open before work in combat without a word", function()
	local T, client = start()
	local wheel = client:padWheelOf("spells")
	client:padSpells(square(client), spells(8))
	client:padSpells(square(client), spells(8))
	client.combat = true
	for _, from in ipairs({ disc(client), square(client) }) do
		client:padSpells(from, spells(8, 3))
		for place = 1, 8 do
			client:padChoose(place)
			equal(chosen(T, wheel), tostring(place))
		end
		client:padAura(4, true)
		bare(client, wheel)
		client:padSpells(from, spells(8))
	end
	noErrors(client)
end)

test("choosing in a wheel makes no garbage", function()
	local depth, before, made, runs, on = 0, 0, 0, 0, false
	local _, client = start({ before = function(env)
		local hook = env.hooksecurefunc
		env.hooksecurefunc = function(object, name, fn)
			if type(object) == "string" then return hook(object, name) end
			return hook(object, name, function(...)
				if not on then return fn(...) end
				depth, runs = depth + 1, runs + 1
				if depth == 1 then before = collectgarbage("count") end
				fn(...)
				if depth == 1 then made = made + collectgarbage("count") - before end
				depth = depth - 1
			end)
		end
	end })
	client:padSpells(square(client), spells(8))
	client:padMenu(true)
	client:padQuiet({ "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetTexture", "SetAtlas", "SetVertexColor", "SetTextColor", "SetScale", "SetTextureSliceMargins", "SetTexCoord", "SetText", "SetShown", "SetAlpha" })
	local compiled = jit and jit.status()
	if compiled then jit.off(); jit.flush() end
	local function turn()
		for place = 1, 8 do client:padChoose(place); client:padMenuChoose(place) end
		client:padMenuChoose(nil)
		client:padMenuSecond()
		client:padAura(1, true); client:padAura(1, false)
	end
	turn(); turn()
	collectgarbage("collect"); collectgarbage("stop")
	local least = math.huge
	on = true
	for _ = 1, 5 do
		made = 0
		turn()
		least = math.min(least, made)
	end
	on = false
	collectgarbage("restart")
	if compiled then jit.on() end
	equal(runs > 100, true, "hooks that ran: " .. runs)
	equal(least * 1024, 0, "bytes")
	noErrors(client)
end)

test("the ground of a wheel is a dark disc that holds all its buttons", function()
	local T, client = start()
	local wheel = client:padWheelOf("spells")
	client:padSpells(square(client), spells(8))
	local ground = T.Pad.Parts(wheel).ground
	-- The game's own picture: a frame of ours would be met by the game when it goes through the children.
	equal(ground, wheel.Background)
	same(T, ground, "night")
	equal(round(ground:GetTexture()), true)
	equal(table.concat({ ground:GetTexCoord() }, " "), "0 1 0 1")
	near(ground:GetAlpha(), T.Settings.Get("hud.opacity"))
	near(ground:GetWidth(), 168)
	near(ground:GetWidth(), ground:GetHeight())
	local x, y = middle(wheel)
	local gx, gy = middle(ground)
	near(gx, x); near(gy, y)
	assert(wheel:GetFrameLevel() < wheel.buttons[1]:GetFrameLevel(), "the ground lies over the buttons")
	for _, button in ipairs(wheel.buttons) do
		-- The farthest corner of a button.
		local bx, by = middle(button)
		local far = math.sqrt((bx - x) ^ 2 + (by - y) ^ 2) + button:GetWidth() / 2
		assert(far <= ground:GetWidth() / 2, "a button reaches over the ground")
	end
	noErrors(client)
end)

test("the arrow of a wheel is ours and points to the chosen spell", function()
	local T, client = start()
	local wheel = client:padWheelOf("spells")
	client:padSpells(square(client), spells(8))
	-- Our file in the game's own picture, and no other picture there.
	local frame = wheel.SelectionArrow
	local arrow = T.Pad.Parts(wheel).arrow
	equal(arrow, frame.Texture)
	equal(#{ frame:GetRegions() }, 1)
	equal(#{ frame:GetChildren() }, 0)
	assert(arrow:GetTexture():find("Pointer-Whole", 1, true), arrow:GetTexture())
	same(T, arrow, "nightYellow")
	equal(table.concat({ arrow:GetTexCoord() }, " "), "0 1 0 1")
	local unit = frame:GetWidth() / 21
	for place = 1, 8 do
		client:padChoose(place)
		equal(arrow:IsVisible(), true)
		near(arrow:GetWidth(), 21 * unit); near(arrow:GetHeight(), 35 * unit)
		-- Four units nearer to the middle of the wheel.
		local at = math.pi / 4 * (place - 1)
		local x, y = middle(arrow)
		local fx, fy = middle(frame)
		near(x - fx, -4 * math.sin(at) * unit, 0.01, "across " .. place)
		near(y - fy, -4 * math.cos(at) * unit, 0.01, "up " .. place)
	end
	noErrors(client)
end)

test("the arrow of a wheel is never seen without an open wheel", function()
	local T, client = start({ class = "HUNTER" })
	for _, name in ipairs({ "spells", "pet", "petspells" }) do
		equal(T.Pad.Parts(client:padWheelOf(name)).arrow:IsVisible(), false, name)
	end
	local wheel = client:padWheelOf("spells")
	local arrow = T.Pad.Parts(wheel).arrow
	client:padSpells(square(client), spells())
	equal(arrow:IsVisible(), false)
	client:padChoose(2)
	equal(arrow:IsVisible(), true)
	client:padSpells(square(client), spells())
	equal(wheel:IsShown(), false)
	equal(arrow:IsVisible(), false)
	-- The size stays with another scale of the interface.
	T.Settings.Set("theme.dark", false)
	T.Fire("SizeChanged")
	near(arrow:GetHeight(), wheel.SelectionArrow:GetHeight())
	noErrors(client)
end)

test("a spell without mana or that cannot be used is tinted as on the bars", function()
	local T, client = start()
	local wheel = client:padWheelOf("spells")
	local list = spells()
	list[2].usable, list[2].mana = false, false
	list[3].usable = false
	local colors = T.Bars.Options.colors
	-- The first time a button is dressed after the game has colored it, later before.
	for _ = 1, 2 do
		client:padSpells(square(client), list)
		for i, wanted in ipairs({ { 1, 1, 1 }, colors.mana, colors.unusable }) do
			local r, g, b = wheel.buttons[i].icon:GetVertexColor()
			equal(r .. " " .. g .. " " .. b, table.concat(wanted, " "), "spell " .. i)
		end
		client:padSpells(square(client), list)
	end
	noErrors(client)
end)

test("a pressed spell stays in its place and gets our light", function()
	local T, client = start()
	local wheel = client:padWheelOf("spells")
	client:padSpells(square(client), spells())
	local button = wheel.buttons[1]
	local function place() return table.concat({ button.icon:rect() }, " ") end
	local before = place()
	inside(client, button.icon, button, "the icon")
	-- The game puts it back into the middle each time, and a third point beside our corners pulls at it.
	local function alone() equal(button.icon.points.CENTER, nil) end
	alone()
	client:padMouse(button, "over")
	equal(place(), before); alone()
	equal(button.HighlightTexture:IsShown(), true)
	client:padMouse(button, "down")
	equal(place(), before); alone()
	equal(button.PushedTexture:GetDrawLayer(), "ARTWORK")
	client:padMouse(button, nil)
	equal(place(), before)
	bare(client, wheel)
	noErrors(client)
end)

test("the two wheels of a pet look the same", function()
	local T, client = start({ class = "HUNTER" })
	local commands, own = client:padWheelOf("pet"), client:padWheelOf("petspells")
	client:padPetWheel(disc(client), { { icon = "Icon1", active = true }, { icon = "Icon2" }, { icon = "Icon3" }, { icon = "Icon4" }, { icon = "Icon5" }, { icon = "Icon6", usable = false } })
	bare(client, commands, "commands")
	client:padChoose(3)
	equal(chosen(T, commands), "3")
	equal(T.Pad.Look(commands.buttons[1]).ringLine:IsShown(), true)
	equal(commands.buttons[1].CheckedTexture:GetAlpha(), 1)
	bare(client, commands, "commands, one chosen")
	client:padPetWheel(disc(client))
	client:padPetSpells(disc(client), { { icon = "Icon7", auto = "on" }, { icon = "Icon8", auto = true }, { icon = "Icon9" } })
	equal(#own.buttons, 3)
	for _, button in ipairs(own.buttons) do equal(T.Pad.Look(button).shape, "round") end
	client:padChoose(2)
	equal(chosen(T, own), "2")
	same(T, own.buttons[1].AutoCastOverlay.Corners, "pictureRing")
	-- The interface was hidden and is back: the game lays this wheel out again, without attaching it.
	own:GetScript("OnShow")(own)
	equal(round(own.Background:GetTexture()), true)
	noErrors(client)
end)

test("the first wheel of a pet in combat waits as well", function()
	local T, client = start({ class = "HUNTER" })
	client.combat = true
	client:padPetSpells(disc(client), { { icon = "Icon7", auto = "on" }, { icon = "Icon8" } })
	client:padPetWheel(disc(client), { { icon = "Icon1" }, { icon = "Icon2" } })
	noErrors(client)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	noErrors(client)
	for _, kind in ipairs({ "pet", "petspells" }) do
		for _, button in ipairs(client:padWheelOf(kind).buttons) do assert(T.Pad.Look(button), kind) end
	end
end)

-- ---------------------------------------------------------------------------
-- The menu wheel
-- ---------------------------------------------------------------------------

local function lights(T, radial)
	local list = {}
	for i, segment in ipairs(radial.SegmentList) do if T.Pad.Parts(segment).light:IsShown() then list[#list + 1] = i end end
	return table.concat(list, " ")
end

test("no page of the menu wheel shows the game's art", function()
	local T, client = start()
	local radial = client.env.GamepadRadial
	client:padMenu(true)
	for _, page in ipairs({ 1, 2, 3, "emotes", 2 }) do
		client:padMenuPage(page)
		bare(client, radial, "page " .. page)
		for i, segment in ipairs(radial.SegmentList) do
			if segment:IsShown() then
				client:padMenuChoose(i)
				local part = T.Pad.Parts(segment)
				equal(part.glyph:IsShown() and part.glyph.icon ~= nil, true, "no icon for " .. segment.handler.label)
			end
		end
		bare(client, radial, "page " .. page .. ", one chosen")
		client:padMenuChoose(nil)
	end
	noErrors(client)
end)

test("the chosen part of the menu lies on a lit disc, and only that one", function()
	local T, client = start()
	local radial = client.env.GamepadRadial
	client:padMenu(true)
	equal(lights(T, radial), "")
	for _, i in ipairs({ 1, 4, 8 }) do
		client:padMenuChoose(i)
		equal(lights(T, radial), tostring(i))
	end
	local part = T.Pad.Parts(radial.Segment8)
	same(T, part.light.disc, "nightContainer")
	same(T, part.glyph, "onNight")
	-- The disc alone is only a little lighter than the ground.
	same(T, part.light.ring, "nightPrimary")
	equal(part.light.ring:IsVisible(), true)
	assert(part.light.ring:GetTexture():find("Ring"), part.light.ring:GetTexture())
	equal(table.concat({ part.light.ring:rect() }, " "), table.concat({ part.light.disc:rect() }, " "), "the ring is not around the disc")
	assert(contrast(T, "nightPrimary", "night") >= 3 and contrast(T, "nightPrimary", "nightContainer") >= 3 and contrast(T, "nightPrimary", "nightRaised") >= 3)
	same(T, radial.Segment8.IconLabel, "onNight")
	-- Another page keeps the place of the stick.
	client:padMenuPage(1)
	equal(lights(T, radial), "8")
	client:padMenuChoose(nil)
	equal(lights(T, radial), "")
	-- Closed with a part chosen, the game forgets it only when the wheel opens again.
	client:padMenuChoose(3)
	client:padMenu(false)
	client:padMenu(true)
	equal(lights(T, radial), "")
	noErrors(client)
end)

test("icon and name of a part lie inside its disc, and the discs apart from each other", function()
	local T, client = start()
	local radial = client.env.GamepadRadial
	client:padMenu(true)
	local ground = T.Pad.Parts(radial).ground
	local gx, gy = middle(ground)
	for page = 1, 2 do
		client:padMenuPage(page)
		for i, segment in ipairs(radial.SegmentList) do
			local part, label = T.Pad.Parts(segment), segment.IconLabel
			local x, y = middle(part.light)
			local radius = part.light:GetWidth() / 2
			local nx, ny = middle(radial.SegmentList[i % 8 + 1])
			assert(math.sqrt((nx - x) ^ 2 + (ny - y) ^ 2) >= 2 * radius, "two discs touch")
			assert(math.sqrt((gx - x) ^ 2 + (gy - y) ^ 2) + radius <= ground:GetWidth() / 2, "a disc reaches over the ground")
			-- The corners of icon and name.
			local lines = Fake.wrap(label, label:GetWidth())
			local wide = 0
			for _, line in ipairs(lines) do
				local keep = label:GetText()
				label:SetText(line); label:SetWidth(0)
				wide = math.max(wide, label:GetStringWidth())
				label:SetText(keep)
			end
			local _, _, _, top = label:rect()
			local low = top - #lines * label:lineHeight() - y
			assert(#lines <= 2, "three lines: " .. label:GetText())
			assert(math.sqrt(low * low + (wide / 2) ^ 2) <= radius, label:GetText() .. " reaches out of its disc")
			-- The box of an icon is a square of its size. The line around it is higher, and empty there.
			local _, iy = middle(part.glyph)
			local half = part.glyph.units / 2
			assert(iy - half >= top, "the icon lies on the name")
			assert(math.sqrt((iy + half - y) ^ 2 + half ^ 2) <= radius, "the icon reaches out")
		end
	end
	noErrors(client)
end)

test("a long name stays in its disc: two lines, then smaller, then cut", function()
	local T, client = start()
	local radial = client.env.GamepadRadial
	client:padMenu(true)
	local label = radial.Segment3.IconLabel
	-- The longest names of the game in German and Russian (RADIAL_LABEL_... in its GlobalStrings): name, lines, size.
	-- The last one is ours: the game has none that must be cut.
	for _, one in ipairs({
		{ "Charakter", 1, 12 },
		{ "Dungeonbrowser", 1, 11 },
		{ "Sammlungen", 1, 12 },
		{ "Quests & Karten", 2, 12 },
		{ "St\195\164rkungseffekte ansehen", 2, 11 },
		{ "Minikarte (Einstellungen)", 2, 11 },
		{ "\208\154\208\187\208\176\209\129\209\129\208\184\209\135\208\181\209\129\208\186\208\184\208\181", 1, 12 },
		{ "\208\154\208\189\208\184\208\179\208\176 \208\183\208\176\208\186\208\187\208\184\208\189\208\176\208\189\208\184\208\185", 2, 12 },
		{ "\208\159\209\128\208\181\208\186\208\187\208\190\208\189\208\184\209\130\209\140 \208\186\208\190\208\187\208\181\208\189\208\184", 2, 12 },
		{ "\208\157\208\176\209\129\209\130\209\128\208\190\208\185\208\186\208\184 \208\188\208\184\208\189\208\184-\208\186\208\176\209\128\209\130\209\139", 2, 12 },
		{ "\208\159\208\190\208\187\208\190\208\182\208\184\209\130\208\181\208\187\209\140\208\189\209\139\208\181 \209\141\209\132\209\132\208\181\208\186\209\130\209\139", 2, 11 },
		{ "Minimapverfolgung", 1, 11, "cut" },
	}) do
		client:padMenuName("character", one[1])
		equal(label:GetText(), one[1])
		local lines = Fake.wrap(label, label:GetWidth())
		equal(#lines, one[2], one[1] .. " lines")
		near(label.fontSize, one[3], 1e-6, one[1] .. " size")
		local widest = label:GetStringWidth()
		if one[4] then
			-- One line without a break, which the game ends with dots.
			equal(label.noWrap, true, one[1])
		else
			assert(widest <= label:GetWidth(), one[1] .. " is wider than its box")
		end
		equal(label:GetWidth(), one[3] == 12 and 90 or 94, "box")
		local last = label:GetText()
		label:SetText(lines[#lines])
		-- It got the size of a name of its own.
		T.Media.Font(label, T.Media.Medium, one[3], "")
		if #lines == 2 then assert(label:GetStringWidth() <= (one[3] == 12 and 76 or 80), one[1] .. " reaches out below") end
		label:SetText(last)
	end
	-- Several words that do not fit are cut in the second line, which has less room.
	client:padMenuName("character", "Minimapverfolgung und Kommunikation")
	near(label.fontSize, 11); equal(label.noWrap or false, false); near(label:GetWidth(), 80)
	-- The next name is as large as before.
	client:padMenuName("character", "Bags")
	near(label.fontSize, 12); near(label:GetWidth(), 90)
	noErrors(client)
end)

test("a part that cannot be used now is dimmed, icon and name", function()
	local T, client = start()
	local radial = client.env.GamepadRadial
	client:padMenu(true)
	local segment = radial.Segment3
	local part = T.Pad.Parts(segment)
	client:padMenuPart("character", "off", true)
	near(part.glyph:GetAlpha(), 0.38); near(segment.IconLabel:GetAlpha(), 0.38)
	equal(part.glyph.icon, "person")
	client:padMenuChoose(3)
	same(T, part.light.disc, "nightRaised")
	equal(part.light.ring:IsVisible(), true)
	bare(client, radial)
	client:padMenuPart("character", "off", nil)
	near(part.glyph:GetAlpha(), 1); near(segment.IconLabel:GetAlpha(), 1)
	-- An open window has another picture in the game, and the same icon here.
	client:padMenuPart("character", "open", true)
	equal(part.glyph.icon, "person")
	bare(client, radial)
	noErrors(client)
end)

test("a picture we do not know stays the game's, inside its disc", function()
	local T, client = start()
	local radial = client.env.GamepadRadial
	client:padMenu(true)
	local segment = radial.Segment7
	local part = T.Pad.Parts(segment)
	client:padMenuPart("gamemenu", "loading", "UI-HUD-MicroMenu-StreamDLYellow-Up")
	equal(part.glyph:IsShown(), false)
	equal(segment.SegmentIcon:GetAtlas(), "UI-HUD-MicroMenu-StreamDLYellow-Up")
	inside(client, segment.SegmentIcon, part.light, "the picture")
	client:padMenuPart("gamemenu", "loading", nil)
	equal(part.glyph:IsShown(), true)
	bare(client, radial)
	noErrors(client)
end)

test("news and a pulse are a point on the icon", function()
	local T, client = start()
	local radial = client.env.GamepadRadial
	client:padMenuPart("talents", "pulse", true)
	client:padMenuPart("character", "notice", true)
	client:padMenu(true)
	local talents, character = T.Pad.Parts(radial.Segment4), T.Pad.Parts(radial.Segment3)
	equal(talents.point:IsShown(), true)
	equal(character.point:IsShown(), false)
	equal(radial.Segment3.NotificationOverlay:IsVisible(), true)
	same(T, radial.Segment3.NotificationOverlay, "nightDanger")
	bare(client, radial)
	client:padMenuPart("talents", "pulse", nil)
	equal(talents.point:IsShown(), false)
	client:padMenuPart("talents", "pulse", true)
	equal(talents.point:IsShown(), true)
	-- The part in the same place of another page has none.
	client:padMenuPage(1)
	equal(talents.point:IsShown(), false)
	noErrors(client)
end)

test("title, points of the pages and keys stand in the middle of the wheel", function()
	local T, client = start()
	local radial = client.env.GamepadRadial
	client:padMenu(true)
	local part = T.Pad.Parts(radial)
	local x, y = middle(radial.Background)
	local free = 150 - T.Pad.Parts(radial.Segment1).light:GetWidth() / 2
	for _, one in ipairs({ radial.HeaderText, part.dots[1], part.dots[3], part.left, part.right }) do
		local l, b, r, t = one:rect()
		for _, at in ipairs({ { l, b }, { l, t }, { r, b }, { r, t } }) do
			assert(math.sqrt((at[1] - x) ^ 2 + (at[2] - y) ^ 2) < free, "it reaches into a part")
		end
	end
	local function lit()
		local list = ""
		for i, dot in ipairs(part.dots) do list = list .. (dot:IsVisible() and (dot.role == "nightPrimary" and i or "-") or " ") end
		return list
	end
	equal(lit(), "-2-")
	assert(contrast(T, part.dots[2].role, part.dots[1].role) >= 3 and contrast(T, part.dots[2].role, "night") >= 3)
	client:padMenuPage(3)
	equal(lit(), "--3")
	client:padMenuPage("emotes")
	equal(lit(), "   ")
	equal(part.left:IsVisible(), false)
	client:padMenuPage(1)
	equal(lit(), "1--")
	equal(part.left:IsVisible(), true)
	noErrors(client)
end)

test("the keys of the menu wheel are those of the controller", function()
	local T, client = start()
	local radial = client.env.GamepadRadial
	client:padMenu(true)
	local part, menu = T.Pad.Parts(radial), T.Pad.Parts(radial.ContextActionSelector)
	for set, words in pairs({ Letters = { "LB", "RB" }, Shapes = { "L1", "R1" }, Reverse = { "L", "R" }, Generic = { "LB", "RB" } }) do
		client:padDevice(set)
		equal(part.left.words:GetText(), words[1], set)
		equal(part.right.words:GetText(), words[2], set)
		equal(menu.key.words.icon, "open_with")
	end
	bare(client, radial)
	noErrors(client)
end)

test("the menu below the wheel is a card of ours that holds its words", function()
	local T, client = start()
	local radial = client.env.GamepadRadial
	client:padMenuQueue(true)
	client:padMenu(true)
	local menu = radial.ContextActionSelector
	local part = T.Pad.Parts(menu)
	same(T, menu.IndicatorTop.Label, "onNight")
	for _, key in ipairs({ "IndicatorTop", "IndicatorBottom" }) do
		client:padMenuPress(key, true)
		inside(client, menu[key].Highlight, part.card, key)
		bare(client, radial, key)
		client:padMenuPress(key, false)
	end
	-- The longest entry of the game, Russian for opening the menu of the group finder, breaks into two lines and stays on the light.
	local entry = menu.IndicatorBottom
	local before = entry.Label:GetText()
	entry.Label:SetText("\208\158\209\130\208\186\209\128\209\139\209\130\209\140 \208\186\208\190\208\189\209\130\208\181\208\186\209\129\209\130\208\189\208\190\208\181 \208\188\208\181\208\189\209\142")
	local lines = Fake.wrap(entry.Label, entry.Label:GetWidth())
	equal(#lines, 2)
	assert(entry.Highlight:GetHeight() >= #lines * entry.Label:lineHeight(), "the words are higher than their light")
	entry.Label:SetText(before)
	equal(part.icon:IsShown(), false)
	-- The group finder has a menu of its own while a search runs.
	client:padMenuPage(1)
	client:padMenuChoose(1)
	equal(part.icon:IsShown(), true)
	equal(part.icon.icon, "groups")
	bare(client, radial)
	client:padMenuChoose(2)
	equal(part.icon:IsShown(), false)
	noErrors(client)
end)

test("the menu wheel works in combat", function()
	local T, client = start()
	client.combat = true
	client:padMenu(true)
	client:padMenuChoose(2)
	client:padMenuPage(1)
	client:padMenuPage("emotes")
	equal(lights(T, client.env.GamepadRadial), "2")
	bare(client, client.env.GamepadRadial)
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- The screen for assigning spells
-- ---------------------------------------------------------------------------

local EDIT = {}
local function same2(list, what) equal(table.concat(list, " "), "", what) end

test("opening the screen shows no art of the game", function()
	local T, client = start({ wheels = EDIT })
	client:padAction(square(client), { icon = "Icon1", spell = 1 })
	client:padEdit("move")
	same2(client:padArt()); same2(client:padArt("around"))
	for _, which in ipairs({ "none", "left", "right", "both", "none" }) do
		client:padEditTrigger(which ~= "none" and which or nil)
		client:update(0.1)
		same2(client:padEditArt(), which)
		client:update(2)
		same2(client:padEditArt(), which .. ", later")
	end
	client:padEditPage(2)
	client:padDevice("Shapes")
	same2(client:padEditArt(), "another controller")
	client:padEdit("bind", { name = "Fireball", icon = "Icon1" })
	same2(client:padEditArt(), "bind")
	noErrors(client)
end)

test("the chosen cluster of that screen has rings with their dark line, in their place", function()
	local T, client = start({ wheels = EDIT })
	client:padAction(square(client), { icon = "Icon1", spell = 1 })
	client:padEdit("move")
	client:padEditTrigger("left")
	local bars = client.env.GamepadActionBarEditFrame.PageUnit.actionBars
	local function check(what)
		for called, bar in pairs({ left = bars.leftBar, right = bars.rightBar }) do
			for i, button in ipairs(bar.actionButtons) do
				local look = T.Pad.Look(button)
				equal(look.ring:IsShown(), called == "left", what .. " ring " .. called .. i)
				equal(look.ringLine:IsShown(), called == "left", what .. " line " .. called .. i)
				if called == "left" then inside(client, look.ring, button, "a ring") end
			end
		end
	end
	check("at first")
	client:padEditPage(2)
	client:padEditTrigger("left")
	check("another page")
	noErrors(client)
end)

test("a new spell on that screen leaves the line as the ring is", function()
	local T, client = start({ wheels = EDIT })
	client:padEdit("move")
	client:padEditTrigger("left")
	local bar = client.env.GamepadActionBarEditFrame.PageUnit.actionBars.leftBar
	client:padAction(square(client), { icon = "Icon3", spell = 3, count = 5 })
	client:event("ACTIONBAR_UPDATE_STATE")
	local function check(what)
		for i, button in ipairs(bar.actionButtons) do
			equal(button.CheckedTexture:IsShown(), true, what .. " ring " .. i)
			equal(T.Pad.Look(button).ringLine:IsShown(), true, what .. " line " .. i)
		end
	end
	check("the event")
	for _, button in ipairs(bar.actionButtons) do button:SetChecked(false) end
	check("the state")
	for _, button in ipairs(bar.actionButtons) do button:Update() end
	check("the action")
	local button = bar.actionButtons[1]
	local function loses(what, how)
		for _, action in ipairs({ { icon = "Icon4", spell = 4, count = 3 }, { icon = "Icon4", spell = 4, macro = "Heal", count = 3 }, false }) do
			client:padEditAction(button, action or nil)
			button[how](button)
			check(what)
		end
	end
	loses("the number", "UpdateCount")
	loses("a new action", "Update")
	noErrors(client)
end)

test("the arrow of a button for a wheel is ours on that screen too", function()
	local T, client = start({ wheels = EDIT })
	client:padEdit("move")
	local button = client.env.GamepadActionBarEditFrame.PageUnit.actionBars.leftBar.Left.ActionButton1
	client:padEditFlyout(button, true)
	-- The game gives it its picture again, a part of a larger file.
	button.Arrow:SetTexCoord(0.25, 0.5, 0.25, 0.5)
	button:UpdateArrowTexture()
	equal(button.Arrow:IsVisible(), true)
	assert(tostring(button.Arrow:GetTexture()):find("Flyout-", 1, true), tostring(button.Arrow:GetTexture()))
	same(T, button.Arrow, "nightYellow")
	equal(table.concat({ button.Arrow:GetTexCoord() }, " "), "0 1 0 1")
	same2(client:padEditArt())
	noErrors(client)
end)

test("a cluster without the game's lights is dressed all the same", function()
	local T, client = start({ wheels = EDIT, before = function(_, client) client:padEditPlain() end })
	equal(client.env.GamepadActionBarEditFrame.PageUnit.actionBars.leftBar.EditModeFocusBackground, nil)
	noErrors(client)
	assert(T.Pad.Parts(client.env.GamepadActionBarEditFrame.PageUnit.LeftIcon).key)
end)

test("a fixed action has a lock there and none on the main bar", function()
	local T, client = start({ wheels = EDIT })
	client:padEdit("move")
	local top = client.env.GamepadActionBarEditFrame.PageUnit.actionBars.topBar
	local count = 0
	T.Pad.Each(function(button, shape)
		local part = T.Pad.Parts(button)
		if part and part.lock then
			count = count + 1
			equal(shape, "round")
			equal(part.lock:IsVisible(), true)
			equal(part.lock.words.icon, "lock")
			same(T, part.lock.words, "onNight")
			-- At the lower left.
			local x, y = middle(button)
			local lx, ly = middle(part.lock)
			assert(lx < x and ly < y, "the lock stands elsewhere")
		end
	end, client.env.GamepadActionBarEditFrame.PageUnit)
	equal(count, 4)
	assert(T.Pad.Parts(top.Right.ActionButton1).lock)
	T.Pad.Each(function(button) equal(T.Pad.Parts(button), nil, "a lock on the main bar") end)
	noErrors(client)
end)

test("Pad.Each goes through the unit it is given", function()
	local T, client = start({ wheels = EDIT })
	local main, edit = {}, {}
	T.Pad.Each(function(button) main[button] = true end)
	T.Pad.Each(function(button, shape, index, cluster)
		edit[#edit + 1] = button
		assert(not main[button], "a button of the main bar")
		assert(index >= 1 and index <= 4 and cluster.actionButtons)
	end, client.env.GamepadActionBarEditFrame.PageUnit)
	equal(#edit > 0 and #edit % 8, 0)
	for _, button in ipairs(edit) do assert(T.Pad.Look(button), "not dressed") end
	noErrors(client)
end)

test("closing it brings back the main bar in our look", function()
	local T, client = start({ wheels = EDIT })
	client:padAction(square(client), { icon = "Icon1", spell = 1 })
	client:padEdit("move")
	equal(client.env.GamepadMainActionBarFrame:IsShown(), false)
	client:padEditTrigger("right")
	client:padEdit(nil)
	equal(client.env.GamepadMainActionBarFrame:IsShown(), true)
	client:trigger("left")
	client:update(1)
	same2(client:padArt()); same2(client:padArt("around"))
	equal(T.Pad.Look(square(client)).lead:IsShown(), true)
	noErrors(client)
end)

test("the signs of the triggers there light up with their cluster", function()
	local T, client = start({ wheels = EDIT })
	client:padEdit("move")
	local unit = client.env.GamepadActionBarEditFrame.PageUnit
	local function lit()
		local list = ""
		for i, key in ipairs({ "LeftIcon", "RightIcon", "CenteredIcons" }) do list = list .. (T.Pad.Parts(unit[key]).key.lit and i or "-") end
		return list
	end
	equal(lit(), "---")
	client:padEditTrigger("left"); equal(lit(), "1--")
	client:padEditTrigger("right"); equal(lit(), "-2-")
	client:padEditTrigger("both"); equal(lit(), "--3")
	client:padEditTrigger(nil); equal(lit(), "---")
	client:padDevice("Shapes")
	equal(T.Pad.Parts(unit.LeftIcon).key.words:GetText(), "L2")
	equal(T.Pad.Parts(unit.CenteredIcons).key.words:GetText(), "L2 + R2")
	-- The game's glows got their pictures again with the other controller.
	for _, trigger in ipairs({ "left", "right", "both" }) do
		client:padEditTrigger(trigger)
		client:padDevice(trigger == "right" and "Shapes" or "Letters")
		same2(client:padEditArt(), trigger)
	end
	noErrors(client)
end)

test("the pages there are a card with the page in use on a disc", function()
	local T, client = start({ wheels = EDIT })
	client:padEdit("move")
	local tracker = client.env.GamepadActionBarEditFrame.PageUnit.PageTracker
	local function shown()
		local list = ""
		for i, slot in ipairs(tracker.slots) do list = list .. (T.Pad.Parts(slot).ground:IsShown() and i or "-") end
		return list
	end
	equal(shown(), "1---")
	client:padEditPage(3)
	equal(shown(), "--3-")
	same(T, T.Pad.Parts(tracker.slots[3]).words, "night")
	same(T, T.Pad.Parts(tracker.slots[1]).words, "onNight")
	equal(T.Pad.Parts(tracker.SwitchPagePrompt).key.words:GetText(), "LB + RB")
	noErrors(client)
end)

test("the messages of that screen are cards of ours", function()
	local T, client = start({ wheels = EDIT })
	client:padEdit("bind", { name = "Fireball", icon = "Icon1" })
	local edit = client.env.GamepadActionBarEditFrame
	for _, info in ipairs({ edit.BindingInfoFrame, edit.EditActionBarsInfoFrame }) do
		same(T, T.Pad.Parts(info).card.shape, "night")
		same(T, info.TitleBox.TitleText, "onNight")
		inside(client, info.TitleBox.TitleText, info, "the title")
	end
	local info = edit.BindingInfoFrame
	local _, titleLow = info.TitleBox.TitleText:rect()
	local _, _, _, textTop = info.BindInstructionText:rect()
	assert(titleLow >= textTop, "the title lies on the text")
	noErrors(client)
end)

-- ---------------------------------------------------------------------------

test("one part that fails leaves the others alone", function()
	local T, client = start({ wheels = EDIT, before = function(_, client)
		client:padLose()
	end })
	assert(#client.errors > 0, "nothing was reported")
	assert(T.Pad.Parts(client:padWheelOf("pet")).arrow)
	assert(T.Pad.Parts(client:padWheelOf("spells")).ground)
	assert(T.Pad.Parts(client.env.GamepadRadial.Segment1).light)
	assert(T.Pad.Parts(client.env.GamepadActionBarEditFrame.BindingInfoFrame).card)
	assert(T.Pad.Parts(client.env.GamepadActionBarEditFrame.PageUnit.PageTracker.slots[1]))
end)

test("a slot that cannot be dressed leaves its cluster alone", function()
	local T, client = start({ wheels = EDIT, before = function(_, client) client:padEditLose() end })
	local unit = client.env.GamepadActionBarEditFrame.PageUnit
	local bar, lost = unit.actionBars.leftBar, unit.actionBars.leftBar.Left.ActionButton1
	equal(T.Pad.Look(lost), nil)
	local told = #client.errors
	assert(told > 0, "nothing was reported")
	client:padEdit("move")
	for _, which in ipairs({ "left", "both", "left" }) do client:padEditTrigger(which) end
	client:padDevice("Shapes")
	equal(table.concat(client.errors, "\n", told + 1), "")
	equal(T.Pad.Parts(unit.LeftIcon).key.lit, true)
	for i, button in ipairs(bar.actionButtons) do
		if button ~= lost then equal(T.Pad.Look(button).ringLine:IsShown(), true, "line " .. i) end
	end
end)

test("wheels and screen wait for the end of combat", function()
	local T, client = start({ wheels = EDIT, combat = true })
	noErrors(client)
	equal(T.Pad.Parts(client.env.GamepadRadial), nil)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	noErrors(client)
	client:padMenu(true)
	bare(client, client.env.GamepadRadial)
	client:padEdit("move")
	same2(client:padEditArt())
end)

test("switched off nothing of it is touched", function()
	local T, client = start({ wheels = EDIT, set = { ["pad.on"] = false } })
	client:padSpells(square(client), spells())
	client:padMenu(true)
	equal(T.Pad.Parts(client:padWheelOf("spells")), nil)
	equal(T.Pad.Parts(client.env.GamepadRadial), nil)
	equal(T.Pad.Look(client:padWheelOf("spells").buttons[1]), nil)
	assert(#client:padWheelArt(client.env.GamepadRadial) > 0)
	noErrors(client)
end)

local function firstOpening(scale)
	local T, client = start({ class = "HUNTER", pad = { scale = scale } })
	local function state(wheel)
		local list = { "arrow " .. T.Pad.Parts(wheel).arrow:GetTexture(), "ground " .. wheel.Background:GetTexture() }
		for i, button in ipairs(wheel.buttons) do
			local look, part = T.Pad.Look(button), T.Pad.Parts(button)
			list[#list + 1] = ("%d: %.2f %.3f count %.2f rings %s %s %s"):format(i, look.size, look.scaled, button.Count.fontSize, part.ring:GetTexture(), part.chosen.line:GetTexture(), look.ringLine:GetTexture())
			near(look.scaled, scale, 1e-6, "scale")
		end
		return table.concat(list, "\n")
	end
	for _, one in ipairs({ { "spells", client.padSpells, spells() }, { "pet", client.padPetWheel, { { icon = "Icon1" }, { icon = "Icon2" } } }, { "petspells", client.padPetSpells, { { icon = "Icon3" }, { icon = "Icon4" } } } }) do
		local wheel = client:padWheelOf(one[1])
		one[2](client, disc(client), one[3])
		local first = state(wheel)
		-- Everything anew.
		T.Fire("SizeChanged")
		equal(first, state(wheel), one[1])
		one[2](client, disc(client), one[3])
	end
	noErrors(client)
end

test("at its first opening a wheel already has its sizes", function()
	-- The usual scale at 1080p, and a large one as at 4K, where the arrow needs another file. Before it opens a wheel has no parent, and so not that scale.
	firstOpening(768 / 1080)
	firstOpening(2.5)
end)

test("buttons of every wheel of a fight are dressed when it ends", function()
	local T, client = start()
	local wheel = client:padWheelOf("spells")
	client.combat = true
	client:padSpells(square(client), spells(6))
	client:padSpells(square(client), spells(6))
	client:padSpells(disc(client), spells(3))
	client:padSpells(disc(client), spells(3))
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	-- In the next fight all of them are ours.
	client.combat = true
	client:padSpells(square(client), spells(6))
	equal(#wheel.buttons, 6)
	for i, button in ipairs(wheel.buttons) do equal(T.Pad.Look(button) ~= nil, true, "button " .. i) end
	bare(client, wheel)
	noErrors(client)
end)

test("after another resolution grounds and arrow have the files for it", function()
	local T, client = start()
	client:padMenu(true)
	client:padSpells(square(client), spells())
	client.height, client.width = 2160, 3840
	client:event("DISPLAY_SIZE_CHANGED")
	local radial = client.env.GamepadRadial
	for _, disc in ipairs({ T.Pad.Parts(radial).ground.disc, T.Pad.Parts(radial.Segment1).light.disc }) do
		equal(disc:GetTexture(), T.Media.DiscFile(disc.units * T.Bars.Scaled(disc:GetParent())), disc.units)
	end
	local arrow = T.Pad.Parts(client:padWheelOf("spells")).arrow
	local before = arrow:GetTexture()
	T.Media.Chevron(arrow, 35 * T.Bars.Scaled(arrow:GetParent()))
	equal(before, arrow:GetTexture())
	noErrors(client)
end)

test("the wheels follow the size of the interface", function()
	local T, client = start()
	client:padSpells(square(client), spells())
	client:padMenu(true)
	local ground = T.Pad.Parts(client.env.GamepadRadial).ground
	T.Settings.Set("size.scale", 1.4)
	client:settle()
	local gx, gy = middle(ground)
	local x, y = middle(client.env.GamepadRadial.Background)
	near(gx, x); near(gy, y)
	inside(client, T.Pad.Parts(client:padWheelOf("spells").buttons[1]).ring, client:padWheelOf("spells").buttons[1], "the ring")
	noErrors(client)
end)
