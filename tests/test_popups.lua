-- The game's questions.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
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
	button:SetEnabled(false); button.scripts.OnDisable(button)
	equal(shape.role, "onNight")
	near(shape.alpha, 0.12, 0.001)
	-- The game dresses some of them again while they cannot be used.
	T.Look.Button(button, "nightPrimary", "night", 12)
	equal(shape.role, "onNight")
	button:SetEnabled(true); button.scripts.OnEnable(button)
	equal(shape.role, "nightPrimary")
	equal(shape.alpha, 1)
	equal(client.errors[1], nil)
end)
