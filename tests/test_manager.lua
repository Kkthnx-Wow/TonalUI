-- The game's group panel at the left edge in our look.
local Fake = require("fake")

local function start(set, gamepad)
	local client = Fake.new({ gamepad = gamepad, saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end
local function chip(button)
	for _, part in ipairs(button.children) do
		if part.role == "nightContainer" or part.role == "nightRaised" then return part.role end
	end
end
local function clean(client) equal(client.errors[1], nil, "errors") end
-- The card is the only frame on the display that takes the mouse and has no name.
local function bottomOf(part) return part:GetBottom() end

test("the panel shows every part on our card, one below the other", function()
	local client = start()
	local panel = client:manager({ leader = true, target = true, mark = 1 })
	local display = panel.displayFrame
	equal(panel.Background.alpha, 0); equal(panel.line.alpha, 0)
	local parts = { display.ModeControlDropdown, display.editMode, display.raidMarkers, display.RestrictPingsLabel, display.RestrictPingsDropdown, panel.BottomButtons }
	for i = 2, #parts do
		equal(parts[i]:GetTop() <= bottomOf(parts[i - 1]), true, "part " .. i .. " below the one before")
	end
	for _, part in ipairs(parts) do
		equal(part:GetLeft() >= panel:GetLeft() + 11.9 and part:GetRight() <= panel:GetRight() - 11.9, true, "inside")
	end
	clean(client)
end)

test("a marker shows that it is set, and cannot be used without a target", function()
	local client = start()
	local markers = client:manager({ leader = true, target = true, mark = 3 }).displayFrame.raidMarkers
	equal(chip(markers.raidMarker3), "nightContainer"); equal(chip(markers.raidMarker4), "nightRaised")
	equal(markers.raidMarker3.markerTexture.alpha, 1)
	client:manager({ leader = true })
	equal(chip(markers.raidMarker3), "nightRaised"); near(markers.raidMarker3.markerTexture.alpha, 0.38, 0.001)
	markers:SetTab(markers.raidMarkerGroundTab)
	equal(chip(markers.raidMarkerGroundTab), "nightContainer"); equal(chip(markers.raidMarkerUnitTab), "nightRaised")
	clean(client)
end)

test("in combat nothing moves or sizes the protected panel", function()
	local client = start()
	client:manager({ leader = true, closed = true })
	client.combat = true
	local panel = client:manager({ raid = true, leader = true })
	equal(panel:GetHeight(), 320)
	clean(client)
end)

test("closed, no button looks out from the edge", function()
	local client = start()
	local panel = client:manager({ leader = true, closed = true })
	equal(panel.BottomButtons:IsShown(), false)
	clean(client)
end)

test("what only changes the game's raid frames goes away with them", function()
	local client = start()
	local display = client:manager({ raid = true, leader = true }).displayFrame
	equal(display.settings:IsShown(), false); equal(display.hiddenModeToggle:IsShown(), false)
	equal(display.everyoneIsAssistButton:IsShown(), true)
	equal(display.filterOptions.filterGroupButtons[1]:IsShown(), false)
	client = start({ ["group.raid"] = false })
	display = client:manager({ raid = true, leader = true }).displayFrame
	equal(display.settings:IsShown(), true); equal(display.hiddenModeToggle:IsShown(), true)
	local groups = display.filterOptions.filterGroupButtons
	equal(groups[1]:IsShown(), true)
	equal(chip(groups[1]), "nightContainer"); equal(chip(groups[2]), "nightRaised")
	clean(client)
end)

test("the way out of a dungeon's group only shows where there is one", function()
	local client = start()
	local panel = client:manager({ leader = true })
	local out = client.env.CompactRaidFrameManagerLeaveInstanceGroupButton
	equal(out.alpha, 0)
	local before = panel.BottomButtons:GetHeight()
	client:manager({ leader = true, dungeon = true })
	equal(out.alpha, 1); equal(panel.BottomButtons:GetHeight() > before, true)
	clean(client)
end)

test("the panel has one ring along our card while the controller is in it", function()
	local client, T = start(nil, true)
	local panel = client:manager({ leader = true })
	local glow, card = panel.FrameGlow, nil
	for _, spot in ipairs({ panel.displayFrame:GetChildren() }) do
		if spot.shape and spot.shadow then card = spot end
	end
	local layers = { glow:GetChildren() }
	equal(#layers, 1)
	equal(glow.GlowTexture:GetAlpha(), 0)
	local ring = layers[1].ring
	equal(ring:IsVisible(), false)
	glow:Show()
	equal(ring:IsVisible(), true)
	for i, side in ipairs({ ring:rect() }) do near(side, (select(i, card:rect())), 0.01, "side " .. i) end
	equal(ring.radius, card.shape.radius)
	near(ring.painted[1], (T.Theme.Color("nightPrimary")), 0.01)
	clean(client)
end)

test("switched off, the panel keeps the game's look", function()
	local client = start({ ["manager.on"] = false })
	local panel = client:manager({ leader = true })
	equal(panel.Background.alpha or 1, 1)
	equal(panel.FrameGlow.GlowTexture:GetAlpha(), 1)
	clean(client)
end)
