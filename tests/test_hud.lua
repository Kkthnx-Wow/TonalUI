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

local function sameColor(texture, r, g, b)
	near(texture.painted[1], r, 0.001, "red")
	near(texture.painted[2], g, 0.001, "green")
	near(texture.painted[3], b, 0.001, "blue")
end

local function share(bar)
	local l, _, r = bar.active:rect()
	return (r - l) / bar:GetWidth()
end

test("the player card shows name, level, health and power", function()
	local T, client = start()
	local card = T.HUD.Frames.player
	equal(card:IsVisible(), true)
	equal(card.nameText.text, "Tester Realm")
	equal(card.levelText.text, "60")
	equal(card.healthText.text, "2.8K")
	near(share(card.Health), 2800 / 3400, 0.001)
	near(share(card.Power), 2500 / 4000, 0.001)
	equal(T.HUD.Frames.target:IsVisible(), false)
	noErrors(client)
end)

test("an empty power bar of someone else has a whole track, a filled one the usual", function()
	local T, client = start()
	client:target(creature({ power = 0, mostPower = 100 }))
	local power = T.HUD.Frames.target.Power
	equal(power:IsVisible(), true)
	near(Fake.reveal(power.trackShape.alpha), 0, 0.001); assert(Fake.reveal(power.whole.alpha) > 0)
	local l, _, r = power.whole:rect()
	local bl, _, br = power:rect()
	near(l, bl, 0.01); near(r, br, 0.01)
	client:target(creature({ power = 40, mostPower = 100 }))
	near(Fake.reveal(power.whole.alpha), 0, 0.001); assert(Fake.reveal(power.trackShape.alpha) > 0)
	noErrors(client)
end)

test("the gap and the track follow the fill, and stay inside the bar", function()
	local T, client = start()
	local bar = T.HUD.Frames.player.Health
	local _, _, activeRight = bar.active:rect()
	local trackLeft, _, trackRight = bar.track:rect()
	local _, _, right = bar:rect()
	near(trackLeft - activeRight, T.dp(4), 0.001)
	equal(trackRight, right)
	equal(bar.track.parent.clips, true, "a full bar cuts off its track")
	noErrors(client)
end)

test("a target shows percent, and its states", function()
	local T, client = start()
	local card = T.HUD.Frames.target
	client:target(creature())
	equal(card:IsVisible(), true)
	equal(card.healthText.text, "61%")
	sameColor(card.Health.activeShape, T.Theme.Color("nightDanger"))
	equal(card.Health.over.alpha, 0)
	near(share(card.Power), 0, 0.001, "no mana")
	near(card.Power.track:GetWidth(), card.Power:GetWidth(), 0.001, "an empty bar is all track")

	client.units.target.health = 200
	client:event("UNIT_HEALTH", "target")
	equal(card.healthText.text, "20%")
	equal(card.Health.over.alpha, 1)

	client.units.target.dead = true
	client:event("UNIT_HEALTH", "target")
	equal(card.healthText.text, "Dead")
	equal(card.Health.over.alpha, 0)

	client:target(creature({ level = -1, tapped = true }))
	equal(card.levelText.text, "??")
	sameColor(card.Health.activeShape, T.Theme.Color("outline"))

	client:target(creature({ player = true, offline = true }))
	equal(card.healthText.text, "Offline")
	equal(card.alpha, 0.6)
	near(share(card.Health), 0, 0.001)
	client:target(creature({ player = true, ghost = true, health = 1 }))
	equal(card.healthText.text, "Ghost")
	equal(card.alpha, 1)
	client:target(nil)
	equal(card:IsVisible(), false)
	noErrors(client)
end)

test("names, classes and amounts that cannot be read are still shown", function()
	local T, client = start()
	client:target(creature({ name = "Seriane", surname = "Vale", class = "PALADIN", player = true, hidden = true, reaction = 5 }))
	local card = T.HUD.Frames.target
	equal(card.nameText.text, "Seriane")
	sameColor(card.Health.activeShape, T.Color.FromHex("#F48CBA"))
	noErrors(client)
end)

test("a new target does not glide from the old one, but changes do", function()
	local T, client = start()
	client:target(creature())
	local health = T.HUD.Frames.target.Health
	equal(health.how, 0)
	client:event("UNIT_HEALTH", "target")
	equal(health.how, 1)
	T.Settings.Set("motion.reduce", true)
	equal(T.HUD.Frames.player.Health.smoothing, 0, "the player too")
	client:target(creature())
	client:event("UNIT_HEALTH", "target")
	equal(health.how, 0)
	noErrors(client)
end)

test("the theme recolors the HUD", function()
	local T, client = start()
	client:target(creature())
	T.Settings.Set("theme.dark", false)
	sameColor(T.HUD.Frames.target.Health.activeShape, T.Theme.Color("nightDanger"))
	local r, g, b = T.Color.FromHex("#3FC7EB")
	sameColor(T.HUD.Frames.player.Health.activeShape, T.Theme.Primary(r, g, b))
	noErrors(client)
end)

test("a new size waits for the end of combat", function()
	local T, client = start()
	local card = T.HUD.Frames.player
	local before = card:GetWidth()
	client.combat = true
	T.Settings.Set("size.scale", 1.4)
	equal(card:GetWidth(), before)
	local face = card.ring:GetWidth()
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(card:GetWidth(), T.dpEven(264))
	equal(face, 48, "the inside waits too")
	equal(card.ring:GetWidth(), T.dpEven(48))
	equal(card.Castbar:GetHeight(), 2 * T.dp(4))
	noErrors(client)
end)

