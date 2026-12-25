local Fake = require("fake")

local GOBLIN = { name = "Garrick", class = "ROGUE", level = 12, health = 30, most = 100, power = 50, mostPower = 100, kind = "MANA", player = true, guild = "Defias", reaction = 5 }

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	if options.early then options.early(client.env) end
	local T = client:loadAll()
	local u = {}
	for key, value in pairs(GOBLIN) do u[key] = value end
	client.units.target = u
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	return T, client, client.env
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function has(text, part) assert(text:find(part, 1, true), "no \"" .. part .. "\" in: " .. text) end
local function color(line) return ("%.2f %.2f %.2f"):format(unpack(line.painted)) end

test("a tooltip stands on our card, and its own frame is invisible", function()
	local T, client, env = start()
	local tip = env.GameTooltip
	local card = T.Tips.Card(tip)
	client:showSpell(1)
	equal(tip.NineSlice.alpha, 0)
	equal(card:IsVisible(), true)
	equal(card.ring:IsShown(), false)
	equal(card.health:IsShown(), false)
	local l, b, r, t = card:rect()
	local x, y, z, w = tip:rect()
	equal(("%d %d %d %d"):format(l, b, r, t), ("%d %d %d %d"):format(x, y, z, w))
	assert(T.Tips.Card(env.ItemRefTooltip) and T.Tips.Card(env.ShoppingTooltip1), "the others have no card")
	noErrors(client)
end)

test("the tooltip of the page where a controller changes its bars has our card and stays where the game puts it", function()
	local T, client, env = start()
	local tip = env.GamepadActionBarEditFrameActionTooltip
	local card = T.Tips.Card(tip)
	assert(card, "no card")
	equal(tip.NineSlice.alpha, 0)
	tip:GetParent():Show()
	-- As RepositionActionDisplayTooltip (ActionBarEditFrame.lua:183).
	tip:ClearAllPoints()
	tip:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 300, -200)
	tip:SetSize(200, 80)
	tip:Show()
	equal(card:IsVisible(), true)
	equal(tip:GetLeft(), 300)
	equal(card:GetLeft(), tip:GetLeft())
	noErrors(client)
end)

test("a unit shows its color, its guild and whom it is targeting", function()
	local T, client, env = start()
	client.units.targettarget = { name = "Hogger", class = "WARRIOR", level = 11, health = 5, most = 5, power = 0, mostPower = 1, kind = "MANA", reaction = 2 }
	client:showUnit("target")
	local tip = env.GameTooltip
	equal(color(tip:GetLeftLine(1)), ("%.2f %.2f %.2f"):format(T.Values.Color("target", true)))
	equal(color(tip:GetLeftLine(2)), ("%.2f %.2f %.2f"):format(T.Theme.Color("nightPrimary")))
	has(client:tip(), "Target: |cff")
	has(client:tip(), "Hogger|r")
	noErrors(client)
end)

test("whom a unit is targeting is only compared with the player where the game allows it", function()
	local T, client, env = start({ early = function(env)
		local is = env.UnitIsUnit
		env.UnitIsUnit = function(a, b) if b == "player" or a == "player" then error("not allowed to ask") end return is(a, b) end
		env.C_Secrets.CanCompareUnitTokens = function() return false end
	end })
	client.units.targettarget = { name = "Hogger", class = "WARRIOR", level = 11, health = 5, most = 5, power = 0, mostPower = 1, kind = "MANA", reaction = 2 }
	client:showUnit("target")
	has(client:tip(), "Hogger|r")
	noErrors(client)
end)

test("the health bar is on the card and follows a hidden value", function()
	local T, client, env = start()
	client:showUnit("target")
	local tip, card = env.GameTooltip, T.Tips.Card(env.GameTooltip)
	equal(card.health:IsVisible(), true)
	near(card.health.value, 0.3, 0.001)
	local _, bottom = card:rect()
	local _, theirs = tip:rect()
	assert(theirs - bottom >= 18, "the card does not reach below the text")
	client:showSpell(1)
	equal(card.health:IsShown(), false)
	noErrors(client)
end)

test("hidden units and items are left alone", function()
	local _, client = start()
	client.units.target.hidden = true
	client:showUnit("target")
	has(client:tip(), "Level 12")
	assert(not client:tip():find("Target"), "said whom a hidden unit targets")
	client:showItem({ id = 5, quality = 4, hidden = true })
	noErrors(client)
end)

test("an item has a border in the color of its quality, and the next tooltip has none", function()
	local T, client, env = start()
	local card = T.Tips.Card(env.GameTooltip)
	client:showItem({ id = 5, quality = 3 })
	equal(card.ring:IsShown(), true)
	equal(color(card.ring), "0.00 0.44 0.87")
	client:showItem({ id = 6, quality = 1 })
	equal(card.ring:IsShown(), false)
	client:showItem({ id = 5, quality = 3 })
	client:showSpell(1)
	equal(card.ring:IsShown(), false)
	T.Settings.Set("tip.quality", false)
	client:showItem({ id = 5, quality = 3 })
	equal(card.ring:IsShown(), false)
	noErrors(client)
end)

