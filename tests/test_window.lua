local Fake = require("fake")

local function start(options)
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	return T, client
end

local function noErrors(client)
	equal(client.errors[1], nil, "errors")
end

test("nothing is built before the window is opened", function()
	local _, client = start()
	equal(client.env.TonalUIWindow, nil)
	client.env.SlashCmdList.TONALUI("")
	equal(client.env.TonalUIWindow:IsShown(), true)
	client.env.TonalUI_OnCompartmentClick()
	equal(client.env.TonalUIWindow:IsShown(), false)
	noErrors(client)
end)

test("every page opens, at every size, in both themes", function()
	for _, height in ipairs({ 768, 1080, 1440, 2160 }) do
		for _, scale in ipairs({ 0.8, 1, 1.4 }) do
			local T, client = start({ height = height })
			T.Settings.Set("dev.gallery", true)
			T.Settings.Set("size.scale", scale)
			T.Settings.Set("theme.dark", height ~= 1440)
			for _, page in ipairs({ "appearance", "hud", "frames", "groups", "castbars", "profiles", "gallery", "about" }) do
				T.Window.Open(page)
				client:settle()
				local window = client.env.TonalUIWindow
				assert(window:GetWidth() <= client.width and window:GetHeight() <= client.height, "window larger than the screen")
			end
			noErrors(client)
		end
	end
end)

test("every visible button can be pressed on every page", function()
	local T, client = start()
	T.Settings.Set("dev.gallery", true)
	for _, page in ipairs({ "appearance", "hud", "frames", "groups", "castbars", "profiles", "gallery", "about" }) do
		T.Window.Open(page)
		for i = 1, #client.widgets do
			local w = client.widgets[i]
			if w.kind == "Button" and w:IsVisible() then
				client:click(w)
				client:update(0.02)
				T.Window.Open(page)
				T.Controls.CloseOverlays()
			end
		end
	end
	client:settle()
	noErrors(client)
end)

test("nothing moves once the window is closed", function()
	local T, client = start()
	T.Window.Open("profiles")
	client:click(client:button("New profile"))
	client.env.TonalUIWindow:Hide()
	equal(T.Tween.Active(), 0)
	equal(client.focus, nil)
	T.Window.Open("profiles")
	equal(pcall(client.button, client, "Create"), false, "the dialog is gone")
	noErrors(client)
end)

test("a row works its switch", function()
	local T, client = start()
	T.Window.Open("appearance")
	client:click(client:button("Dark theme"))
	equal(T.Settings.Get("theme.dark"), false)
	client:click(client:button("Dark theme"))
	equal(T.Settings.Get("theme.dark"), true)
	noErrors(client)
end)

local function slider(client)
	for _, w in ipairs(client.widgets) do
		if w.clean and w:IsVisible() then return w end
	end
end

test("the size slider applies only when let go", function()
	local T, client = start()
	T.Window.Open("appearance")
	local size = slider(client)
	client.mouseDown = true
	client.cursorX = size:GetLeft() + size:GetWidth()
	size.scripts.OnMouseDown(size, "LeftButton")
	client:update(0.02)
	equal(T.Settings.Get("size.scale"), 1)
	equal(size.value, 1.4)
	client.mouseDown = false
	client:update(0.02)
	equal(T.Settings.Get("size.scale"), 1.4)
	equal(T.dp(10), 14)
	noErrors(client)
end)

-- Every color paints the whole interface anew, so a drag must not give one on each frame.
test("dragging the color bar gives colors at a pace, and the last one when let go", function()
	local T, client = start()
	T.Settings.Set("theme.seed", "custom")
	T.Window.Open("appearance")
	local picker
	for _, w in ipairs(client.widgets) do if w.strips and w:IsVisible() then picker = w end end
	local bar, given, frames = picker.bar, 0, 60
	T.Listen("ThemeChanged", function() given = given + 1 end)
	local function at(share)
		client.cursorX = bar:GetLeft() + bar:GetWidth() * share
		return T.Color.ToHex(T.Color.FromHCT(share * 360, 48, 60))
	end
	client.mouseDown = true
	local wanted = at(0.1)
	bar.scripts.OnMouseDown(bar, "LeftButton")
	equal(T.Settings.Get("theme.color"), wanted, "the first one at once")
	for i = 1, frames do
		at(0.1 + 0.5 * i / frames)
		client:update(1 / 60)
		-- The handle is at the pointer on every frame.
		near(picker.hue, 360 * (0.1 + 0.5 * i / frames), 0.01)
	end
	assert(given >= 12 and given <= 21, "colors in a second: " .. given)
	-- A pointer that rests gets its color without being let go.
	wanted = at(0.7)
	for _ = 1, 5 do client:update(1 / 60) end
	equal(T.Settings.Get("theme.color"), wanted, "at rest")
	wanted = at(0.8); client:update(1 / 60); wanted = at(0.81); client:update(1 / 60)
	client.mouseDown = false
	client:update(1 / 60)
	equal(T.Settings.Get("theme.color"), wanted, "let go")
	near(picker.hue, 360 * 0.81, 0.01)
	local before = given
	for _ = 1, 10 do client:update(1 / 60) end
	equal(given, before)
	noErrors(client)
end)

