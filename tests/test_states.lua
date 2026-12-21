local Fake = require("fake")

local function start(options)
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	return T, client
end

local function noErrors(client)
	equal(client.errors[1], nil, "errors")
end

local function creature(changes)
	local u = { name = "Hederine Slayer", class = "WARRIOR", level = 59, health = 610, most = 1000, power = 0, mostPower = 0, kind = "MANA", reaction = 2 }
	for k, v in pairs(changes or {}) do u[k] = v end
	return u
end

local function visible(container, key)
	local n, last = 0, nil
	for _, group in ipairs(container.groups) do
		if group.key == key then
			for _, b in ipairs(group.buttons) do if b:IsShown() then n, last = n + 1, b end end
		end
	end
	return n, last
end

test("the target's castbar shows casts it may not read, with a lock", function()
	local T, client = start()
	client:target(creature())
	local card = T.HUD.Frames.target
	local bar = card.Castbar
	equal(bar:IsVisible(), false)
	client:cast("Shadow Bolt", 2, false, "target", true)
	equal(bar:IsVisible(), true)
	equal(bar.Text.text, "Shadow Bolt")
	equal(bar.lock.alpha, 1)
	equal(bar.over.alpha, 1)
	equal(bar.role, "primary")
	client:event("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
	equal(bar.lock.alpha, 0)
	client:update(1)
	equal(bar.Time.text, "1.0")
	client:cast("Mind Flay", 3, true, "target")
	equal(bar.role, "tertiary")
	equal(bar.lock.alpha, 0)
	equal(T.HUD.Frames.player.Castbar:IsVisible(), false)
	noErrors(client)
end)

test("an interrupt is not shown on the next target, a running cast is", function()
	local T, client = start()
	client:target(creature())
	local bar = T.HUD.Frames.target.Castbar
	client:cast("Shadow Bolt", 2, false, "target", true)
	client:endCast("INTERRUPTED", "target")
	equal(bar.Text.text, "Interrupted")
	equal(bar.lock.alpha, 0)
	client:target(creature({ name = "Other" }))
	equal(bar:IsVisible(), false)
	client:cast("Heal", 2, false, "target")
	client:target(creature({ name = "Third" }))
	equal(bar:IsVisible(), true)
	equal(bar.Text.text, "Heal")
	noErrors(client)
end)

test("a castbar moves and scales with its card", function()
	local T, client = start()
	client:target(creature())
	client:cast("Heal", 2, false, "target")
	local card = T.HUD.Frames.target
	for _, scale in ipairs({ 1, 1.4 }) do
		T.Settings.Set("size.scale", scale)
		T.HUD.MoveTo(card.mover, 400, 500)
		local l, _, r, t = card:rect()
		local al, ab = card.Castbar.picture:rect()
		equal(al, l + T.dp(8))
		equal(ab > t, true)
		local _, _, br = card.Castbar:rect()
		equal(br, r - T.dp(12))
	end
	noErrors(client)
end)

test("debuffs come first, then buffs, and they follow the target", function()
	local T, client = start()
	local blue = { 0, 0, 1 }
	local auras = {}
	for i = 1, 10 do auras[#auras + 1] = { harmful = true, icon = blue, count = i } end
	auras[#auras + 1] = { icon = blue, time = "5 m" }
	client:target(creature({ auras = auras }))
	local card = T.HUD.Frames.target
	equal((visible(card.auras, "debuffs")), 8)
	local n, buff = visible(card.auras, "buffs")
	equal(n, 1)
	equal(buff.timeLabel.text, "5 m")
	local l, b = card:rect()
	local bl, _, _, bt = buff:rect()
	equal(bl, l)
	equal(bt, b - T.dp(8) - T.dp(28) - T.dp(4), "second row")
	equal(buff.clicks, false, "the mouse clicks through")
	client:target(creature())
	equal((visible(card.auras, "debuffs")), 0)
	equal(T.HUD.Frames.player.auras, nil)
	noErrors(client)
end)

test("a new size reaches the aura icons once they are not locked", function()
	local T, client = start()
	client:target(creature({ auras = { { icon = { 1, 0, 0 } } } }))
	local _, buff = visible(T.HUD.Frames.target.auras, "buffs")
	client.secretAuras = true
	T.Settings.Set("size.scale", 1.4)
	equal(buff:GetWidth(), 28)
	client.secretAuras = false
	client:event("ADDON_RESTRICTION_STATE_CHANGED", 1, 0)
	client:update(0.01)
	equal(buff:GetWidth(), T.dp(28))
	equal(buff.icon:GetWidth(), T.dp(28))
	client.combat = true
	T.Settings.Set("size.scale", 1)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:update(0.01)
	equal(buff:GetWidth(), 28)
	noErrors(client)
end)

test("the player's signs: combat, resting, threat, leader", function()
	local T, client = start()
	local card, u = T.HUD.Frames.player, client.units.player
	equal(card.status:IsShown(), false)
	client.resting = true
	client:event("PLAYER_UPDATE_RESTING")
	equal(card.status.glyph.icon, "bedtime")
	u.fighting, u.threat = true, 3
	client:event("PLAYER_REGEN_DISABLED")
	client:event("UNIT_THREAT_SITUATION_UPDATE", "player")
	equal(card.status.glyph.icon, "swords")
	equal(card.threat:IsShown(), true)
	u.threat = Fake.hide(3)
	client:event("UNIT_THREAT_SITUATION_UPDATE", "player")
	equal(card.threat:IsShown(), false, "a hidden threat")
	u.threat = 1
	client:event("UNIT_THREAT_SITUATION_UPDATE", "player")
	equal(card.threat:IsShown(), false, "high, but not attacked")
	u.leader = true
	client:event("PARTY_LEADER_CHANGED")
	equal(card.rank.glyph.icon, "crown")
	noErrors(client)
end)

test("the target's signs: elite, PvP and raid marker", function()
	local T, client = start()
	local card = T.HUD.Frames.target
	client:target(creature({ rank = "elite", marker = 8 }))
	equal(card.rank.glyph.icon, "star")
	equal(card.status:IsShown(), false)
	equal(card.RaidTargetIndicator:IsShown(), true)
	client:target(creature({ player = true, pvp = true }))
	equal(card.rank:IsShown(), false)
	equal(card.status.glyph.icon, "flag")
	equal(card.RaidTargetIndicator:IsShown(), false)
	client:target(creature({ player = true, pvp = true, leader = true, hidden = true }))
	equal(card.status:IsShown(), false, "hidden answers show nothing")
	equal(card.rank:IsShown(), false)
	noErrors(client)
end)

test("combo points are for rogues and for druids in cat form", function()
	local T, client = start()
	equal(T.HUD.Frames.player.combo, nil)

	T, client = start({ class = "DRUID" })
	local card = T.HUD.Frames.player
	equal(card.combo:IsShown(), false)
	client.combo = 3
	client:target(creature())
	client.units.player.kind = "ENERGY"
	client:event("UNIT_DISPLAYPOWER", "player")
	equal(card.combo:IsShown(), true)
	for i, pill in ipairs(card.combo.pills) do
		equal(pill.clip:GetWidth(), i <= 3 and pill:GetWidth() or 0, "pill " .. i)
	end
	client:target(nil)
	equal(card.combo.pills[1].clip:GetWidth(), 0)
	noErrors(client)
end)

test("heals on their way and shields past full health", function()
	local T, client = start()
	client:target(creature({ health = 500, coming = 200 }))
	local health = T.HUD.Frames.target.Health
	near(health.active:GetWidth() / health:GetWidth(), 0.5, 0.001)
	near(health.coming:GetWidth() / health:GetWidth(), 0.7, 0.001)
	equal(health.OverDamageAbsorbIndicator.alpha, 0)
	client.units.target.shielded = true
	client:event("UNIT_ABSORB_AMOUNT_CHANGED", "target")
	equal(health.OverDamageAbsorbIndicator.alpha, 1)
	client.units.target.dead = true
	client:event("UNIT_HEALTH", "target")
	equal(health.comingShape.alpha, 0)
	client.units.target.dead = false
	client:event("UNIT_HEALTH", "target")
	equal(health.comingShape.alpha, 0.5)
	T.Settings.Set("size.scale", 1.4)
	client:event("UNIT_HEAL_PREDICTION", "target")
	near(health.coming:GetWidth() / health:GetWidth(), 0.7, 0.002)
	noErrors(client)
end)

test("a hunter's pet shows its mood, others do not", function()
	local T, client = start({ class = "HUNTER" })
	client.units.pet = creature({ name = "Ashpaw", reaction = 5 })
	client.mood = 1
	client:watch()
	client:event("UNIT_PET", "player")
	local pet = T.HUD.Frames.pet
	equal(pet.mood.icon, "sentiment_dissatisfied")
	equal(pet.mood:IsShown(), true)
	client.mood = 3
	client:event("UNIT_HAPPINESS", "pet")
	equal(pet.mood.icon, "sentiment_satisfied")
	client.mood = nil
	client:event("UNIT_HAPPINESS", "pet")
	equal(pet.mood:IsShown(), false)
	noErrors(client)
end)

test("a fight with casts, auras and new targets touches nothing protected", function()
	local T, client = start({ class = "ROGUE" })
	client.units.player.kind = "ENERGY"
	client.combat, client.secretAuras = true, true
	for i = 1, 3 do
		client:target(creature({ rank = "rare", marker = i, auras = { { harmful = true, icon = { 1, 0, 0 } } } }))
		client:cast("Heal", 2, false, "target", true)
		client:endCast("INTERRUPTED", "target")
		client.combo = i
		client:event("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")
		client:event("UNIT_THREAT_SITUATION_UPDATE", "player")
	end
	T.Settings.Set("theme.dark", false)
	T.Settings.Set("size.scale", 1.2)
	client:settle()
	noErrors(client)
end)

test("without the game's aura container the rest still works", function()
	local client = Fake.new()
	client.env.AnchorUtil = nil
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	equal(#client.errors > 0, true)
	equal(T.HUD.Frames.target.auras, nil)
	equal(T.HUD.Frames.focus ~= nil, true)
	client:target(creature())
	equal(T.HUD.Frames.target.healthText.text, "61%")
end)

test("combo points that move to a new target show without a power event", function()
	local T, client = start({ class = "ROGUE" })
	client.units.player.kind, client.combo = "ENERGY", 0
	client:target(creature())
	client.combo = 1
	client:event("COMBO_TARGET_CHANGED")
	local pill = T.HUD.Frames.player.combo.pills[1]
	equal(pill.clip:GetWidth(), pill:GetWidth())
	noErrors(client)
end)
