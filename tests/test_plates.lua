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
	return T, client, client.env
end

local function wolf(more)
	local u = { name = "Gray Wolf", level = 12, health = 600, most = 1000, power = 0, mostPower = 0, kind = "MANA", reaction = 2 }
	for k, v in pairs(more or {}) do u[k] = v end
	return u
end
local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function color(w) return ("%.2f %.2f %.2f"):format(unpack(w.painted)) end
local function role(T, name) return ("%.2f %.2f %.2f"):format(T.Theme.Color(name)) end
local function text(w) return tostring(Fake.reveal(w:GetText())) end

test("an enemy gets a card, also one that shows up in combat", function()
	local T, client = start()
	client.combat = true
	local card, plate = client:plate("nameplate1", wolf({ rank = "elite" }))
	equal(text(card.nameText), "Gray Wolf")
	equal(text(card.levelText), "12")
	equal(text(card.health.text), "60%")
	equal(card.body:IsVisible(), true)
	equal(card.alone:IsVisible(), false)
	equal(card.rank:IsVisible(), true)
	equal(plate.hits, card)
	equal(plate.bounds, card.bounds)
	equal(plate.UnitFrame:IsVisible(), false)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	noErrors(client)
end)

test("a plate that is used again shows nothing of the last unit", function()
	local T, client = start()
	local card = client:plate("nameplate1", wolf({ rank = "elite", marker = 3 }))
	client:unplate("nameplate1")
	local again = client:plate("nameplate2", { name = "Seriane", surname = "Vale", class = "PALADIN", player = true, level = 20, health = 90, most = 100, power = 1, mostPower = 1, kind = "MANA", reaction = 5, friend = true })
	equal(again, card)
	equal(card.body:IsVisible(), false)
	equal(text(card.alone), "Seriane Vale")
	equal(card.class:IsVisible(), true)
	equal(card.marker:IsShown(), false)
	client:unplate("nameplate2")
	client:plate("nameplate1", wolf())
	equal(card.body:IsVisible(), true)
	equal(card.class:IsVisible(), false)
	equal(card.rank:IsVisible(), false)
	noErrors(client)
end)

test("the target has an outline and the others step back", function()
	local T, client = start()
	local a, b = client:plate("nameplate1", wolf()), client:plate("nameplate2", wolf({ name = "Bear" }))
	equal(a.alpha, 1)
	client:target(client.units.nameplate1)
	equal(a.edge:IsShown(), true)
	equal(color(a.edge), role(T, "primary"))
	equal(a.alpha, 1)
	equal(b.edge:IsShown(), false)
	assert(b.alpha < 1)
	client:target(client.units.nameplate2)
	equal(a.edge:IsShown(), false)
	client:target(nil)
	equal(b.edge:IsShown(), false)
	equal(a.alpha, 1)
	T.Settings.Set("plate.dim", false)
	client:target(client.units.nameplate1)
	equal(b.alpha, 1)
	noErrors(client)
end)

test("threat: nothing alone, red for who is hit, and for a tank who lost it", function()
	local T, client = start()
	local u = wolf({ held = 3, fighting = true })
	local card = client:plate("nameplate1", u)
	equal(card.edge:IsShown(), false)
	client.group = "party"
	local function look() client:event("UNIT_THREAT_LIST_UPDATE", "nameplate1"); return card.edge:IsShown() end
	equal(look(), true)
	equal(color(card.edge), role(T, "dangerLine"))
	client.role = "TANK"
	equal(look(), false)
	u.held = nil
	equal(look(), false)
	client.units.nameplate1target = { name = "Healer", ours = true }
	equal(look(), true)
	client.units.nameplate1target = nil
	u.held = 0
	equal(look(), true)
	u.fighting = false
	equal(look(), false)
	client.hideThreat = true
	equal(look(), false)
	noErrors(client)
end)

test("someone who turns on you gets a card on the same plate", function()
	local T, client = start()
	local u = wolf({ name = "Guard", friend = true, reaction = 5 })
	local card = client:plate("nameplate1", u)
	equal(card.body:IsVisible(), false)
	u.friend, u.reaction = false, 2
	client:event("UNIT_FACTION", "nameplate1")
	equal(card.body:IsVisible(), true)
	client:settle()
	equal(card.auras:IsShown(), true)
	noErrors(client)
end)