test("a color that waits is given once, however the drag ends", function()
	for name, stop in pairs({
		["the window closes"] = function(client) client.env.TonalUIWindow:Hide() end,
		["the picker hides"] = function(_, _, picker) picker:Hide() end,
		["another page opens"] = function(_, T) T.Window.Open("about") end,
		["the drag is stopped"] = function(_, T) T.StopDrag() end,
	}) do
		local T, client = start()
		T.Settings.Set("theme.seed", "custom")
		T.Window.Open("appearance")
		local picker
		for _, w in ipairs(client.widgets) do if w.strips and w:IsVisible() then picker = w end end
		local bar, given = picker.bar, 0
		client.mouseDown = true
		client.cursorX = bar:GetLeft() + bar:GetWidth() * 0.1
		bar.scripts.OnMouseDown(bar, "LeftButton")
		client.cursorX = bar:GetLeft() + bar:GetWidth() * 0.4
		client:update(1 / 60)
		local wanted = T.Color.ToHex(T.Color.FromHCT(0.4 * 360, 48, 60))
		equal(T.Settings.Get("theme.color") ~= wanted, true, name .. ": it waits")
		T.Listen("ThemeChanged", function() given = given + 1 end)
		stop(client, T, picker)
		for _ = 1, 10 do client:update(1 / 60) end
		equal(T.Settings.Get("theme.color"), wanted, name)
		equal(given, 1, name)
		noErrors(client)
	end
end)

test("closing the window during a drag ends it", function()
	local T, client = start()
	T.Window.Open("appearance")
	local size = slider(client)
	client.mouseDown = true
	client.cursorX = size:GetLeft() + 5
	size.scripts.OnMouseDown(size, "LeftButton")
	client.env.TonalUIWindow:Hide()
	client.cursorX = size:GetLeft() + size:GetWidth()
	client:update(0.02)
	client.mouseDown = false
	client:update(0.02)
	equal(size.dragging, false)
	equal(T.Settings.Get("size.scale"), 0.8)
	noErrors(client)
end)

test("profiles: refused names, create, copy, delete", function()
	local T, client = start()
	T.Window.Open("profiles")
	client:click(client:button("New profile"))
	for _, name in ipairs({ "", "   ", "Default", " Default " }) do
		client.focus:SetText(name)
		client:click(client:button("Create"))
		assert(client:button("Create"), "the dialog stays open")
		equal(T.Settings.Current(), "Default")
	end
	client.focus:SetText(" |cRaid| ")
	client:click(client:button("Create"))
	equal(T.Settings.Current(), "cRaid")
	T.Settings.Set("theme.dark", false)
	client:click(client:button("Copy this profile"))
	client:click(client:button("Create"))
	equal(T.Settings.Current(), "cRaid copy")
	equal(T.Settings.Get("theme.dark"), false)
	client:click(client:button("Delete"))
	client:click(client:button("Cancel"))
	equal(T.Settings.Current(), "cRaid copy")
	noErrors(client)
end)

test("search finds an option, opens its page and lights it up", function()
	local T, client = start()
	T.Window.Open("about")
	local box
	for _, w in ipairs(client.widgets) do
		if w.kind == "EditBox" and w:IsVisible() and not box then box = w end
	end
	box:SetText("dark")
	client:click(client:button("Dark theme"))
	assert(T.Tween.Active() > 0)
	box:SetText("(%zz")
	assert(not pcall(client.button, client, "About"))
	box:SetText("")
	assert(client:button("About"))
	client:settle()
	noErrors(client)
end)

test("any color: picked from a swatch, the bar and a code", function()
	local T, client = start()
	T.Window.Open("appearance")
	client:click(client:button("Custom"))
	equal(T.Settings.Get("theme.seed"), "custom")
	local field
	for _, w in ipairs(client.widgets) do
		if w.kind == "EditBox" and w:IsVisible() and w.letters == 9 then field = w end
	end
	field:SetFocus()
	field:SetText("hello")
	field.scripts.OnEnterPressed(field)
	equal(T.Settings.Get("theme.color"), "#4285F4")
	field:ClearFocus()
	equal(field.text, "#4285F4", "a bad code is put back")
	field:SetFocus()
	field:SetText("#00ff00")
	field:ClearFocus()
	equal(T.Settings.Get("theme.color"), "#00FF00", "leaving the field uses the code")
	field:SetFocus()
	field:SetText("#0000ff")
	field.scripts.OnEscapePressed(field)
	equal(T.Settings.Get("theme.color"), "#00FF00", "Escape keeps the old code")
	field:SetFocus()
	field:SetText("ff7c0a")
	field.scripts.OnEnterPressed(field)
	equal(T.Settings.Get("theme.color"), "#FF7C0A")
	client:click(client:button("Class color"))
	equal(T.Settings.Get("theme.seed"), "class")
	client:settle()
	noErrors(client)
end)