test("tooltips stand above the bags, also with a health bar, or at the pointer", function()
	local T, client, env = start()
	local tip, card = env.GameTooltip, T.Tips.Card(env.GameTooltip)
	client:showSpell(1)
	local _, low, right = card:rect()
	local _, _, free = env.TonalUITooltip:rect()
	near(right, free, 1)
	client:showUnit("target")
	local _, again = card:rect()
	near(again, low, 1.5, "the card with a health bar stands as low")
	T.Settings.Set("tip.place", "pointer")
	client:showSpell(1)
	equal(tip.anchor, "ANCHOR_CURSOR_RIGHT")
	noErrors(client)
end)

test("a tooltip goes above the open inventory window, and beside it without room", function()
	local _, client, env = start()
	client:showUnit("target")
	local _, _, _, x, y = env.GameTooltip:GetPoint()
	local bags = env.CreateFrame("Frame", "TonalUIInventory", env.UIParent)
	local function open(height)
		bags:ClearAllPoints()
		bags:SetSize(400, height)
		bags:SetPoint("BOTTOMRIGHT", -10, 10)
		client:showUnit("target")
		local _, _, _, atX, atY = env.GameTooltip:GetPoint()
		return atX, atY
	end
	local atX, atY = open(200)
	equal(atX, x)
	equal(atY > y, true, "above")
	atX, atY = open(env.UIParent:GetHeight() - 60)
	equal(atX < x, true, "beside")
	equal(atY, y)
	bags:Hide()
	client:showUnit("target")
	_, _, _, atX, atY = env.GameTooltip:GetPoint()
	equal(atX, x); equal(atY, y)
end)

test("units can be hidden in combat, items not", function()
	local _, client, env = start({ set = { ["tip.calm"] = true } })
	client.combat = true
	client:showUnit("target")
	equal(env.GameTooltip:IsShown(), false)
	client:showItem({ id = 5, quality = 3 })
	equal(env.GameTooltip:IsShown(), true)
	client.combat = false
	client:showUnit("target")
	equal(env.GameTooltip:IsShown(), true)
	noErrors(client)
end)

test("without our tooltip the game's stays as it is", function()
	local T, client, env = start({ set = { ["tip.on"] = false } })
	client:showUnit("target")
	equal(T.Tips.Card(env.GameTooltip), nil)
	equal(env.GameTooltip.NineSlice.alpha, 1)
	equal(env.TonalUITooltip, nil)
	noErrors(client)
end)

test("a player's tooltip has the guild rank, whether they are away or busy, and their role", function()
	local T, client, env = start()
	local u, tip = client.units.target, env.GameTooltip
	u.rank, u.away, u.role = "Officer", true, "HEALER"
	client:showUnit("target")
	local name, guild = tip:GetLeftLine(1):GetText(), tip:GetLeftLine(2):GetText()
	has(name, "Garrick"); has(name, "(Away)"); has(name, "Roles\\HEALER-")
	has(guild, "<Defias>"); has(guild, "Officer")
	equal(#tip.lines, 3, "a new line was added")
	-- Busy, no role and no guild.
	u.away, u.busy, u.role, u.guild = nil, true, nil, nil
	client:showUnit("target")
	name = tip:GetLeftLine(1):GetText()
	has(name, "(Busy)"); assert(not name:find("Roles") and not name:find("Away"), name)
	-- What the game already says is not said twice.
	u.name = "Garrick <DND>"
	client:showUnit("target")
	equal(tip:GetLeftLine(1):GetText(), "Garrick <DND>")
	noErrors(client)
end)

test("what the game hides about a player is left out, and the details can be turned off", function()
	local T, client, env = start()
	local u, tip = client.units.target, env.GameTooltip
	u.rank, u.away, u.role, u.hideRank, u.hideState, client.hideRoles = "Officer", true, "HEALER", true, true, true
	client:showUnit("target")
	equal(tip:GetLeftLine(1):GetText(), "Garrick"); equal(tip:GetLeftLine(2):GetText(), "<Defias>")
	u.hideRank, u.hideState, client.hideRoles = nil, nil, nil
	T.Settings.Set("tip.details", false)
	client:showUnit("target")
	equal(tip:GetLeftLine(1):GetText(), "Garrick"); equal(tip:GetLeftLine(2):GetText(), "<Defias>")
	noErrors(client)
end)

test("holding Shift shows a unit in combat although units are hidden there", function()
	local _, client = start({ set = { ["tip.calm"] = true } })
	client.combat = true
	client:showUnit("target")
	equal(client:tip(), "")
	client.shift = true
	client:showUnit("target")
	has(client:tip(), "Garrick")
	noErrors(client)
end)