test("a cast shows below the card, with a lock when nothing stops it", function()
	local T, client = start()
	client:plate("nameplate1", wolf())
	client:cast("Howl", 2, false, "nameplate1", true)
	local bar = client.plates.nameplate1.unitFrame.Castbar
	equal(bar:IsVisible(), true)
	equal(text(bar.Text), "Howl")
	equal(Fake.reveal(bar.lock.alpha), 1)
	client:unplate("nameplate1")
	client:plate("nameplate2", wolf())
	equal(client.plates.nameplate2.unitFrame.Castbar:IsVisible(), false)
	T.Settings.Set("plate.cast", false)
	client:cast("Howl", 2, false, "nameplate2")
	equal(client.plates.nameplate2.unitFrame.Castbar:IsVisible(), false)
	noErrors(client)
end)

test("the card lights up under the pointer and goes dark again", function()
	local T, client = start()
	local card = client:plate("nameplate1", wolf())
	client.units.mouseover = client.units.nameplate1
	client:event("UPDATE_MOUSEOVER_UNIT")
	assert(card.glow.alpha > 0)
	client.units.mouseover = nil
	client:settle()
	equal(card.glow.alpha, 0)
	noErrors(client)
end)

test("the game cannot take the clicks back, and its sign goes home", function()
	local T, client = start()
	local card, plate = client:plate("nameplate1", wolf())
	plate.UnitFrame:UpdateHitTestArea()
	equal(plate.hits, card)
	local sign = plate.UnitFrame.SoftTargetFrame
	equal(sign.points.BOTTOM.rel, card)
	client:unplate("nameplate1")
	equal(sign.points.BOTTOM.rel, plate.UnitFrame)
	noErrors(client)
end)

test("hidden names, classes and health do no harm", function()
	local T, client = start()
	local card = client:plate("nameplate1", wolf({ name = "Ilo", surname = "Ash", player = true, class = "MAGE", hidden = true }))
	equal(text(card.nameText), "Ilo")
	equal(card.class:IsVisible(), false)
	noErrors(client)
end)

test("plates that were there first are taken over, other plate addons left alone", function()
	local T, client = start({ before = function(client) client:plate("nameplate1", wolf()) end })
	assert(client.plates.nameplate1.unitFrame.card)
	noErrors(client)
	T, client = start({ addons = { Plater = true } })
	equal(client:plate("nameplate1", wolf()), nil)
	T, client = start({ set = { ["plate.on"] = false } })
	equal(client:plate("nameplate1", wolf()), nil)
	noErrors(client)
end)

test("options reach plates that are already there", function()
	local T, client = start()
	local card = client:plate("nameplate1", wolf())
	client:settle()
	T.Settings.Set("plate.width", 200)
	client:settle()
	equal(card:GetWidth(), T.dp(200))
	T.Settings.Set("plate.health", "none")
	equal(text(card.health.text), "")
	T.Settings.Set("plate.auras", false)
	equal(card.auras.groups[1].off, true)
	equal(card.auras:IsShown(), true)
	T.Settings.Set("plate.purge", false)
	T.Settings.Set("plate.control", false)
	equal(card.auras:IsShown(), false)
	T.Settings.Set("theme.dark", false)
	client:settle()
	noErrors(client)
end)

test("the game's plate is as large as the card, also after the game sized it", function()
	local T, client, env = start()
	local card = client:plate("nameplate1", wolf())
	local function covers()
		local scale = env.UIParent:GetEffectiveScale() / T.HUD.Root:GetEffectiveScale()
		return client.plateSize[1] * scale >= card:GetWidth() and client.plateSize[2] * scale >= card:GetHeight()
	end
	equal(covers(), true)
	client.combat = true
	env.NamePlateDriverFrame:UpdateNamePlateSize()
	equal(covers(), false)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(covers(), true)
	T.Settings.Set("plate.width", 200)
	client:settle()
	equal(covers(), true)
	noErrors(client)
end)

test("a new UI size leaves friends as a name, and not dimmed", function()
	local T, client = start()
	local card = client:plate("nameplate1", wolf({ name = "Guard", friend = true, reaction = 5 }))
	client:plate("nameplate2", wolf())
	client:target(client.units.nameplate2)
	equal(card.alpha, 1)
	T.Settings.Set("size.scale", 1.2)
	client:settle()
	equal(card.plain, true)
	equal(card.alpha, 1)
	noErrors(client)
end)

