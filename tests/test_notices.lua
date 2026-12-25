-- Texts over the world, the bars for breath and swings, and the card of the queue in our look.
local Fake = require("fake")
local function truthy(value, label) equal(value and true or false, true, label) end

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function noErrors(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
end
local function color(object, r, g, b)
	near(object.painted[1], r, 0.01); near(object.painted[2], g, 0.01); near(object.painted[3], b, 0.01)
end
local function progress(frame)
	for _, part in ipairs(frame.children) do
		if part.activeShape then return part end
		local found = part.isFrame and progress(part)
		if found then return found end
	end
end
local function shape(frame, name)
	for _, part in ipairs(frame.children) do if part.role == name then return part end end
end

test("names of places keep a color that says something, and only the plain one becomes ours", function()
	local client, T, env = start()
	client:place("Durotar", "Razor Hill", "Horde Territory", "hostile")
	color(env.ZoneTextString, 1, 0.1, 0.1); color(env.SubZoneTextString, 1, 0.1, 0.1)
	client:place("The Hinterlands", "Aerie Peak")
	color(env.ZoneTextString, T.Theme.Color("onNight")); color(env.SubZoneTextString, T.Theme.Color("onNight"))
	local font, size, flags = env.ZoneTextString:GetFont()
	equal(font, T.Media.Medium); equal(size, 32); equal(flags, "OUTLINE")
	noErrors(client)
end)

test("errors get our font with an edge and keep their red", function()
	local client, T, env = start()
	env.UIErrorsFrame:AddMessage("Too far away", 1, 0.1, 0.1)
	local font, _, flags = env.UIErrorsFrame:GetFont()
	equal(font, T.Media.Medium); equal(flags, "OUTLINE")
	color(env.UIErrorsFrame.line, 1, 0.1, 0.1)
	noErrors(client)
end)

test("a raid warning is never read, and each of its texts is dressed once", function()
	local client, T = start()
	local text = client:warn(Fake.hide("Hidden words"))
	local set, times = text.SetFont, 0
	equal(text.font, T.Media.Medium); equal(text.flags, "OUTLINE"); color(text, 1, 0.28, 0)
	text.SetFont = function(...) times = times + 1; return set(...) end
	client:unwarn()
	equal(client:warn("Again", { 1, 1, 0 }), text); equal(times, 0); color(text, 1, 1, 0)
	equal(client:warn("Second").font, T.Media.Medium)
	noErrors(client)
end)

test("the bar for breath follows the game's and its words lie above it", function()
	local client = start()
	local timer = client:breath(1, "Breath", 45, 60)
	local bar = progress(timer)
	equal(bar.most, 60); equal(bar.value, 45); equal(timer.StatusBar.alpha, 0); equal(timer.Border.alpha, 0)
	timer.StatusBar:SetValue(20)
	equal(bar.value, 20)
	truthy(timer.Text:GetBottom() >= bar:GetTop(), "words above the bar")
	truthy(bar:GetBottom() >= timer:GetBottom(), "bar inside")
	noErrors(client)
end)

test("a swing timer keeps the size of Edit Mode, and its red words stay readable", function()
	local client, T = start()
	local swing = client:swing("MainHand", 0.5, "1.1")
	equal(swing.Background.texture, nil); equal(swing.StatusBar.Pip.texture, nil)
	truthy(shape(swing, "night"))
	color(swing.StatusBar:GetStatusBarTexture(), T.Theme.Color("nightFill"))
	swing:SetSize(120, 40)
	equal(swing.StatusBar:GetHeight(), 40); equal(swing.StatusBar:GetWidth(), 120)
	client:swing("MainHand", 0, "0.0", true)
	color(swing.StatusBar.TypeLabel, 1, 0.125, 0.125); equal(swing.StatusBar.alpha, 1)
	noErrors(client)
end)

test("the queue shows our roles, pale for who is missing, again on every fill", function()
	local client, T = start()
	local list = { { "The Deadmines", roles = { "TANK" }, need = { TANK = 0, HEALER = 1, DAMAGER = 2 } } }
	local queue, pool = client:queue(list)
	local entry = pool[1]
	equal(queue.NineSlice.alpha, 0)
	truthy(entry.RoleIcon1.texture:find("Roles\\TANK", 1, true)); truthy(entry.HealersFound.RoleIcon.texture:find("Roles\\HEALER", 1, true))
	equal(entry.TanksFound.RoleIcon.alpha, 1); near(entry.HealersFound.RoleIcon.alpha, 0.38, 0.001)
	color(entry.Title, T.Theme.Color("onNight")); color(entry.ExtraText, T.Theme.Color("onNightVariant"))
	local parts = #entry.children
	list[1].need.HEALER = 0
	list[2] = { "Warsong Gulch", status = "In queue" }
	client:queue(list)
	equal(entry.HealersFound.RoleIcon.alpha, 1); equal(#entry.children, parts)
	color(pool[2].Title, T.Theme.Color("onNight"))
	noErrors(client)
end)

test("a hidden name of a role leaves the game's picture, and the rest of the queue is ours", function()
	local client = start()
	local list = { { "The Deadmines", roles = { "TANK" }, need = { TANK = 1, HEALER = 1, DAMAGER = 2 } } }
	local entry = select(2, client:queue(list))[1]
	near(entry.TanksFound.RoleIcon.alpha, 0.38, 0.001)
	for _, icon in ipairs({ entry.RoleIcon1, entry.TanksFound.RoleIcon }) do icon.GetAtlas = function() return Fake.hide("UI-LFG-RoleIcon-Tank") end end
	client:queue(list)
	-- The row may have shown somebody missing before, and their paleness must not stay.
	near(entry.TanksFound.RoleIcon.alpha, 1, 0.001)
	truthy(not (entry.RoleIcon1.texture or ""):find("Roles\\", 1, true)); truthy(not (entry.TanksFound.RoleIcon.texture or ""):find("Roles\\", 1, true))
	truthy(entry.HealersFound.RoleIcon.texture:find("Roles\\HEALER", 1, true)); near(entry.DamagersFound.RoleIcon.alpha, 0.38, 0.001)
	noErrors(client)
end)

test("a screenshot message lies on a card, and the line for following has our color", function()
	local client, T, env = start()
	local status = client:status("Screen Captured")
	color(status.Text, T.Theme.Color("onNight"))
	equal(#status.children, 3)
	client:follow("Following Kess")
	color(env.AutoFollowStatusText, T.Theme.Color("onNight"))
	noErrors(client)
end)

test("a bubble that explains something is a card with a tail that turns, and is used again", function()
	local client, T = start()
	local tip = client:explain("Share this set", "Down")
	equal(tip.BG.texture, nil); equal(tip.Arrow.Arrow.alpha, 0); equal(tip.Arrow.Glow.alpha, 0)
	color(tip.Text, T.Theme.Color("onNight"))
	local regions = { tip.Arrow:GetRegions() }
	local tail = regions[#regions]
	equal(tail.texture, T.Media.Tail); equal(tail.width, 16); equal(tail.height, 8)
	local parts = #tip.children
	tip:Hide()
	equal(client:explain("Something else", "Left"), tip)
	equal(tail.width, 8); equal(tail.height, 16)
	equal(#tip.children, parts)
	color(tip.Text, T.Theme.Color("onNight"))
	noErrors(client)
end)

test("stunned and silenced: a card around the icon and the longer line", function()
	local client, T = start()
	for _, text in ipairs({ "Rooted", "Interrupted (Shadow Magic) for a very long name" }) do
		local loss = client:hold(text, "6.4")
		equal(loss.blackBg.alpha, 0); equal(loss.RedLineTop.alpha, 0); equal(loss.RedLineBottom.alpha, 0)
		equal(loss.Icon.alpha or 1, 1)
		color(loss.AbilityName, T.Theme.Color("nightDanger")); color(loss.TimeLeft.NumberText, T.Theme.Color("onNight"))
		local card
		for _, part in ipairs(loss.children) do if part.isFrame and part:GetHeight() == 72 then card = card or part end end
		near(loss.Icon:GetLeft() - card:GetLeft(), 12, 0.1)
		equal(loss.AbilityName:GetRight() <= card:GetRight() - 11.9, true, "words inside")
	end
	noErrors(client)
end)

test("a hidden place of the icon leaves the card as wide as it was", function()
	local client, _, env = start()
	local loss, card = env.LossOfControlFrame
	client:hold("Rooted", "6.4")
	for _, part in ipairs(loss.children) do if part.isFrame and part:GetHeight() == 72 then card = card or part end end
	local wide, point = card:GetWidth(), loss.Icon.GetPoint
	loss.Icon.GetPoint = function() return "CENTER", loss, "CENTER", Fake.hide(-200), 0 end
	client:hold("Interrupted (Shadow Magic) for a very long name", "6.4")
	equal(card:GetWidth(), wide)
	loss.Icon.GetPoint = point
	client:hold("Interrupted (Shadow Magic) for a very long name", "6.4")
	truthy(card:GetWidth() > wide)
	noErrors(client)
end)

test("notices.on = false leaves the game's look", function()
	local client, T, env = start({ ["notices.on"] = false })
	client:place("The Hinterlands")
	color(env.ZoneTextString, 1, 0.9294, 0.7607)
	equal(client:breath(1, "Breath", 45, 60).StatusBar.alpha, 1)
	equal(client:swing("MainHand", 0.5, "1.1").Background.texture, "ui-swingtimerbar-background")
	equal(client:queue({}).NineSlice.alpha, 1)
	equal(client:warn("Warning").font == T.Media.Medium, false)
	noErrors(client)
end)
