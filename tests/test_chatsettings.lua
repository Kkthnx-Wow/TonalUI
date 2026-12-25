-- The game's window for its chat in our look.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end
local function clean(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
end
local function shape(frame, role)
	for _, part in ipairs(frame.children) do if part.role == role then return part end end
end

test("chat settings: every page opens in our look, without an error", function()
	local client, _, env = start()
	for _, page in ipairs({ "Chat", "Channels", "Other", "Speech", "SpeechTypes", "SpeechChannels" }) do client:chatSettings(page) end
	for tab = 1, 5 do client:chatSettings("Combat", tab) end
	equal(shape(env.ChatConfigFrameOkayButton, "nightPrimary") ~= nil, true)
	equal(env.ChatConfigBackgroundFrame.NineSlice.alpha, 0)
	equal(shape(env.ChatConfigBackgroundFrame, "nightRaised") ~= nil, true)
	clean(client)
end)

test("chat settings: only the open page and the open tab stand on a pill", function()
	local client, _, env = start()
	local function open(count, name, role)
		local found = {}
		for i = 1, count do
			local pill = shape(env[name .. i], role)
			if pill and pill:IsShown() then found[#found + 1] = i end
		end
		return table.concat(found, " ")
	end
	client:chatSettings("Chat")
	equal(open(#env.CHAT_CONFIG_CATEGORIES, "ChatConfigCategoryFrameButton", "nightContainer"), "1")
	client:chatSettings("Combat", 3)
	equal(open(#env.CHAT_CONFIG_CATEGORIES, "ChatConfigCategoryFrameButton", "nightContainer"), "2")
	equal(open(5, "CombatConfigTab", "nightContainer"), "3")
	client:chatSettings("Combat", 5)
	equal(open(5, "CombatConfigTab", "nightContainer"), "5")
	clean(client)
end)

-- The name of a community is hidden in a dungeon, and with it how wide it is and where it stands. The
-- point itself stays readable here: == with a hidden one fails only in the game.
test("chat settings: a channel with a hidden width and place gets the room it has", function()
	local client = Fake.new({})
	local env = client.env
	local make = env.ChatConfig_CreateCheckboxes
	local text, row, wide, point
	env.ChatConfig_CreateCheckboxes = function(frame, ...)
		make(frame, ...)
		local first = env[frame:GetName() .. "Checkbox1"]
		if first.ColorSwatch and not text then
			row, text = first, first.CheckButton.Text
			wide, point = text.GetStringWidth, text.GetPoint
			text.GetStringWidth = function() return Fake.hide(400) end
			text.GetPoint = function() return "LEFT", row.CheckButton, "RIGHT", Fake.hide(-2), 2 end
		end
	end
	client:loadAll()
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	client:chatSettings("Chat"); client:chatSettings("Channels")
	assert(text, "a row with a color was made")
	assert((text.width or 0) > 0, "the words end where the color begins")
	equal(client.errors[1], nil)
	-- Outside again, the next time the rows are filled puts right what had to wait, once.
	text.GetStringWidth, text.GetPoint = wide, point
	for _ = 1, 2 do
		client:chatSettings("Chat"); client:chatSettings("Channels")
		near(text:GetLeft() - row.CheckButton:GetRight(), 3, 0.01)
		equal(text.width or 0, 0, "a short name has its own width")
	end
	equal(client.errors[1], nil)
end)

test("chat settings: switched off, the window stays as it is", function()
	local client, _, env = start({ ["chatsettings.on"] = false })
	client:chatSettings("Chat")
	equal(env.ChatConfigBackgroundFrame.NineSlice.alpha ~= 0, true)
	equal(shape(env.ChatConfigBackgroundFrame, "nightRaised"), nil)
	clean(client)
end)