test("icons for many new enemies come one plate after another", function()
	local T, client = start()
	client.combat = true
	local cards = {}
	for i = 1, 3 do cards[i] = client:plate("nameplate" .. i, wolf()) end
	equal(cards[1].auras, nil)
	client:unplate("nameplate2")
	client:settle()
	assert(cards[1].auras and cards[3].auras)
	equal(cards[2].auras, nil)
	client:plate("nameplate2", wolf())
	client:settle()
	assert(cards[2].auras)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	noErrors(client)
end)

test("plates are looked at again when names of characters are switched on", function()
	local T, client = start()
	local u = wolf({ name = "Vendor", friend = true, reaction = 5, widgets = true })
	client:plate("nameplate1", u)
	local frame = client.plates.nameplate1.unitFrame
	equal(frame:IsShown(), false)
	u.widgets = false
	client:event("CVAR_UPDATE", "nameplateShowFriendlyNpcs", "1")
	client:settle()
	equal(frame:IsShown(), true)
	equal(text(frame.card.alone), "Vendor")
	noErrors(client)
end)

test("a full row of debuffs begins and ends where the card does, at every width", function()
	local T, client = start({ set = { ["plate.purge"] = false } })
	local auras = {}
	for i = 1, 12 do auras[i] = { harmful = true, icon = { 0, 0, 1 } } end
	local card = client:plate("nameplate1", wolf({ auras = auras }))
	client:settle()
	for width = 110, 200, 10 do
		T.Settings.Set("plate.width", width)
		client:settle()
		client:event("UNIT_AURA", "nameplate1")
		card.auras:UpdateAllAuras()
		local first, last
		for _, b in ipairs(card.auras.groups[1].buttons) do
			if b:IsShown() then first, last = first or b, b end
		end
		local l, _, r = card:rect()
		near((first:rect()), l, 0.01, "left at " .. width)
		near((select(3, last:rect())), r, 0.01, "right at " .. width)
		near(first:GetWidth(), T.dp(26), 3)
		equal((select(4, first:rect())), (select(4, last:rect())), "one row")
	end
	noErrors(client)
end)

test("the guild shows under a friend's name when chosen, and a hidden one does no harm", function()
	local T, client = start()
	local card = client:plate("nameplate1", wolf({ name = "Sersbull Dfk", friend = true, reaction = 5, player = true, class = "DRUID", guild = "Tonal" }))
	equal(card.plain, true)
	equal(card.guild:IsShown(), false)
	T.Settings.Set("plate.guild", true)
	client:settle()
	equal(card.guild:IsShown(), true)
	equal(text(card.guild), "<Tonal>")
	-- Smaller, and grey where the name has the color of the class.
	equal(color(card.guild), role(T, "onNightVariant"))
	equal(color(card.guild) ~= color(card.alone), true)
	equal(card.guild.fontSize < card.alone.fontSize, true)
	local alone = client:plate("nameplate2", wolf({ name = "Lone Wolf", friend = true, reaction = 5, player = true, class = "DRUID" }))
	equal(alone.guild:IsShown(), false)
	local hidden = client:plate("nameplate3", wolf({ name = "Hid Den", friend = true, reaction = 5, player = true, class = "DRUID", guild = Fake.hide("Secret") }))
	equal(hidden.guild:IsShown(), true)
	noErrors(client)
end)

test("the game's sign makes room for a marker only above a bare name, also one set later", function()
	local T, client = start({ set = { ["plate.auras"] = false, ["plate.names"] = true } })
	local _, plate = client:plate("nameplate1", wolf())
	local _, friend = client:plate("nameplate2", wolf({ friend = true, reaction = 5 }))
	local function up(p) return p.UnitFrame.SoftTargetFrame.points.BOTTOM.y end
	local before, bare = up(plate), up(friend)
	client.units.nameplate1.marker, client.units.nameplate2.marker = 3, 4
	client:event("RAID_TARGET_UPDATE")
	equal(up(plate), before, "beside the card")
	equal(up(friend) > bare, true, "above the name")
	noErrors(client)
end)

