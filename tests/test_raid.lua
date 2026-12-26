-- The layout of a raid: HUD/Group.lua, and what its cards show of it.
local Fake = require("fake")

local function start(set, options)
	options = options or {}
	options.saved = { version = 1, profiles = { Default = set or {} } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	return T, client
end
local function noErrors(client) equal(client.errors[1], nil, "errors") end

local KINDS = { WARRIOR = "RAGE", ROGUE = "ENERGY" }
local function member(name, changes)
	local u = { name = name, surname = "Vale", class = "WARRIOR", level = 60, health = 500, most = 1000, power = 10, mostPower = 100, reaction = 5, player = true }
	for k, v in pairs(changes or {}) do u[k] = v end
	u.kind = u.kind or KINDS[u.class] or "MANA"
	return u
end
-- n members, five in a group, beginning with group first.
local function raid(n, first)
	local list = {}
	for i = 1, n do list[i] = member("M" .. i, { group = math.floor((i - 1) / 5) + (first or 1) }) end
	return list
end
local function card(T, group, n) return T.HUD.RaidCards.headers[group]:GetAttribute("child" .. n) end
local function size(one) return one:GetWidth(), one:GetHeight() end
local function is(T, one, width, height, words)
	local w, h = size(one)
	equal(w, T.dpEven(width), words)
	equal(h, T.dpEven(height), words)
end
local function corner(one) local l, _, _, t = one:rect() return l, t end

test("cards fit themselves to the raid and start at the same corner", function()
	for _, tall in ipairs({ 1080, 1440 }) do
		local T, client = start(nil, { height = tall })
		local left, top
		for _, case in ipairs({ { 40, 92, 40 }, { 25, 92, 40 }, { 20, 120, 44 }, { 11, 120, 44 }, { 10, 144, 48 }, { 5, 144, 48 } }) do
			client:join("raid", raid(case[1]))
			client:settle()
			is(T, card(T, 1, 1), case[2], case[3], case[1] .. " members")
			local l, t = corner(card(T, 1, 1))
			left, top = left or l, top or t
			near(l, left, 0.01); near(t, top, 0.01)
			-- Where it was before: 32 from the left, and 356 above the middle.
			near(l, T.dp(32), 0.01); near(t, tall / 2 + T.dp(356), 1)
			-- Nobody stands on another.
			local seen = {}
			for group = 1, math.ceil(case[1] / 5) do
				for n = 1, 5 do
					local one = card(T, group, n)
					if one:IsVisible() then
						local a, b, c, d = one:rect()
						for _, o in ipairs(seen) do assert(a >= o[3] or c <= o[1] or b >= o[4] or d <= o[2], "on another") end
						seen[#seen + 1] = { a, b, c, d }
					end
				end
			end
			equal(#seen, case[1])
		end
		noErrors(client)
	end
end)

-- n members spread over so many groups.
local function spread(n, groups)
	local list = {}
	for i = 1, n do list[i] = member("M" .. i, { group = (i - 1) % groups + 1 }) end
	return list
end

test("the raid keeps its distance to the focus card and its castbar with cards of any size", function()
	for _, tall in ipairs({ 1080, 1440 }) do
		for _, scale in ipairs({ 1, 1.1, 1.2, 1.4 }) do
			local T, client = start({ ["size.scale"] = scale }, { height = tall })
			client.units.focus = member("Watched")
			client:watch()
			client:event("PLAYER_FOCUS_CHANGED")
			local fl, fb, fr = T.HUD.Frames.focus:rect()
			local ft = select(4, T.HUD.Frames.focus.Castbar.holder:rect())
			for _, case in ipairs({ { 5, 1 }, { 10, 2 }, { 10, 5 }, { 15, 3 }, { 20, 4 }, { 20, 6 }, { 25, 5 }, { 40, 8 } }) do
				client:join("raid", spread(case[1], case[2]))
				client:settle()
				local words = ("%d in %d groups at %s, %d"):format(case[1], case[2], scale, tall)
				-- The gap between two raid cards, counted from the line for threat or a debuff. The smallest
				-- cards have no smaller ones to give way to, so for them it is enough to stay off the focus.
				local room = T.dpEven(4)
				if card(T, 1, 1):GetWidth() == T.dpEven(92) then room = 0 end
				for group = 1, case[2] do
					for i = 1, 5 do
						local one = card(T, group, i)
						if one:IsVisible() then
							local l, b, r, t = one.threat.parent:rect()
							assert(l >= fr + room or r <= fl - room or b >= ft + room or t <= fb - room, words .. ": on the focus")
						end
					end
				end
			end
			local function expect(n, groups, width, high)
				client:join("raid", spread(n, groups)); client:settle()
				is(T, card(T, 1, 1), width, high, ("%d in %d at %s, %d"):format(n, groups, scale, tall))
			end
			-- No smaller than it takes.
			if scale == 1.2 then
				-- The third column ends a pixel or two left of the focus card, but 11 above its castbar.
				expect(10, 2, 144, 48); expect(15, 3, 120, 44); expect(20, 4, 120, 44)
			elseif scale == 1.4 then
				expect(10, 2, 120, 44); expect(20, 4, 92, 40)
			end
			noErrors(client)
		end
	end
end)

test("a focus card right beside the raid makes its cards smaller", function()
	for _, tall in ipairs({ 1080, 1440 }) do
		local T, client = start({ ["size.scale"] = 1.2 }, { height = tall })
		client.units.focus = member("Watched")
		client:watch()
		client:event("PLAYER_FOCUS_CHANGED")
		client:join("raid", spread(15, 3))
		client:settle()
		local _, b, r = card(T, 3, 3):rect()
		local clear, unit = T.dpEven(4) + T.dp(2), select(2, T.Size.Screen())
		for _, case in ipairs({ { clear, 120, 44 }, { clear - 1, 92, 40 }, { 1, 92, 40 }, { clear, 120, 44 } }) do
			-- Places are kept in dp.
			T.Settings.SetPosition("focus", "BOTTOMLEFT", (r + case[1]) / unit, b / unit)
			T.HUD.Frames.focus.mover.update()
			T.Fire("PlacesChanged")
			client:settle()
			near((T.HUD.Frames.focus:rect()), r + case[1], 0.01)
			is(T, card(T, 1, 1), case[2], case[3], case[1] .. " pixels beside it")
		end
		noErrors(client)
	end
end)

test("empty groups leave no hole, and in a fight nothing moves but newcomers have a card", function()
	local T, client = start()
	client:join("raid", raid(10, 3))
	client:settle()
	local l = corner(card(T, 3, 1))
	near(l, T.dp(32), 0.01, "group 3 stands first")
	client.combat = true
	local list = raid(10, 3)
	list[11] = member("Late", { group = 1 })
	client:join("raid", list)
	is(T, card(T, 3, 1), 144, 48, "waits")
	equal(card(T, 1, 1):IsVisible(), true)
	local nl = card(T, 1, 1):rect()
	assert(nl >= select(3, card(T, 4, 1):rect()), "on another group")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	is(T, card(T, 3, 1), 120, 44, "after the fight")
	near((corner(card(T, 1, 1))), T.dp(32), 0.01, "group 1 is first again")
	noErrors(client)
end)

test("the roster may be hidden", function()
	local T, client = start()
	client:join("raid", raid(10))
	client:settle()
	client.hideRoster = true
	client:join("raid", raid(12))
	client:settle()
	is(T, card(T, 1, 1), 144, 48, "stays as it was")
	-- Also when something else lays it out again.
	client.hideRoster = false
	client:join("raid", raid(10, 3))
	client:settle()
	client.hideRoster = true
	T.Settings.Set("group.target", false)
	is(T, card(T, 3, 1), 144, 48, "after an option")
	near((corner(card(T, 3, 1))), T.dp(32), 0.01, "after an option")
	T.Settings.Set("size.scale", 1.2)
	near((corner(card(T, 3, 1))), T.dp(32), 0.01, "at another size")
	is(T, card(T, 3, 1), 144, 48, "at another size")
	-- But nothing is taken over from one raid to the next.
	client:join("party", {})
	client:join("raid", raid(40))
	client:settle()
	is(T, card(T, 1, 1), 92, 40, "a new raid that is hidden")
	near((corner(card(T, 1, 1))), T.dp(32), 0.01, "a new raid that is hidden")
	noErrors(client)
end)

test("sorted by role the raid starts at its corner, whatever groups are used", function()
	for _, flow in ipairs({ "columns", "rows" }) do
		local T, client = start({ ["raid.flow"] = flow, ["group.sort"] = "role" })
		local header = T.HUD.RaidCards.headers[1]
		for _, case in ipairs({ { raid(10), 144, 48 }, { raid(10, 2), 144, 48 }, { raid(10, 4), 144, 48 }, { spread(10, 6), 144, 48 }, { spread(20, 8), 120, 44 }, { raid(25, 2), 92, 40 } }) do
			client:join("raid", case[1])
			client:settle()
			local first, words = header:GetAttribute("child1"), flow .. ", " .. #case[1] .. " from group " .. case[1][1].group
			local l, t = corner(first)
			near(l, T.dp(32), 0.01, words); near(t, 540 + T.dp(356), 1, words)
			is(T, first, case[2], case[3], words)
		end
		noErrors(client)
	end
end)

test("another order counts after a reload, and the numbers wait for it too", function()
	local T, client = start({ ["raid.numbers"] = true })
	client:join("raid", raid(10))
	client:settle()
	local _, top = corner(card(T, 1, 1))
	T.Settings.Set("group.sort", "role")
	T.HUD.RaidCards.mover.update()
	client:event("GROUP_ROSTER_UPDATE")
	equal(T.HUD.RaidCards.numbers[1]:IsShown(), true)
	near((select(2, corner(card(T, 1, 1)))), top, 0.01)
	T, client = start({ ["raid.numbers"] = true, ["group.sort"] = "role" })
	client:join("raid", raid(10))
	client:settle()
	_, top = corner(card(T, 1, 1))
	T.Settings.Set("group.sort", "group")
	T.HUD.RaidCards.mover.update()
	near((select(2, corner(card(T, 1, 1)))), top, 0.01, "no room without numbers")
	noErrors(client)
end)

test("without the fit an unmoved raid stands exactly where version 1.0.0 had it", function()
	for _, case in ipairs({ { 1080, 1 }, { 1440, 1 }, { 1200, 1 }, { 1200, 1.2 }, { 1440, 1.4 }, { 2160, 1 } }) do
		local T, client = start({ ["raid.fit"] = false, ["size.scale"] = case[2] }, { height = case[1] })
		client:join("raid", raid(40))
		client:settle()
		local l, t = corner(card(T, 1, 1))
		-- Then the middle of the block was 248 above the middle of the screen.
		local high = 5 * (T.dpEven(40) + T.dpEven(4)) - T.dpEven(4)
		near(l, T.dp(32), 0.01); near(t, case[1] / 2 + T.dp(248) + high / 2, 0.01, case[1] .. " at " .. case[2])
		noErrors(client)
	end
end)

test("without the fit the player sets the size, and every group keeps its column", function()
	local T, client = start({ ["raid.fit"] = false })
	client:join("raid", raid(10, 3))
	client:settle()
	is(T, card(T, 3, 1), 92, 40, "as before")
	near((corner(card(T, 3, 1))), T.dp(32) + 2 * (T.dpEven(92) + T.dpEven(4)), 0.01)
	T.Settings.Set("raid.width", 160)
	T.Settings.Set("raid.height", 64)
	is(T, card(T, 3, 1), 160, 64)
	noErrors(client)
end)

test("a raid that was moved keeps its place", function()
	-- As a profile of version 1.0.0 has it: the block was 764 by 216.
	for _, case in ipairs({ { "TOPLEFT", 40, -100 }, { "LEFT", 40, 60 }, { "BOTTOMLEFT", 40, 200 }, { "", 20, 30 } }) do
		local point = case[1] ~= "" and case[1] or "CENTER"
		local T, client = start()
		T.Settings.SetPosition("raid", point, case[2], case[3])
		T.HUD.RaidCards.mover.update()
		client:join("raid", raid(40))
		client:settle()
		local l, t = corner(card(T, 1, 1))
		local width, height = client.width, client.height
		local left = point:find("LEFT") and case[2] or (width - 764) / 2 + case[2]
		local top = point:find("TOP") and height + case[3] or point:find("BOTTOM") and case[3] + 216 or height / 2 + case[3] + 108
		near(l, left, 1, point); near(t, top, 1, point)
		noErrors(client)
	end
end)

test("groups in rows, sorted by group and by role", function()
	for _, sort in ipairs({ "group", "role" }) do
		local T, client = start({ ["raid.flow"] = "rows", ["group.sort"] = sort })
		client:join("raid", raid(25))
		client:settle()
		local first, second, below
		if sort == "group" then
			first, second, below = card(T, 1, 1), card(T, 1, 2), card(T, 2, 1)
		else
			local header = T.HUD.RaidCards.headers[1]
			first, second, below = header:GetAttribute("child1"), header:GetAttribute("child2"), header:GetAttribute("child6")
		end
		local l, b, r, t = first:rect()
		local sl, _, _, st = second:rect()
		local bl, _, _, bt = below:rect()
		near(sl, r + T.dpEven(4), 0.01, sort); near(st, t, 0.01, sort)
		near(bl, l, 0.01, sort); near(bt, b - T.dpEven(4), 0.01, sort)
		T.Settings.Set("raid.flow", "columns")
		near((second:rect()), l, 0.01, sort .. ": back to columns")
		noErrors(client)
	end
end)

test("numbers stand at the groups that have members", function()
	local T, client = start({ ["raid.numbers"] = true })
	client:join("raid", raid(10, 2))
	client:settle()
	local numbers = T.HUD.RaidCards.numbers
	for group = 1, 8 do equal(numbers[group]:IsShown(), group == 2 or group == 3, "group " .. group) end
	for _, flow in ipairs({ "columns", "rows" }) do
		T.Settings.Set("raid.flow", flow)
		for group = 2, 3 do
			equal(tostring(numbers[group].text), tostring(group))
			local l, b, r, t = numbers[group]:rect()
			local cl, cb, cr, ct = card(T, group, 1):rect()
			if flow == "columns" then
				assert(b >= ct - 0.01, "on the card"); near((l + r) / 2, (cl + cr) / 2, 1)
			else
				assert(r <= cl + 0.01, "on the card"); near((b + t) / 2, (cb + ct) / 2, 1)
			end
		end
	end
	-- They go with the group, also in a fight.
	client.combat = true
	client:join("raid", raid(5, 2))
	equal(numbers[3]:IsShown(), false)
	client:join("party", {})
	equal(numbers[2]:IsShown(), false)
	client.combat = false
	T.Settings.Set("raid.numbers", false)
	client:join("raid", raid(5))
	equal(numbers[1]:IsShown(), false)
	noErrors(client)
end)

test("your target has a line on the edge of its card, also when that is hidden", function()
	local T, client = start()
	local list = raid(5)
	client:join("raid", list)
	client:target(list[2])
	local one, two = card(T, 1, 1), card(T, 1, 2)
	equal(one.chosen.alpha, 0)
	equal(two.chosen.alpha, 1)
	client.units.target = list[1]
	client.combat = true
	client:event("PLAYER_TARGET_CHANGED")
	equal(one.chosen.alpha, 1); equal(two.chosen.alpha, 0)
	local l = one:rect()
	near((one.chosen.parent:rect()) - l, 0, 0.01)
	client.combat = false
	client:settle()
	T.Settings.Set("group.target", false)
	equal(one.chosen.alpha, 0)
	client:event("PLAYER_TARGET_CHANGED")
	equal(one.chosen.alpha, 0)
	-- The game may hide who that is.
	T.Settings.Set("group.target", true)
	client.hideTarget = true
	client:event("PLAYER_TARGET_CHANGED")
	equal(Fake.reveal(one.chosen.alpha), 1)
	equal(Fake.reveal(two.chosen.alpha), 0)
	noErrors(client)
end)

local function mana(one) return one.Power:IsVisible() end

test("healers show their mana, by role or by class", function()
	local T, client = start()
	local priest = member("Heal", { class = "PRIEST", group = 1, power = 40 })
	local druid = member("Bear", { class = "DRUID", kind = "RAGE", group = 1 })
	local mage, warrior = member("Mage", { class = "MAGE", group = 1 }), member("War", { group = 1 })
	local list = { priest, druid, mage, warrior }
	client:join("raid", list)
	client:settle()
	local function expect(words, ...)
		for i, want in ipairs({ ... }) do equal(mana(card(T, 1, i)), want, words .. ", card " .. i) end
	end
	expect("nobody has a role", true, true, false, false)
	priest.role, druid.role, mage.role, warrior.role = "DAMAGER", "HEALER", "DAMAGER", "TANK"
	client.time = client.time + 1
	client:event("PLAYER_ROLES_ASSIGNED")
	expect("roles", false, true, false, false)
	T.Settings.Set("raid.power", "mana")
	expect("all with mana, also the druid in a form", true, true, true, false)
	T.Settings.Set("raid.power", "none")
	expect("off", false, false, false, false)
	T.Settings.Set("raid.power", "healers")
	client.hideRoles, client.time = true, client.time + 1
	client:event("PLAYER_ROLES_ASSIGNED")
	expect("hidden roles", true, true, false, false)
	-- Each card asks about its own person: the roles of others change nothing.
	client.hideRoles, client.time = nil, client.time + 1
	priest.role, druid.role, mage.role = nil, "TANK", "HEALER"
	client:event("PLAYER_ROLES_ASSIGNED")
	expect("only some have a role", true, false, true, false)
	client:join("raid", { priest })
	expect("the others have left", true)
	client:join("raid", { priest, druid, mage, warrior })
	expect("and are back", true, false, true, false)
	noErrors(client)
end)

test("a class that comes late brings the line", function()
	local T, client = start()
	local priest = member("Heal", { class = "PRIEST", group = 1 })
	priest.class = nil
	client:join("raid", { priest })
	client:settle()
	equal(mana(card(T, 1, 1)), false)
	priest.class = "PRIEST"
	client.combat = true
	client:event("UNIT_NAME_UPDATE", "raid1")
	equal(mana(card(T, 1, 1)), true)
	noErrors(client)
end)

test("a druid in a form shows mana, and what is behind the bar follows mana too", function()
	for _, who in ipairs({ "healers", "mana" }) do
		local T, client = start({ ["raid.power"] = who })
		local druid = member("Bear", { class = "DRUID", kind = "MANA", group = 1, mana = 40, mostMana = 100 })
		client:join("raid", { druid })
		client:settle()
		local one = card(T, 1, 1)
		equal(mana(one), true, who)
		druid.kind, druid.power = "RAGE", 0
		client:event("UNIT_DISPLAYPOWER", "raid1")
		equal(mana(one), true, who .. ", as a bear")
		one:UpdateAllElements("ForceUpdate")
		equal(Fake.reveal(one.Power.whole.alpha), 0, "the bar has a gap")
		near(Fake.reveal(one.Power.trackShape.alpha), 0.3, 0.01)
		druid.power, druid.mana = 50, 0
		one:UpdateAllElements("ForceUpdate")
		near(Fake.reveal(one.Power.whole.alpha), 0.3, 0.01, "no mana, no gap")
		noErrors(client)
	end
	local T, client = start({ ["raid.power"] = "mana" })
	client.hidePowerType = true
	client:join("raid", { member("Mage", { class = "MAGE", group = 1 }) })
	equal(mana(card(T, 1, 1)), false, "hidden kind")
	noErrors(client)
end)

test("mana lies neither on the health bar nor on the line for your target", function()
	for _, tall in ipairs({ 1080, 1440 }) do
		local T, client = start({ ["raid.fit"] = false }, { height = tall })
		client:join("raid", { member("Heal", { class = "PRIEST", group = 1 }), member("War", { group = 1 }) })
		client:settle()
		local with, without = card(T, 1, 1), card(T, 1, 2)
		for _, scale in ipairs({ 0.8, 1, 1.2, 1.4 }) do
			T.Settings.Set("size.scale", scale)
			for _, high in ipairs({ 40, 44, 48, 64 }) do
				T.Settings.Set("raid.height", high)
				local words = (" (%d at %s, %d)"):format(high, scale, tall)
				local _, b, _, t = with.Power:rect()
				local free = select(2, with.Health:rect()) - t
				assert(free >= (scale < 1 and 1 or 2), "only " .. free .. " free below the health bar" .. words)
				local line = select(2, with.chosen.parent:rect()) + T.dp(4)
				assert(b >= line, "on the line for your target by " .. line - b .. words)
				assert(select(4, with.Health:rect()) <= select(2, with.nameText:rect()) + 1, "on the name" .. words)
				local function down(one) return select(4, one:rect()) - select(4, one.Health:rect()) end
				assert(down(with) < down(without), "gives way upwards" .. words)
			end
		end
		T.Settings.Set("size.scale", 1)
		T.Settings.Set("raid.height", 40)
		near(select(4, without:rect()) - select(4, without.Health:rect()), T.dp(24), 0.01, "as before")
		noErrors(client)
	end
end)

test("debuff, defensive and sign leave the health bar free above a line of mana", function()
	for _, tall in ipairs({ 1080, 1440 }) do
		for _, scale in ipairs({ 1, 1.2, 1.4 }) do
			local T, client = start({ ["size.scale"] = scale }, { height = tall, class = "PRIEST" })
			local list = raid(40)
			list[1].class, list[1].kind = "PRIEST", "MANA"
			list[1].auras = { { harmful = true, removable = true, icon = { 1, 0, 0 } }, { defensive = true, icon = { 1, 1, 0 } } }
			client:join("raid", list)
			client:settle()
			local one = card(T, 1, 1)
			equal(one.mana, true)
			local top = select(4, one.Health:rect())
			-- With other sizes 18 dp may round up by a pixel.
			local over = scale > 1 and 1 or 0
			for name, sign in pairs({ debuff = one.auras.slots.removable, defensive = one.help.slots.defensive, notice = one.notice }) do
				local _, b, _, t = sign:rect()
				assert(b >= top - over, ("%s %s into the bar at %s, %d"):format(name, top - b, scale, tall))
				assert(t <= select(4, one:rect()) - 1, name .. " leaves the card")
			end
			near((select(4, one.notice:rect())), (select(4, one.auras.slots.removable:rect())), 0.01, "the sign covers the debuff")
			noErrors(client)
		end
	end
end)

test("a card without the line hears nothing about power", function()
	local T, client = start()
	client:join("raid", { member("War", { group = 1 }), member("Heal", { class = "PRIEST", group = 1 }) })
	client:settle()
	equal(card(T, 1, 1):IsElementEnabled("Power") or false, false)
	equal(card(T, 1, 2):IsElementEnabled("Power"), true)
	-- The same card for a healer, in a fight.
	client.combat = true
	client:join("raid", { member("Heal", { class = "PRIEST", group = 1 }), member("War", { group = 1 }) })
	equal(mana(card(T, 1, 1)), true)
	equal(mana(card(T, 1, 2)), false)
	noErrors(client)
end)

test("the page asks for a size only where it counts", function()
	local T, client = start()
	T.Window.Open("groups")
	local function seen(text)
		local n = 0
		for _, w in ipairs(client.widgets) do if w.text == text and w:IsVisible() then n = n + 1 end end
		return n
	end
	equal(seen("Of a raid card"), 0)
	T.Settings.Set("raid.fit", false)
	equal(seen("Of a raid card"), 2)
	noErrors(client)
end)

test("a change in the group makes no frames", function()
	local T, client = start()
	client:join("raid", raid(10))
	client:settle()
	client.combat = true
	local widgets = #client.widgets
	-- Healers too, whose cards get a line.
	local list = raid(40)
	for i = 1, 40, 2 do list[i].class, list[i].kind = "PRIEST", "MANA" end
	client:join("raid", list)
	client:event("PLAYER_TARGET_CHANGED")
	equal(mana(card(T, 8, 2)), true)
	equal(#client.widgets, widgets)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	equal(#client.widgets, widgets)
	noErrors(client)
end)
