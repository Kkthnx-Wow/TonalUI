-- Where castbar and cards stand while the game shows its controller buttons: HUD/Pad.lua, HUD/Castbar.lua
-- and HUD/Card.lua.
local Fake = require("fake")

local function noErrors(client)
	equal(#client.errors, 0, table.concat(client.errors, "; "))
end

local function start(options)
	options.gamepad = options.gamepad ~= false
	-- The game's bags are not looked at here.
	local set = options.set or {}
	set["bags.on"] = false
	options.saved = { version = 1, profiles = { Default = set } }
	local client = Fake.new(options)
	if options.before then options.before(client.env, client) end
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	return client.ns, client
end

-- What the client answers for a UI scale: units of the game to pixels.
local function screen(height, uiScale, more)
	local options = { height = height, pad = { scale = height * uiScale / 768 } }
	for key, value in pairs(more or {}) do options[key] = value end
	return start(options)
end

local function mover(T, id)
	for _, one in ipairs(T.HUD.Movers) do if one.id == id then return one end end
	error("no part " .. id)
end

local PARTS = { "castbar", "player", "target", "pet", "targettarget", "focus" }

local function places(T)
	local list = {}
	for _, id in ipairs(PARTS) do list[#list + 1] = id .. " " .. table.concat({ T.HUD.Rect(mover(T, id)) }, " ") end
	return table.concat(list, "\n")
end

local function stand(T, what, left, bottom, right, top)
	-- Rounding to whole pixels takes one at most.
	local gap = T.dp(8)
	for i, area in ipairs(T.Pad.Areas()) do
		local over = left < area[3] + gap - 1.1 and right > area[1] - gap + 1.1 and bottom < area[4] + gap - 1.1 and top > area[2] - gap + 1.1
		equal(over, false, ("%s (%d %d %d %d) at area %d"):format(what, left, bottom, right, top, i))
	end
end

test("castbar, cards and the first row of auras stand clear of the controller buttons", function()
	-- Units and dp grow alike with the height of the screen, so another one only rounds in another way.
	for _, height in ipairs({ 1080, 1440 }) do
		for _, uiScale in ipairs(height == 1080 and { 0.64, 0.71, 0.85, 1 } or { 0.71 }) do
			for _, scale in ipairs({ 0.8, 1, 1.2, 1.4 }) do
				local T, client = screen(height, uiScale, { set = { ["size.scale"] = scale } })
				local way = (" at %d, %s, %s"):format(height, uiScale, scale)
				for _, id in ipairs(PARTS) do
					local left, bottom, wide, high = T.HUD.Rect(mover(T, id))
					stand(T, id .. way, left, bottom, left + wide, bottom + high)
					-- Where it stands is where it was told to.
					local l, b = mover(T, id).frame:rect()
					near(l, left, 1, id .. way); near(b, bottom, 1, id .. way)
				end
				local left, bottom, wide = T.HUD.Rect(mover(T, "target"))
				stand(T, "auras" .. way, left, bottom - T.HUD.FirstRow(), left + wide, bottom)
				-- And clear of each other and of the chat.
				local order = { "pet", "player", "target", "targettarget" }
				for i = 1, 3 do
					local l, _, w = T.HUD.Rect(mover(T, order[i]))
					assert(l + w <= (T.HUD.Rect(mover(T, order[i + 1]))), order[i] .. " on the next one" .. way)
				end
				local cl, cb, cw, ch = T.HUD.Rect(mover(T, "chat"))
				for i = 1, 2 do
					local l, b, w, h = T.HUD.Rect(mover(T, order[i]))
					equal(l < cl + cw and l + w > cl and b < cb + ch and b + h > cb, false, order[i] .. " on the chat" .. way)
				end
				noErrors(client)
			end
		end
	end
end)

test("at 1080p the cards rise by 32 and the castbar stands on 364", function()
	local T = screen(1080, 0.71)
	near(T.Pad.Lift(), 32, 2)
	near(T.Pad.Top(), 356, 3)
	near(select(2, T.HUD.Rect(mover(T, "castbar"))), 364, 3)
	local left, _, wide = T.HUD.Rect(mover(T, "player"))
	near(left + wide, (T.HUD.Rect(mover(T, "castbar"))) - 8, 1, "a gap beside the castbar, and no further")
end)

test("where the buttons reach too high the cards go aside instead", function()
	local T = screen(1080, 1)
	local left = T.HUD.Rect(mover(T, "target"))
	assert(left > 960 + 136 + 50, "it stays")
	assert(T.Pad.Lift() <= 40, "it rises by " .. T.Pad.Lift())
	local pl, _, pw = T.HUD.Rect(mover(T, "player"))
	near(960 - (pl + pw), left - 960, 1, "both sides alike")
end)

test("nothing moves when a trigger is pressed or a cluster hides", function()
	local T, client = start({ pad = { compact = true } })
	local before = places(T)
	client.combat = true
	for _, which in ipairs({ "left", "both", "right" }) do client:trigger(which); equal(places(T), before, which) end
	client:trigger(nil)
	equal(places(T), before)
	noErrors(client)
end)

test("clusters moved to a corner free the middle, after Edit Mode at once", function()
	local T, client = start({ pad = { x = -600, y = 110 } })
	equal(T.Pad.Top(), 0)
	near(select(2, T.HUD.Rect(mover(T, "castbar"))), 232, 1)
	local T, client = start({})
	local lifted, there = T.Pad.Lift(), places(T)
	equal(lifted > 0 and T.Pad.Top() > 0, true)
	client:padAt(3000, 110)
	client.env.EditModeManagerFrame:UpdateLayoutInfo()
	equal(T.Pad.Lift(), 0); equal(T.Pad.Top(), 0)
	near(select(2, mover(T, "castbar").frame:rect()), 232, 1)
	client:padAt(0, 110)
	-- In a fight nothing may move, and it is made up for after it.
	client.combat = true
	client.env.EditModeManagerFrame:UpdateLayoutInfo()
	near(select(2, mover(T, "castbar").frame:rect()), 232, 1)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(places(T), there)
	noErrors(client)
end)

test("a place chosen by the player stays, and so does everything with a mouse", function()
	local T = screen(1080, 0.71, { set = { ["place.pad.castbar"] = "CENTER 0.00 -100.00", ["place.pad.player"] = "CENTER -300.00 -200.00" } })
	near(select(2, T.HUD.Rect(mover(T, "castbar"))), 540 - 100 - 24, 1)
	near(select(2, T.HUD.Rect(mover(T, "player"))), 540 - 200 - 36, 1)
	local T = start({ gamepad = false })
	equal(T.Pad.Lift(), 0); equal(T.Pad.Top(), 0); equal(#T.Pad.Areas(), 0)
	near(select(2, T.HUD.Rect(mover(T, "castbar"))), 232, 1)
	near(select(2, T.HUD.Rect(mover(T, "player"))), 540 - 136 - 36, 1)
end)

test("a place of the buttons that the game hides moves nothing", function()
	local T, client = start({ before = function(env)
		local x = Fake.hide(900)
		rawset(env.GamepadMainActionBarFrame, "GetCenter", function() return x, 211 end)
	end })
	equal(#T.Pad.Areas(), 0)
	equal(T.Pad.Lift(), 0)
	noErrors(client)
end)

-- The game's own place for it with a controller: RIGHT at BOTTOM of the screen, -28, 128, 230 by 38
-- (EditModePresetLayouts.lua:767-778). In units of the game, as the clusters.
local function totemsAt(client, x, y)
	local bar, scale = client.env.MultiCastActionBarFrame, client.env.GamepadMainActionBarFrame:GetEffectiveScale()
	rawset(bar, "GetEffectiveScale", function() return scale end)
	local middle = client.env.UIParent:GetWidth() / 2 / scale
	rawset(bar, "GetLeft", function() return middle + x - 230 end)
	rawset(bar, "GetRight", function() return middle + x end)
	rawset(bar, "GetBottom", function() return y - 19 end)
	rawset(bar, "GetTop", function() return y + 19 end)
end

test("a shaman's totems count as buttons of the game: our parts rise above them", function()
	local T, client = screen(1080, 0.71, { class = "SHAMAN" })
	local before, count = places(T), #T.Pad.Areas()
	totemsAt(client, -28, 128)
	client:totems(4, true, true)
	equal(#T.Pad.Areas(), count + 1)
	equal(places(T), before, "where the game puts them they lie among the clusters, so nothing of ours moves")
	noErrors(client)

	-- Moved above the clusters, where the castbar stands.
	totemsAt(client, 115, 390)
	client.env.EditModeManagerFrame:UpdateLayoutInfo()
	for _, id in ipairs(PARTS) do
		local left, bottom, wide, high = T.HUD.Rect(mover(T, id))
		stand(T, id, left, bottom, left + wide, bottom + high)
	end
	assert(places(T) ~= before, "nothing rose")
	noErrors(client)
end)

test("the first totem is learned: our parts make room at once, after a fight if there is one", function()
	local T, client = screen(1080, 0.71, { class = "SHAMAN" })
	totemsAt(client, 115, 390)
	local castbar = mover(T, "castbar").frame
	local low = select(2, castbar:rect())
	client.combat = true
	client:totems(1, false, false)
	equal(select(2, castbar:rect()), low)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	local risen = select(2, castbar:rect())
	assert(risen > low, "still on the totems")
	-- A vehicle hides the bar for a while. Nothing jumps for that.
	client.env.MultiCastActionBarFrame:Hide()
	client.env.EditModeManagerFrame:UpdateLayoutInfo()
	equal(select(2, castbar:rect()), risen)
	noErrors(client)
end)

test("a hidden place of the totems moves nothing", function()
	local T, client = screen(1080, 0.71, { class = "SHAMAN" })
	local before, count = places(T), #T.Pad.Areas()
	totemsAt(client, 115, 390)
	rawset(client.env.MultiCastActionBarFrame, "GetTop", function() return Fake.hide(900) end)
	client:totems(4, true, true)
	equal(#T.Pad.Areas(), count)
	equal(places(T), before)
	noErrors(client)
end)