test("the HUD waits when it is loaded in combat", function()
	local client = Fake.new()
	local T = client:loadAll()
	client.combat = true
	client:event("PLAYER_LOGIN")
	equal(T.HUD.Frames.player, nil)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(T.HUD.Frames.player:IsVisible(), true)
	equal(T.HUD.Frames.player.healthText.text, "2.8K", "filled without a loading screen")
	noErrors(client)
end)

test("changes of target in combat touch nothing protected", function()
	local T, client = start()
	client.combat = true
	for _, u in ipairs({ creature(), creature({ dead = true }), creature({ player = true, offline = true }) }) do
		client:target(u)
		client:event("UNIT_HEALTH", "target")
		client:event("UNIT_FACTION", "target")
	end
	T.Settings.Set("theme.dark", false)
	client:cast("Frostbolt", 2)
	client:endCast("STOP")
	client:settle()
	noErrors(client)
end)

test("dying, coming back and a new level show at once", function()
	local T, client = start()
	local card, u = T.HUD.Frames.player, client.units.player
	u.dead = true
	client:event("PLAYER_DEAD")
	equal(card.healthText.text, "Dead")
	u.dead, u.ghost = false, true
	client:event("PLAYER_ALIVE")
	equal(card.healthText.text, "Ghost")
	u.ghost = false
	client:event("PLAYER_UNGHOST")
	equal(card.healthText.text, "2.8K")
	client:event("PLAYER_LEVEL_UP", 61)
	equal(card.levelText.text, "61")
	noErrors(client)
end)

test("hovering shows the tooltip", function()
	local T, client = start()
	local card = T.HUD.Frames.player
	card.scripts.OnEnter(card)
	equal(client.tooltip, "player")
	card.scripts.OnLeave(card)
	equal(client.tooltip, nil)
	client:settle()
	noErrors(client)
end)

test("the castbar follows casts and channels", function()
	local T, client = start()
	local bar = T.HUD.Frames.player.Castbar
	equal(bar:IsVisible(), false)
	client:cast("Frostbolt", 2.5)
	equal(bar:IsVisible(), true)
	equal(bar.Text.text, "Frostbolt")
	client:update(1)
	near(share(bar), 0.4, 0.001)
	equal(bar.Time.text, "1.5")
	near(bar.late:GetWidth(), bar:GetWidth() * 0.05 / 2.5, 0.01)
	sameColor(bar.activeShape, T.Theme.Color("primary"))
	client:endCast("STOP")
	client:update(0.01)
	equal(bar:IsVisible(), false)

	client:cast("Blizzard", 8, true)
	client:update(2)
	near(share(bar), 0.75, 0.001)
	sameColor(bar.activeShape, T.Theme.Color("tertiary"))
	client:endCast("CHANNEL_STOP")
	client:update(0.01)
	equal(bar:IsVisible(), false)
	noErrors(client)
end)

test("a failed cast stays for a moment, and the next one starts clean", function()
	local T, client = start()
	local bar = T.HUD.Frames.player.Castbar
	client:cast("Frostbolt", 2.5)
	client:endCast("INTERRUPTED")
	client:update(0.1)
	equal(bar.Text.text, "Interrupted")
	equal(bar.Time.text, "")
	near(share(bar), 1, 0.001)
	sameColor(bar.activeShape, T.Theme.Color("danger"))
	equal(bar.late:IsShown(), false)
	client:cast("Fireball", 3)
	client:update(1)
	equal(bar.Text.text, "Fireball")
	equal(bar.Time.text, "2.0")
	sameColor(bar.activeShape, T.Theme.Color("primary"))
	client:endCast("FAILED")
	for _ = 1, 10 do client:update(0.1) end
	equal(bar:IsVisible(), false)
	noErrors(client)
end)

test("a cast without a length or without delay has no latency mark", function()
	local T, client = start()
	local bar = T.HUD.Frames.player.Castbar
	client:cast("Amalgamation", 0)
	equal(bar.late:IsShown(), false)
	client.latency = 0
	client:cast("Frostbolt", 2)
	equal(bar.late:IsShown(), false)
	noErrors(client)
end)

test("another suite is asked about once, and keeping it keeps ours off", function()
	local T, client = start({ addons = { KkthnxUI = true } })
	equal(T.HUD.IsOn(), false)
	equal(client.env.TonalUIConflict:IsShown(), true)
	client:click(client:button("Keep KkthnxUI"))
	equal(client.env.TonalUIConflict:IsShown(), false)
	equal(T.HUD.IsOn(), false)
	noErrors(client)

	local again, second = start({ addons = { KkthnxUI = true }, saved = client.env.TonalUIDB })
	equal(second.env.TonalUIConflict, nil, "asked twice")
	equal(again.HUD.IsOn(), false)
	second.env.SlashCmdList.TONALUI("hud")
	second:click(second:button("Use TonalUI"))
	equal(second.disabled.KkthnxUI, "guid-Tester")
	equal(second.reloads, 1)
	noErrors(second)

	local last, third = start({ saved = second.env.TonalUIDB })
	equal(last.HUD.IsOn(), true)
	third.env.SlashCmdList.TONALUI("hud")
	equal(#third.printed, 1)
	noErrors(third)
end)
