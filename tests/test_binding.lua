-- The game's windows for keys in our look: quick keybind and click casting.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	return client, T, client.env
end
local function noErrors(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
end
local LINES = { "Default bindings", { "Target", "Icon1", "Left Button", kind = 2 }, "Custom bindings", { "Renew", "Icon4", "Unbound" }, { "Empty", nil, "Click a spell", kind = 5 } }
local function plus(row) for _, w in ipairs(row.children) do if w.icon == "add" then return w end end end

test("quick keybind has our card, and its parts lie under each other", function()
	local client, T, env = start()
	local w = client:quickKeybind("Key bound")
	assert(w.Header.Text:GetBottom() >= w.InstructionText:GetTop(), "title on the words")
	assert(w.OutputText:GetBottom() >= w.UseCharacterBindingsButton:GetTop() - 8, "words on the box")
	equal(T.Look.GroundOf(w.OkayButton), "nightPrimary")
	near(w.DefaultsButton:GetLeft() - w.OkayButton:GetRight(), 8, 0.01)
	near(w.CancelButton:GetRight() - w.OkayButton:GetLeft(), 400, 0.01)
	noErrors(client)
end)

test("click casting is dressed when it loads", function()
	for _, loaded in ipairs({ false, true }) do
		local client, T = start({ clicksLoaded = loaded })
		local w = client:clickBinding(LINES)
		local rows = w.ScrollBox.rows
		equal(rows[2].Icon.alpha or 1, 1); equal(plus(rows[2]):IsShown(), false)
		equal(rows[5].Icon.alpha, 0); equal(plus(rows[5]):IsShown(), true)
		assert(w.AddBindingButton:GetLeft() >= w.ResetButton:GetRight() + 4, "buttons touch")
		assert(rows[2].Name:GetRight() <= rows[2].DeleteButton:GetLeft(), "words under the button")
		assert(w.MouseoverCastKeyDropdown:GetBottom() >= w.ScrollBoxBackground:GetTop(), "menu under the list")
		equal(T.Look.GroundOf(w.SaveButton), "nightPrimary")
		noErrors(client)
	end
end)

test("a click that fills a line again takes the plus away", function()
	local client = start()
	local w = client:clickBinding(LINES)
	local row = w.ScrollBox.rows[5]
	row:Init({ elementType = 5, name = "Renew", icon = "Icon4", says = "Click here", bindingInfo = {} })
	equal(plus(row):IsShown(), false); equal(row.Icon.alpha, 1); equal(row.NewOutline:IsShown(), true)
	noErrors(client)
end)

test("binding.on = false leaves them as the game made them", function()
	local client, T = start({ set = { ["binding.on"] = false } })
	local w = client:quickKeybind()
	equal(T.Look.GroundOf(w.OkayButton), nil)
	equal(T.Look.GroundOf(client:clickBinding(LINES).SaveButton), nil)
	noErrors(client)
end)
