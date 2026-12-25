-- The game's questions.
local Fake = require("fake")

local function start(set, pad)
	local client = Fake.new({ gamepad = pad, pad = pad and { icons = "Letters", scales = true }, saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function is(T, part, role)
	local r, g, b = T.Theme.Color(role)
	near(part.painted[1], r, 0.01, role); near(part.painted[2], g, 0.01, role); near(part.painted[3], b, 0.01, role)
end

test("a question lies on our card, and the game measures nothing of ours", function()
	local client, T, env = start()
	local before = {}
	for _, part in ipairs(env.StaticPopup1.children) do before[part] = true end
	local popup = client:popup({ text = "Destroy it?", sub = "It is gone then.", buttons = { "Yes", "No" } })
	equal(popup.BG.Top.alpha, 0)
	equal(popup.BG.Bottom.alpha, 0)
	is(T, popup.Text, "onNight")
	is(T, popup.SubText, "onNightVariant")
	for _, part in ipairs(popup.children) do assert(before[part], "a foreign part on the question") end
	-- The game colors and fills it again.
	popup = client:popup({ text = "Leave?", sub = "Now?", buttons = { "Yes", "No", "Later" } })
	is(T, popup.SubText, "onNightVariant")
	equal(client.errors[1], nil)
end)

test("a question with everything in it", function()
	local client, T = start()
	local popup = client:popup({ text = "Name?", sub = "Exact.", box = true, item = true, money = true, list = true, close = true, extra = "Block", buttons = { "Yes" } }, 2)
	equal(popup.EditBox.NineSlice.Center.alpha, 0)
	equal(popup.ItemFrame.NameFrame.alpha, 0)
	equal(popup.MoneyInputFrame.gold.texture.alpha, 1)
	is(T, popup.EditBox.Instructions, "onNightVariant")
	equal(popup.ExtraButton.Flash.alpha, 0)
	equal(client.errors[1], nil)
end)

test("a question that misses a part does not keep the others from our look", function()
	local client = Fake.new({})
	local env = client.env
	env.StaticPopup1.Separator = nil
	client:loadAll()
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	assert(client.errors[1], "the missing part is reported")
	for i = 2, 4 do equal(env["StaticPopup" .. i].BG.Top.alpha, 0, "question " .. i) end
end)

test("the game keeps its questions when they are turned off", function()
	local client = start({ ["popups.on"] = false })
	local popup = client:popup({ text = "Destroy it?", buttons = { "Yes", "No" } })
	assert(popup.BG.Top.alpha ~= 0)
	equal(client.errors[1], nil)
end)

test("a filled button that cannot be used has a faint ground, and its color back after", function()
	local client, T, env = start()
	local button = env.CreateFrame("Button", nil, env.UIParent)
	button:SetSize(120, 22)
	T.Look.Button(button, "nightPrimary", "night", 12)
	local shape
	for _, part in ipairs(button.children) do if part.role == "nightPrimary" then shape = part end end
	button:SetEnabled(false)
	equal(shape.role, "onNight")
	near(shape.alpha, 0.12, 0.001)
	-- The game dresses some of them again while they cannot be used.
	T.Look.Button(button, "nightPrimary", "night", 12)
	equal(shape.role, "onNight")
	button:SetEnabled(true)
	equal(shape.role, "nightPrimary")
	equal(shape.alpha, 1)
	equal(client.errors[1], nil)
end)

-- The game reads the scripts of these buttons when it puts its signs on them, and goes on to what only it may do.
test("the buttons of a question turn faint and back at every opening, and the game finds no handler of ours on them", function()
	for _, pad in ipairs({ false, true }) do
		local client, T = start({ ["pad.on"] = true }, pad or nil)
		local function ground(button)
			for _, part in ipairs(button.children) do if part.role == "nightRaised" or part.role == "onNight" then return part end end
		end
		-- Not even after the game has put scripts of its own there.
		local hooked = 0
		for _, button in ipairs(client.env.StaticPopup1.ButtonContainer.Buttons) do
			local hook = button.HookScript
			button.HookScript = function(self, script, fn) if script == "OnEnable" or script == "OnDisable" then hooked = hooked + 1 end; return hook(self, script, fn) end
		end
		for round = 1, 3 do
			local popup = client:popup({ text = "Destroy it?", buttons = { "Yes", "No" }, extra = "Block", off = round ~= 2 and 1 or nil })
			local yes, no = popup.ButtonContainer.Buttons[1], popup.ButtonContainer.Buttons[2]
			local mine = ground(yes)
			equal(mine.role, round ~= 2 and "onNight" or "nightRaised", "opening " .. round)
			yes:Enable(); equal(mine.role, "nightRaised"); equal(mine.alpha or 1, 1)
			yes:Disable(); equal(mine.role, "onNight"); near(mine.alpha, 0.12, 0.001)
			yes:SetEnabled(true); equal(mine.role, "nightRaised")
			equal(ground(no).role, "nightRaised")
			for _, script in ipairs({ "OnEnable", "OnDisable" }) do
				local fn = yes:GetScript(script)
				assert(not fn or debug.getinfo(fn, "S").source:find("fake"), "a handler of ours")
			end
			if pad then assert(T.Hints.Sign(client.popupIcons[popup].PAD1), "our sign") end
		end
		equal(hooked, 0)
		equal(client.errors[1], nil)
	end
end)

test("a button of the game with scripts of its own keeps them, and ours are not taken for one of them", function()
	local client, T, env = start()
	local button = client.windowButton(env.UIParent, nil, 120, 22)
	local told = 0
	for _, script in ipairs({ "OnEnable", "OnDisable" }) do button:SetScript(script, function() told = told + 1 end) end
	T.Look.Button(button, "nightPrimary", "night", 12)
	local shape
	for _, part in ipairs(button.children) do if part.role == "nightPrimary" then shape = part end end
	button:SetEnabled(false); equal(shape.role, "onNight"); button:SetEnabled(true); equal(shape.role, "nightPrimary")
	equal(told, 2)
	equal(client.errors[1], nil)
end)