test("icons that lock the frame around them are put away after the fight", function()
	local T, client = start()
	local card = client:plate("nameplate1", wolf())
	client:settle()
	equal(card.auras:IsShown(), true)
	card.auras.IsProtected = function() return true end
	client.combat = true
	local u = client.units.nameplate1
	u.friend, u.reaction = true, 5
	T.Settings.Set("plate.names", true)
	client:event("UNIT_FACTION", "nameplate1")
	equal(card.plain, true)
	equal(card.auras:IsShown(), true); equal(card.auras.alpha, 0)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(card.auras:IsShown(), false)
	noErrors(client)
end)

test("who has the stance of a tank but no role is told like a tank", function()
	local T, client = start()
	client.group, client.stance = "party", true
	local u = wolf({ held = 3, fighting = true })
	local card = client:plate("nameplate1", u)
	equal(card.edge:IsShown(), false)
	u.held = 0
	client:event("UNIT_THREAT_LIST_UPDATE", "nameplate1")
	equal(card.edge:IsShown(), true)
	noErrors(client)
end)

test("plates keep room for the icons, and a bare name takes only its line", function()
	local T, client = start()
	local card, plate = client:plate("nameplate1", wolf())
	local _, _, _, top = card:rect()
	local _, _, _, above = card.bounds:rect()
	near(above - top, T.dp(4) + T.dp(26), 4)
	local friend, other = client:plate("nameplate2", wolf({ friend = true, reaction = 5 }))
	equal(other.hits, friend.line); equal(other.bounds, friend.line)
	assert(friend.line:GetHeight() < friend:GetHeight())
	client.units.nameplate2.friend, client.units.nameplate2.reaction = false, 2
	client:event("UNIT_FACTION", "nameplate2")
	equal(other.hits, friend); equal(other.bounds, friend.bounds)
	T.Settings.Set("plate.auras", false)
	T.Settings.Set("plate.purge", false)
	client:settle()
	near((select(4, card.bounds:rect())), (select(4, card:rect())), 0.01)
	noErrors(client)
end)

test("a friend who is the target and the focus are marked", function()
	local T, client = start()
	local friend = client:plate("nameplate1", wolf({ friend = true, reaction = 5 }))
	equal(friend.mark:IsVisible(), false)
	client:target(client.units.nameplate1)
	equal(friend.mark:IsVisible(), true)
	client:target(nil)
	equal(friend.mark:IsVisible(), false)
	local enemy = client:plate("nameplate2", wolf())
	client.units.focus = client.units.nameplate2
	client:event("PLAYER_FOCUS_CHANGED")
	equal(enemy.edge:IsShown(), true)
	equal(color(enemy.edge), role(T, "tertiary"))
	equal(enemy.mark:IsVisible(), false)
	noErrors(client)
end)

test("an enemy a quest is about has a sign, until the quest is done", function()
	local T, client = start()
	local u = wolf({ wanted = true })
	local card = client:plate("nameplate1", u)
	equal(card.quest:IsVisible(), true)
	u.wanted = false
	client:event("QUEST_LOG_UPDATE"); client:event("QUEST_LOG_UPDATE")
	client:settle()
	equal(card.quest:IsVisible(), false)
	u.wanted = true
	T.Settings.Set("plate.quest", false)
	client:settle()
	equal(card.quest:IsVisible(), false)
	noErrors(client)
end)

test("the level has the color of how hard the enemy is, and a hidden one does no harm", function()
	local T, client = start()
	local mine = client.env.UnitLevel("player")
	local hard = client:plate("nameplate1", wolf({ level = mine + 6 }))
	local even = client:plate("nameplate2", wolf({ level = mine }))
	local skull = client:plate("nameplate3", wolf({ level = -1 }))
	local gray = client:plate("nameplate4", wolf({ level = Fake.hide(9) }))
	equal(color(hard.levelText), color(skull.levelText))
	assert(color(hard.levelText) ~= color(even.levelText))
	equal(color(gray.levelText), role(T, "onSurfaceVariant"))
	noErrors(client)
end)

