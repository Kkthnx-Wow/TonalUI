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
	equal(plate.bounds, card)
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
	equal(color(card.edge), role(T, "danger"))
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

test("the guild shows under a friend's name when chosen, and a hidden one does no harm", function()
	local T, client = start()
	local card = client:plate("nameplate1", wolf({ name = "Sersbull Dfk", friend = true, reaction = 5, player = true, class = "DRUID", guild = "Tonal" }))
	equal(card.plain, true)
	equal(card.guild:IsShown(), false)
	T.Settings.Set("plate.guild", true)
	client:settle()
	equal(card.guild:IsShown(), true)
	equal(text(card.guild), "<Tonal>")
	local alone = client:plate("nameplate2", wolf({ name = "Lone Wolf", friend = true, reaction = 5, player = true, class = "DRUID" }))
	equal(alone.guild:IsShown(), false)
	local hidden = client:plate("nameplate3", wolf({ name = "Hid Den", friend = true, reaction = 5, player = true, class = "DRUID", guild = Fake.hide("Secret") }))
	equal(hidden.guild:IsShown(), true)
	noErrors(client)
end)
