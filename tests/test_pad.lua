-- The game's controller bars: first the stand-in for them (tests/fake_gamepad.lua), which has to be as strict as the game, then our look on it (Bars/Pad.lua).
local Fake = require("fake")

local ORDER = { "topBar", "leftBar", "rightBar", "bottomBar" }
local BARS = { "topBar", "leftBar", "rightBar", "bottomBar", "possessBar", "stanceBar", "friendlyTargetingBar", "hostileTargetingBar", "shortcutsBar" }

-- What this file does itself counts as done by an addon.
local function fails(fn, words)
	local ok, err = pcall(fn)
	equal(ok, false, "allowed: " .. words)
	equal(tostring(err):find(words, 1, true) ~= nil, true, "wrong error: " .. tostring(err))
end

local function noErrors(client)
	equal(#client.errors, 0, tostring(client.errors[1]))
end

-- Where the middle of a button lies, seen from the middle of its cluster.
local function middle(button, bar)
	local x, y = button:GetCenter()
	local barX, barY = bar:GetCenter()
	return x - barX, y - barY
end

test("the stand-in grows and shrinks clusters as the game does", function()
	local client = Fake.new({ gamepad = true })
	local left = client:padBar("leftBar")
	equal(left.Left.ActionButton1:GetWidth(), 32)
	equal(left.Right.ActionButton1:GetWidth(), 30)
	client:trigger("left")
	equal(left.Left.ActionButton1:GetWidth(), 40)
	equal(left.Right.ActionButton1:GetWidth(), 38)
	client:padPress(left.Left.ActionButton1, true)
	equal(left.Left.ActionButton1:GetWidth(), 40)
	client:trigger(nil)
	client:padPress(left.Left.ActionButton1, true)
	equal(left.Left.ActionButton1:GetWidth(), 28)
end)

test("the stand-in puts the game's art back on every trigger", function()
	local client = Fake.new({ gamepad = true })
	local button = client:padBar("leftBar").Left.ActionButton1
	button:GetNormalTexture():SetTexture(nil)
	client:trigger("left")
	equal(button:GetNormalTexture():GetAtlas() ~= nil, true)
end)

test("without a controller the stand-in has no controller bars", function()
	local client = Fake.new()
	equal(client.env.GamepadMainActionBarFrame, nil)
	equal(client.trigger, nil)
end)

test("there are nine clusters with 72 buttons, and the triggers choose the active one", function()
	local client = Fake.new({ gamepad = true })
	local count = 0
	for _, name in ipairs(BARS) do count = count + #client:padBar(name).actionButtons end
	equal(count, 72)
	fails(function() client:padBar("middleBar") end, "middleBar")
	for which, name in pairs({ left = "leftBar", right = "rightBar", both = "bottomBar", none = "topBar" }) do
		client:trigger(which ~= "none" and which or nil)
		for _, other in ipairs(ORDER) do
			local bar = client:padBar(other)
			equal(bar.Left.ActionButton1:GetWidth(), other == name and 40 or 32, which .. " " .. other)
			equal(bar:GetWidth(), other == name and 266 or 208)
			equal(bar.BackgroundFocus:IsShown(), other == name)
		end
	end
	fails(function() client:trigger("up") end, "up")
end)

test("the buttons stand where the game puts them, and a pressed one two lower", function()
	local client = Fake.new({ gamepad = true })
	local bar = client:padBar("rightBar")
	local small = { Left = { { -92, 0 }, { -58, 17 }, { -24, 0 }, { -58, -17 } }, Right = { { 25, 0 }, { 55, 18 }, { 85, 0 }, { 55, -18 } } }
	local large = { Left = { { -119, 0 }, { -75, 23 }, { -31, 0 }, { -75, -23 } }, Right = { { 32, 0 }, { 70, 23 }, { 108, 0 }, { 70, -23 } } }
	local function check(places)
		for side, list in pairs(places) do
			for i, place in ipairs(list) do
				local x, y = middle(bar[side]["ActionButton" .. i], bar)
				near(x, place[1], 0.01, side .. i)
				near(y, place[2], 0.01, side .. i)
			end
		end
	end
	check(small)
	local button = bar.Right.ActionButton2
	client:padPress(button, true)
	near(select(2, middle(button, bar)), 16, 0.01)
	client:padPress(button, false)
	near(select(2, middle(button, bar)), 18, 0.01)
	equal(button:GetWidth(), 30)
	client:trigger("right")
	check(large)
	client:padPress(button, true)
	near(select(2, middle(button, bar)), 21, 0.01)
	client:padPress(button, false)
	client:trigger(nil)
	check(small)
end)

test("a button held while its cluster shrinks stays small until it is let go", function()
	local client = Fake.new({ gamepad = true })
	client:trigger("left")
	local button = client:padBar("leftBar").Left.ActionButton1
	client:padPress(button, true)
	client:trigger(nil)
	equal(button:GetWidth(), 28)
	equal(button:GetButtonState(), "NORMAL")
	client:padPress(button, false)
	equal(button:GetWidth(), 32)
end)

test("shape, size, growing and then the parts of the cluster: the order of the game", function()
	local client = Fake.new({ gamepad = true })
	local hook = client.env.hooksecurefunc
	local bar = client:padBar("leftBar")
	local round, square = bar.Right.ActionButton1, bar.Left.ActionButton1
	local seen = {}
	local function note(what, button)
		return function() seen[#seen + 1] = what .. " " .. button:GetWidth() end
	end
	hook(round, "UpdateEmptySlotBackgroundTexture", note("slot", round))
	hook(round, "SetShapeToCircle", note("circle", round))
	hook(round, "SetSize", note("size", round))
	hook(round, "Expand", note("expand", round))
	hook(round, "Collapse", note("collapse", round))
	hook(round.CheckedTexture, "SetPoint", note("checked", round))
	hook(round.ButtonIcon, "SetPoint", note("sign", round))
	hook(bar, "ExpandActionButtons", note("cluster", round))
	hook(bar, "CollapseActionButtons", note("cluster", round))
	client:trigger("left")
	equal(table.concat(seen, ", "), "slot 30, circle 30, size 38, expand 38, sign 38, checked 38, checked 38, cluster 38")
	seen = {}
	client:trigger(nil)
	-- The game does not bring the checked picture back in.
	equal(table.concat(seen, ", "), "slot 38, circle 38, size 30, collapse 30, sign 30, cluster 30")
	near(round.CheckedTexture:GetWidth(), 38, 0.01)
	seen = {}
	hook(square, "SetShapeToSquare", note("square", square))
	client:padPress(square, true)
	equal(table.concat(seen, ", "), "square 32")
end)

test("both shapes bring their own art", function()
	local client = Fake.new({ gamepad = true })
	local bar = client:padBar("leftBar")
	for side, shape in pairs({ Left = "square", Right = "circle" }) do
		local button, slot = bar[side].ActionButton1, "gamepad-actionbar-" .. shape .. "slot-border-"
		equal(button:GetNormalTexture():GetAtlas(), slot .. "normal")
		equal(button:GetPushedTexture():GetAtlas(), slot .. "pressed")
		equal(button:GetHighlightTexture():GetAtlas(), slot .. "hover")
		equal(button:GetCheckedTexture():GetAtlas(), slot .. "selected")
		equal(button.NormalTexture, button:GetNormalTexture())
		equal(button.CircleMask:IsShown(), side == "Right")
		equal(button.SquareMask:IsShown(), side == "Left")
		equal(button.IconMask:IsShown(), false)
		equal(button.CircleShadow:IsShown(), side == "Right")
		equal(button.SquareShadow:IsShown(), side == "Left")
	end
	client:trigger("left")
	equal(bar.Left.ActionButton1.SquareShadow:IsShown(), false)
	equal(bar.Left.ActionButton1.SquareShadowFocus:IsShown(), true)
	equal(bar.Right.ActionButton1.CircleShadowFocus:IsShown(), true)
end)

test("another controller changes the signs without a trigger", function()
	local client = Fake.new({ gamepad = true, pad = { icons = "Letters" } })
	local env, unit = client.env, client.env.GamepadMainActionBarFrame.PageUnit
	local bar = client:padBar("leftBar")
	local face, calls = bar.Right.ActionButton1, 0
	equal(face.SlotArt:GetAtlas(), "gamepad-actionbar-circleslot-xbox-x-normal")
	equal(face.ButtonIcon.NormalTexture:GetAtlas(), "gamepad-xbox1-buttonx-normal")
	env.InputDeviceIconSetManager:RegisterActiveInputDeviceIconSetUpdatedCallback(function() calls = calls + 1 end, {})
	-- The game keeps the first function, so a hook on this one never runs (spec 4.3).
	env.hooksecurefunc(face.ButtonIcon, "RefreshIconTextures", function() error("the game does not run this") end)
	for set, wanted in pairs({ Shapes = { "circleslot-ps-square", "gamepad-ps-buttonsquare-normal", "gamepad-ps-triggerl2-focus" },
		Reverse = { "circleslot-xbox-y", "gamepad-switch-128x-face-y-normal", "gamepad-switch-128x-zl-selected" } }) do
		client:padDevice(set)
		equal(env.InputDeviceIconSetManager:GetActiveInputDeviceIconSet(), set)
		equal(face.SlotArt:GetAtlas(), "gamepad-actionbar-" .. wanted[1] .. "-normal")
		equal(face.ButtonIcon.NormalTexture:GetAtlas(), wanted[2])
		equal(unit.LeftIcon.ActiveTexture:GetAtlas(), wanted[3])
		equal(bar.Left.ActionButton2.SlotArt:GetAtlas(), "gamepad-actionbar-squareslot-generic-dpadup-normal")
	end
	equal(calls, 2)
	client:padDevice(env.InputDeviceIconSetManager:GetActiveInputDeviceIconSet())
	equal(calls, 2, "the same controller again")
	fails(function() client:padDevice("Wheel") end, "Wheel")
end)

test("a page shows its own actions, and the fixed ones stay", function()
	local client = Fake.new({ gamepad = true })
	local button, jump = client:padBar("leftBar").Left.ActionButton1, client:padBar("topBar").Right.ActionButton4
	local first = button:GetID()
	client:padAction(button, { icon = "Icon3", macro = "Nova", count = 4 })
	equal(button.icon:IsShown(), true)
	equal(button.icon:GetTexture(), "Icon3")
	equal(button.Name:GetText(), "Nova")
	equal(button.Count:GetText(), "4")
	client:padPage(2)
	-- 32 places on a page, 4 of them fixed and without an action.
	equal(button:GetID(), first + 28)
	equal(button.icon:IsShown(), false)
	equal(button.Name:GetText(), "")
	client:padPage(1)
	equal(button.icon:IsShown(), true)
	equal(jump:GetID(), 0)
	equal(jump.SpecialActionIcon:IsShown(), true)
	equal(jump.SpecialActionIcon:GetAtlas(), "gamepad-ability-icon-jump")
	-- The page of a possessed creature cannot be chosen without one: the game goes on to the first.
	client:padPage(3)
	client:padPage(4)
	equal(client.env.GamepadMainActionBarFrame.PageUnit:GetCurrentPage(), 1)
end)

test("the state of an action shows on its button", function()
	local client = Fake.new({ gamepad = true })
	local button = client:padBar("leftBar").Right.ActionButton2
	local function color(action)
		client:padAction(button, action)
		return table.concat({ button.icon:GetVertexColor() }, " ", 1, 3)
	end
	equal(color({ icon = "Icon1" }), "1 1 1")
	equal(color({ icon = "Icon1", usable = false, noMana = true }), "0.5 0.5 1")
	equal(color({ icon = "Icon1", usable = false }), "0.4 0.4 0.4")
	client:padAction(button, { icon = "Icon1", current = true, cooldown = { start = 995, stop = 1009 }, range = false })
	equal(button:GetChecked(), true)
	equal(button.cooldown.running.stop, 1009)
	equal(button.RangeIndicator:IsShown(), true)
	equal(button.ButtonIcon.DisabledTexture:IsShown(), true)
	client:padAction(button, nil)
	equal(button:GetChecked(), false)
	equal(button.icon:IsShown(), false)
	equal(button.cooldown.running, nil)
end)

test("the options of Edit Mode count: compact, empty bars, signs, highlight and place", function()
	local client = Fake.new({ gamepad = true, pad = { compact = true } })
	for which, name in pairs({ left = "leftBar", both = "bottomBar" }) do
		client:trigger(which)
		for _, other in ipairs(ORDER) do equal(client:padBar(other):IsShown(), other == name, which .. " " .. other) end
	end
	near(client:padBar("leftBar"):GetCenter(), client:padBar("bottomBar"):GetCenter(), 0.01)

	client = Fake.new({ gamepad = true, pad = { empty = false } })
	local left = client:padBar("leftBar")
	equal(left:IsShown(), false)
	equal(client:padBar("topBar"):IsShown(), true, "the one with the fixed actions")
	client:padAction(left.Left.ActionButton1, { icon = "Icon1" })
	equal(left:IsShown(), true)

	client = Fake.new({ gamepad = true, pad = { prompts = true, highlight = false } })
	client:trigger("left")
	left = client:padBar("leftBar")
	equal(left.Left.ActionButton1.ButtonIcon:IsShown(), true)
	equal(left.BackgroundFocus:IsShown(), false)
	client:trigger(nil)
	equal(left.Left.ActionButton1.ButtonIcon:IsShown(), false)

	client = Fake.new({ gamepad = true })
	left = client:padBar("leftBar")
	client:trigger("left")
	equal(left.Left.ActionButton1.ButtonIcon:IsShown(), false)
	local frame = client.env.GamepadMainActionBarFrame
	equal(frame:GetBottom(), 110)
	near(frame:GetCenter(), client.width / 2, 0.01)
	client = Fake.new({ gamepad = true, pad = { x = -600, y = 40 } })
	equal(client.env.GamepadMainActionBarFrame:GetBottom(), 40)
	near(client.env.GamepadMainActionBarFrame:GetCenter(), client.width / 2 - 600, 0.01)
end)

test("in combat an addon may not move, size, show or change a button", function()
	local client = Fake.new({ gamepad = true })
	local bar = client:padBar("leftBar")
	local button = bar.Left.ActionButton1
	client.combat = true
	for name, change in pairs({
		SetSize = function() button:SetSize(10, 10) end, SetWidth = function() button:SetWidth(10) end, SetPoint = function() button:SetPoint("CENTER", 1, 1) end,
		ClearAllPoints = function() button:ClearAllPoints() end, SetScale = function() button:SetScale(2) end, Hide = function() button:Hide() end,
		Show = function() button:Show() end, SetShown = function() button:SetShown(false) end, SetParent = function() button:SetParent(client.env.UIParent) end,
		SetAttribute = function() button:SetAttribute("type", "spell") end, SetFrameLevel = function() button:SetFrameLevel(9) end, SetID = function() button:SetID(9) end,
	}) do fails(change, "blocked in combat: " .. name) end
	-- What a protected button hangs on is protected with it.
	fails(function() bar:Hide() end, "blocked in combat: Hide")
	fails(function() client.env.GamepadMainActionBarFrame:SetPoint("CENTER") end, "blocked in combat: SetPoint")
	-- Calling the game's own function does not help.
	fails(function() button:ApplyPressedStyle(true) end, "by an addon")
	equal(button:GetWidth(), 32)
	-- Pictures and texts are free, also in combat.
	button:GetNormalTexture():SetTexture(nil)
	button.icon:SetPoint("CENTER")
	button.HotKey:SetAlpha(0)
	button.SpellCastAnimFrame:SetAlpha(0)
	button:CreateTexture():SetAllPoints(button)
	client.combat = false
	button:SetSize(10, 10)
	button:SetAttribute("type", "spell")
	equal(button:GetWidth(), 10)
	equal(button:GetAttribute("type"), "spell")
end)

test("in combat the game itself may do all that, but no hook on it", function()
	local client = Fake.new({ gamepad = true })
	local env = client.env
	local button = client:padBar("leftBar").Left.ActionButton1
	client.combat = true
	client:trigger("left")
	client:padPress(button, true)
	client:padPress(button, false)
	client:padPage(2)
	client:padDevice("Shapes")
	equal(button:GetWidth(), 40)
	equal(client.combat, true)

	local fought, runs = nil, 0
	env.hooksecurefunc(button, "SetShapeToSquare", function(self)
		runs, fought = runs + 1, env.InCombatLockdown()
		self:GetNormalTexture():SetTexture(nil)
	end)
	client:trigger("both")
	equal(runs, 1)
	equal(fought, true, "a hook sees the fight")
	equal(button:GetNormalTexture():GetTexture(), nil)

	env.hooksecurefunc(button, "Expand", function(self) self:SetSize(50, 50) end)
	fails(function() client:trigger("left") end, "blocked in combat: SetSize")
	-- One that hands the call on and leaves nothing of itself behind.
	client = Fake.new({ gamepad = true })
	button = client:padBar("leftBar").Left.ActionButton1
	client.env.hooksecurefunc(button, "Expand", function(self) return self:Hide() end)
	client.combat = true
	fails(function() client:trigger("left") end, "blocked in combat: Hide")
end)

test("scripts and callbacks of an addon run under its own rules", function()
	local client = Fake.new({ gamepad = true, pad = { empty = false } })
	local env, bar = client.env, client:padBar("leftBar")
	env.InputDeviceIconSetManager:RegisterActiveInputDeviceIconSetUpdatedCallback(function(owner) return owner:Hide() end, bar)
	client.combat = true
	fails(function() client:padDevice("Shapes") end, "blocked in combat: Hide")
	bar:HookScript("OnShow", function(self) self:SetAlpha(1); self:SetScale(2) end)
	fails(function() client:padAction(bar.Left.ActionButton1, { icon = "Icon1" }) end, "blocked in combat: SetScale")
end)

test("a field written by an addon is a fault at any time", function()
	local client = Fake.new({ gamepad = true })
	local frame = client.env.GamepadMainActionBarFrame
	local button = client:padBar("leftBar").Left.ActionButton1
	for what, object in pairs({ button = button, icon = button.icon, cooldown = button.cooldown, sign = button.ButtonIcon, cluster = client:padBar("leftBar"),
		unit = frame.PageUnit, frame = frame, tag = frame.PageUnit.LeftIcon, tracker = frame.PageUnit.PageTracker }) do
		fails(function() object.tonal = true end, "written by an addon: tonal")
		equal(object.tonal, nil, what)
	end
	-- Also one that is there already, and one the game would write if an addon called it.
	fails(function() button.collapsed = true end, "written by an addon: collapsed")
	fails(function() button.icon = nil end, "written by an addon: icon")
	fails(function() button:Collapse() end, "written by an addon: collapsed")
	client.env.hooksecurefunc(button, "Expand", function(self) self.ours = true end)
	fails(function() client:trigger("left") end, "written by an addon: ours")
end)

test("the list of the game's art knows what is taken off and what comes back", function()
	local client = Fake.new({ gamepad = true })
	local function has(name, where)
		for _, one in ipairs(client:padArt(where)) do if one == name then return true end end
		return false
	end
	local button = client:padBar("leftBar").Left.ActionButton1
	local normal, shadow = "leftBar.Left.ActionButton1.NormalTexture", "leftBar.Left.ActionButton1.SquareShadow"
	equal(has(normal), true)
	equal(has(shadow), true)
	equal(has("leftBar.Left.ActionButton1.CircleShadow"), false, "hidden by the game")
	equal(has("leftBar.Left.ActionButton1.PushedTexture"), true, "one press away")
	equal(has("leftBar.BackgroundFocus"), false)
	equal(has("leftBar.Right.ActionButton1.cooldown"), true, "the round sweep")
	-- An icon is no art of the game's look.
	client:padAction(button, { icon = "Icon1" })
	equal(has("leftBar.Left.ActionButton1.icon"), false)
	button.NormalTexture:SetTexture("Interface\\AddOns\\TonalUI\\Media\\Shapes\\Any")
	button.SquareShadow:SetAlpha(0)
	equal(has(normal), false)
	equal(has(shadow), false)
	button.PushedTexture:SetColorTexture(1, 1, 1, 0.2)
	equal(has("leftBar.Left.ActionButton1.PushedTexture"), false)
	client:trigger("left")
	equal(has(normal), true)
	equal(has(shadow), false)
	equal(has("leftBar.Left.ActionButton1.SquareShadowFocus"), true)
	equal(has("leftBar.BackgroundFocus"), true)
	-- What stands around the clusters is asked for by itself.
	equal(has("PageUnit.LeftShoulderBackground"), false)
	equal(has("PageUnit.LeftShoulderBackground", "around"), true)
	equal(has("PageUnit.LeftIcon.ActiveTexture", "around"), true)
	equal(has("PageUnit.LeftIcon.NormalTexture", "around"), false)
end)

test("the parts around the clusters stand where they were measured", function()
	local client = Fake.new({ gamepad = true })
	local unit = client.env.GamepadMainActionBarFrame.PageUnit
	local x, y = unit:GetCenter()
	local function box(part, left, bottom, right, top)
		local l, b, r, t = part:rect()
		near(l - x, left, 0.01) near(b - y, bottom, 0.01) near(r - x, right, 0.01) near(t - y, top, 0.01)
	end
	-- Spec 4.4.
	box(unit.LeftShoulderBackground, -158, 100, -108, 145)
	box(unit.RightShoulderBackground, 108, 100, 158, 145)
	equal(select(2, unit.PageTracker:rect()) - y, 103)
	equal(unit.PageTracker:GetHeight(), 40)
	equal(unit.LeftShoulderIcon:GetAtlas(), "gamepad-targeting-friendly")
	equal(unit.RightShoulderIcon:GetAtlas(), "gamepad-targeting-hostile")
end)

test("the addon starts beside the controller bars without a word", function()
	local client = Fake.new({ gamepad = true })
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	client:trigger("left")
	client:trigger(nil)
	noErrors(client)
	equal(table.concat(client:padArt(), " "), "")
end)

-- ---------------------------------------------------------------------------
-- Places where the stand-in was kinder than the game
-- ---------------------------------------------------------------------------

local function lists(client, name, where)
	for _, one in ipairs(client:padArt(where)) do if one == name then return true end end
	return false
end

test("an opacity set in a hook does not outlast the game's animation", function()
	local client = Fake.new({ gamepad = true })
	local bar = client:padBar("leftBar")
	local square, round = bar.Left.ActionButton1.SquareShadowFocus, bar.Right.ActionButton1.CircleShadowFocus
	client.env.hooksecurefunc(bar, "ExpandActionButtons", function() square:SetAlpha(0); round:SetAlpha(0) end)
	client:trigger("left")
	equal(lists(client, "leftBar.Left.ActionButton1.SquareShadowFocus"), true, "still under way")
	client:update(0.1)
	near(square:GetAlpha(), 1 - 0.6 * 0.1 / 0.33, 0.001)
	client:update(0.3)
	near(square:GetAlpha(), 0.4, 0.001)
	near(round:GetAlpha(), 0.4, 0.001)
	equal(lists(client, "leftBar.Left.ActionButton1.SquareShadowFocus"), true)
	-- Without its picture it stays away.
	client:trigger(nil)
	square:SetTexture(nil)
	client:trigger("left")
	client:update(0.1)
	equal(lists(client, "leftBar.Left.ActionButton1.SquareShadowFocus"), false)
	-- Once it is over, an opacity holds until the cluster grows again.
	client:settle()
	round:SetAlpha(0)
	client:settle()
	equal(round:GetAlpha(), 0)
	client:padAction(bar.Left.ActionButton1, { icon = "Icon1" })
	client:settle()
	equal(round:GetAlpha(), 0, "grown already")
end)

test("the glows of a trigger come and go in the game's time", function()
	local client = Fake.new({ gamepad = true })
	local tag = client.env.GamepadMainActionBarFrame.PageUnit.LeftIcon
	-- The lower one comes when the cluster first shrinks, at the start, the upper one when it first grows.
	equal(tag.animatedGlowTop, nil)
	equal(tag.animatedGlowBottom:IsShown(), false)
	client:trigger("left")
	local top, bottom = tag.animatedGlowTop, tag.animatedGlowBottom
	equal(top:IsShown() and bottom:IsShown(), true)
	client:update(0.25)
	near(bottom.GlowBottomTexture:GetAlpha(), 0.45, 0.001)
	client:update(0.3)
	equal(top:IsShown(), false)
	equal(bottom:IsShown(), true)
	near(bottom.GlowBottomTexture:GetAlpha(), 0.2, 0.001)
	client:trigger(nil)
	client:update(0.2)
	equal(bottom:IsShown(), true, "fading")
	client:update(0.2)
	equal(bottom:IsShown(), false)
	-- Let go and pressed again while it still moves.
	client:trigger("left")
	client:update(0.1)
	client:trigger(nil)
	equal(top:IsShown(), false)
	client:update(0.1)
	client:trigger("left")
	equal(top:IsShown(), true)
	client:settle()
	near(bottom.GlowBottomTexture:GetAlpha(), 0.2, 0.001)

	client = Fake.new({ gamepad = true, pad = { highlight = false } })
	client:trigger("left")
	tag = client.env.GamepadMainActionBarFrame.PageUnit.LeftIcon
	equal(tag.animatedGlowTop:IsShown() or tag.animatedGlowBottom:IsShown(), false)
end)

test("masks add up, and one of the game left on shows", function()
	local client = Fake.new({ gamepad = true })
	local bar = client:padBar("leftBar")
	local round, square = bar.Right.ActionButton1, bar.Left.ActionButton1
	equal(round.icon.mask, round.CircleMask, "the one that cuts")
	equal(square.icon.mask, square.SquareMask)
	equal(round.icon:GetNumMaskTextures(), 3)
	equal(round.Flash:GetNumMaskTextures(), 2)
	equal(round.SpecialActionIcon:GetNumMaskTextures(), 2)
	local ours = round:CreateMaskTexture()
	round.icon:AddMaskTexture(ours)
	equal(round.icon:GetNumMaskTextures(), 4)
	equal(round.icon.mask, ours)
	round.icon:RemoveMaskTexture(ours)
	equal(round.icon.mask, round.CircleMask)
	round.icon:AddMaskTexture(ours)
	for _, name in ipairs({ "IconMask", "CircleMask", "SquareMask" }) do round.icon:RemoveMaskTexture(round[name]) end
	equal(round.icon:GetNumMaskTextures(), 1)
	equal(round.icon:GetMaskTexture(1), ours)
end)

test("a callback for another controller runs before the game's or after them", function()
	for _, order in ipairs({ "first", "last" }) do
		local client = Fake.new({ gamepad = true, pad = { callbacks = order ~= "first" and order or nil } })
		local art = client:padBar("leftBar").Right.ActionButton1.SlotArt
		client.env.InputDeviceIconSetManager:RegisterActiveInputDeviceIconSetUpdatedCallback(function() art:SetAtlas("ours") end, {})
		client:padDevice("Shapes")
		equal(art:GetAtlas(), order == "last" and "ours" or "gamepad-actionbar-circleslot-ps-square-normal", order)
	end
	fails(function() Fake.new({ gamepad = true, pad = { callbacks = "never" } }) end, "never")
end)

test("an owner has one callback, a second takes its place", function()
	local client = Fake.new({ gamepad = true })
	local manager, owner, seen = client.env.InputDeviceIconSetManager, {}, {}
	manager:RegisterActiveInputDeviceIconSetUpdatedCallback(function() seen[#seen + 1] = "one" end, owner)
	manager:RegisterActiveInputDeviceIconSetUpdatedCallback(function(self, more) seen[#seen + 1] = more; equal(self, owner) end, owner, "two")
	client:padDevice("Shapes")
	equal(table.concat(seen, " "), "two")
end)

test("a cast sets up its pictures through the function kept at loading", function()
	local client = Fake.new({ gamepad = true })
	local hook = client.env.hooksecurefunc
	local button = client:padBar("leftBar").Right.ActionButton1
	local cast, calls = button.SpellCastAnimFrame, 0
	hook(button, "SetupCastingAnim", function() error("the game does not run this") end)
	hook(cast, "SetupAnimAtlases", function() calls = calls + 1 end)
	cast.Fill.CastFill:SetTexture("ours")
	client.combat = true
	client:padCast(button, "cast")
	equal(calls, 1)
	equal(cast:IsShown(), true)
	equal(cast.Fill.CastFill:GetAtlas(), "gamepad-hud-actionbar-cast-fill")
	equal(cast.Fill.InnerGlowTexture:GetAtlas(), "gamepad-actionbar-circleslot-casting")
	equal(lists(client, "leftBar.Right.ActionButton1.SpellCastAnimFrame.Fill.CastFill"), true)
	client:padCast(button, "channel")
	equal(calls, 2)
	equal(cast.Fill.CastFill:GetAtlas(), "gamepad-hud-actionbar-channel-fill")
	fails(function() client:padCast(button, "sing") end, "sing")
end)

test("the end of a cast makes the sweep black again", function()
	local client = Fake.new({ gamepad = true })
	local button = client:padBar("leftBar").Right.ActionButton1
	local sweep, cast = button.cooldown, button.SpellCastAnimFrame
	sweep:SetSwipeTexture("ours", 0.5, 0.6, 0.7, 0.8)
	client:padCast(button, "cast")
	equal(sweep.swipeAlpha, 0, "hidden while casting")
	client:padCast(button, nil)
	equal(cast.EndBurst:IsShown(), true)
	client:update(0.3)
	equal(cast:IsShown(), true)
	client:update(0.3)
	equal(cast:IsShown(), false)
	equal(table.concat(sweep.swipeColor, " ") .. " " .. sweep.swipeAlpha, "0 0 0 1")
	equal(sweep.swipe, "ours")
end)

test("a class button puts its art back on each press", function()
	local client = Fake.new({ gamepad = true })
	local unit = client.env.GamepadMainActionBarFrame.PageUnit
	local button, shaped = unit.LeftClassAction, 0
	near(button.CheckedTexture:GetWidth(), 46, 0.01)
	near(button.CircleShadow:GetWidth(), 46, 0.01)
	client.env.hooksecurefunc(button, "SetShapeToCircle", function() shaped = shaped + 1 end)
	button.NormalTexture:SetTexture(nil)
	local _, before = button:GetCenter()
	client:padPress(button, true)
	equal(shaped, 1)
	equal(button.NormalTexture:GetAtlas(), "gamepad-actionbar-circleslot-border-normal")
	equal(button:GetWidth(), 38)
	near(select(2, button:GetCenter()), before - 2, 0.01)
	client:padPress(button, false)
	equal(shaped, 2)
	near(select(2, button:GetCenter()), before, 0.01)
end)

-- The game's own functions, Blizzard_GamepadActionBars/Camelot/PetActionFlyout.lua:132-173.
local function petButton(client, state)
	-- A plain one: the stand-in's own button refuses every field from an addon, and this fault needs one.
	local button = client.env.CreateFrame("Button")
	client.env.GamepadMainActionBarFrame = { PageUnit = { LeftClassAction = button } }
	button.Flash = button:CreateTexture()
	button.Flash:Hide()
	function button:UpdateFlash() self:SetFlashing(self:IsShown() and state.attacks) end
	function button:SetFlashing(enabled)
		local function toggle(shown)
			if shown == nil then shown = not self.Flash:IsShown() end
			self.popup.AttackButton.Flash:SetShown(shown)
			self.Flash:SetShown(shown)
		end
		if enabled then
			if not self.flashTicker then
				self.flashTicker = client.env.C_Timer.NewTicker(client.env.ATTACK_BUTTON_FLASH_TIME, function() toggle() end)
				toggle(true)
			end
		elseif self.flashTicker then
			self.flashTicker:Cancel()
			self.flashTicker = nil
			toggle(false)
		end
	end
	return button
end

test("an attacking pet flashes without an error before its wheel was open, and with the wheel after", function()
	local client = Fake.new({ class = "HUNTER" })
	client.env.ATTACK_BUTTON_FLASH_TIME = 0.4
	client:loadAll()
	local state = { attacks = true }
	local button = petButton(client, state)
	button.popup = nil
	equal(pcall(button.UpdateFlash, button), false, "the game's fault is there")
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	equal(button.Flash:IsShown(), true)
	client:update(0.45)
	equal(button.Flash:IsShown(), false)
	local attack = button:CreateTexture()
	button.popup = { AttackButton = { Flash = attack } }
	attack:Hide()
	client:update(0.45)
	equal(button.Flash:IsShown(), true)
	equal(attack:IsShown(), true, "both together")
	button.popup = nil
	state.attacks = false
	button:UpdateFlash()
	equal(button.Flash:IsShown(), false)
	equal(button.flashTicker, nil)
	noErrors(client)
end)

test("the black ground of the fixed buttons is the game's art", function()
	local client = Fake.new({ gamepad = true })
	for i = 1, 4 do equal(lists(client, "topBar.Right.ActionButton" .. i .. ".(ground)"), true, "button " .. i) end
	local button = client:padBar("topBar").Right.ActionButton1
	local ground
	for _, part in ipairs({ button:GetRegions() }) do if part.texture == "Color" then ground = part end end
	equal(ground.mask, button.CircleMask)
	equal(select(1, ground:GetDrawLayer()), "BACKGROUND")
	local name = "topBar.Right.ActionButton1.(ground)"
	ground:SetAlpha(0)
	equal(lists(client, name), false)
	ground:SetAlpha(1)
	equal(lists(client, name), true)
	ground:SetColorTexture(0.1, 0.2, 0.3, 1)
	equal(lists(client, name), false)
end)

test("every state the game shows can be asked for and is counted", function()
	local client = Fake.new({ gamepad = true })
	local button, at = client:padBar("leftBar").Left.ActionButton1, "leftBar.Left.ActionButton1."
	for part, action in pairs({ Border = { equipped = true }, SpellHighlightTexture = { marked = true }, NewActionTexture = { fresh = true }, LevelLinkLockIcon = { locked = true },
		["AutoCastOverlay.Corners"] = { pet = true }, ["AutoCastOverlay.Shine"] = { pet = "on" }, lossOfControlCooldown = { control = { start = 995, stop = 1009 } } }) do
		equal(lists(client, at .. part), false, part)
		action.icon = "Icon1"
		client:padAction(button, action)
		equal(lists(client, at .. part), true, part)
		client:padAction(button, nil)
		equal(lists(client, at .. part), false, part)
	end
	client:padAim(button, true)
	equal(lists(client, at .. "TargetReticleAnimFrame.Base") and lists(client, at .. "TargetReticleAnimFrame.Highlight"), true)
	client:padAim(button, false)
	equal(lists(client, at .. "TargetReticleAnimFrame.Base"), false)
	client:padCast(button, "cast")
	client:padCast(button, "interrupt")
	equal(button.SpellCastAnimFrame:IsShown(), false)
	equal(lists(client, at .. "InterruptDisplay.Base.Base") and lists(client, at .. "InterruptDisplay.Highlight.HighlightTexture"), true)
	client:update(1.1)
	equal(button.InterruptDisplay:IsShown(), true)
	client:update(0.2)
	equal(button.InterruptDisplay:IsShown(), false)
	-- The mark of a spell pulses, so an opacity does not take it away.
	client:padAction(button, { icon = "Icon1", marked = true })
	button.SpellHighlightTexture:SetAlpha(0)
	client:update(0.35)
	near(button.SpellHighlightTexture:GetAlpha(), 1, 0.001)
	button.SpellHighlightTexture:SetTexture(nil)
	equal(lists(client, at .. "SpellHighlightTexture"), false)
end)

test("sweeps and effects lie on the level of their button, sweeps hang on the icon", function()
	local client = Fake.new({ gamepad = true })
	local button = client:padBar("leftBar").Left.ActionButton1
	local function check()
		local level = button:GetFrameLevel()
		for _, key in ipairs({ "cooldown", "lossOfControlCooldown", "chargeCooldown", "InterruptDisplay", "SpellCastAnimFrame", "TargetReticleAnimFrame" }) do
			equal(button[key]:GetFrameLevel(), level, key)
		end
		equal(button.SpellCastAnimFrame.Fill:GetFrameLevel(), level)
		equal(button.InterruptDisplay.Base:GetFrameLevel(), level)
		equal(button.AutoCastOverlay:GetFrameLevel(), level + 1)
	end
	check()
	client:trigger("left")
	check()
	for key, sub in pairs({ Base = 2, Highlight = 3 }) do
		local layer, at = button.TargetReticleAnimFrame[key]:GetDrawLayer()
		equal(layer .. at, "OVERLAY" .. sub)
	end
	near(button.cooldown:GetWidth(), 34, 0.01)
	near(button.chargeCooldown:GetWidth(), 36, 0.01)
	button.icon:ClearAllPoints()
	button.icon:SetPoint("TOPLEFT", 1, -1)
	button.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	near(button.cooldown:GetWidth(), 32, 0.01)
	near(button.lossOfControlCooldown:GetWidth(), 32, 0.01)
	near(button.chargeCooldown:GetWidth(), 34, 0.01)
end)

test("a script that hands its call on is still the addon's", function()
	local client = Fake.new({ gamepad = true, pad = { empty = false } })
	local bar = client:padBar("leftBar")
	local button = bar.Left.ActionButton1
	bar:HookScript("OnShow", function(self) return self:SetScale(2) end)
	client.combat = true
	fails(function() client:padAction(button, { icon = "Icon1" }) end, "blocked in combat: SetScale")
	-- The same on a frame of the addon that hangs below.
	client = Fake.new({ gamepad = true, pad = { empty = false } })
	bar = client:padBar("leftBar")
	local ours = client.env.CreateFrame("Frame", nil, bar)
	local function show() return bar:SetScale(2) end
	ours:SetScript("OnShow", show)
	equal(ours:GetScript("OnShow"), show)
	client.combat = true
	fails(function() client:padAction(bar.Left.ActionButton1, { icon = "Icon1" }) end, "blocked in combat: SetScale")
	ours:SetScript("OnShow", nil)
	equal(ours:GetScript("OnShow"), nil)
end)

test("the rarer protected functions are refused in combat too", function()
	local client = Fake.new({ gamepad = true })
	local button = client:padBar("leftBar").Left.ActionButton1
	client.combat = true
	for name, value in pairs({ SetToplevel = true, SetIgnoreParentScale = true, SetClampRectInsets = 0, SetHyperlinksEnabled = true, SetRolesets = 1 }) do
		fails(function() button[name](button, value, value, value, value) end, "blocked in combat: " .. name)
	end
end)

test("an error inside a protected call leaves the client as strict as before", function()
	local client = Fake.new({ gamepad = true })
	local button = client:padBar("leftBar").Left.ActionButton1
	button:SetScript("OnAttributeChanged", function() error("ours") end)
	fails(function() button:SetAttribute("type", "spell") end, "ours")
	equal(client.secure or false, false)
	equal(button:IsProtected(), true)
end)

test("the sign of an empty place is not dimmed", function()
	local client = Fake.new({ gamepad = true, pad = { prompts = true } })
	local button = client:padBar("leftBar").Left.ActionButton1
	equal(button.ButtonIcon.NormalTexture:IsShown(), true)
	equal(button.ButtonIcon.DisabledTexture:IsShown(), false)
	client:padAction(button, { icon = "Icon1", range = false })
	equal(button.ButtonIcon.DisabledTexture:IsShown(), true)
	client:padAction(button, { icon = "Icon1", range = true })
	equal(button.ButtonIcon.NormalTexture:IsShown(), true)
end)

test("a disabled button takes no press, but lets go", function()
	local client = Fake.new({ gamepad = true })
	local button = client:padBar("leftBar").Left.ActionButton1
	button:SetEnabled(false)
	client:padPress(button, true)
	equal(button:GetWidth(), 32)
	button:SetEnabled(true)
	client:padPress(button, true)
	equal(button:GetWidth(), 28)
	button:SetEnabled(false)
	client:padPress(button, false)
	equal(button:GetWidth(), 32)
	equal(button:GetButtonState(), "PUSHED", "the state stays")
end)

test("the checked picture and the round sweep are set by the button's own functions", function()
	local client = Fake.new({ gamepad = true })
	local hook, bar = client.env.hooksecurefunc, client:padBar("leftBar")
	local round, square, seen = bar.Right.ActionButton1, bar.Left.ActionButton1, {}
	hook(round, "SetCheckedTexture", function(_, name) seen[#seen + 1] = name end)
	hook(round.cooldown, "SetSwipeTexture", function(_, name, ...) seen[#seen + 1] = name; equal(select("#", ...), 0) end)
	hook(square.cooldown, "SetSwipeTexture", function() error("the square one is left alone") end)
	client:trigger("left")
	equal(table.concat(seen, " "), "gamepad-actionbar-circleslot-border-selected Interface\\CharacterFrame\\TempPortraitAlphaMask")
	-- An addon has to give the color, as the game's documents say.
	equal(pcall(round.cooldown.SetSwipeTexture, round.cooldown, "ours"), false)
end)

test("large signs reach five units outside their frame", function()
	for _, large in ipairs({ true, false }) do
		local client = Fake.new({ gamepad = true, pad = { large = large } })
		local sign = client:padBar("leftBar").Left.ActionButton1.ButtonIcon
		near(sign.NormalTexture:GetWidth(), sign:GetWidth() + (large and 10 or 0), 0.01)
		client:padDevice("Shapes")
		near(sign.NormalTexture:GetWidth(), sign:GetWidth() + (large and 10 or 0), 0.01)
	end
end)

test("the signs of LB and RB have a size, and the game sets it again", function()
	local client = Fake.new({ gamepad = true })
	local frame = client.env.GamepadMainActionBarFrame
	local width = frame.PageUnit.LeftShoulderIcon:GetWidth()
	equal(width > 0, true)
	frame.PageUnit.LeftShoulderIcon:SetSize(1, 1)
	frame:ResetShoulderIcons()
	equal(frame.PageUnit.LeftShoulderIcon:GetWidth(), width)
end)

test("while a window has the controller no cluster grows and the trigger tags are gone", function()
	local client = Fake.new({ gamepad = true })
	local unit, bar = client.env.GamepadMainActionBarFrame.PageUnit, client:padBar("leftBar")
	client:trigger("left")
	client:padWindow(true)
	equal(bar:GetWidth(), 208)
	equal(unit.LeftIcon:IsShown(), false)
	client:trigger("right")
	equal(client:padBar("rightBar"):GetWidth(), 208)
	client:padWindow(false)
	equal(client:padBar("rightBar"):GetWidth(), 266)
	equal(unit.LeftIcon:IsShown(), true)
end)

test("the mark on the inspect button lies on its sign", function()
	local client = Fake.new({ gamepad = true })
	local button = client:padBar("topBar").Right.ActionButton2
	local mark
	for _, part in ipairs({ button:GetRegions() }) do
		if part.atlas == "gamepad-actionbar-circleslot-permabound" and part ~= button.PermaboundOverlay then mark = part end
	end
	near(mark:GetWidth(), button.SpecialActionIcon:GetWidth(), 0.01)
	near(mark:GetWidth(), button:GetWidth() + 6, 0.01)
end)

-- ---------------------------------------------------------------------------
-- Our look on the game's buttons
-- ---------------------------------------------------------------------------

local function start(options)
	options = options or {}
	if options.gamepad == nil then options.gamepad = true end
	options.saved = { version = 1, profiles = { Default = options.set or {} } }
	local client = Fake.new(options)
	if options.before then options.before(client.env, client) end
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	return client.ns, client
end

local function bare(client, what)
	equal(table.concat(client:padArt(), " "), "", what)
end

test("nothing of the game's art comes back", function()
	for _, pad in ipairs({ {}, { callbacks = "last" }, { large = false }, { empty = false }, { prompts = true, compact = true } }) do
		local _, client = start({ pad = pad })
		for _, which in ipairs({ "left", "right", "both" }) do
			client:trigger(which)
			bare(client, which)
			client:padPress(client:padBar("topBar").Left.ActionButton1, true)
			client:padPress(client:padBar("topBar").Left.ActionButton1, false)
			client:padPage(2)
			bare(client, which)
			client:update(0.1)
			bare(client, which .. " a little later")
			client:settle()
			bare(client, which .. " at the end")
		end
		client:trigger(nil)
		bare(client)
		client:padDevice("Shapes")
		bare(client, "another controller")
		noErrors(client)
	end
end)

test("in combat the look follows the triggers without touching a button", function()
	local T, client = start()
	client.combat = true
	client:trigger("left")
	local button = client:padBar("leftBar").Left.ActionButton1
	local look = T.Pad.Look(button)
	equal(look.across, button:GetWidth() * T.Bars.Scaled(button))
	equal(look.lead:IsShown(), true)
	client:trigger("both")
	equal(look.across, button:GetWidth() * T.Bars.Scaled(button))
	equal(look.lead:IsShown(), false)
	bare(client)
	client:padCast(button, "cast")
	client:padAlert(button, true)
	client:padWindow(true)
	client:padWindow(false)
	client:padDevice("Reverse")
	client:padPage(2)
	bare(client)
	noErrors(client)
end)

test("after a reload in combat the look arrives when combat ends", function()
	local client = Fake.new({ gamepad = true })
	local T = client:loadAll()
	client.combat = true
	client:event("PLAYER_LOGIN")
	noErrors(client)
	client:trigger("left")
	equal(#client:padArt() > 0, true)
	equal(T.Pad.Look(client:padBar("leftBar").Left.ActionButton1), nil)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	bare(client)
	-- The cluster that was chosen in the meantime.
	equal(T.Pad.Look(client:padBar("leftBar").Left.ActionButton1).lead:IsShown(), true)
	equal(T.Pad.Look(client:padBar("topBar").Left.ActionButton1).lead:IsShown(), false)
	noErrors(client)
end)

test("the look waits for the settings of the game, and then for the end of combat", function()
	local T, client = start({ pad = { late = true } })
	local button = client:padBar("topBar").Right.ActionButton1
	equal(T.Pad.Look(button), nil)
	client.combat = true
	client:padLoaded()
	equal(T.Pad.Look(button), nil)
	noErrors(client)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	bare(client)
	noErrors(client)
end)

test("another controller changes the signs at once", function()
	for _, order in ipairs({ "first", "last" }) do
		local T, client = start({ pad = { callbacks = order } })
		client:padDevice("Shapes")
		equal(T.Pad.Look(client:padBar("topBar").Right.ActionButton4).glyph.icon, "close", order)
		equal(T.Pad.Look(client:padBar("shortcutsBar").Right.ActionButton1).sign.words.icon, "square", order)
		bare(client, order)
	end
end)

test("colored signs follow the option and another controller at once", function()
	local T, client = start({ pad = { prompts = true } })
	local look = T.Pad.Look(client:padBar("leftBar").Right.ActionButton1)
	local function is(role, sign)
		for i, text in ipairs({ look.glyph, look.sign.words }) do
			local want = { T.Theme.Color(i == 1 and role or sign or role) }
			for k = 1, 3 do near(text.painted[k], want[k], 1e-9, role) end
		end
	end
	is("onNightVariant", "onNight")
	T.Settings.Set("pad.colors", true)
	is("nightBlue")
	client:padDevice("Shapes")
	is("nightPink")
	client:padDevice("Reverse")
	is("nightYellow")
	client:trigger("left")
	is("nightYellow")
	T.Settings.Set("pad.colors", false)
	is("onNightVariant", "onNight")
	equal(T.HUD.NeedsReload(), false)
	noErrors(client)
end)

test("the game's cast fill stays only when our castbar is off", function()
	for _, case in ipairs({ { {}, false }, { { ["cast.player"] = false }, true }, { { ["frame.player"] = false }, true } }) do
		local stays = case[2]
		local T, client = start({ set = case[1] })
		for _, side in ipairs({ "Left", "Right" }) do
			local button = client:padBar("topBar")[side].ActionButton4
			local cast, display = button.SpellCastAnimFrame, button.InterruptDisplay
			local parts = { cast.Fill.CastFill, cast.Fill.InnerGlowTexture, cast.EndBurst.GlowRing, display.Base.Base, display.Highlight.HighlightTexture }
			local function check(what)
				for i, part in ipairs(parts) do
					equal((part:GetTexture() or part:GetAtlas()) ~= nil, stays, what .. i)
					local cut = false
					for k = 1, part:GetNumMaskTextures() do cut = cut or part:GetMaskTexture(k) == T.Pad.Look(button).mask end
					equal(cut, stays, "cut to our shape " .. i)
				end
			end
			check("at login ")
			client:padCast(button, "cast")
			check("cast ")
			client:padCast(button, nil)
			client:settle()
			client:padCast(button, "channel")
			check("channel ")
			client:padCast(button, "interrupt")
			client:trigger("left")
			client:trigger(nil)
			check("interrupt ")
			client:settle()
		end
		noErrors(client)
	end
end)

test("the shade of a cooldown comes back after a cast as ours", function()
	local _, client = start()
	local button = client:padBar("topBar").Left.ActionButton1
	client:padCast(button, "cast")
	equal(button.cooldown.swipeAlpha, 0)
	client:padCast(button, "interrupt")
	near(button.cooldown.swipeAlpha, 0.65, 1e-9)
	-- A cast in a cluster that is hidden meanwhile.
	_, client = start({ pad = { compact = true } })
	button = client:padBar("topBar").Left.ActionButton1
	client:padCast(button, "cast")
	client:trigger("left")
	near(button.cooldown.swipeAlpha, 0.65, 1e-9, "hidden with its cluster")
end)

test("switched off, with a mouse and with a controller that comes later the game keeps its look", function()
	local function off(env) env.InputUtil.IsGamepadUIEnabled = function() return false end end
	for name, options in pairs({ option = { set = { ["pad.on"] = false } }, mouse = { before = off } }) do
		local hooks = 0
		local before = options.before
		options.before = function(env, client)
			if before then before(env) end
			local hook = env.hooksecurefunc
			env.hooksecurefunc = function(object, ...)
				local top = object
				while type(top) == "table" and top.GetParent and top ~= env.GamepadMainActionBarFrame do top = top:GetParent() end
				if top == env.GamepadMainActionBarFrame or object == env.ActionButtonSpellAlertManager then hooks = hooks + 1 end
				return hook(object, ...)
			end
			options.art = table.concat(client:padArt(), " ")
		end
		local T, client = start(options)
		equal(table.concat(client:padArt(), " "), options.art, name)
		equal(#options.art > 0, true)
		if name == "mouse" then
			-- The game changes to its controller bars at once. Ours follow with the next reload.
			equal(T.Pad.On(), false)
			client.env.InputUtil.IsGamepadUIEnabled = function() return true end
			equal(T.Pad.On(), false)
		end
		client:trigger("left")
		client:padDevice("Shapes")
		equal(hooks, 0, name)
		equal(T.Pad.Look(client:padBar("leftBar").Left.ActionButton1), nil)
		equal(#client:padArt() > 0, true)
		noErrors(client)
	end
end)

test("the mode is asked once, and not while the files load", function()
	local asked = 0
	local client = Fake.new({ gamepad = true })
	client.env.InputUtil.IsGamepadUIEnabled = function()
		asked = asked + 1
		return true
	end
	local T = client:loadAll()
	equal(asked, 0)
	client:event("PLAYER_LOGIN")
	asked = 0
	equal(T.Pad.On(), true)
	equal(asked, 0)
end)

test("every button of every cluster is dressed", function()
	local T, client = start()
	local seen, count = {}, 0
	T.Pad.Each(function(button, shape, index, cluster)
		count = count + 1
		seen[button] = true
		local round = button:GetParent() == cluster.Right
		equal(shape, round and "round" or nil)
		equal(cluster[round and "Right" or "Left"]["ActionButton" .. index], button)
		equal(T.Pad.Look(button).shape, shape)
	end)
	equal(count, 8 * #BARS)
	for _, name in ipairs(BARS) do equal(seen[client:padBar(name).Right.ActionButton4], true, name) end
end)

test("an action in use has our ring with its dark line", function()
	local T, client = start()
	client:trigger("left")
	local button = client:padBar("leftBar").Left.ActionButton1
	local look = T.Pad.Look(button)
	client:padAction(button, { icon = "Icon1", current = true })
	equal(look.ringLine:IsShown(), true)
	equal(look.lead:IsShown(), false)
	client:padAction(button, nil)
	equal(look.ringLine:IsShown(), false)
	equal(look.lead:IsShown(), true)
	-- The game checks its back button by a way of its own.
	local back = client:padBar("topBar").Right.ActionButton3
	client:padTaxi(true)
	equal(T.Pad.Look(back).ringLine:IsShown(), true)
	client:padTaxi(false)
	equal(T.Pad.Look(back).ringLine:IsShown(), false)
	noErrors(client)
end)

test("the look follows a button that changes its size alone", function()
	local T, client = start()
	local button = client:padBar("leftBar").Left.ActionButton1
	local look, per = T.Pad.Look(button), T.Bars.Scaled(button)
	client.combat = true
	client:padWheel(button, true)
	near(look.across, 40 * per, 1e-9)
	client:padWheel(button, false)
	near(look.across, 32 * per, 1e-9)
	client:padPress(button, true)
	near(look.across, 28 * per, 1e-9)
	client:padPress(button, false)
	near(look.across, 32 * per, 1e-9)
	noErrors(client)
end)

test("the ring stays on its button when the game chooses a cluster twice", function()
	local _, client = start()
	client:trigger("left")
	client:trigger("left")
	for _, side in ipairs({ "Left", "Right" }) do
		local button = client:padBar("leftBar")[side].ActionButton1
		local ring, l = button:GetCheckedTexture():rect(), button:rect()
		equal(ring >= l, true, side)
	end
	noErrors(client)
end)

test("range and use of an action color its icon, and range comes first", function()
	local T, client = start()
	local button = client:padBar("leftBar").Right.ActionButton2
	local colors, look = T.Bars.Options.colors, T.Pad.Look(button)
	local function check(action, state)
		client:padAction(button, action)
		local wanted = colors[state] or { 1, 1, 1 }
		local color = { button.icon:GetVertexColor() }
		for i = 1, 3 do near(color[i], wanted[i], 1e-9, tostring(state) .. i) end
		equal(look.far:IsShown(), state == "range", tostring(state))
	end
	check({ icon = "Icon1" })
	check({ icon = "Icon1", usable = false, noMana = true }, "mana")
	check({ icon = "Icon1", usable = false }, "unusable")
	check({ icon = "Icon1", usable = false, range = false }, "range")
	check({ icon = "Icon1", usable = false, range = true }, "unusable")
	check({ icon = "Icon1", range = false }, "range")
	-- The game colors the icon again without a word about the range.
	client:event("ACTIONBAR_UPDATE_USABLE")
	equal(look.far:IsShown(), true)
	near(select(2, button.icon:GetVertexColor()), colors.range[2], 1e-9)
	check(nil)
	noErrors(client)
end)

test("hidden values about an action are left alone", function()
	local T, client = start()
	local button = client:padBar("leftBar").Left.ActionButton2
	client:padAction(button, { icon = "Icon1", range = false })
	client.env.C_ActionBar.GetActionDisplayCount = function() return Fake.hide("5") end
	client:event("SPELL_UPDATE_CHARGES")
	equal(T.Pad.Look(button).hasCount, true)
	equal(T.Pad.Look(button).far:IsShown(), true)
	noErrors(client)
end)

test("a highlighted spell glows in our way", function()
	local T, client = start()
	local button = client:padBar("bottomBar").Right.ActionButton1
	local glow = T.Pad.Look(button).glow
	client.combat = true
	client:padAlert(button, true)
	equal(glow:IsShown(), true)
	bare(client)
	client:padAlert(button, false)
	equal(glow:IsShown(), false)
	client:padAlert(button, true)
	bare(client, "again")
	noErrors(client)
	-- One that was already there at login.
	T, client = start({ before = function(_, one) one:padAlert(one:padBar("topBar").Left.ActionButton2, true) end })
	equal(T.Pad.Look(client:padBar("topBar").Left.ActionButton2).glow:IsShown(), true)
	bare(client, "at login")
end)

test("name and number share a button also when they change in play", function()
	local T, client = start({ set = { ["bars.names"] = true } })
	client:trigger("left")
	local button = client:padBar("leftBar").Left.ActionButton1
	local look = T.Pad.Look(button)
	local action = { icon = "Icon1", macro = "Kick" }
	client:padAction(button, action)
	equal(look.name:IsShown(), true)
	equal(look.name:GetText(), "Kick")
	client:padAction(button, { icon = "Icon1", macro = "Bash" })
	equal(look.name:GetText(), "Bash")
	client.actions[button:GetID()].count = 3
	client:event("SPELL_UPDATE_CHARGES")
	equal(look.name:IsShown(), false)
	client.actions[button:GetID()].count = nil
	client:event("SPELL_UPDATE_CHARGES")
	equal(look.name:IsShown(), true)
	-- Without growing, only the choice of the cluster says who shows a name.
	client:trigger(nil)
	client:padAction(button, { icon = "Icon1", macro = "Hi" })
	client:padSetting("expand", false)
	equal(look.name:IsShown(), false)
	client:trigger("left")
	equal(look.name:IsShown(), true)
	equal(look.lead:IsShown(), true)
	client:trigger(nil)
	equal(look.name:IsShown(), false)
	equal(look.lead:IsShown(), false)
	noErrors(client)
end)

test("a change in Edit Mode shows at once", function()
	local T, client = start()
	client:trigger("left")
	local button = client:padBar("leftBar").Left.ActionButton1
	local look = T.Pad.Look(button)
	equal(look.lead:IsShown(), true)
	client:padSetting("highlight", false)
	equal(look.lead:IsShown(), false)
	client:padSetting("highlight", true)
	equal(look.lead:IsShown(), true)
	client:padSetting("expand", false)
	equal(look.across, button:GetWidth() * T.Bars.Scaled(button))
	-- With a sign the number needs more room.
	local close = look.close
	client:padSetting("prompts", true)
	equal(close, false)
	equal(look.close, true)
	client:padSetting("prompts", false)
	equal(look.close, false)
	noErrors(client)
end)

test("a cluster loses its frame while a window has the controller", function()
	local T, client = start()
	local look = T.Pad.Look(client:padBar("topBar").Left.ActionButton1)
	equal(look.lead:IsShown(), true)
	client:padWindow(true)
	equal(look.lead:IsShown(), false)
	client:padWindow(false)
	equal(look.lead:IsShown(), true)
	-- Or was chosen only while one was open.
	T, client = start({ before = function(_, one) one:padWindow(true) end })
	equal(T.Pad.Look(client:padBar("topBar").Left.ActionButton1).lead:IsShown(), false)
	noErrors(client)
end)

test("the sign for inspecting keeps its place with another target", function()
	local _, client = start()
	local button = client:padBar("topBar").Right.ActionButton2
	local l, b, r, t = button.SpecialActionIcon:rect()
	client.combat = true
	client:event("PLAYER_TARGET_CHANGED")
	for i, side in ipairs({ button.SpecialActionIcon:rect() }) do near(side, ({ l, b, r, t })[i], 1e-6) end
	noErrors(client)
end)

test("the buttons of a possessed creature follow it", function()
	local T, client = start()
	local button = client:padBar("possessBar").Left.ActionButton1
	local look = T.Pad.Look(button)
	client:padPet(button, { icon = "Icon1", active = true, usable = false })
	equal(look.ringLine:IsShown(), true)
	near((button.icon:GetVertexColor()), T.Bars.Options.colors.unusable[1], 1e-9)
	client:padRange(button, true, false)
	equal(look.far:IsShown(), false, "nobody to be far away from")
	client.env.UnitExists = function(unit) return unit == "target" end
	client:padRange(button, true, false)
	equal(look.far:IsShown(), true)
	client:padPet(button, { icon = "Icon1" })
	equal(look.ringLine:IsShown(), false)
	equal(look.far:IsShown(), true, "range comes first")
	near(select(2, button.icon:GetVertexColor()), T.Bars.Options.colors.range[2], 1e-9)
	client:padPet(button, nil)
	equal(look.far:IsShown(), false)
	noErrors(client)
end)

-- Counts what the functions make that we gave the game, and nothing of the stand-in itself. While it counts, the parts do nothing,
-- because the stand-in makes tables for them.
test("a trigger makes no garbage", function()
	local depth, before, made, runs, on = 0, 0, 0, 0, false
	local T, client = start({ pad = { prompts = true }, set = { ["bars.names"] = true }, before = function(env)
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
	local bar = client:padBar("leftBar")
	client:padAction(bar.Left.ActionButton1, { icon = "Icon1", macro = "Kick", count = 3, current = true })
	client:padAction(bar.Right.ActionButton1, { icon = "Icon1", macro = "Kick", range = false })
	for _ = 1, 3 do client:trigger("left"); client:trigger(nil) end
	local widths = {}
	T.Pad.Each(function(button) widths[button] = { small = button:GetWidth() } end)
	for _, which in ipairs({ "left", "right", "both", "none" }) do
		client:trigger(which ~= "none" and which or nil)
		T.Pad.Each(function(button) if not button:IsCollapsed() then widths[button].large = button:GetWidth() end end)
	end
	local function nothing() end
	for _, widget in ipairs(client.widgets) do
		for _, key in ipairs({ "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight", "SetScale", "SetAlpha", "SetTexture", "SetAtlas", "SetColorTexture", "SetTextureSliceMargins", "SetTexCoord",
			"SetBlendMode", "SetVertexColor", "SetTextColor", "SetFont", "SetFontHeight", "SetText", "SetJustifyH", "SetDrawSwipe", "SetSwipeTexture", "SetSwipeColor", "SetDrawEdge", "SetDrawBling" }) do
			if widget[key] then rawset(widget, key, nothing) end
		end
		for _, key in ipairs({ "GetStringWidth", "GetUnboundedStringWidth" }) do
			if widget[key] then rawset(widget, key, function() return 10 end) end
		end
	end
	for button, width in pairs(widths) do
		-- To show a frame or to read a color costs the stand-in a table, too.
		rawset(T.Pad.Look(button).far, "SetShown", nothing)
		rawset(button.RangeIndicator, "GetVertexColor", function() return 1, 0.1, 0.1 end)
		rawset(button, "GetWidth", function(self) return self.collapsed and width.small or width.large or width.small end)
	end
	local compiled = jit and jit.status()
	-- What was compiled in earlier tests stays in use, and leaves out tables that nobody reads.
	if compiled then jit.off(); jit.flush() end
	local cast, usable = bar.Left.ActionButton1, bar.Right.ActionButton1
	local function turn()
		client:trigger("left"); client:trigger("right"); client:trigger("both"); client:trigger(nil)
		client:padCast(cast, "cast"); client:padCast(cast, "interrupt")
		client:event("ACTIONBAR_UPDATE_STATE"); client:event("SPELL_UPDATE_CHARGES"); client:event("PLAYER_TARGET_CHANGED")
		client:padRange(usable, true, false); client:padRange(usable, true, true)
	end
	turn(); turn()
	collectgarbage("collect")
	collectgarbage("stop")
	-- Lua itself now and then takes room for its calls. What a hook makes, it makes in every round, so the smallest one counts.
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
	equal(runs > 500, true, "hooks that ran: " .. runs)
	equal(least * 1024, 0, "bytes")
	noErrors(client)
end)

test("the sign of a button follows the range without a trigger", function()
	local T, client = start({ pad = { prompts = true } })
	client:trigger("left")
	local button = client:padBar("leftBar").Right.ActionButton1
	client:padAction(button, { icon = "Icon1", range = true })
	local words = T.Pad.Look(button).sign.words
	equal(words:GetAlpha(), 1)
	client:padRange(button, true, false)
	near(words:GetAlpha(), T.Controls.DisabledContent, 1e-9)
	client:padRange(button, true, true)
	equal(words:GetAlpha(), 1)
	noErrors(client)
end)

test("the button to shoot has its ring, also after d-pad and face buttons were swapped", function()
	local T, client = start()
	local bar = client:padBar("hostileTargetingBar")
	local check, checks = T.Pad.Look, 0
	local function shoot(button, what)
		local line = check(button).ringLine
		client:padShoot(true)
		equal(button:GetChecked(), true, what)
		equal(line:IsShown(), true, what .. " on")
		client:padShoot(false)
		equal(line:IsShown(), false, what .. " off")
	end
	shoot(bar.Right.ActionButton1, "at first")
	for round = 1, 6 do
		client:padSwap()
		shoot(bar[round % 2 == 1 and "Left" or "Right"].ActionButton1, "swap " .. round)
	end
	noErrors(client)
	-- However often it was swapped, a button is looked after once or twice.
	for _, side in ipairs({ "Left", "Right" }) do
		local line = check(bar[side].ActionButton1).ringLine
		local set = line.SetShown
		checks = 0
		rawset(line, "SetShown", function(...) checks = checks + 1; return set(...) end)
		client:padShoot(true)
		equal(checks <= 2, true, side .. " " .. checks)
	end
	equal(checks > 0, true)
end)

test("a trigger dresses each button once", function()
	local T, client = start()
	local passes, hover = 0, T.Bars.Hover
	T.Bars.Hover = function(...) passes = passes + 1; return hover(...) end
	-- Eight buttons shrink and eight grow.
	client:trigger("left")
	equal(passes, 16)
	client:trigger("right")
	equal(passes, 32)
	client:trigger(nil)
	equal(passes, 48)
	bare(client)
	noErrors(client)
end)

test("the cluster for stances is measured again when it gets a place", function()
	local T, client = start({ pad = { scale = 0.75, stance = false } })
	local button = client:padBar("stanceBar").Left.ActionButton1
	local look = T.Pad.Look(button)
	local other = T.Pad.Look(client:padBar("topBar").Left.ActionButton1)
	assert(look.scaled ~= other.scaled, "the stand-in gives it the scale of the others")
	client.combat = true
	client:padStance("Left")
	near(look.scaled, other.scaled, 1e-9)
	near(look.across, button:GetWidth() * other.scaled, 1e-9)
	noErrors(client)
end)

test("the button to assist has its sign only without a picture", function()
	local T, client = start()
	for _, called in ipairs({ "friendlyTargetingBar", "hostileTargetingBar" }) do
		local glyph = T.Pad.Look(client:padBar(called).Right.ActionButton3).glyph
		for _, now in ipairs({ true, false, true, false }) do
			client:padAssist(now)
			equal(glyph:IsShown(), not now, called)
		end
	end
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- The pointer in windows (Bars/PadPointer.lua)
-- ---------------------------------------------------------------------------

-- The game's picture on one of its two pointers, and how many others lie beside it.
local function pointer(client, which)
	local icon = (which or client.env.SmartNavigation.Pointer).Icon
	return icon.Cursor, select("#", icon:GetRegions()) - 1, #{ icon:GetChildren() }
end

local function colored(T, part, role)
	local want = { T.Theme.Color(role) }
	for i = 1, 3 do near(part.painted[i], want[i], 1e-9, role) end
end

local HAMMER = "gamepad-repairhammercursor-vendor"
local UPRIGHT, TURNED = { 0, 0, 0, 1, 1, 0, 1, 1 }, { 1, 0, 0, 0, 1, 1, 0, 1 }

-- What the game's own texture shows: our file or the hammer, with the size, the corners and the color of each.
local function shows(T, client, want, what, which)
	local cursor, beside, frames = pointer(client, which)
	equal(beside + frames, 0, what .. ": nothing of ours beside it")
	equal(cursor:IsShown(), true, what)
	near(cursor:GetAlpha(), 1, 1e-9, what)
	near(cursor:GetScale(), 0.8, 1e-9, what)
	local size, corners = { 42, 70 }, UPRIGHT
	if want.hammer then
		equal(cursor:GetAtlas(), HAMMER, what)
		size, corners = { 58, 66 }, { 0.75, 0.5, 0.75, 1, 1, 0.5, 1, 1 }
		local color = { (want.aim and client.env.GAMEPAD_SMARTNAV_TARGETING_CURSOR_COLOR or client.env.GAMEPAD_SMARTNAV_CURSOR_COLOR).GetRGBA() }
		for i = 1, 3 do near(cursor.painted[i], color[i], 1e-9, what .. ": the color of the game") end
	else
		equal(tostring(cursor.texture):find("Pointer%-Whole%-%d") ~= nil, true, what .. ": " .. tostring(cursor.texture))
		colored(T, cursor, want.aim and "nightTeal" or "nightYellow")
		if want.up then size, corners = { 70, 42 }, TURNED end
	end
	near(cursor.width, size[1], 1e-9, what .. ": width")
	near(cursor.height, size[2], 1e-9, what .. ": height")
	local now = { cursor:GetTexCoord() }
	for i = 1, 8 do near(now[i], corners[i], 1e-9, what .. ": corner " .. i) end
end

test("a button that cannot be dressed is reported and leaves the others alone", function()
	local T, client = start({ before = function(_, c) c:padLose(c:padBar("leftBar").Left.ActionButton1, "NewActionTexture") end })
	equal(#client.errors, 1)
	client.errors = {}
	equal(T.Pad.Look(client:padBar("leftBar").Left.ActionButton1), nil)
	local clusters = 0
	T.Pad.Each(function(button) if T.Pad.Look(button) then clusters = clusters + 1 end end)
	equal(clusters, 71)
	client.combat = true
	for _, which in ipairs({ "left", "right" }) do client:trigger(which) end
	client:trigger(nil)
	client:padDevice("Shapes")
	noErrors(client)
end)

test("both pointers of the game show our file in the game's own texture", function()
	local T, client = start()
	equal(client.env.SmartNavigation:IsShown() or client.env.GamepadHudMode:IsShown(), false, "hidden until a window opens")
	shows(T, client, {}, "windows")
	shows(T, client, {}, "parts of the interface", client.env.GamepadHudMode.GamepadHudCursor)
	noErrors(client)
end)

test("the pointer follows the theme and the size of the screen", function()
	local T, client = start()
	local cursor = pointer(client)
	equal(cursor.texture:match("%-(%d+)%.tga$"), "64")
	T.Bars.Scaled = function() return 2 end
	T.Size.Again()
	equal(cursor.texture:match("%-(%d+)%.tga$"), "128")
	T.Theme.Color = function() return 0.1, 0.2, 0.3 end
	T.Theme.Apply()
	near(cursor.painted[3], 0.3, 1e-9)
	noErrors(client)
end)

-- What the game can do to its pointer, and what has to show then.
local STEPS = {
	right = function(client, now) client:padPoint(false); now.up = false end,
	up = function(client, now) client:padPoint(true); now.up = true end,
	hammer = function(client, now) client:padPointer(HAMMER); now.hammer = true end,
	back = function(client, now) client:padPointer(nil); now.hammer = false end,
	aim = function(client, now) now.aim = not now.aim; client:padSpellAim(now.aim) end,
}
local NAMES = { "right", "up", "hammer", "back", "aim" }

test("size, corners, picture and color of the pointer are right after every order of steps", function()
	-- The game keeps the size and the corners of its first turn, so that one comes before us or after us, with
	-- either picture.
	for _, before in ipairs({ {}, { "right" }, { "up" }, { "hammer" }, { "aim" }, { "hammer", "up", "aim" }, { "up", "hammer" } }) do
		for _, first in ipairs(#before == 0 and { "up", "hammer" } or { "back" }) do
			local now, way = {}, "before: " .. table.concat(before, " ") .. "; then"
			local T, client = start({ before = function(_, client)
				for _, step in ipairs(before) do STEPS[step](client, now) end
			end })
			shows(T, client, now, way)
			client.combat = true
			local function go(step)
				STEPS[step](client, now)
				way = way .. " " .. step
				shows(T, client, now, way)
			end
			go(first)
			for _, one in ipairs(NAMES) do
				for _, two in ipairs(NAMES) do
					for _, three in ipairs(NAMES) do go(one); go(two); go(three) end
				end
			end
			noErrors(client)
		end
	end
end)

test("the name of the game's picture may be written in another way, and a new one of its stays", function()
	for atlas, ours in pairs({ ["Gamepad-LargeCursor-White"] = true, ["gamepad-somethingnew"] = false }) do
		local _, client = start({ before = function(env)
			local cursor = env.SmartNavigation.Pointer.Icon.Cursor
			rawset(cursor, "atlas", atlas)
			rawset(cursor, "SetAtlas", function(self, name) rawset(self, "atlas", name) end)
		end })
		equal(pointer(client):GetAtlas(), not ours and atlas or nil)
		noErrors(client)
	end
end)

test("nothing is written into the tables of the pointer, and the game dims it", function()
	local _, client = start()
	local navigation = client.env.SmartNavigation
	local cursor = pointer(client)
	for _, object in ipairs({ cursor, navigation.Pointer.Icon, navigation.Pointer }) do
		equal(rawget(object, "role") or rawget(object, "look") or rawget(object, "other"), nil)
	end
	client:padPointerActive(false)
	near(navigation:GetAlpha(), 0.35, 1e-9)
	near(cursor:GetAlpha(), 1, 1e-9, "dimmed by the game's frame alone")
end)

test("the pointer stays the game's when switched off, with a mouse, or when there is none", function()
	local function mouse(env) env.InputUtil.IsGamepadUIEnabled = function() return false end end
	local function none(env) env.SmartNavigation, env.GamepadHudMode = nil, nil end
	for name, options in pairs({ option = { set = { ["pad.on"] = false } }, mouse = { before = mouse }, none = { before = none } }) do
		local _, client = start(options)
		if name ~= "none" then
			client:padSpellAim(true)
			client:padPoint(true)
			client:padPointer(nil)
			local cursor, beside = pointer(client)
			equal(beside, 0, name)
			equal(cursor:GetAtlas(), "gamepad-largecursor", name)
			near(cursor.painted[2], 1, 1e-9, name)
		end
		noErrors(client)
	end
end)

test("the test build notes once what the pointer shows, and once more with the menu open", function()
	local T, client = start()
	local env = client.env
	local navigation, menu = env.SmartNavigation, env.GameMenuFrame or env.CreateFrame("Frame", "GameMenuFrame", env.UIParent)
	menu:Hide()
	local wheel = env.CreateFrame("Frame", "GamepadSpellFlyout", env.UIParent)
	wheel.SelectionArrow = env.CreateFrame("Frame", nil, wheel)
	wheel.SelectionArrow:Hide()
	local function place() client:padPoint(false); client:update(1.1) end
	client:padPoint(false)
	navigation:Hide()
	client:update(1.1)
	equal(env.TonalUIDB.padPointer, nil, "the pointer was gone again")
	place()
	noErrors(client)
	local first = env.TonalUIDB.padPointer.first
	local text = table.concat(first, "\n")
	for _, words in ipairs({ "windows: visible true", "own scale 0.800", "Pointer%-Whole%-64", "opacity 1.000", "pictures 1", "parts: visible false", "arrow of GamepadSpellFlyout: visible false", "arrow of GamepadPetSpellFlyout: not there" }) do
		equal(text:find(words) ~= nil, true, words .. " in " .. text)
	end
	equal(env.TonalUIDB.padPointer.menu, nil)
	menu:Show()
	place()
	local kept = env.TonalUIDB.padPointer.menu
	equal(#kept, 6)
	place()
	equal(env.TonalUIDB.padPointer.first == first and env.TonalUIDB.padPointer.menu == kept, true, "once each")
	noErrors(client)
end)

test("the option for colored signs is offered only with the look of the buttons", function()
	local T, client = start()
	T.Window.Open("bars")
	local function offered()
		for _, w in ipairs(client.widgets) do
			if w.kind == "FontString" and w.text == "Colored button signs" and w:IsVisible() then return true end
		end
		return false
	end
	equal(offered(), true)
	T.Settings.Set("pad.on", false)
	equal(offered(), false)
	T.Settings.Set("pad.on", true)
	equal(offered(), true)
	noErrors(client)
end)

test("the page of the action bars shows what counts with a controller, and with a mouse what counts there", function()
	for _, pad in ipairs({ true, false }) do
		local options = { gamepad = pad, set = { ["bags.on"] = false } }
		options.saved = { version = 1, profiles = { Default = options.set } }
		local client = Fake.new(options)
		client:loadAll()
		client:event("PLAYER_LOGIN")
		client:settle()
		local T = client.ns
		local function there(words)
			for _, w in ipairs(client.widgets) do if w.kind == "FontString" and w.text == words and w:IsVisible() then return true end end
			return false
		end
		T.Window.Open("bars")
		client:settle()
		equal(there("A controller is on, so the game's own buttons are used."), pad)
		for _, words in ipairs({ "TonalUI's action bars", "Bars", "Buttons per row", "Key texts", "Bag bar", "Cast on key press", "Bind keys" }) do
			equal(there(words), not pad, words)
		end
		for _, words in ipairs({ "Controller", "Controller buttons", "Colored button signs", "Macro names", "Counts", "Experience bar", "Lock the bars" }) do
			equal(there(words), true, words)
		end
		T.Settings.Set("pad.on", false)
		client:settle()
		equal(there("Colored button signs"), false)
		equal(there("Macro names"), not pad, "ours have them too")
		equal(there("Reload to apply"), true)
		T.Settings.Set("pad.on", true)
		client:settle()
		equal(there("Reload to apply"), false)
		-- The search still finds what is not on the page now.
		for _, key in ipairs({ "bar1.size", "bars.keys", "bars.on", "pad.colors" }) do T.Window.Open("bars", key) end
		-- The interface changes while the page is open.
		options.gamepad = not pad
		client:event("INPUT_DEVICE_INTERFACE_TRANSITION")
		equal(there("Reload to apply"), true)
		equal(there("A controller is on, so the game's own buttons are used."), false)
		noErrors(client)
	end
end)

-- The page of the action bars, and whether words can be seen on it.
local function barsPage(options)
	options.set = options.set or {}
	options.set["bags.on"] = false
	options.saved = { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	client.ns.Window.Open("bars")
	client:settle()
	return client, function(words)
		local list = {}
		for _, w in ipairs(client.widgets) do if w.kind == "FontString" and w.text == words and w:IsVisible() then list[#list + 1] = w end end
		return list
	end
end

test("the experience options show with a controller only where they do something", function()
	for _, other in ipairs({ false, "Bartender4", "Dominos" }) do
		local client, seen = barsPage({ gamepad = true, addons = other and { [other] = true } or nil })
		equal(client.ns.Shell.IsOn("experience"), not other)
		for _, words in ipairs({ "Experience", "Experience bar", "Text on the bar" }) do equal(#seen(words), other and 0 or 1, words) end
		equal(#seen("Controller buttons"), 1)
		noErrors(client)
	end
end)

test("with a mouse the reload for the controller buttons stands beside them, and nothing above moves", function()
	local client, seen = barsPage({})
	local T = client.ns
	local function top(words) return select(4, seen(words)[1]:rect()) end
	local before = top("Controller buttons")
	equal(#seen("Reload to apply"), 0)
	T.Settings.Set("pad.on", false); client:settle()
	equal(#seen("Reload to apply"), 1)
	equal(top("Controller buttons"), before, "the switch stays under the pointer")
	local below = before - top("Reload to apply")
	assert(below > 0 and below < T.dp(120), "beside it: " .. below)
	-- Another change has its own at the top.
	T.Settings.Set("bars.on", false); client:settle()
	equal(#seen("Reload to apply"), 2)
	T.Settings.Set("pad.on", true); client:settle()
	equal(#seen("Reload to apply"), 1)
	assert(top("Reload to apply") > top("Controller buttons"))
	T.Settings.Set("bars.on", true); client:settle()
	equal(#seen("Reload to apply"), 0)
	noErrors(client)
end)