test("the target's plate shows combo points, and they move with the target", function()
	local T, client = start({ class = "ROGUE" })
	client.units.player.kind, client.combo = "ENERGY", 3
	local one = client:plate("nameplate1", wolf())
	local two = client:plate("nameplate2", wolf({ name = "Bear" }), 300)
	client:target(client.units.nameplate1)
	local combo = T.HUD.PlateCombo and one.combo or nil
	local row
	for _, child in ipairs({ one:GetChildren() }) do if child.pills then row = child end end
	equal(row ~= nil and row:IsVisible(), true, "on the target")
	equal(combo, nil)
	for i, pill in ipairs(row.pills) do equal(pill.clip:GetWidth(), i <= 3 and pill:GetWidth() or 0, "pill " .. i) end
	client:target(client.units.nameplate2)
	equal(row:GetParent(), two)
	local rl, _, rr = row:rect()
	near((rl + rr) / 2, (function() local l, _, r = two:rect() return (l + r) / 2 end)(), 0.51, "dots stand in the middle")
	T.Settings.Set("combo.shape", "bars")
	near((select(1, row:rect())), (two:rect()), 0.01)
	near((select(3, row:rect())), (select(3, two:rect())), 0.01)
	local function gap(card, bar) return (select(2, card:rect())) - (select(4, bar:rect())) end
	local bars = { client.plates.nameplate1.unitFrame.Castbar.holder, client.plates.nameplate2.unitFrame.Castbar.holder }
	near(gap(one, bars[1]), T.dp(2), 0.01)
	assert((select(2, row:rect())) > (select(4, bars[2]:rect())), "the castbar makes room")
	client.combo = 0
	client:event("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")
	equal(row.pills[1].clip:GetWidth(), 0)
	T.Settings.Set("plate.combo", false)
	equal(row:IsShown(), false)
	T.Settings.Set("plate.combo", true)
	equal(row:IsShown(), true)
	client:unplate("nameplate2")
	equal(row:IsShown(), false)
	noErrors(client)
end)

test("crowd control and removable buffs have places of their own, also on a plate made in a fight", function()
	local T, client = start()
	client.combat, client.secretAuras = true, true
	local card = client:plate("nameplate1", wolf({ auras = { { harmful = true, control = true, icon = { 1, 0, 0 }, time = "5 s" }, { purge = true, icon = { 0, 0, 1 } } } }))
	client:settle()
	local slots = card.auras.slots
	equal(slots.control:IsShown(), true)
	equal(slots.purge:IsShown(), true)
	local function skin(b) for _, child in ipairs({ b:GetChildren() }) do if child.button == b then return child end end end
	local left, _, right = skin(slots.control):rect()
	local edge, _, far, top = card:rect()
	near(right, edge - T.dp(4), 1)
	near(right - left, T.dp(28), 1)
	local _, low, last = skin(slots.purge):rect()
	near(last, far, 1)
	near(low, top + T.dp(4), 1)
	local before = card.auras.groups[1].o.maxFrameCount
	client.combat, client.secretAuras = false, false
	client:event("PLAYER_REGEN_ENABLED")
	T.Settings.Set("plate.purge", false)
	client:settle()
	equal(card.auras.groups[1].o.maxFrameCount, before + 1)
	equal(slots.purge:IsShown(), false)
	T.Settings.Set("plate.control", false)
	equal(slots.control:IsShown(), false)
	noErrors(client)
end)

test("a cast names its target and warns, and all of it goes with the cast", function()
	local T, client = start()
	client:plate("nameplate1", wolf())
	client.grave = true
	client:cast("Howl", 2, false, "nameplate1", false, { name = "Seriane", class = "PALADIN", me = true })
	local bar = client.plates.nameplate1.unitFrame.Castbar
	equal(text(bar.whom), "Seriane")
	equal(Fake.reveal(bar.aimed.alpha), 1)
	equal(Fake.reveal(bar.grave.alpha), 1)
	client.grave = false
	client:cast("Howl", 2, false, "nameplate1")
	equal(text(bar.whom), "")
	equal(Fake.reveal(bar.aimed.alpha), 0)
	equal(Fake.reveal(bar.grave.alpha), 0)
	T.Settings.Set("plate.castTarget", false)
	T.Settings.Set("plate.castAlert", false)
	client.grave = true
	client:cast("Howl", 2, false, "nameplate1", false, { name = "Seriane", class = "PALADIN", me = true })
	equal(text(bar.whom), "")
	equal(bar.aimed.alpha, 0)
	equal(bar.grave.alpha, 0)
	noErrors(client)
end)

