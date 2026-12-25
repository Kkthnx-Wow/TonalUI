-- The combo points: HUD/Resources.lua, on the card, on their own and on plates.
local Fake = require("fake")

local function start(set, options)
	options = options or {}
	options.class = options.class or "ROGUE"
	options.saved = { version = 1, profiles = { Default = set or {} } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	client.units.player.kind = options.class == "ROGUE" and "ENERGY" or client.units.player.kind
	return T, client, T.HUD.Frames.player and T.HUD.Frames.player.combo
end
local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function wolf() return { name = "Gray Wolf", level = 12, health = 600, most = 1000, power = 0, mostPower = 0, kind = "MANA", reaction = 2 } end
local function give(client, points)
	client.combo = points
	client:event("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")
end
local function color(w) return ("%.2f %.2f %.2f"):format(unpack(w.painted)) end
local function role(T, name) return ("%.2f %.2f %.2f"):format(T.Theme.Color(name)) end
local function mover(T)
	for _, one in ipairs(T.HUD.Movers) do if one.id == "combo" then return one end end
end
local function height(w) local _, b, _, t = w:rect() return t - b end

test("the points are dots of the chosen size, whole pixels and even", function()
	local T, client, combo = start()
	client:target(wolf())
	give(client, 2)
	for _, scale in ipairs({ 0.8, 1, 1.4 }) do
		T.Settings.Set("size.scale", scale)
		for _, high in ipairs({ 8, 16, 28 }) do
			T.Settings.Set("combo.height", high)
			local last
			for i, pill in ipairs(combo.pills) do
				local l, b, r, t = pill:rect()
				near(r - l, T.dpEven(high), 1e-6); near(t - b, T.dpEven(high), 1e-6)
				equal((r - l) % 2, 0)
				if last then near(l - last, T.dp(6), 1e-6, "gap") end
				last = r
				equal(pill.shade.slice > 0 and pill.shade.scale > 0, true)
				equal(pill.clip:GetWidth(), i <= 2 and pill:GetWidth() or 0)
			end
		end
	end
	noErrors(client)
end)

test("bars fill the row that was there before, whatever the gap", function()
	local T, client, combo = start({ ["combo.shape"] = "bars" })
	client:target(wolf())
	for _, gap in ipairs({ 2, 4, 6, 12 }) do
		T.Settings.Set("combo.gap", gap)
		local l = combo.pills[1]:rect()
		local r = select(3, combo.pills[5]:rect())
		near(r - l, T.dpEven(216), 0.01)
	end
	noErrors(client)
end)

test("each point has a color of the palette, or all one", function()
	local T, client, combo = start()
	client:target(wolf())
	local roles = { "nightRed", "nightOrange", "nightYellow", "nightLime", "nightGreen" }
	for i, pill in ipairs(combo.pills) do equal(color(pill.full), role(T, roles[i])) end
	T.Settings.Set("theme.dark", false)
	for i, pill in ipairs(combo.pills) do equal(color(pill.full), role(T, roles[i])) end
	T.Settings.Set("combo.colors", false)
	for _, pill in ipairs(combo.pills) do equal(color(pill.full), role(T, "pictureGlow")) end
	noErrors(client)
end)

test("empty and full points are told apart without color, on dark and light ground", function()
	local T = start()
	for _, dark in ipairs({ true, false }) do
		T.Settings.Set("theme.dark", dark)
		local function contrast(a, b)
			local r, g, bl = T.Theme.Color(a)
			return T.Color.Contrast(r, g, bl, T.Theme.Color(b))
		end
		-- WCAG 1.4.11: 3 to 1 for what has to be recognized.
		assert(contrast("nightEdge", "night") >= 5, "edge on its own ground")
		assert(math.max(contrast("nightEdge", "surfaceContainer"), contrast("night", "surfaceContainer")) >= 5, "an empty one on the card")
		for _, name in ipairs({ "nightRed", "nightOrange", "nightYellow", "nightLime", "nightGreen", "pictureGlow" }) do
			assert(contrast(name, "night") >= 7, name .. " against an empty one")
		end
	end
end)

test("five points glow, and nothing moves unseen", function()
	local T, client, combo = start()
	client.comboSeen = true
	client:target(wolf())
	for i = 0, 4 do
		give(client, i)
		equal(combo.glow:IsShown(), false, i .. " points")
	end
	give(client, 5)
	equal(combo.glow:IsVisible(), true)
	equal(combo.glow.breath.playing, true)
	assert(combo.fifth.clip:GetWidth() > combo:GetWidth(), "the light is cut off")
	give(client, 0)
	equal(combo.glow:IsShown(), false, "spent")
	equal(combo.glow.breath.playing, false)
	-- Gone with the target.
	give(client, 5)
	client.units.player.kind = "MANA"
	client:event("UNIT_DISPLAYPOWER", "player")
	equal(combo:IsShown(), false)
	equal(combo.glow.breath.playing, false)
	client.units.player.kind = "ENERGY"
	T.Settings.Set("motion.reduce", true)
	client:event("UNIT_DISPLAYPOWER", "player")
	equal(combo.glow:IsVisible(), true)
	equal(combo.glow.breath.playing, false, "it stands still")
	T.Settings.Set("combo.shine", false)
	equal(combo.glow:IsShown(), false)
	noErrors(client)
end)

test("a hidden number fills points and glow through the game's own bars", function()
	local T, client, combo = start()
	client:target(wolf())
	give(client, 4)
	equal(combo.pills[4].clip:GetWidth() > 0 and combo.pills[5].clip:GetWidth() == 0, true)
	equal(combo.fifth.clip:GetWidth(), 0, "no glow at four")
	give(client, 5)
	equal(combo.fifth.clip:GetWidth() > 0 and combo.glow:IsVisible(), true)
	equal(combo.glow.breath.playing or false, false)
	-- Known again: the light that stood still may not stay behind.
	client.comboSeen = true
	give(client, 5)
	equal(combo.glow.breath.playing, true)
	client.comboSeen = false
	give(client, 5)
	equal(combo.glow:IsVisible(), true)
	equal(combo.glow.breath.playing, false)
	client.comboSeen = true
	give(client, 3)
	equal(combo.glow:IsShown(), false)
	noErrors(client)
end)

test("the points leave the card and come back, and keep their place", function()
	local T, client, combo = start()
	client:target(wolf())
	local card = T.HUD.Frames.player
	local own = mover(T)
	equal(T.HUD.IsUsed(own), false)
	local function onCard()
		local _, b = combo:rect()
		local l, _, r, t = card:rect()
		local cl, _, cr = combo:rect()
		near(b - t, T.dp(4), 0.01); near((cl + cr) / 2, (l + r) / 2, 0.51)
	end
	onCard()
	-- In a fight it waits for the end.
	client.combat = true
	T.Settings.Set("combo.own", true)
	equal(combo:GetParent(), card)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(combo:GetParent(), T.HUD.Root)
	equal(T.HUD.IsUsed(own), true)
	T.HUD.MoveTo(own, 700, 640)
	near((combo:rect()), 700, 1); near((select(2, combo:rect())), 640, 1)
	T.Settings.Set("combo.shape", "bars")
	T.Settings.Set("combo.width", 300)
	near(combo:GetWidth(), T.dpEven(300), 0.01)
	T.Settings.Set("combo.own", false)
	onCard()
	T.Settings.Set("combo.own", true)
	near((select(2, combo:rect())), 640, 1, "the place was kept")
	equal(combo:IsVisible(), true)
	noErrors(client)
end)

test("on their own the points start clear of cards, castbar and controller buttons", function()
	for _, case in ipairs({ { nil, 1 }, { nil, 1.4 }, { 0.64, 1 }, { 0.71, 1 }, { 1, 1 }, { 0.71, 1.4 } }) do
		local ui, scale = case[1], case[2]
		local T, client, combo = start({ ["combo.own"] = true, ["size.scale"] = scale, ["combo.height"] = 28, ["bags.on"] = false }, { gamepad = ui and true, pad = ui and { scale = 1080 * ui / 768 } })
		local way = (" at %s, %s"):format(ui or "mouse", scale)
		local l, b, r, t = combo:rect()
		local function clear(what, left, bottom, right, top)
			equal(l < right and r > left and b < top and t > bottom, false, what .. way)
		end
		for _, unit in ipairs({ "player", "target" }) do clear(unit, T.HUD.Frames[unit]:rect()) end
		clear("castbar", T.HUD.Frames.player.Castbar.holder:rect())
		for i, area in ipairs(T.Pad.Areas()) do clear("area " .. i, unpack(area)) end
		noErrors(client)
	end
end)

test("the focus card and its auras make room for the points on the card", function()
	for _, high in ipairs({ 8, 16, 28 }) do
		local T, client, combo = start({ ["combo.height"] = high })
		client.units.focus = wolf()
		client:watch()
		client:event("PLAYER_FOCUS_CHANGED")
		client:target(wolf())
		local _, fb = T.HUD.Frames.focus:rect()
		local rows = T.HUD.FirstRow() + T.dp(4) + (T.HUD.FirstRow() - T.dp(8))
		assert(fb - rows >= select(4, combo:rect()), "on its auras at " .. high)
		noErrors(client)
	end
end)

test("the focus stands between raid and points at every size", function()
	for _, tall in ipairs({ 1080, 1440 }) do
		for _, scale in ipairs({ 1, 1.2, 1.4 }) do
			for _, high in ipairs({ 8, 16, 28 }) do
				local T, client, combo = start({ ["size.scale"] = scale, ["combo.height"] = high }, { height = tall })
				local way = (" at %d, %s, %d"):format(tall, scale, high)
				-- The block of the raid has room for larger cards, so its lowest card counts.
				local list = {}
				for i = 1, 40 do list[i] = wolf(); list[i].player, list[i].class, list[i].group = true, "MAGE", math.floor((i - 1) / 5) + 1 end
				client:join("raid", list)
				client:settle()
				local focus, raid = T.HUD.Frames.focus, select(2, T.HUD.RaidCards.headers[8]:GetAttribute("child5"):rect())
				assert(select(4, focus.Castbar.holder:rect()) <= raid, "castbar in the raid" .. way)
				assert(select(2, focus:rect()) - T.HUD.FirstRow() >= select(4, combo:rect()), "auras on the points" .. way)
			end
		end
	end
end)

test("the castbar of a plate makes room for higher points", function()
	local T, client = start()
	client:plate("nameplate1", wolf())
	client:target(client.units.nameplate1)
	local plate = client.plates.nameplate1.unitFrame
	local row
	for _, child in ipairs({ plate.card:GetChildren() }) do if child.pills then row = child end end
	for _, shape in ipairs({ "dots", "bars" }) do
		T.Settings.Set("combo.shape", shape)
		for _, high in ipairs({ 6, 10, 16 }) do
			T.Settings.Set("plate.comboHeight", high)
			near(height(row), T.dpEven(high), 0.01)
			near((select(2, row:rect())) - (select(4, plate.Castbar.holder:rect())), 2 * T.dp(2), 0.01, shape .. high)
			near((select(2, plate.card:rect())) - (select(4, row:rect())), T.dp(4), 0.01, "to the card")
		end
	end
	give(client, 5)
	equal(row.glow:IsVisible(), true)
	noErrors(client)
end)

test("a class without points has no part for them", function()
	local T, client = start(nil, { class = "MAGE" })
	equal(mover(T), nil)
	equal(T.HUD.Frames.player.combo, nil)
	equal(T.HUD.ComboRoom(), 0)
	noErrors(client)
end)

test("points in a fight make no frames, also for the first plate", function()
	local T, client, combo = start()
	-- The card of the target makes one of its own pictures late.
	client:target(wolf())
	client:plate("nameplate1", wolf())
	client.combat = true
	local widgets = #client.widgets
	client:target(client.units.nameplate1)
	for i = 0, 50 do give(client, i % 6) end
	equal(#client.widgets, widgets)
	noErrors(client)
end)

test("the page offers the width only where it counts", function()
	local T, client = start()
	T.Window.Open("frames")
	local function seen(text)
		for _, w in ipairs(client.widgets) do
			if w.text == text and w:IsVisible() then return true end
		end
		return false
	end
	local function there() return seen("Of all five long bars together") end
	equal(seen("Of dots also the width"), true)
	equal(there(), false)
	T.Settings.Set("combo.own", true)
	equal(there(), false, "dots")
	T.Settings.Set("combo.shape", "bars")
	equal(there(), true)
	T.Settings.Set("combo.own", false)
	equal(there(), false)
	noErrors(client)
end)

-- Round 1 of the look.
test("a higher dot never shows less color", function()
	for _, tall in ipairs({ 1080, 1440 }) do
		local T, client, combo = start(nil, { height = tall })
		for _, scale in ipairs({ 1, 1.4 }) do
			T.Settings.Set("size.scale", scale)
			local last = 0
			for high = 8, 28, 2 do
				T.Settings.Set("combo.height", high)
				local across = height(combo.pills[1].core)
				assert(across >= last, ("%d of color at %d, %s, before it %d"):format(across, tall, high, last))
				last = across
			end
		end
	end
end)

test("the ground of an empty point ends inside its edge", function()
	local T, client, combo = start()
	for _, shape in ipairs({ "dots", "bars" }) do
		T.Settings.Set("combo.shape", shape)
		local pill = combo.pills[1]
		near(height(pill.shade), height(pill.edge) - 2, 0.01)
		near(pill.shade:GetWidth(), pill:GetWidth() - 2, 0.01)
		-- What is full covers the edge.
		assert(pill.ground:GetFrameLevel() < pill:GetFrameLevel() and pill:GetFrameLevel() < pill.clip:GetFrameLevel() and pill.clip:GetFrameLevel() < pill.core:GetFrameLevel())
		near(height(pill.rim), height(pill), 0.01)
	end
end)

test("rings of the glow do not touch each other, whatever the gap", function()
	for _, tall in ipairs({ 1080, 1440 }) do
		local T, client, combo = start(nil, { height = tall })
		client.comboSeen = true
		client:target(wolf())
		give(client, 5)
		for gap = 3, 12 do
			T.Settings.Set("combo.gap", gap)
			local _, _, right = combo.glow.lights[1].ring:rect()
			assert((combo.glow.lights[2].ring:rect()) > right, ("gap %d at %d"):format(gap, tall))
		end
	end
end)

test("on a plate the ring keeps away from card and castbar, and the halo lies below them", function()
	for _, tall in ipairs({ 1080, 1440 }) do
		local T, client = start(nil, { height = tall })
		client.comboSeen = true
		client:plate("nameplate1", wolf())
		client:target(client.units.nameplate1)
		give(client, 5)
		local plate = client.plates.nameplate1.unitFrame
		local row
		for _, child in ipairs({ plate.card:GetChildren() }) do if child.pills then row = child end end
		for high = 6, 16, 2 do
			T.Settings.Set("plate.comboHeight", high)
			local _, b, _, t = row.glow.lights[1].ring:rect()
			assert((select(2, plate.card:rect())) - t >= 2, "card")
			assert(b - (select(4, plate.Castbar.holder:rect())) >= 2, "castbar")
		end
		assert(row.glow.back:GetFrameLevel() < plate.Castbar.holder:GetFrameLevel())
		assert(row.glow.back:GetFrameLevel() < plate.card:GetFrameLevel() or plate.card:GetFrameLevel() == 0)
	end
end)

local function shown(container, key)
	local n = 0
	for _, group in ipairs(container.groups) do
		if group.key == key then
			for _, b in ipairs(group.buttons) do if b:IsShown() then n = n + 1 end end
		end
	end
	return n
end

local function watched(client)
	local u = wolf()
	u.auras = {}
	for i = 1, 16 do u.auras[i] = { harmful = i <= 9, icon = { 1, 0, 0 } } end
	client.units.focus = u
	client:watch()
	client:event("PLAYER_FOCUS_CHANGED")
	client:settle()
end

local function free(T, combo, auras, way)
	local low = math.huge
	for _, group in ipairs(auras.groups) do
		for _, b in ipairs(group.buttons) do if b:IsShown() then low = math.min(low, (select(2, b:rect()))) end end
	end
	assert(low >= (select(4, T.HUD.Frames.player:rect())) - 1, "on the player's card" .. way)
	assert(low >= (select(4, combo:rect())) - 1, "on the points" .. way)
end

test("the auras of the focus never lie on the player's card or on the points", function()
	for _, tall in ipairs({ 1080, 1440 }) do
		for _, scale in ipairs({ 0.8, 1, 1.2, 1.4 }) do
			for _, high in ipairs({ 8, 16, 28 }) do
				local T, client, combo = start({ ["size.scale"] = scale, ["combo.height"] = high }, { height = tall })
				client:target(wolf())
				watched(client)
				local auras = T.HUD.Frames.focus.auras
				free(T, combo, auras, (" at %d, %s, %d"):format(tall, scale, high))
				assert(shown(auras, "debuffs") >= 8, "debuffs stay")
				if scale == 1 and high <= 16 then assert(shown(auras, "buffs") > 0, "two rows fit at " .. tall) end
				noErrors(client)
			end
		end
	end
end)

test("the focus gets its buffs back where there is room again, and a fight waits", function()
	local T, client, combo = start({ ["size.scale"] = 1.4 })
	client:target(wolf())
	watched(client)
	local auras = T.HUD.Frames.focus.auras
	equal(shown(auras, "buffs"), 0)
	local mover = T.HUD.Frames.focus.mover
	client.combat = true
	T.HUD.MoveTo(mover, 900, 700)
	equal(shown(auras, "buffs"), 0)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	assert(shown(auras, "buffs") > 0, "moved away")
	-- Points on their own below the focus.
	T.Settings.Set("size.scale", 1)
	T.Settings.Set("combo.own", true)
	local x, y = T.HUD.Rect(mover)
	T.HUD.MoveTo(combo.mover, x, y - T.HUD.FirstRow(2))
	client:settle()
	equal(shown(auras, "buffs"), 0, "points under it")
	noErrors(client)
end)

test("without the player's card the page still has the look of the points on plates", function()
	local T, client = start()
	T.Window.Open("frames")
	local function seen(text)
		for _, w in ipairs(client.widgets) do
			if w.text == text and w:IsVisible() then return true end
		end
		return false
	end
	T.Settings.Set("frame.player", false)
	equal(seen("For rogues and druids, also on nameplates"), true)
	equal(seen("Glow at five points"), true)
	equal(seen("Separate combo points"), false)
	equal(seen("Of dots also the width"), false)
end)

test("a search for the width leads to what hides it", function()
	local T, client = start()
	local flashed
	local function look(key)
		flashed = nil
		T.Window.Open("frames", key)
		return flashed
	end
	local option = T.Layout.Option
	T.Layout.Option = function(page, card, key)
		local row = option(page, card, key)
		row.Flash = function() flashed = key end
		return row
	end
	T.Window.Open("frames")
	T.Settings.Set("combo.own", true)
	equal(look("combo.width"), "combo.shape")
	T.Settings.Set("combo.shape", "bars")
	equal(look("combo.width"), "combo.width")
	T.Settings.Set("frame.player", false)
	T.Settings.Set("combo.own", false)
	equal(look("combo.width"), "frame.player")
end)

local function plateRow(client, name)
	for _, child in ipairs({ client.plates[name].unitFrame.card:GetChildren() }) do if child.pills then return child end end
end

test("the look of both rows changes at once in a fight, the rest waits", function()
	local T, client, combo = start()
	client:plate("nameplate1", wolf())
	client:target(client.units.nameplate1)
	give(client, 5)
	local row = plateRow(client, "nameplate1")
	client.combat = true
	T.Settings.Set("combo.gap", 10)
	near((combo.pills[2]:rect()) - select(3, combo.pills[1]:rect()), T.dp(10), 0.01)
	near((row.pills[2]:rect()) - select(3, row.pills[1]:rect()), T.dp(10), 0.01)
	T.Settings.Set("combo.colors", false)
	equal(color(combo.pills[5].full), role(T, "pictureGlow"))
	equal(color(row.pills[5].full), role(T, "pictureGlow"))
	T.Settings.Set("combo.shine", false)
	equal(combo.glow:IsShown(), false)
	equal(row.glow:IsShown(), false)
	T.Settings.Set("combo.shape", "bars")
	near(combo:GetWidth(), T.dpEven(216), 0.01)
	near(row:GetWidth(), T.dpEven(T.Settings.Get("plate.width")), 0.01)
	local l, _, r = combo:rect()
	near((combo.pills[1]:rect()), l, 0.51); near((select(3, combo.pills[5]:rect())), r, 0.51)
	T.Settings.Set("combo.own", true)
	equal(combo:GetParent(), T.HUD.Frames.player, "waits")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(combo:GetParent(), T.HUD.Root)
	noErrors(client)
end)

test("bars of any width start clear of cards, their auras, castbars and controller buttons", function()
	for _, case in ipairs({ { nil, 1 }, { nil, 1.2 }, { nil, 1.4 }, { 0.64, 1 }, { 0.71, 1 }, { 1, 1 }, { 0.71, 1.4 } }) do
		local ui, scale = case[1], case[2]
		local T, client, combo = start({ ["combo.own"] = true, ["combo.shape"] = "bars", ["size.scale"] = scale, ["bags.on"] = false }, { gamepad = ui and true, pad = ui and { scale = 1080 * ui / 768 } })
		for _, wide in ipairs({ 216, 264, 300, 400, 480 }) do
			T.Settings.Set("combo.width", wide)
			client:settle()
			local way = (" at %s, %s, %d wide"):format(ui or "mouse", scale, wide)
			local l, b, r, t = combo:rect()
			local function clear(what, left, bottom, right, top)
				equal(l < right and r > left and b < top and t > bottom, false, what .. way)
			end
			for unit, card in pairs(T.HUD.Frames) do
				local left, bottom, right, top = card:rect()
				local large = unit == "target" or unit == "focus"
				clear(unit, left, bottom - (large and T.HUD.FirstRow(2) or 0), right, top)
				clear("castbar of " .. unit, card.Castbar and card.Castbar.holder:rect() or 0, card.Castbar and select(2, card.Castbar.holder:rect()) or 0, card.Castbar and select(3, card.Castbar.holder:rect()) or 0, card.Castbar and select(4, card.Castbar.holder:rect()) or 0)
			end
			for i, area in ipairs(T.Pad.Areas()) do clear("area " .. i, unpack(area)) end
			assert(b >= 0 and t <= 1080, "on the screen" .. way)
		end
		-- A place the player chose stays.
		T.HUD.MoveTo(combo.mover, 500, 420)
		T.Settings.Set("combo.width", 484 - 4)
		near((combo:rect()), 500, 1); near((select(2, combo:rect())), 420, 1)
		noErrors(client)
	end
end)

test("points on their own follow a castbar that was moved", function()
	local T, client, combo = start({ ["combo.own"] = true })
	local cast = T.HUD.Frames.player.Castbar.holder.mover
	local left, bottom = T.HUD.Rect(cast)
	local _, before = combo:rect()
	T.HUD.MoveTo(cast, left, before - 10)
	client:settle()
	local _, now = combo:rect()
	assert(now >= select(4, cast.frame:rect()), "above it")
	T.HUD.ResetPlace(cast)
	client:settle()
	near((select(2, combo:rect())), before, 0.01, "and back")
end)

test("the focus makes no room for points that are not below it", function()
	local function low(set)
		local T, client = start(set)
		client:settle()
		return (select(2, T.HUD.Rect(T.HUD.Frames.focus.mover)))
	end
	local plain = low({ ["combo.own"] = true })
	assert(low({ ["combo.height"] = 28 }) > plain, "below it")
	equal(low({ ["combo.height"] = 28, ["frame.player"] = false }), plain, "no card")
	local T, client = start({ ["combo.height"] = 28 })
	T.HUD.MoveTo(T.HUD.Frames.player.mover, 300, 300)
	client:settle()
	near((select(2, T.HUD.Rect(T.HUD.Frames.focus.mover))), plain, 0.01, "moved")
	T.HUD.ResetPlace(T.HUD.Frames.player.mover)
	client:settle()
	assert(select(2, T.HUD.Rect(T.HUD.Frames.focus.mover)) > plain, "and back")
end)

test("points that move to another target show on its plate without a power event", function()
	local T, client = start()
	client:plate("nameplate1", wolf())
	client:target(client.units.nameplate1)
	local row = plateRow(client, "nameplate1")
	client.combo = 3
	client:event("COMBO_TARGET_CHANGED")
	equal(row.pills[3].clip:GetWidth() > 0, true)
	equal(row.pills[4].clip:GetWidth(), 0)
end)

test("the smallest points on plates have corners in a low window too", function()
	for _, shape in ipairs({ "dots", "bars" }) do
		for _, tall in ipairs({ 640, 672, 720 }) do
			local T, client = start({ ["plate.comboHeight"] = 6, ["size.scale"] = 0.8, ["combo.shape"] = shape }, { height = tall })
			client:plate("nameplate1", wolf())
			client:target(client.units.nameplate1)
			give(client, 5)
			local row = plateRow(client, "nameplate1")
			equal(row:IsVisible(), true)
			for i, pill in ipairs(row.pills) do
				-- Set up to the last one, not only the first.
				near(height(pill), T.dpEven(6), 0.01, "point " .. i)
				for _, name in ipairs({ "shade", "rim", "full" }) do assert(pill[name]:GetScale() > 0, name) end
			end
			noErrors(client)
		end
	end
end)
