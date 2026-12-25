local Fake = require("fake")

local function start(saved)
	local client = Fake.new(saved and { saved = { version = 1, profiles = { Default = saved } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	return T, client
end

local function right(w) return w:GetLeft() + w:GetWidth() end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function member(name, group)
	return { name = name, surname = "Vale", class = "WARRIOR", level = 60, health = 500, most = 1000, power = 10, mostPower = 100, kind = "RAGE", reaction = 5, player = true, group = group }
end

local function target(client)
	client:target({ name = "Hogger", level = 11, health = 600, most = 1000, power = 300, mostPower = 400, kind = "MANA", reaction = 2 })
end

test("health and power texts follow their options at once", function()
	local T, client = start()
	target(client)
	local player, other = T.HUD.Frames.player, T.HUD.Frames.target
	equal(other.healthText.text, "60%")
	equal(other.powerText:IsShown(), false)
	T.Settings.Set("frame.healthTarget", "both")
	equal(other.healthText.text, "600  60%")
	T.Settings.Set("frame.healthTarget", "none")
	equal(other.healthText.text, "")
	equal(player.healthText.text ~= "", true)
	T.Settings.Set("frame.power", true)
	equal(other.powerText:IsShown(), true)
	equal(other.powerText.text, "300")
	noErrors(client)
end)

test("without a portrait the texts start at the edge, and it comes back", function()
	local T, client = start()
	target(client)
	local player = T.HUD.Frames.player
	local left = player.Health:GetLeft()
	T.Settings.Set("frame.portrait", false)
	equal(player.Portrait.alpha, 0)
	assert(player.Health:GetLeft() < left - T.dp(40))
	assert(player.nameText:GetLeft() >= right(player.chip), "name on the level")
	T.Settings.Set("frame.portrait", true)
	equal(player.Health:GetLeft(), left)
	equal(player.Portrait.alpha, 1)
	noErrors(client)
end)

test("a change in combat waits for its end and says so", function()
	local T, client = start()
	T.Window.Open("frames")
	local left = T.HUD.Frames.player.Health:GetLeft()
	client.combat = true
	T.Settings.Set("frame.portrait", false)
	equal(T.HUD.Frames.player.Health:GetLeft(), left)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	assert(T.HUD.Frames.player.Health:GetLeft() < left)
	noErrors(client)
end)

test("a frame that is switched off is not made, and asks for a reload", function()
	local T, client = start()
	equal(T.HUD.NeedsReload(), false)
	T.Window.Open("frames")
	equal(pcall(client.button, client, "Reload to apply"), false)
	T.Settings.Set("frame.targettarget", false)
	equal(T.HUD.NeedsReload(), true)
	assert(client:button("Reload to apply"))
	T.Settings.Set("frame.targettarget", true)
	equal(pcall(client.button, client, "Reload to apply"), false)
	noErrors(client)

	T, client = start({ ["frame.targettarget"] = false, ["frame.player"] = false, ["group.party"] = false, ["group.raid"] = false, ["cast.target"] = false })
	target(client)
	equal(T.HUD.Frames.targettarget, nil)
	equal(T.HUD.Frames.player, nil)
	equal(T.HUD.Frames.target.Castbar, nil)
	equal(T.HUD.PartyCards, nil)
	equal(T.HUD.RaidCards, nil)
	client.env.SlashCmdList.TONALUI("move")
	client:settle()
	noErrors(client)
end)

test("the party can stand side by side and show the player", function()
	local T, client = start()
	client:join("party", { member("Torvald"), member("Kess") })
	local header = T.HUD.PartyCards.headers[1]
	local function card(n) return header:GetAttribute("child" .. n) end
	equal(card(3):IsVisible(), false)
	T.Settings.Set("group.self", true)
	equal(card(3):IsVisible(), true)
	equal(card(1).unit, "player")
	T.Settings.Set("group.stack", "side")
	equal(card(1):GetTop(), card(2):GetTop())
	equal(card(2):GetLeft() - right(card(1)), T.dpEven(8))
	T.Settings.Set("group.stack", "down")
	equal(card(1):GetLeft(), card(2):GetLeft())
	equal(card(1):GetBottom() - card(2):GetTop(), T.dpEven(8))
	noErrors(client)
end)

test("a raid by role is one header with all forty cards", function()
	local T, client = start({ ["group.sort"] = "role" })
	local list = {}
	for i = 1, 40 do list[i] = member("M" .. i, (i - 1) % 8 + 1) end
	client.combat = true
	client:join("raid", list)
	-- While they fit themselves to the raid, the block keeps room for larger cards.
	T.Settings.Set("raid.fit", false)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(#T.HUD.RaidCards.headers, 1)
	local last = T.HUD.RaidCards.headers[1]:GetAttribute("child40")
	equal(last:IsVisible(), true)
	equal(right(last), right(T.HUD.RaidCards))
	equal(last:GetBottom(), T.HUD.RaidCards:GetBottom())
	noErrors(client)
end)

test("the castbar works without icon, time and latency", function()
	local T, client = start()
	client:cast("Frostbolt", 2)
	local bar = T.HUD.Frames.player.Castbar
	equal(bar.late:IsShown(), true)
	T.Settings.Set("cast.icon", false)
	T.Settings.Set("cast.time", false)
	T.Settings.Set("cast.latency", false)
	equal(bar.picture:IsShown(), false)
	equal(bar.Time:IsShown(), false)
	equal(bar.late:IsShown(), false)
	client:cast("Frostbolt", 2)
	equal(bar.late:IsShown(), false)
	noErrors(client)
end)

test("aura icons have a plain mask, a tile behind them and a sweep", function()
	local T, client = start()
	local button = T.HUD.Frames.target.auras.groups[1].buttons[1]
	equal(button.icon.mask.slice, nil)
	assert(button.icon.mask.texture:find("IconShape"))
	equal(button.sweep.reverse, true)
	equal(button.timeLabel.parent.level > button.sweep.level, true)
	noErrors(client)
end)

test("the target's target needs the target card", function()
	local T, client = start({ ["frame.target"] = false })
	equal(T.HUD.Frames.targettarget, nil)
	noErrors(client)
end)

test("tiles behind aura icons change color only when the game allows it", function()
	local T, client = start()
	local tile
	for _, w in ipairs(client.widgets) do
		if w.tile and w.button then tile = tile or w.tile end
	end
	local before = tile.painted[1]
	client.combat, client.secretAuras = true, true
	T.Settings.Set("theme.dark", false)
	equal(tile.painted[1], before)
	client.combat, client.secretAuras = false, false
	client:event("PLAYER_REGEN_ENABLED")
	client:update(0.1)
	assert(tile.painted[1] ~= before)
	noErrors(client)
end)

test("without portraits a ready sign leaves the name readable", function()
	local T, client = start()
	client:join("party", { member("Torvald") })
	local card = T.HUD.PartyCards.headers[1]:GetAttribute("child1")
	assert(card.notice:GetLeft() < card:GetLeft() + T.dp(50))
	T.Settings.Set("group.portrait", false)
	assert(card.notice:GetLeft() > card:GetLeft() + T.dp(150))
	T.Settings.Set("group.portrait", true)
	assert(card.notice:GetLeft() < card:GetLeft() + T.dp(50))
	noErrors(client)
end)