test("the health bar tells the threat in a group", function()
	local T, client = start()
	local u = wolf({ fighting = true, held = 0 })
	local card = client:plate("nameplate1", u)
	local function look() client:event("UNIT_THREAT_LIST_UPDATE", "nameplate1"); return color(card.health.activeShape) end
	local function threat(n) return ("%.2f %.2f %.2f"):format(T.Values.ThreatColor(n)) end
	local plain = role(T, "danger")
	equal(look(), plain, "alone")
	client.group = "party"
	for n = 0, 3 do
		u.held = n
		equal(look(), threat(n), "threat " .. n)
	end
	client.role = "TANK"
	equal(look(), threat(0), "a tank that holds it")
	u.held = 2
	equal(look(), threat(2))
	u.held = 0
	equal(look(), threat(3), "a tank that lost it")
	client.hideThreat = true
	equal(look(), plain, "hidden")
	client.hideThreat = false
	T.Settings.Set("plate.threatBar", false)
	equal(look(), plain, "off")
	noErrors(client)
end)

test("your own crowd control shows once, and in the row when it has no place of its own", function()
	local T, client = start()
	local card = client:plate("nameplate1", wolf({ auras = { { harmful = true, control = true, icon = { 1, 0, 0 } } } }))
	client:settle()
	local first = card.auras.groups[1].buttons[1]
	equal(card.auras.slots.control:IsShown(), true)
	equal(first:IsShown(), false)
	T.Settings.Set("plate.control", false)
	client:settle()
	equal(first:IsShown(), true)
	noErrors(client)
end)

test("a friend with a card gets no combo points until they turn", function()
	local T, client = start({ class = "ROGUE", set = { ["plate.names"] = false } })
	client.units.player.kind, client.combo = "ENERGY", 2
	local card = client:plate("nameplate1", wolf({ friend = true, reaction = 5 }))
	client:target(client.units.nameplate1)
	local function row() for _, child in ipairs({ card:GetChildren() }) do if child.pills and child:IsVisible() then return child end end end
	equal(row(), nil)
	client.units.nameplate1.friend, client.units.nameplate1.reaction = false, 2
	client:event("UNIT_FACTION", "nameplate1")
	assert(row(), "an enemy now")
	noErrors(client)
end)

test("a hit looks at the health and not at color and threat again", function()
	local _, client = start()
	client.group = "party"
	local u = wolf({ fighting = true, held = 0 })
	local card = client:plate("nameplate1", u)
	local calm = color(card.health.activeShape)
	u.held = 3
	for _, event in ipairs({ "UNIT_HEALTH", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED" }) do
		client:event(event, "nameplate1")
		equal(color(card.health.activeShape), calm, event)
	end
	client:event("UNIT_THREAT_LIST_UPDATE", "nameplate1")
	equal(color(card.health.activeShape) ~= calm, true)
	noErrors(client)
end)

test("the color of a plate still follows side, tapping, a late class and an aura that makes a tank", function()
	local T, client = start()
	local u = wolf({ fighting = true, held = 0 })
	local card = client:plate("nameplate1", u)
	local function look() return color(card.health.activeShape) end
	equal(look(), role(T, "danger"))
	u.tapped = true
	client:event("UNIT_FACTION", "nameplate1")
	equal(look(), role(T, "outline"), "tapped by someone else")
	u.tapped, client.group = nil, "party"
	client:event("GROUP_ROSTER_UPDATE")
	client:event("UNIT_THREAT_LIST_UPDATE", "nameplate1")
	local calm = look()
	-- The class of a player who has just come into sight is not known at first.
	local late = client:plate("nameplate2", wolf({ name = "Late", player = true, class = false }))
	local unknown = color(late.health.activeShape)
	client.units.nameplate2.class = "MAGE"
	client:event("UNIT_NAME_UPDATE", "nameplate2")
	equal(color(late.health.activeShape) ~= unknown, true, "the class came later")
	client.stance = true
	client:event("UNIT_AURA", "player", {})
	equal(look() ~= calm, true, "told like a tank")
	noErrors(client)
end)
