local Fake = require("fake")

local function start(set)
	local client = Fake.new(set and { saved = { version = 1, profiles = { Default = set } } } or {})
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	return T, client
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function person(more)
	local u = { name = "Kess", surname = "Vale", class = "PALADIN", level = 60, health = 5, most = 10, power = 1, mostPower = 10, kind = "MANA", reaction = 5, player = true }
	for key, value in pairs(more or {}) do u[key] = value end
	return u
end

test("a player has a class icon at the portrait, a creature has none", function()
	local T, client = start()
	local you, other = T.HUD.Frames.player, T.HUD.Frames.target
	equal(you.classBadge:IsVisible(), true)
	assert(you.classBadge.glyph.texture:find("MAGE-BOLD-32", 1, true), you.classBadge.glyph.texture)
	client:target(person())
	assert(other.classBadge.glyph.texture:find("PALADIN-BOLD", 1, true))
	client:target(person({ player = false, reaction = 2 }))
	equal(other.classBadge:IsShown(), false)
	noErrors(client)
end)

test("the class icon can take the place of the portrait, or be off", function()
	local T, client = start({ ["frame.class"] = "face" })
	local you = T.HUD.Frames.player
	equal(you.classFace:IsVisible(), true)
	equal(you.classBadge:IsShown(), false)
	T.Settings.Set("frame.class", "none")
	equal(you.classFace:IsShown(), false)
	equal(you.classDisc:IsShown(), false)
	T.Settings.Set("frame.class", "badge")
	equal(you.classBadge:IsShown(), true)
	T.Settings.Set("frame.portrait", false)
	equal(you.classBadge:IsShown(), false)
	noErrors(client)
end)

test("a hidden class shows no icon", function()
	local T, client = start({ ["frame.class"] = "face" })
	client:target(person({ hidden = true }))
	equal(T.HUD.Frames.target.classFace:IsShown(), false)
	noErrors(client)
end)

test("every class has its pictures", function()
	for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
		for _, size in ipairs({ 32, 64, 128 }) do
			assert(io.open(("Media/Classes/%s-%d.tga"):format(class, size), "rb"), class):close()
		end
	end
end)

test("the white class icons are tinted in the class color", function()
	local T, client = start({ ["class.style"] = "white" })
	local glyph = T.HUD.Frames.player.classBadge.glyph
	assert(glyph.texture:find("MAGE-WHITE-32", 1, true), glyph.texture)
	local mage = client.env.RAID_CLASS_COLORS.MAGE
	equal(glyph.painted[1], mage.r)
	T.Settings.Set("class.style", "color")
	assert(glyph.texture:find("MAGE-32", 1, true), glyph.texture)
	noErrors(client)
end)

test("every class has its white pictures", function()
	for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
		for _, size in ipairs({ 32, 64, 128 }) do
			assert(io.open(("Media/Classes/%s-WHITE-%d.tga"):format(class, size), "rb"), class):close()
		end
	end
end)
