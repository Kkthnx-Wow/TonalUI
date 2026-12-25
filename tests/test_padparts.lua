-- What stands around the controller buttons (Bars/PadParts.lua).
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.gamepad = true
	options.saved = { version = 1, profiles = { Default = options.set or {} } }
	local client = Fake.new(options)
	if options.before then options.before(client.env, client) end
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	return client.ns, client, client.env.GamepadMainActionBarFrame.PageUnit
end

local function noErrors(client) equal(#client.errors, 0, tostring(client.errors[1])) end
local function bare(client, what)
	equal(table.concat(client:padArt("around"), " "), "", what)
	equal(table.concat(client:padArt(), " "), "", what)
end
local function lit(T) return (T.Pad.Tag("left").lit and "L" or "-") .. (T.Pad.Tag("right").lit and "R" or "-") .. (T.Pad.Tag("both").lit and "B" or "-") end
-- Our parts on one of the game's frames.
local function ours(frame, kind)
	local list = {}
	for _, child in ipairs({ frame:GetChildren() }) do if child.words or child.ground then list[#list + 1] = child end end
	assert(#list == 1, (kind or "part") .. "s of ours: " .. #list)
	return list[1]
end
local function same(T, part, role, what)
	local red, green, blue = T.Theme.Color(role)
	local r, g, b
	if part.kind == "FontString" then r, g, b = part:GetTextColor() else r, g, b = part:GetVertexColor() end
	near(r, red, 1e-6, what); near(g, green, 1e-6, what); near(b, blue, 1e-6, what)
end

local WORDS = { Generic = { "LT", "RT" }, Letters = { "LT", "RT" }, Shapes = { "L2", "R2" }, Reverse = { "ZL", "ZR" } }
test("the triggers are called as on the controller", function()
	local T, client = start()
	for set, wanted in pairs(WORDS) do
		local left, right = T.Pad.TriggerWords(set)
		equal(left, wanted[1], set)
		equal(right, wanted[2], set)
		client:padDevice(set)
		equal(T.Pad.TriggerWords(), wanted[1])
		-- Without a press of a trigger.
		equal(T.Pad.Tag("left").words:GetText(), wanted[1])
		equal(T.Pad.Tag("right").words:GetText(), wanted[2])
		equal(T.Pad.Tag("both").words:GetText(), wanted[1] .. " + " .. wanted[2])
	end
	noErrors(client)
end)

test("nothing of the game's art is left around the clusters", function()
	for _, pad in ipairs({ {}, { callbacks = "last" }, { large = false }, { empty = false }, { prompts = true, compact = true }, { class = "Left", legend = true, marker = "last" } }) do
		local _, client, unit = start({ pad = pad })
		client:padClass("Left", { flyout = true })
		client:padClass("Right", { flyout = false, pet = false, inRange = true })
		bare(client)
		for _, which in ipairs({ "left", "right", "both" }) do
			client:trigger(which)
			client:padPress(unit.LeftClassAction, true)
			bare(client, which)
			client:padPress(unit.LeftClassAction, false)
			client:update(0.1)
			bare(client, which .. " a little later")
		end
		client:trigger(nil)
		for _, set in ipairs({ "Shapes", "Reverse", "Generic" }) do
			client:padDevice(set)
			bare(client, set)
			client:trigger("both")
			bare(client, set .. " held")
			client:trigger(nil)
		end
		for _, kind in ipairs({ "friendly", "both", "hostile" }) do
			client:padTarget(kind)
			client:padSpecial(kind == "both")
			client:padPage(2); client:padPage(1)
			bare(client, kind)
		end
		client:padTarget(nil)
		client:padHold(unit.LeftIcon, true)
		client:update(0.2)
		bare(client, "a long press")
		noErrors(client)
	end
end)

-- What an addon has hooked, by the thing and the name of the function.
local function counting(hooks)
	return function(env)
		local hook = env.hooksecurefunc
		env.hooksecurefunc = function(object, name, fn)
			if type(object) == "table" then
				hooks[object] = hooks[object] or {}
				hooks[object][name] = (hooks[object][name] or 0) + 1
			end
			return hook(object, name, fn)
		end
	end
end

test("a glow that the game makes after us never shows, and is hooked once", function()
	for _, fight in ipairs({ false, true }) do
		for _, first in ipairs({ "left", "right", "both" }) do
			local hooks = {}
			local _, client, unit = start({ before = counting(hooks) })
			local icons = { left = { unit.LeftIcon }, right = { unit.RightIcon }, both = unit.CenteredIcons.InputIcons }
			for _, list in pairs(icons) do
				for _, icon in ipairs(list) do equal(icon.animatedGlowTop, nil, "made by the first pull only") end
			end
			client.combat = fight
			client:trigger(first)
			for _, icon in ipairs(icons[first]) do
				equal(icon.animatedGlowTop:IsShown(), true)
				equal(icon.animatedGlowTop.GlowTopTexture:GetTexture(), nil)
				equal(icon.animatedGlowBottom.GlowBottomTexture:GetTexture(), nil)
			end
			bare(client, first)
			client:padDevice("Shapes")
			bare(client, first .. " with another controller")
			for _ = 1, 2 do
				for _, which in ipairs({ "left", "right", "both" }) do
					client:trigger(which)
					bare(client, which)
					client:update(0.1)
					bare(client, which .. " a little later")
				end
				client:trigger(nil)
				bare(client, "let go")
			end
			-- Another cluster takes the sign and gives it back.
			client:padOverride(true); client:trigger("left"); client:trigger(nil); client:padOverride(false)
			for _, list in pairs(icons) do
				for _, icon in ipairs(list) do equal(hooks[icon.animatedGlowTop.GlowTopTexture].SetAtlas, 1) end
			end
			noErrors(client)
		end
	end
end)

test("the lower glow may come after us too, and another cluster may be the first to make them", function()
	local _, client, unit = start({ before = function(env, c)
		local icon = env.GamepadMainActionBarFrame.PageUnit.LeftIcon
		icon.animatedGlowBottom.GlowBottomTexture:SetTexture(nil)
		c:padLose(icon, "animatedGlowBottom")
	end })
	equal(unit.LeftIcon.animatedGlowBottom, nil)
	client.combat = true
	client:padOverride(true)
	equal(unit.LeftIcon.animatedGlowBottom ~= nil, true)
	client:trigger("left")
	equal(unit.LeftIcon.animatedGlowTop ~= nil, true)
	bare(client)
	client:update(0.1)
	bare(client)
	-- Both clusters have their animations now. Made anew for a sign that moves over, they may make a glow and play it later.
	client:trigger(nil)
	client:padOverride(false)
	for _, on in ipairs({ true, false }) do
		client:settle()
		for key, texture in pairs({ animatedGlowTop = "GlowTopTexture", animatedGlowBottom = "GlowBottomTexture" }) do
			unit.LeftIcon[key][texture]:SetTexture(nil)
			client:padLose(unit.LeftIcon, key)
		end
		client:padOverride(on)
		client:trigger("left")
		bare(client, on and "over" or "and back")
		client:trigger(nil)
	end
	-- The animation for shrinking may be made while a trigger is let go.
	client:trigger("left")
	unit.LeftIcon.animatedGlowBottom.GlowBottomTexture:SetTexture(nil)
	client:padLose(unit.LeftIcon, "animatedGlowBottom")
	client:padLose(client:padBar("leftBar"), "collapseSequence")
	client:trigger(nil)
	equal(unit.LeftIcon.animatedGlowBottom:IsShown(), true)
	bare(client, "let go")
	noErrors(client)
end)

-- What is broken -> the pictures of the game that may stay then.
local BROKEN = {
	{ "PageUnit.LeftIcon", function(unit, c) c:padLose(unit.LeftIcon, "LoadBarGlow") end },
	{ "PageUnit.LeftShoulder", function(unit, c) c:padLose(unit, "LeftShoulderBackground") end },
	{ "PageUnit.PageTracker", function(unit, c) c:padLose(unit.PageTracker, "slots") end },
	{ "hostileTargetingBar", function(_, c) c:padLose(c:padBar("hostileTargetingBar").Left.ActionButton1, "IconOverlay") end },
	{ "topBar.Right.ActionButton1.Arrow", function(_, c) c:padLose(c:padBar("topBar").Right.ActionButton1, "Arrow") end },
	{ "friendlyTargetingBar.Left.ActionButton2", function(_, c) c:padLose(c:padBar("friendlyTargetingBar").Left.ActionButton2, "Flash") end },
	{ "PageUnit.LeftInputPrompt", function(unit, c) c:padLose(unit.LeftInputPrompt, "IconDivider1") end },
}
test("one part that fails is reported and leaves the others alone", function()
	for _, case in ipairs(BROKEN) do
		local T, client, unit = start({ pad = { legend = true, class = "Left" }, before = function(env, c) case[2](env.GamepadMainActionBarFrame.PageUnit, c) end })
		equal(#client.errors, 1, case[1] .. ": " .. tostring(client.errors[2]))
		client.errors = {}
		client:trigger("both")
		client:trigger("right")
		client:padTarget("both")
		client:padTarget(nil)
		for _, name in ipairs(client:padArt("around")) do
			equal(name:sub(1, #case[1]), case[1], "still the game's")
		end
		equal(T.Pad.Tag("right").lit, true, case[1])
		equal(#ours(unit.RightInputPrompt).words:GetText() > 0, true, case[1])
		noErrors(client)
	end
end)

test("the arrow is dressed too on the buttons for a possessed creature, which have no turn", function()
	local T, client = start()
	local button = client:padBar("possessBar").Left.ActionButton1
	equal(button.flyoutArrowAngleRads, nil)
	same(T, button.Arrow, "nightYellow")
	noErrors(client)
end)

test("the sign of the held trigger is lit, and with both only that of both", function()
	local T, client = start()
	equal(lit(T), "---")
	client.combat = true
	client:trigger("left"); equal(lit(T), "L--")
	equal(T.Pad.Tag("left").role, "nightPrimary")
	same(T, T.Pad.Tag("left").ground, "nightPrimary")
	same(T, T.Pad.Tag("left").words, "night")
	client:trigger("both"); equal(lit(T), "--B")
	equal(T.Pad.Tag("left").role, "nightRaised")
	same(T, T.Pad.Tag("left").ground, "nightRaised")
	same(T, T.Pad.Tag("left").words, "onNight")
	client:trigger("right"); equal(lit(T), "-R-")
	client:trigger(nil); equal(lit(T), "---")
	noErrors(client)
end)

test("the signs are lit too when the clusters do not grow and have no ring", function()
	local T, client = start()
	client:padSetting("expand", false)
	client:padSetting("highlight", false)
	client:trigger("left")
	equal(lit(T), "L--")
	noErrors(client)
end)

test("a sign stands in the middle below its cluster and is as high as the design says", function()
	local T, client, unit = start()
	for which, bar in pairs({ left = "leftBar", right = "rightBar", both = "bottomBar" }) do
		local tag = T.Pad.Tag(which)
		equal(tag:GetHeight(), T.dpEven(20))
		equal(tag:GetWidth() > tag:GetHeight(), true, "wide enough for its words")
		equal(tag:GetWidth() >= tag.words:GetStringWidth() + 2 * T.dp(6), true)
		local scaled = T.Bars.Scaled(client:padBar(bar))
		local x, y = tag:GetCenter()
		local bx, by = client:padBar(bar):GetCenter()
		near(x, bx * scaled, 0.6, which)
		near(y, (by - 35) * scaled, 0.6, which)
		-- Between the lowest buttons, in the small and in the large cluster.
		for _, hold in ipairs({ false, which }) do
			client:trigger(hold or nil)
			local l, _, r, t = tag:rect()
			local d, f = client:padBar(bar).Left.ActionButton4, client:padBar(bar).Right.ActionButton4
			equal(select(3, d:rect()) * scaled <= l and f:rect() * scaled >= r, true, which .. " beside a button")
			equal(t <= select(2, client:padBar(bar).Left.ActionButton3:rect()) * scaled + 1, true, which .. " below the buttons")
		end
		client:trigger(nil)
	end
	noErrors(client)
end)

test("a sign follows its cluster when another one takes the place", function()
	local T, client = start()
	client:trigger("left")
	client.combat = true
	client:padOverride(true)
	equal(client:padBar("leftBar"):IsShown(), false)
	equal(T.Pad.Tag("left"):IsVisible(), true)
	equal(lit(T), "L--", "still held")
	client:trigger(nil); equal(lit(T), "---")
	client:trigger("left"); equal(lit(T), "L--")
	client:padOverride(false)
	equal(lit(T), "L--", "back again")
	client:trigger(nil); equal(lit(T), "---")
	noErrors(client)
end)

test("while a window has the controller the signs are gone", function()
	local T, client = start()
	client:padWindow(true)
	equal(T.Pad.Tag("left"):IsVisible(), false)
	client:padWindow(false)
	equal(T.Pad.Tag("left"):IsVisible(), true)
	noErrors(client)
end)

test("friend and foe have our sign in green and red, also when the game swaps them", function()
	local T, client, unit = start()
	local function sign(side)
		local back = unit[side .. "ShoulderBackground"]
		for _, child in ipairs({ unit:GetChildren() }) do
			if child.back == back then
				for _, region in ipairs({ child:GetRegions() }) do if region.icon then return region end end
			end
		end
	end
	local function check(side, icon, role)
		equal(unit[side .. "ShoulderIcon"]:GetAlpha(), 0, "the game's sign")
		equal(sign(side):IsVisible(), true)
		equal(sign(side).icon, icon)
		same(T, sign(side), role)
	end
	check("Left", "location_searching", "nightGreen")
	check("Right", "my_location", "nightRed")
	client:padTarget("friendly")
	check("Right", "apps", "onNight")
	client:padTarget()
	check("Right", "my_location", "nightRed")
	-- What the game may add later stays its own.
	unit.LeftShoulderIcon:SetAtlas("gamepad-targeting-new")
	equal(unit.LeftShoulderIcon:GetAlpha(), 1)
	equal(sign("Left"):IsShown(), false)
	noErrors(client)
end)

test("LB and RB have a plate of ours in their place, with a ring while they are held", function()
	local T, client, unit = start()
	local scaled = T.Bars.Scaled(unit)
	for _, side in ipairs({ "Left", "Right" }) do
		local back, plate = unit[side .. "ShoulderBackground"], nil
		for _, child in ipairs({ unit:GetChildren() }) do if child.back == back then plate = child end end
		same(T, plate.ground, "night")
		same(T, plate.edge, "scrim")
		equal(plate:GetFrameLevel() < unit:GetFrameLevel(), true, "below the target sign")
		-- Where the game's own plate shows in its picture.
		local l, b, r, t = plate:rect()
		local bl, bb, br, bt = back:rect()
		near(l, (bl + 6) * scaled, 1e-6); near(b, (bb + 7) * scaled, 1e-6); near(r, (br - 6) * scaled, 1e-6); near(t, (bt - 7) * scaled, 1e-6)
		local ring = unit[side .. "ShoulderHighlight"]
		equal(ring:IsShown(), false)
		client.combat = true
		client:padTarget(side == "Left" and "friendly" or "hostile")
		equal(ring:IsShown(), true)
		equal(ring:GetTexture():find("TonalUI.*Ring") ~= nil, true)
		same(T, ring, "pictureRing")
		-- Around the plate, inside of its thin edge.
		local rl, rb, rr, rt = ring:rect()
		near(rl * scaled, l + T.dp(1), 0.01, "left"); near(rb * scaled, b + T.dp(1), 0.01, "bottom")
		near(rr * scaled, r - T.dp(1), 0.01, "right"); near(rt * scaled, t - T.dp(1), 0.01, "top")
		client:padTarget(nil)
		client.combat = false
		equal(ring:IsShown(), false)
	end
	noErrors(client)
end)

test("the display of the pages is a card of ours with the page in use on a disc", function()
	local T, client, unit = start({ pad = {} })
	local tracker = unit.PageTracker
	client.combat = true
	client:padTarget("both")
	equal(tracker:IsVisible(), true)
	local function check(current, disabled)
		for i, slot in ipairs(tracker.slots) do
			local page = ours(slot, "page")
			equal(page.ground:IsShown(), i == current, "disc " .. i)
			same(T, page.words, i == current and "night" or "onNight", "number " .. i)
			near(page.words:GetAlpha(), i == disabled and T.Controls.DisabledContent or 1, 1e-6, "strength " .. i)
			equal(page.words:GetText(), i < 4 and tostring(i) or "S")
		end
		equal(tracker.specialSlot.text:GetAlpha(), 0)
	end
	check(1)
	client:padPage(2); check(2)
	client:padEmpty(3, true); check(2, 3)
	client:padSpecial(true)
	client:padPage(4); check(4, 3)
	-- The card grows with the game's frame.
	local card
	for _, child in ipairs({ tracker:GetChildren() }) do if not child.currentState and child:GetWidth() > 100 then card = child end end
	near(card:GetWidth(), tracker:GetWidth() * T.Bars.Scaled(tracker), 1e-6)
	equal(tracker:GetWidth(), 130)
	-- Not as high as the game's frame where that is large, and in its middle.
	near(card:GetHeight(), math.min(tracker:GetHeight() * T.Bars.Scaled(tracker), T.dpEven(32)), 1e-6)
	near(select(2, card:GetCenter()), select(2, tracker:GetCenter()) * T.Bars.Scaled(tracker), 1e-6)
	client:padPage(1); check(1, 3)
	noErrors(client)
end)

test("the class button gets the look of a round button and a sign with both keys", function()
	local T, client, unit = start({ pad = { class = "Left" } })
	local button, tag = unit.LeftClassAction, ours(unit.LeftInputPrompt, "sign")
	equal(button:IsShown(), true)
	equal(T.Pad.Look(button).shape, "round")
	equal(T.Pad.Look(button).sign, nil)
	equal(tag.words:GetText(), "LB + LT")
	equal(ours(unit.RightInputPrompt, "sign").words:GetText(), "RB + RT")
	equal(tag:GetHeight(), T.dpEven(20))
	local across = T.Pad.Look(button).across
	client.combat = true
	client:padPress(button, true)
	equal(tag.lit, true)
	equal(T.Pad.Look(button).across, across)
	client:padPress(button, false)
	equal(tag.lit, false)
	client:padDevice("Shapes")
	equal(tag.words:GetText(), "L1 + L2")
	client:padDevice("Reverse")
	equal(tag.words:GetText(), "L + ZL")
	bare(client)
	noErrors(client)
end)

test("the class button is dressed again when another controller comes", function()
	local T, client, unit = start({ pad = { class = "Left" } })
	local button, refresh, seen = unit.LeftClassAction, T.Pad.Refresh, 0
	T.Pad.Refresh = function(one) if one == button then seen = seen + 1 end; return refresh(one) end
	client:padDevice("Shapes")
	equal(seen, 1)
	noErrors(client)
end)

-- The game mixes its functions in at login, and those for a pet with every pet anew. A hook on the old ones is lost.
test("the class button follows what can be used, also with another pet", function()
	local T, client, unit = start({ pad = { class = "Right" } })
	local button = unit.RightClassAction
	local wanted = T.Bars.Options.colors.unusable
	client.combat = true
	for round = 1, 3 do
		client:padClass("Right", { pet = true, flyout = false, usable = false })
		near(button.icon:GetVertexColor(), wanted[1], 1e-6, "round " .. round)
		client:padClassUsable("Right", true)
		equal(button.icon:GetVertexColor(), 1, "round " .. round)
		client:padClassUsable("Right", false)
		near(button.icon:GetVertexColor(), wanted[1], 1e-6, "alone, round " .. round)
		equal(T.Pad.Look(button).use, "unusable")
	end
	client:padClass("Right", { pet = true, flyout = false, usable = true, inRange = false })
	equal(T.Pad.Look(button).far:IsShown(), true)
	noErrors(client)
end)

test("what a pet casts on its own has our color, also after a press", function()
	local T, client, unit = start({ pad = { class = "Right" } })
	client:padClass("Right", { pet = "on", flyout = false })
	local button = unit.RightClassAction
	for _ = 1, 2 do
		same(T, button.AutoCastOverlay.Corners, "pictureRing")
		same(T, button.AutoCastOverlay.Shine, "pictureRing")
		client:padPress(button, true)
		client:padPress(button, false)
	end
	noErrors(client)
end)

test("the arrow for a wheel is ours, yellow, and keeps its place and its turn", function()
	local T, client, unit = start({ pad = { class = "Left" } })
	for _, button in ipairs({ unit.LeftClassAction, client:padBar("leftBar").Left.ActionButton1 }) do
		client:padFlyout(button, true)
		local arrow = button.Arrow
		local place = { arrow:GetPoint(1) }
		local function check(turn)
			equal(arrow:IsShown(), true)
			equal(arrow:GetTexture():find("TonalUI.*Flyout%-%d+") ~= nil, true, tostring(arrow:GetTexture()))
			same(T, arrow, "nightYellow")
			equal(arrow:GetRotation(), turn)
			-- All of our file, and not the part that an atlas of the game left.
			equal(table.concat({ arrow:GetTexCoord() }, " "), "0 1 0 1")
		end
		check(0)
		client:padPress(button, true); check(0)
		client:padPress(button, false); check(0)
		equal(place[5], 4)
		client:padFlyout(button, true, 1.5)
		check(-1.5)
		client:padPress(button, true); check(-1.5)
		client:padPress(button, false); check(-1.5)
		client:padFlyout(button, false)
		equal(arrow:IsShown(), false)
	end
	noErrors(client)
end)

test("the mark that clears a target marker stays, as a sign of ours", function()
	local T, client = start({ pad = { marker = "last" } })
	client.combat = true
	client:padTarget("friendly")
	-- The upper face button (GP/TargetActionBars/FriendlyTargetingActionBar.lua, SetUpFaceTop).
	for _, called in ipairs({ "friendlyTargetingBar", "hostileTargetingBar" }) do
		local clears = T.Pad.Look(client:padBar(called).Right.ActionButton2).clears
		equal(clears:IsShown(), true, called)
		equal(clears.words.icon, "close")
		equal(T.Pad.Look(client:padBar(called).Right.ActionButton1).clears, nil, "a portrait has none")
	end
	local inspect = T.Pad.Look(client:padBar("topBar").Right.ActionButton2).clears
	equal(inspect:IsShown(), true)
	client:padTarget(nil)
	equal(inspect:IsShown(), false, "let go")
	bare(client)
	noErrors(client)
end)

test("the mark follows the marker, also after the sides were swapped", function()
	local T, client = start()
	local bar = client:padBar("hostileTargetingBar")
	local function clears(side) return T.Pad.Look(bar[side].ActionButton2).clears:IsShown() end
	equal(clears("Right"), false)
	client:padMarker("last")
	equal(clears("Right"), true)
	equal(clears("Left"), false)
	client:padSwap()
	equal(clears("Left"), true)
	equal(clears("Right"), false)
	client:padMarker(nil)
	equal(clears("Left"), false)
	bare(client)
	noErrors(client)
end)

test("the mark works too when the game hides the marker of a target from addons", function()
	local T, client = start()
	client.combat = true
	client:padTarget("friendly")
	for _, called in ipairs({ "friendlyTargetingBar", "topBar" }) do
		local sign = T.Pad.Look(client:padBar(called).Right.ActionButton2).clears
		for _, step in ipairs({ { "last, hidden", true }, { "hidden", false }, { "last", true }, { nil, false } }) do
			client:padMarker(step[1])
			equal(sign:IsShown() and sign:GetAlpha() > 0, step[2], called .. " " .. tostring(step[1]))
		end
	end
	noErrors(client)
end)

test("a fixed button shows our sign only while the game has no picture for it", function()
	local T, client = start()
	client.combat = true
	local where = {
		pet = client:padBar("friendlyTargetingBar").Right.ActionButton1, focus = client:padBar("shortcutsBar").Right.ActionButton4,
		party = client:padBar("friendlyTargetingBar").Left.ActionButton2, ranged = client:padBar("hostileTargetingBar").Right.ActionButton1,
	}
	for kind, button in pairs(where) do
		local glyph = T.Pad.Look(button).glyph
		equal(glyph:IsShown(), true, kind .. " at first")
		for _, there in ipairs({ true, false, true, false }) do
			client:padUnit(kind, there)
			equal(glyph:IsShown(), not there, kind)
		end
	end
	noErrors(client)
end)

test("the frame of the rotation helper is off, whether it was there before us or not", function()
	local _, client = start({ before = function(_, client) client:padAssisted(client:padBar("topBar").Left.ActionButton1, true) end })
	bare(client, "before")
	client.combat = true
	client:padAssisted(client:padBar("leftBar").Left.ActionButton1, true)
	bare(client, "later")
	noErrors(client)
end)

local function legendOf(options)
	options = options or {}
	options.pad = options.pad or {}
	options.pad.legend = true
	local T, client = start(options)
	return T, client, client.env.GamepadPersistentInputLegend
end
local function entry(legend, called, text)
	for i = 2, #legend.groups[called] do
		local f = legend.groups[called][i]
		if f.ControlDescText.FontString:GetText():find(text, 1, true) then return f, ours(f, "sign") end
	end
	error("no such hint: " .. text)
end

test("the box with hints is a card with signs like those on the buttons", function()
	local T, client, legend = legendOf()
	for _, called in ipairs({ "GAMEPLAY", "FRIENDLY_TARGETING", "MODIFIER", "MENU" }) do
		client:padLegend(called)
		bare(client, called)
		for i = 2, #legend.groups[called] do
			local f = legend.groups[called][i]
			local sign, text = ours(f, "sign"), f.ControlDescText.FontString
			same(T, text, "onNight")
			equal(sign:GetHeight(), T.dpEven(14))
			equal(sign:IsVisible(), true)
			equal(select(3, sign:rect()) + T.dp(8) <= text:rect() * T.Bars.Scaled(f) + 0.01, true, called .. ": room before " .. text:GetText())
		end
	end
	equal(select(2, entry(legend, "GAMEPLAY", "Friendly")).words:GetText(), "LB")
	equal(select(2, entry(legend, "GAMEPLAY", "Ping")).words:GetText(), "R3")
	equal(select(2, entry(legend, "MODIFIER", "Shortcuts")).words:GetText(), "LB + RB")
	equal(select(2, entry(legend, "MODIFIER", "Next page")).words.icon, "arrow_forward")
	equal(select(2, entry(legend, "MODIFIER", "Open bags")).words.icon, "B")
	client:padDevice("Shapes")
	equal(select(2, entry(legend, "GAMEPLAY", "Friendly")).words:GetText(), "L1")
	equal(select(2, entry(legend, "MODIFIER", "Open bags")).words.icon, "circle")
	noErrors(client)
end)

test("a hint follows a swapped key and dims when it cannot be used", function()
	local _, client, legend = legendOf()
	client.combat = true
	local T = client.ns
	local f, sign = entry(legend, "FRIENDLY_TARGETING", "Target pet")
	equal(sign.words.icon, "X")
	client:padHint(f, "SetPromptInputIconKey", 1, "PADDLEFT")
	equal(sign.words.icon, "arrow_back")
	client:padHint(f, "EnableOrDisablePrompt", false)
	near(sign.words:GetAlpha(), T.Controls.DisabledContent, 1e-6)
	near(f.ControlDescText:GetAlpha(), T.Controls.DisabledContent, 1e-6)
	client:padHint(f, "EnableOrDisablePrompt", true)
	equal(sign.words:GetAlpha(), 1)
	equal(f.ControlDescText:GetAlpha(), 1)
	noErrors(client)
end)

test("the words of the hints make room when a sign gets wider", function()
	-- On this controller LB is only an L, so all signs of the group are discs.
	local T, client, legend = legendOf({ pad = { icons = "Reverse" } })
	local group, scaled = legend.groups.FRIENDLY_TARGETING, T.Bars.Scaled(legend)
	local function room(what)
		for i = 2, #group do
			equal(select(3, ours(group[i]):rect()) + T.dp(8) <= group[i].ControlDescText.FontString:rect() * scaled + 0.01, true, what .. " " .. i)
		end
	end
	room("discs")
	client:padHint(group[4], "SetPromptInputIconKey", 1, "PADLSTICK")
	equal(ours(group[4]):GetWidth() > ours(group[4]):GetHeight(), true)
	room("swapped")
	client:padHint(group[4], "SetPromptInputIconKey", 1, "PADDLEFT")
	room("back again")
	client:padDevice("Generic")
	equal(ours(group[2]):GetWidth() > ours(group[2]):GetHeight(), true)
	room("another controller")
	noErrors(client)
end)

test("a hint that could not be used before us is dimmed from the start", function()
	local T, client, legend = legendOf({ before = function(env, client)
		client:padHint(env.GamepadPersistentInputLegend.groups.FRIENDLY_TARGETING[9], "DisablePrompt")
	end })
	near(ours(legend.groups.FRIENDLY_TARGETING[9]).words:GetAlpha(), T.Controls.DisabledContent, 1e-6)
	noErrors(client)
end)

test("the letters have the colors of the controller where the player wants them", function()
	local T, client, legend = legendOf()
	local _, sign = entry(legend, "MODIFIER", "Open bags")
	same(T, sign.words, "onNight")
	T.Settings.Set("pad.colors", true)
	same(T, sign.words, T.Pad.SignRole("B"))
	client:padDevice("Shapes")
	same(T, sign.words, T.Pad.SignRole("circle"))
	same(T, T.Pad.Tag("left").words, "onNight")
	noErrors(client)
end)

test("the color of the letters changes at once in a fight, on buttons and signs", function()
	local T, client, legend = legendOf()
	local _, sign = entry(legend, "MODIFIER", "Open bags")
	local looks = {}
	for _, called in ipairs({ "topBar", "leftBar", "rightBar" }) do looks[#looks + 1] = T.Pad.Look(client:padBar(called).Right.ActionButton3) end
	local function check(on)
		same(T, sign.words, on and "nightRed" or "onNight")
		for _, look in ipairs(looks) do
			same(T, look.glyph, on and "nightRed" or "onNightVariant")
			same(T, look.sign.words, on and "nightRed" or "onNight")
		end
	end
	check(false)
	client.combat = true
	for _, on in ipairs({ true, false, true }) do
		T.Settings.Set("pad.colors", on)
		check(on)
		client:trigger("left"); client:trigger(nil)
		check(on)
	end
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	check(true)
	noErrors(client)
end)

-- The left end of a sign in pixels. The stand-in leaves the scale out of places, so its middle is still in units.
local function leftOf(sign, scaled)
	local l, _, r = sign:rect()
	return (l + r) / 2 * scaled - sign:GetWidth() / 2
end

test("the words of a hint end in dots before the next column and the edge of the card", function()
	for _, scale in ipairs({ 0.9, 1, 1.4 }) do
		local T, client, legend = legendOf({ pad = { scale = scale } })
		local scaled = T.Bars.Scaled(legend)
		local long = "A very long hint that no column of the game has room for, in no language"
		for _, called in ipairs({ "GAMEPLAY", "FRIENDLY_TARGETING", "MODIFIER", "MENU" }) do
			local group = legend.groups[called]
			local starts, cut = {}, 0
			for i = 2, #group do
				local text, sign = group[i].ControlDescText.FontString, ours(group[i], "sign")
				local x = select(4, group[i]:GetPoint(1))
				-- Single signs of a column have their words on one line.
				if #sign.icons == 1 then
					starts[x] = starts[x] or text:rect()
					near(text:rect(), starts[x], 1e-6, called .. " " .. i)
				end
				if text:GetStringWidth() <= sign.room then equal(text.width or 0, 0, "a short text keeps no width") else cut = cut + 1 end
			end
			for i = 2, #group do client:padHint(group[i], "SetPromptText", long) end
			client.combat = true
			for i = 2, #group do
				local text, x = group[i].ControlDescText.FontString, select(4, group[i]:GetPoint(1))
				local right, most = select(3, text:rect()) * scaled, select(3, group[1]:rect()) * scaled - T.dp(12)
				equal(text.noWrap, true)
				for k = 2, #group do
					if select(4, group[k]:GetPoint(1)) > x then most = math.min(most, leftOf(ours(group[k], "sign"), scaled) - T.dp(8)) end
				end
				local marker = group[i].MarkerDisplayTexture
				if marker then right = select(3, marker:rect()) * scaled end
				near(right, most, 0.01, called .. " " .. i)
			end
			client:padHint(group[2], "SetPromptText", "Short")
			equal(group[2].ControlDescText.FontString.width or 0, 0)
			client.combat = false
		end
		noErrors(client)
	end
end)

test("the line under a heading is one line at the height of the game's own", function()
	for _, scale in ipairs({ 0.9, 1, 1.4 }) do
		local T, client, legend = legendOf({ pad = { scale = scale } })
		local scaled, lines = T.Bars.Scaled(legend), 0
		for _, group in pairs(legend.groups) do
			local card
			for _, child in ipairs({ group[1]:GetChildren() }) do if child.columns then card = child end end
			if card.line then
				lines = lines + 1
				for point in pairs(card.line.points) do equal(point:sub(1, 3), "TOP", "two edges would give it a height") end
				equal(card.line:GetHeight(), T.dp(1))
				local l, _, r, t = card.line:rect()
				local cl, _, cr, ct = card:rect()
				local _, low, _, high = group[1].HeaderTrim:rect()
				near(ct * scaled + t - ct, (low + high) / 2 * scaled, 1)
				-- Under the widest sign of the first column, and as far from the right.
				local least = math.huge
				for i = 2, #group do
					local sign = ours(group[i], "sign")
					if #sign.icons == 1 and select(4, group[i]:GetPoint(1)) == 20 then least = math.min(least, leftOf(sign, scaled)) end
				end
				near(cl * scaled + l - cl, least, 1)
				near(cr - r, l - cl, 1e-6)
			end
		end
		equal(lines, 2)
		noErrors(client)
	end
end)

test("a sign that comes back from another cluster is not put out by that one", function()
	local T, client = start()
	client:padOverride(true)
	client:trigger("left")
	client:padOverride(false)
	client:trigger(nil); client:trigger("left")
	equal(T.Pad.Tag("left").lit, true)
	local other = client:padBar("possessBar")
	equal(other.modifierIcon ~= nil, true, "the game leaves it there")
	T.Pad.Light(other, false)
	equal(T.Pad.Tag("left").lit, true)
	client:padSetting("highlight", false); client:padSetting("highlight", true)
	equal(T.Pad.Tag("left").lit, true)
	noErrors(client)
end)

test("discs and signs keep their distance at every scale of the interface", function()
	-- Pixels of one unit, on a screen 1080 high with the interface at 0.64, 0.71 and 1.
	for scale, lower in pairs({ [0.9] = 3, [1] = 2, [1.4] = 0 }) do
		local T, client, unit = start({ pad = { class = "Left", scale = scale } })
		local sign = ours(unit.LeftInputPrompt, "sign")
		equal(select(5, sign:GetPoint(1)), -lower, "class at " .. scale)
		for i, slot in ipairs(unit.PageTracker.slots) do
			local size = ours(slot, "page"):GetWidth()
			equal(size % 2, 0)
			equal(size <= T.dpEven(24) and size <= 24 * T.Bars.Scaled(slot) + 1, true, "disc " .. i)
		end
		noErrors(client)
	end
end)

test("the box with hints stays below the status bar and beside the map", function()
	local T, client, box = legendOf({ set = { ["status.on"] = false } })
	local function top() return box:GetTop() * T.Bars.Scaled(box) end
	-- Without a status bar it stays where the game has it.
	near(select(5, box:GetPoint(1)), -5, 1e-6)
	equal(T.Shell.Top(), 0)
	T.Shell.TurnOn("status")
	client.combat = true
	T.Fire("PlacesChanged")
	near(select(5, box:GetPoint(1)), -5, 1e-6, "not in combat")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(T.Shell.Top() > 0, true)
	equal(top() <= T.HUD.Root:GetHeight() - T.Shell.Top(), true)
	-- A map so large that it reaches over the box.
	local reach = T.Shell.MapReach
	T.Shell.MapReach = function() return T.HUD.Root:GetWidth() - 100, 300 end
	T.Fire("HudChanged")
	equal(top() <= T.HUD.Root:GetHeight() - 300, true)
	T.Shell.MapReach = reach
	T.Fire("SizeChanged")
	near(top(), T.HUD.Root:GetHeight() - T.Shell.Top() - T.dp(T.Shell.MARGIN), 1)
	noErrors(client)
end)

test("the parts wait for the end of combat and then come without an error", function()
	-- Reloaded in a fight, or a fight that begins before the settings of the game are there.
	for _, reloaded in ipairs({ true, false }) do
		local client = Fake.new({ gamepad = true, pad = { class = "Left", legend = true, late = true } })
		local T = client:loadAll()
		client.combat = reloaded
		client:event("PLAYER_LOGIN")
		client.combat = true
		client:settle()
		client:padLoaded()
		client:settle()
		client:trigger("left")
		equal(T.Pad.Tag("left"), nil)
		equal(T.Pad.Look(client.env.GamepadMainActionBarFrame.PageUnit.LeftClassAction), nil)
		equal(#client:padArt("around") > 0, true)
		client.combat = false
		client:event("PLAYER_REGEN_ENABLED")
		client:update(0.01)
		equal(lit(T), "L--")
		bare(client)
		client:padLegend("GAMEPLAY")
		bare(client, "with hints")
		noErrors(client)
	end
end)

test("switched off nothing changes and nothing is hooked", function()
	local function off(env) env.InputUtil.IsGamepadUIEnabled = function() return false end end
	for name, options in pairs({ option = { set = { ["pad.on"] = false } }, mouse = { before = off } }) do
		options.pad = { class = "Left", legend = true, marker = "last" }
		local before, hooks, was = options.before, 0, nil
		options.before = function(env, client)
			if before then before(env) end
			was = table.concat(client:padArt("around"), " ")
			local hook = env.hooksecurefunc
			env.hooksecurefunc = function(object, ...)
				local top = object
				while type(top) == "table" and top.GetParent and top ~= env.GamepadMainActionBarFrame and top ~= env.GamepadPersistentInputLegend do top = top:GetParent() end
				if top and (top == env.GamepadMainActionBarFrame or top == env.GamepadPersistentInputLegend) then hooks = hooks + 1 end
				return hook(object, ...)
			end
		end
		local T, client = start(options)
		equal(hooks, 0, name)
		equal(#was > 0, true)
		client:trigger("left")
		client:trigger(nil)
		client:padTarget("friendly")
		client:padTarget(nil)
		equal(T.Pad.Tag("left"), nil)
		equal(#client:padArt("around") > 0, true)
		noErrors(client)
	end
end)

-- As in test_pad.lua: counts what our hooks make, and nothing of the stand-in.
test("triggers, LB and RB make no garbage", function()
	local depth, before, made, runs, on = 0, 0, 0, 0, false
	local T, client, unit = start({ pad = { class = "Left" }, before = function(env)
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
	local function turn()
		client:trigger("left"); client:trigger("right"); client:trigger("both"); client:trigger(nil)
		client:padTarget("friendly"); client:padTarget("both"); client:padTarget("hostile"); client:padTarget(nil)
		client:padPage(2); client:padPage(1)
		client:padPress(unit.LeftClassAction, true); client:padPress(unit.LeftClassAction, false)
		for _, kind in ipairs({ "pet", "focus", "party", "ranged" }) do client:padUnit(kind, true); client:padUnit(kind, false) end
	end
	turn(); turn()
	local widths = {}
	T.Pad.Each(function(button) widths[button] = { small = button:GetWidth() } end)
	for _, which in ipairs({ "left", "right", "both", "none" }) do
		client:trigger(which ~= "none" and which or nil)
		T.Pad.Each(function(button) if not button:IsCollapsed() then widths[button].large = button:GetWidth() end end)
	end
	widths[unit.LeftClassAction] = { large = 38, small = 38 }
	local function nothing() end
	for _, widget in ipairs(client.widgets) do
		for _, key in ipairs({ "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight", "SetScale", "SetAlpha", "SetTexture", "SetAtlas", "SetColorTexture", "SetTextureSliceMargins", "SetTexCoord",
			"SetRotation", "SetBlendMode", "SetVertexColor", "SetTextColor", "SetFont", "SetFontHeight", "SetText", "SetJustifyH", "SetDrawSwipe", "SetSwipeTexture", "SetSwipeColor", "SetDrawEdge", "SetDrawBling" }) do
			if widget[key] then rawset(widget, key, nothing) end
		end
		for _, key in ipairs({ "GetStringWidth", "GetUnboundedStringWidth" }) do
			if widget[key] then rawset(widget, key, function() return 10 end) end
		end
	end
	for button, width in pairs(widths) do
		rawset(T.Pad.Look(button).far, "SetShown", nothing)
		rawset(button.RangeIndicator, "GetVertexColor", function() return 1, 0.1, 0.1 end)
		rawset(button, "GetWidth", function(self) return self.collapsed and width.small or width.large or width.small end)
	end
	local compiled = jit and jit.status()
	if compiled then jit.off(); jit.flush() end
	turn(); turn()
	collectgarbage("collect")
	collectgarbage("stop")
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
	equal(runs > 200, true, "hooks that ran: " .. runs)
	equal(least * 1024, 0, "bytes")
	noErrors(client)
end)