test("a moved window is remembered, and bad saved places are ignored", function()
	local T, client = start({ saved = { window = { x = 0.1, y = "up" } } })
	T.Window.Open()
	local window = client.env.TonalUIWindow
	near(window:GetLeft() + window:GetWidth() / 2, client.width / 2, 1)
	client.env.TonalUIDB.window.x = 0.1
	window:Hide()
	T.Window.Open()
	near(window:GetLeft() + window:GetWidth() / 2, client.width * 0.6, 1)
	noErrors(client)
end)

test("Blizzard's options get one entry", function()
	local _, client = start()
	equal(client.category.title, "TonalUI")
	client.category.panel:Show()
	client:click(client.category.panel.children[1])
	equal(client.env.TonalUIWindow:IsShown(), true)
end)

-- As Blizzard's CloseSpecialWindows does it.
local function escape(client)
	for _, name in pairs(client.env.UISpecialFrames) do
		local frame = client.env[name]
		if frame and frame:IsShown() then frame:Hide() end
	end
end

test("Escape closes a dialog or menu first, then the window", function()
	local T, client = start()
	T.Settings.Set("dev.gallery", true)
	T.Window.Open("gallery")
	local window = client.env.TonalUIWindow
	for _, words in ipairs({ "Open dialog", "Open menu" }) do
		client:click(client:button(words))
		local overlay = client.env[words == "Open menu" and "TonalUIMenu" or "TonalUIDialog"]
		equal(overlay:IsShown(), true)
		escape(client)
		equal(overlay:IsShown(), false)
		equal(window:IsShown(), true)
	end
	client:click(client:button("Open dialog"))
	window:Hide()
	T.Window.Open()
	equal(client.env.TonalUIDialog:IsShown(), false)
	escape(client)
	equal(window:IsShown(), false)
	noErrors(client)
end)

test("the window and its edges sit on whole pixels", function()
	local T, client = start({ height = 1440, saved = { window = { x = 0.0333, y = -0.0217 } } })
	T.Settings.Set("size.scale", 0.85)
	T.Window.Open()
	for _, edge in ipairs({ client.env.TonalUIWindow:rect() }) do
		equal(edge, math.floor(edge))
	end
end)

test("profiles are listed with Default first and numbers in order", function()
	local T = start()
	for _, name in ipairs({ "Raid 10", "raid 2", "Alt", "Raid 1" }) do T.Settings.Create(name) end
	equal(table.concat(T.Settings.List(), ","), "Default,Alt,Raid 1,raid 2,Raid 10")
end)

test("a drag ends with the control it began on", function()
	local T, client = start()
	T.Settings.Set("hud.opacity", 0.9)
	T.Window.Open("hud")
	client:settle()
	local control
	for _, w in ipairs(client.widgets) do if w.onMove and w.low == 0.6 and w:IsVisible() then control = w end end
	client.mouseDown = true
	client.cursorX = control:GetLeft() + control:GetWidth() / 2
	control.scripts.OnMouseDown(control, "LeftButton")
	local value = T.Settings.Get("hud.opacity")
	client.env.TonalUIWindow:Hide()
	client.cursorX = control:GetLeft()
	client:update(0.02)
	client:update(0.02)
	equal(T.Settings.Get("hud.opacity"), value)
	noErrors(client)
end)

test("import takes a pasted profile, refuses other text, and leaves the name field as it was", function()
	local T, client = start()
	local function labels(want)
		local n = 0
		for _, w in ipairs(client.widgets) do
			if w.kind == "FontString" and w.text == want then n = n + 1 end
		end
		return n
	end
	T.Settings.Set("theme.dark", false)
	local text = T.Settings.Export()
	T.Window.Open("profiles")
	client:click(client:button("Import"))
	equal(labels("Text of the profile"), 2)
	local box = client.focus
	box:SetText("hello")
	box.scripts.OnEnterPressed(box)
	equal(T.Settings.Current(), "Default")
	box:SetText(text)
	box.scripts.OnEnterPressed(box)
	client:settle()
	equal(T.Settings.Current(), "Imported")
	equal(T.Settings.Get("theme.dark"), false)
	client:click(client:button("New profile"))
	equal(labels("Text of the profile"), 0)
	equal(client.focus:GetMaxLetters(), 32)
	noErrors(client)
end)

test("options that do nothing without another one are only there with it", function()
	local T, client = start()
	T.Window.Open("chat")
	client:settle()
	local function there(words) return (pcall(client.button, client, words)) end
	equal(there("Sound for messages"), false)
	T.Settings.Set("messages.on", true)
	client:settle()
	equal(there("Sound for messages"), true)
	T.Settings.Set("messages.on", false)
	client:settle()
	equal(there("Sound for messages"), false)
	-- The search leads to the one that brings it.
	T.Window.Open("chat", "messages.sound")
	client:settle()
	noErrors(client)
end)

test("a link on the About page shows its address to copy", function()
	local T, client = start()
	T.Window.Open("about")
	client:settle()
	client:click(client:button("Ko-fi"))
	client:settle()
	local found
	for _, w in ipairs(client.widgets) do
		if w.kind == "EditBox" and w:IsVisible() and w:GetText() == "https://ko-fi.com/kkthnx" then found = true end
	end
	assert(found)
	noErrors(client)
end)
