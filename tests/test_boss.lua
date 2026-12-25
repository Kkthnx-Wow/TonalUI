local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	if options.before then options.before(client) end
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return T, client
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function boss(name, more)
	local u = { name = name, level = -1, health = 600, most = 1000, power = 40, mostPower = 100, kind = "MANA", reaction = 2, rank = "worldboss" }
	for k, v in pairs(more or {}) do u[k] = v end
	return u
end

local function apart(al, ab, aw, ah, bl, bb, bw, bh)
	return al + aw <= bl or bl + bw <= al or ab + ah <= bb or bb + bh <= ab
end

test("five boss cards are ready before a fight, and the game's own are away", function()
	local T, client = start()
	equal(#T.HUD.BossCards.cards, 5)
	for i, card in ipairs(T.HUD.BossCards.cards) do
		equal(card:IsVisible(), false)
		equal(client.env["Boss" .. i .. "TargetFrame"].events and next(client.env["Boss" .. i .. "TargetFrame"].events), nil)
	end
	client.combat = true
	client:bosses({ boss("Onyxia"), boss("Lucifron", { mostPower = 0, power = 0 }) })
	local one, two = T.HUD.BossCards.cards[1], T.HUD.BossCards.cards[2]
	equal(one:IsVisible(), true)
	equal(two:IsVisible(), true)
	equal(T.HUD.BossCards.cards[3]:IsVisible(), false)
	equal(one.nameText.text, "Onyxia")
	equal(Fake.reveal(one.healthText.text), "60%")
	equal(one.rank:IsShown(), true)
	equal(one.Power.alpha, 1)
	equal(two.Power.alpha, 0, "no power, no bar")
	client:bosses(nil)
	equal(one:IsVisible(), false)
	noErrors(client)
end)

test("a boss card shows the next boss in the same place", function()
	local T, client = start()
	client:bosses({ boss("Majordomo", { marker = 8 }) })
	local one = T.HUD.BossCards.cards[1]
	equal(one.RaidTargetIndicator:IsShown(), true)
	client.combat = true
	client:bosses({ boss("Ragnaros", { health = 100 }) })
	equal(one.nameText.text, "Ragnaros")
	equal(Fake.reveal(one.healthText.text), "10%")
	equal(one.RaidTargetIndicator:IsShown(), false)
	noErrors(client)
end)

test("the target has a line around it, also when the game hides who it is", function()
	local T, client = start()
	local a, b = boss("Vek'lor"), boss("Vek'nilash")
	client:bosses({ a, b })
	local one, two = unpack(T.HUD.BossCards.cards)
	equal(one.mark.alpha, 0)
	client.combat = true
	client:target(a)
	equal(one.mark.alpha, 1)
	equal(two.mark.alpha, 0)
	client.hideTarget = true
	client:target(b)
	equal(one.mark.alpha, 0)
	equal(two.mark.alpha, 1)
	client.env.C_Secrets.CanCompareUnitTokens = function() return false end
	client:target(a)
	equal(one.mark.alpha, 0)
	equal(two.mark.alpha, 0)
	client:target(nil)
	noErrors(client)
end)

test("a cast covers the power of the boss and stays inside its card", function()
	local T, client = start({ set = { ["plate.cast"] = false } })
	client:bosses({ boss("Onyxia") })
	local one = T.HUD.BossCards.cards[1]
	client.combat = true
	client:cast("Fireball", 3, false, "boss1", true)
	equal(one.Castbar:IsVisible(), true)
	equal(Fake.reveal(one.Castbar.Text.text), "Fireball")
	equal(one.Castbar.lock.alpha, 1)
	equal(one.Power.alpha, 0)
	local l, b, r, t = one:rect()
	local cl, cb, cr, ct = one.Castbar.holder:rect()
	assert(cl > l and cb > b and cr < r and ct < t, "inside the card")
	local _, low = one.Health:rect()
	assert(ct <= low + 0.01, "below the health bar")
	client:endCast("STOP", "boss1")
	client:update(1)
	equal(one.Castbar:IsShown(), false)
	equal(one.Power.alpha, 1)
	-- Gone in the middle of a cast, and another one without a cast in its place.
	client:cast("Fireball", 3, false, "boss1")
	client:bosses(nil)
	client:endCast("STOP", "boss1")
	client:bosses({ boss("Nefarian") })
	equal(one.Castbar:IsShown(), false)
	equal(one.Power.alpha, 1)
	noErrors(client)
end)

test("only your debuffs show, beside the card", function()
	local T, client = start()
	client.combat, client.secretAuras = true, true
	client:bosses({ boss("Onyxia", { auras = { { harmful = true, icon = { 1, 0, 0 } }, { icon = { 0, 1, 0 } } } }) })
	local one = T.HUD.BossCards.cards[1]
	equal(#one.auras.groups, 1)
	equal(one.auras.groups[1].filter, "HARMFUL|PLAYER")
	local first, second = one.auras.groups[1].buttons[1], one.auras.groups[1].buttons[2]
	equal(first:IsVisible(), true)
	equal(second:IsVisible(), false)
	equal((select(3, first:rect())), (one:rect()) - T.dp(8))
	noErrors(client)
end)

test("the cards fill their block, and the block stays clear of the others", function()
	local T, client = start()
	client:bosses({ boss("A"), boss("B"), boss("C"), boss("D"), boss("E") })
	client:quest({ "Kobold Candles", { "- 5/8 Large Candle" } })
	for _, scale in ipairs({ 0.8, 1, 1.15, 1.4 }) do
		T.Settings.Set("size.scale", scale)
		client:settle()
		local holder = T.HUD.BossCards
		local l, b, r, t = holder:rect()
		local fl, _, fr, ft = holder.cards[1]:rect()
		local _, lb = holder.cards[5]:rect()
		near(fl, l, 0.01); near(fr, r, 0.01); near(ft, t, 0.01); near(lb, b, 0.01)
		for _, mover in ipairs(T.HUD.Movers) do
			-- With a large UI the screen has no room left between the target and the rows of buffs.
			local aura = mover.id == "buffs" or mover.id == "debuffs"
			if mover.id ~= "boss" and T.HUD.IsUsed(mover) and not (scale > 1 and aura) then
				local ol, ob, ow, oh = T.HUD.Rect(mover)
				assert(apart(l, b, r - l, t - b, ol, ob, ow, oh), mover.id .. " at " .. scale)
			end
		end
		local target = T.HUD.Frames.target.Castbar.holder
		local tl, tb, tr, tt = target:rect()
		assert(apart(l, b, r - l, t - b, tl, tb, tr - tl, tt - tb), "the castbar of the target at " .. scale)
		assert(r <= (client.env.ObjectiveTrackerFrame.NineSlice:rect()), "the quest tracker at " .. scale)
	end
	noErrors(client)
end)

test("a reload in a fight and a new size in combat wait for its end", function()
	local T, client = start({ before = function(client)
		client.combat = true
		client.units.boss1 = boss("Onyxia")
	end })
	equal(T.HUD.BossCards, nil)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	local one = T.HUD.BossCards.cards[1]
	equal(one.nameText.text, "Onyxia")
	client.combat = true
	local width = one:GetWidth()
	T.Settings.Set("size.scale", 1.4)
	equal(one:GetWidth(), width)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	assert(one:GetWidth() > width)
	noErrors(client)
end)

test("move mode shows the column without a boss, and the option leaves the game's own", function()
	local T, client = start()
	client.env.SlashCmdList.TONALUI("move")
	client:settle()
	local found
	for _, w in ipairs(client.widgets) do
		if w.mover and w.mover.id == "boss" and w.tag then found = w end
	end
	equal(found:IsVisible(), true)
	equal(found.label.text, "Bosses")
	noErrors(client)
	T, client = start({ set = { ["boss.on"] = false } })
	equal(T.HUD.BossCards, nil)
	equal(client.env.TonalUIBoss1, nil)
	noErrors(client)
end)

test("the cards can be tried out on the player", function()
	local T, client = start()
	for i = 1, 5 do client.env["TonalUIBoss" .. i]:SetAttribute("unit", "player") end
	client:watch()
	for _, card in ipairs(T.HUD.BossCards.cards) do
		equal(card:IsVisible(), true)
		equal(card.nameText.text, "Tester Realm")
	end
	noErrors(client)
end)

test("a raid marker leaves the skull of a boss alone", function()
	local T, client = start()
	client:bosses({ boss("Majordomo", { marker = 8 }) })
	local one = T.HUD.BossCards.cards[1]
	equal(one.rank:IsShown() and one.RaidTargetIndicator:IsShown(), true)
	assert((select(3, one.RaidTargetIndicator:rect())) <= (one.rank:rect()), "on the skull")
	noErrors(client)
end)
