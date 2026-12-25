-- The questions that end a film, while the game's interface is hidden.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	return client, T, client.env
end
local function noErrors(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
end
local function role(T, part, name)
	local r, g, b = T.Theme.Color(name)
	near(part.painted[1], r, 0.01); near(part.painted[2], g, 0.01); near(part.painted[3], b, 0.01)
end
local function ground(dialog)
	for _, part in ipairs(dialog.Border.children) do
		if part.isFrame then for _, shape in ipairs(part.children) do if shape.role == "night" then return shape, part end end end
	end
end
local function shape(button, name) for _, part in ipairs(button.children) do if part.role == name then return part end end end

test("both questions show our card while the interface is hidden", function()
	local client, T, env = start()
	for _, kind in ipairs({ "cinematic", "movie" }) do
		local dialog = client:film(kind, "What happened before.")
		equal(env.UIParent:IsVisible(), false)
		local card, layer = ground(dialog)
		equal(card:IsVisible(), true, kind)
		local shadow = layer.children[#layer.children]
		assert(shadow.level > dialog.parent.level and shadow.level < layer.level and layer.level < dialog.level, "black, shadow, card, words")
		near(card:GetWidth(), dialog:GetWidth(), 0.01); near(card:GetHeight(), dialog:GetHeight(), 0.01)
		for _, part in ipairs({ dialog.Border:GetRegions() }) do equal(part.alpha, 0) end
	end
	equal(env.MovieFrame.CloseDialog.BackgroundTile.alpha, 0)
	noErrors(client)
end)

test("ending the film does not look like the better answer", function()
	local client, _, env = start()
	client:film("cinematic")
	local row = client:film("movie").Buttons
	for _, b in ipairs({ row.ConfirmButton, row.ResumeButton, env.CinematicFrameCloseDialogConfirmButton, env.CinematicFrameCloseDialogResumeButton }) do
		assert(shape(b, "nightRaised")); equal(shape(b, "nightPrimary") and shape(b, "nightPrimary").layer, "HIGHLIGHT")
	end
	noErrors(client)
end)

test("colors and sizes change while the interface is hidden", function()
	local client, T = start()
	local dialog = client:film("movie", "What happened before.")
	T.Settings.Set("theme.color", "#AA3300"); T.Settings.Set("theme.seed", "custom"); T.Settings.Set("size.scale", 1.4)
	role(T, (ground(dialog)), "night"); role(T, dialog.Title, "onNight"); role(T, dialog.Summary, "onNightVariant")
	noErrors(client)
end)

test("the game measures the same parts, and opening it again makes nothing new", function()
	local client, off = start(), start({ ["films.on"] = false })
	local dialog = client:film("movie", "Before.")
	equal(#dialog.children, #off:film("movie", "Before.").children)
	local count = #client.widgets
	dialog:Hide(); client:film("movie")
	equal(#client.widgets, count); equal(dialog.Summary:IsShown(), false)
	noErrors(client)
end)

test("the first film of a character is dressed, though the interface was never seen", function()
	local client = Fake.new({})
	client:loadAll()
	client.env.UIParent:Hide()
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	for _, kind in ipairs({ "cinematic", "movie" }) do assert(ground(client:film(kind, "Before."))) end
	noErrors(client)
end)

test("larger texts are ours again before the game measures the question", function()
	local client, T, env = start()
	local dialog = client:film("movie", "What happened before.")
	dialog:Hide(); env.MovieFrame:Hide()
	for _, text in ipairs({ dialog.Title, dialog.Summary }) do text:SetFont("Fonts\\FRIZQT__.TTF", 20, "") end
	local cinematic = env.CinematicFrameCloseDialogText
	cinematic:SetFont("Fonts\\FRIZQT__.TTF", 20, "")
	local layout, measured = dialog.Layout, nil
	dialog.Layout = function(self) measured = self.Title.font; return layout(self) end
	client:film("movie", "What happened before."); client:film("cinematic")
	dialog.Layout = layout
	assert(measured:find("TonalUI", 1, true), "measured with our font")
	for _, text in ipairs({ dialog.Title, dialog.Summary, cinematic }) do assert(text.font:find("TonalUI", 1, true)); equal(text.fontSize, 20) end
	noErrors(client)
end)

test("a question is dressed though its film began before our settings were read", function()
	local client = Fake.new({})
	local T, env = client:loadAll(), client.env
	env.UIParent:Hide(); env.CinematicFrame:Show()
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	equal(ground(env.CinematicFrame.closeDialog), nil)
	local dialog = client:film("cinematic")
	assert(ground(dialog)); role(T, env.CinematicFrameCloseDialogText, "onNight")
	noErrors(client)
end)

test("with the option off the game keeps its look", function()
	local client, _, env = start({ ["films.on"] = false })
	local dialog = client:film("cinematic")
	equal(ground(dialog), nil); equal((dialog.Border:GetRegions()).alpha, 1)
	client:film("movie"); equal(env.MovieFrame.CloseDialog.BackgroundTile.alpha, 1)
	noErrors(client)
end)
