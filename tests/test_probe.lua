-- The throwaway probe for the inventory plan (Dev/Probe.lua).
local Fake = require("fake")

local SIZES = { [0] = 16, 8, 10, 12, 14, 0, 28, 16 }

-- What the probe needs of the game that the stand-in client does not have yet.
local function prepare(client)
	local env = client.env
	local make = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, template)
		local w = make(kind == "ItemButton" and "Button" or kind, name, parent, template)
		function w:SetID(id) self.id = id end
		function w:GetID() return self.id or 0 end
		if kind == "EditBox" then
			function w:SetFontObject(font) self.fontObject = font end
		end
		if kind == "ScrollFrame" then
			function w:GetVerticalScrollRange() return 0 end
		end
		if template == "ContainerFrameItemButtonTemplate" then
			w.icon, w.IconBorder = w:CreateTexture(), w:CreateTexture()
			w.Count = w:CreateFontString(nil, "ARTWORK", "NumberFontNormal")
			w.Cooldown = make("Cooldown", nil, w)
			-- As in ContainerFrame.lua:1838-1847.
			function w:SetBagID(id) self.bagID = id end
			function w:GetBagID() return self.bagID or self:GetParent():GetID() end
			function w:UpdateCooldown() end
		end
		return w
	end
	local C = env.C_Container
	C.GetContainerNumSlots = function(bag) return SIZES[bag] or 0 end
	C.GetContainerItemInfo = function(bag, slot)
		if bag == 0 and slot == 1 then return { iconFileID = 134400, stackCount = 5, quality = 3, isLocked = false } end
	end
	C.GetContainerItemCooldown = function() return 0, 0, 1 end
	env.CooldownFrame_Set = function(cooldown) cooldown.set = true end
	env.ITEM_QUALITY_COLORS[3] = env.ITEM_QUALITY_COLORS[3] or { r = 0, g = 0.44, b = 0.87 }
	env.NUM_CONTAINER_FRAMES = 1
	rawset(env.Enum, "PlayerInteractionType", { Merchant = 5, Banker = 8 })
	rawset(env.Enum, "BankType", { Character = 0, Guild = 1, Account = 2 })
	env.Constants = { QuestConsts = env.Constants and env.Constants.QuestConsts, InventoryConstants = { NumReagentBagSlots = 1 } }
	env.GetCVar = function() return "1" end
	env.C_NewItems = { RemoveNewItem = function() end }
	env.CursorHasItem = function() return false end
	env.ChatFontSmall = {}
	env.IsAnyBagOpen = function() return env.ContainerFrame1:IsShown() end
	env.ToggleBackpack = function() env.ContainerFrame1:SetShown(not env.ContainerFrame1:IsShown()) end
	for _, fn in ipairs({ "ToggleBag", "ToggleAllBags", "OpenAllBags", "CloseAllBags", "OpenBag", "CloseBag", "OpenBackpack", "CloseBackpack" }) do
		env[fn] = function() end
	end
	return env
end

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local env = prepare(client)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, env
end

local function probeButtons(client, env)
	local list = {}
	for _, w in ipairs(client.widgets) do
		if w.template == "ContainerFrameItemButtonTemplate" and w:IsVisible() then
			local p = w
			while p and p ~= env.TonalUIProbe do p = p:GetParent() end
			if p then list[#list + 1] = w end
		end
	end
	return list
end

test("nothing of the probe runs until it is opened", function()
	local client, _, env = start()
	equal(env.TonalUIProbe, nil)
	equal(client.errors[1], nil)
end)

test("the probe shows every slot as the game's item button, and writes no bag into it", function()
	local client, _, env = start()
	env.SlashCmdList.TONALUI("probe")
	equal(env.TonalUIProbe:IsShown(), true)
	local list = probeButtons(client, env)
	equal(#list, 16 + 8 + 10 + 12 + 14)
	local first
	for _, b in ipairs(list) do
		equal(b.bagID, nil)
		if b:GetBagID() == 0 and b:GetID() == 1 then first = b end
	end
	equal(first.icon.texture, 134400)
	equal(tostring(first.Count.text), "5")
	equal(first.IconBorder:IsShown(), true)
	equal(first.Cooldown.set, true)
	env.SlashCmdList.TONALUI("probe")
	equal(env.TonalUIProbe:IsShown(), false)
	equal(client.errors[1], nil)
end)

test("the report answers even where the game has no such function", function()
	local client, _, env = start()
	env.SlashCmdList.TONALUI("probe")
	for _, w in ipairs(client.widgets) do
		if w.kind == "Button" and w.text == "Report" then w.scripts.OnClick(w, "LeftButton") end
	end
	client:update(0.1)
	equal(client.errors[1], nil)
end)

test("parked bags still count as open, and the probe follows them", function()
	local client, _, env = start()
	env.SlashCmdList.TONALUI("probe")
	env.SlashCmdList.TONALUI("probe")
	for _, w in ipairs(client.widgets) do
		if w.kind == "Button" and tostring(w.text):find("^Bags:") then w.scripts.OnClick(w, "LeftButton") end
	end
	local home = env.ContainerFrame1:GetParent()
	equal(home ~= env.UIParent and not home:IsShown(), true)
	env.ToggleBackpack()
	equal(env.ContainerFrame1:IsShown(), true)
	equal(env.ContainerFrame1:IsVisible(), false)
	equal(env.TonalUIProbe:IsShown(), true)
	env.ToggleBackpack()
	equal(env.TonalUIProbe:IsShown(), false)
	for _, w in ipairs(client.widgets) do
		if w.kind == "Button" and tostring(w.text):find("^Bags:") then w.scripts.OnClick(w, "LeftButton") end
	end
	equal(env.ContainerFrame1:GetParent() ~= home, true)
	equal(client.errors[1], nil)
end)

test("a bank mode left on parks the bank window at login", function()
	local client, _, env = start({ ["dev.probeBank"] = "hidden" })
	equal(env.BankFrame:GetParent():IsShown(), false)
	equal(client.errors[1], nil)
	client, _, env = start({ ["dev.probeBank"] = "tiny" })
	equal(env.BankFrame:GetParent():IsShown(), true)
	equal(client.errors[1], nil)
end)

test("bank bags stand in a second column while the bank is open", function()
	local client, _, env = start()
	env.SlashCmdList.TONALUI("probe")
	local narrow = env.TonalUIProbe:GetWidth()
	client:event("BANKFRAME_OPENED")
	equal(#probeButtons(client, env), 16 + 8 + 10 + 12 + 14 + 28 + 16)
	equal(env.TonalUIProbe:GetWidth() > narrow * 1.9, true)
	client:event("BANKFRAME_CLOSED")
	equal(#probeButtons(client, env), 16 + 8 + 10 + 12 + 14)
	client:update(0.5)
	equal(client.errors[1], nil)
end)

-- ---------------------------------------------------------------------------
-- The controller probe (Dev/PadProbe.lua)
-- ---------------------------------------------------------------------------

-- The lines in the order they stand. Those without a Try hang on the line above.
local LINES = { "1", "1b", "2", "3", "4", "5", "6", "7", "8", "9", "10" }
local HANGS = { ["1b"] = true }

-- A few of the game's controller frames, with the names its own code uses. Every table is the
-- game's: the probe may hook them, but writes no field of its own.
local function pad(client)
	local env = client.env
	local stub = { hooks = 0, shown = {}, calls = {}, buttons = {} }
	local hook = env.hooksecurefunc
	-- Every hook counts, whatever it is on.
	env.hooksecurefunc = function(object, name, fn)
		stub.hooks = stub.hooks + 1
		return hook(object, name, fn)
	end
	local cluster = env.CreateFrame("Frame", "GamepadMainActionBarFrame", env.UIParent)
	cluster:SetSize(656, 202)
	cluster:SetPoint("BOTTOM", 0, 200)
	local unit = env.CreateFrame("Frame", nil, cluster)
	unit:SetAllPoints(cluster)
	cluster.PageUnit = unit
	unit.actionBars, stub.bars = {}, 0
	for i, name in ipairs({ "topBar", "leftBar" }) do
		local bar = env.CreateFrame("Frame", nil, unit)
		bar:SetSize(208, 68)
		bar:SetPoint("CENTER", i * 40, 0)
		bar.actionButtons, bar.actionBarScaledUp = {}, i == 1
		function bar:ExpandActionButtons() end
		function bar:CollapseActionButtons() end
		unit.actionBars[name], stub.bars = bar, stub.bars + 1
		for slot = 1, 2 do
			local b = env.CreateFrame("Button", nil, bar)
			b:SetSize(32, 32)
			b:SetPoint("LEFT", slot * 40, 0)
			b.icon, b.activeButtonShape = b:CreateTexture(), slot == 1 and "Square" or "Circle"
			local normal, pushed = b:CreateTexture(), b:CreateTexture()
			b.CheckedTexture, b.HighlightTexture, b.SpellHighlightTexture = b:CreateTexture(), b:CreateTexture(), b:CreateTexture()
			b.Border, b.SlotArt = b:CreateTexture(), b:CreateTexture()
			b.CircleMask, b.SquareMask = b:CreateMaskTexture(), b:CreateMaskTexture()
			b.icon:AddMaskTexture(b.SquareMask)
			b.cooldown = env.CreateFrame("Cooldown", nil, b)
			function b.icon:SetTexCoord(left) self.cut = left end
			function b:GetNormalTexture() return normal end
			function b:GetPushedTexture() return pushed end
			-- As in ActionBarButton.lua:235-326: the shape puts all of these back.
			local function bronze(shape)
				b.activeButtonShape = shape
				normal:SetAllPoints(b)
				for _, picture in ipairs({ normal, pushed, b.CheckedTexture, b.HighlightTexture, b.SpellHighlightTexture, b.Border, b.SlotArt }) do
					picture:SetAtlas("bronze")
				end
				b.icon.cut = 0
				b.cooldown.swipe = "bronze"
			end
			function b:SetShapeToCircle() bronze("Circle") end
			function b:SetShapeToSquare() bronze("Square") end
			function b:Expand() end
			function b:Collapse() end
			bar.actionButtons[slot], stub.buttons[#stub.buttons + 1] = b, b
		end
	end
	local wheel = env.CreateFrame("Frame", "GamepadSpellFlyout", env.UIParent)
	wheel.buttons, wheel.Background = {}, wheel:CreateTexture()
	-- As in FlyoutRadial.lua:287-323: the art of every button, then the plate behind them.
	function wheel:UpdateBackground() self.Background:SetAtlas("bronze") end
	function wheel:UpdateLayout()
		for _, b in ipairs(self.buttons) do
			b:UpdateButtonArt()
			b:UpdateMouseState()
		end
		self:UpdateBackground()
	end
	function stub.openWheel()
		local b = env.CreateFrame("Button", nil, wheel)
		b:SetSize(30, 30)
		b.icon = b:CreateTexture()
		local normal = b:CreateTexture()
		function b:GetNormalTexture() return normal end
		function b:GetPushedTexture() end
		function b:UpdateButtonArt() normal:SetAtlas("bronze") end
		function b:UpdateMouseState() normal:SetAtlas("bronze") end
		wheel.buttons = { b }
		wheel:UpdateLayout()
		return b
	end
	-- As in FrameControlsManager.lua and SecureHelper.lua: refused calls give nothing back and tell nobody.
	env.DisplayInterfaceActionBlockedMessage = function() end
	local manager = {}
	env.GamepadMode = { FrameControlsManager = manager }
	manager.isUIFocused = false
	-- A click on the world (FrameControlsManager.lua:712-719): the window stays in the list, the focus goes.
	function stub.clickWorld() manager.isUIFocused = false end
	local function refused()
		if client.combat and not stub.open then env.DisplayInterfaceActionBlockedMessage() return true end
	end
	function manager:FrameShown(frame)
		if refused() then return end
		stub.calls[#stub.calls + 1] = "shown"
		if stub.active == frame then return false end
		stub.active, manager.isUIFocused = frame, true
		if frame.FocusGamepad then frame:FocusGamepad() end
		if not stub.watched then
			stub.watched = true
			frame:HookScript("OnHide", function() refused() end)
		end
		return true
	end
	function manager:FrameHidden(frame)
		if refused() then return end
		stub.calls[#stub.calls + 1] = "hidden"
		if stub.active ~= frame then return false end
		stub.active, manager.isUIFocused = nil, false
		if frame.UnfocusGamepad then frame:UnfocusGamepad() end
		return true
	end
	function manager:GetActiveFrame() return stub.active end
	rawset(env.Enum, "AddOnRestrictionType", { Combat = 0 })
	rawset(env.Enum, "AddOnRestrictionState", { Inactive = 0, Activating = 1, Active = 2 })
	function stub.fight()
		stub.open = not stub.late
		client.combat = true
		client:event("ADDON_RESTRICTION_STATE_CHANGED", 0, 1)
		stub.open = false
		client:event("PLAYER_REGEN_DISABLED")
	end
	function stub.peace()
		client.combat = false
		client:event("PLAYER_REGEN_ENABLED")
	end
	-- As in PromptedBinding.lua and PromptedBindingFooter.lua.
	env.GAMEPAD_FACE_LEFT, env.CONTEXT_ACTION_LABEL_USE = "PAD3", "Use"
	env.SmartNavigation = { RightClick = function() stub.rightClicks = (stub.rightClicks or 0) + 1 end }
	env.GamepadSharedUtility = {
		CreatePromptedBinding = function(key, fn, label)
			assert(key == "PAD3" and label == "Use")
			stub.pressX = fn
			return { AddButtonContext = function(_, context) stub.context = context end }
		end,
		CreatePromptedBindingFooter = function(parent)
			assert(parent == env.TonalUIPadProbeFocus)
			return { AddPromptedBinding = function() end, AddStandardBackPrompt = function() end, Finalize = function() end,
				ShowAndActivateBindings = function() stub.bound = true end, HideAndDeactivateBindings = function() stub.bound = false end }
		end,
	}
	local legend = { promptContainerFrame = { backgroundSlot = cluster:CreateTexture(), backgroundBorder = cluster:CreateTexture() }, promptFrames = {} }
	legend.promptFrames.send = { ControlDescText = { FontString = cluster:CreateFontString(nil, "ARTWORK", "GameFontNormal") } }
	stub.legend = legend
	stub.chat = env.ChatFrame1
	stub.chat.footer = { inputLegend = legend }
	-- Added once the addon is loaded, for its own parts use the stand-ins of other tests.
	function stub.windows()
		local buffs = env.CreateFrame("Frame", nil, env.UIParent)
		local buff = env.CreateFrame("Button", nil, buffs)
		buff.Icon, buff.DebuffBorder = buff:CreateTexture(nil, "BACKGROUND"), buff:CreateTexture()
		buffs.auraFrames = { buff }
		env.BuffFrame, stub.buff = buffs, buff
		local border = env.CreateFrame("Frame", nil, env.UIParent)
		border.Bg = border:CreateTexture()
		env.EditModeManagerFrame = { Border = border }
		env.SettingsPanel = { NineSlice = { Text = border:CreateFontString(nil, "ARTWORK", "GameFontNormal") } }
	end
	return stub
end

local function startPad(set, with)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local env = prepare(client)
	local stub = with and pad(client)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	-- Hooks of the addon's other parts are no part of this.
	if stub then stub.hooks = 0 end
	return client, T, env, stub
end

local function press(client, words, nth)
	for _, w in ipairs(client.widgets) do
		if w.kind == "Button" and w.text == words and w:IsVisible() then
			nth = (nth or 1) - 1
			if nth == 0 then return client:click(w) end
		end
	end
	error("no visible button says " .. words, 2)
end

local function nth(id, onlyTry)
	local at = 0
	for _, line in ipairs(LINES) do
		if not (onlyTry and HANGS[line]) then at = at + 1 end
		if line == tostring(id) then return at end
	end
end

local function try(client, id) press(client, "Try", nth(id, true)) end
local function judge(client, id, words) press(client, words, nth(id)) end

-- As the controller does it: the button is clicked while the pointer is elsewhere.
local function padPress(client, words)
	client.cursorX, client.cursorY = 1, 1
	for _, w in ipairs(client.widgets) do
		if w.kind == "Button" and w.text == words and w:IsVisible() then return w.scripts.OnClick(w, "LeftButton") end
	end
	error("no visible button says " .. words, 2)
end

local function logged(env)
	return table.concat(env.TonalUIDB.padProbe.lines, "\n")
end

local function answer(env, question)
	local kept = env.TonalUIDB.padProbe.answers[tostring(question)]
	return kept and kept.state
end

test("the controller probe hooks nothing before question 1 is tried", function()
	local client, _, env, stub = startPad(nil, true)
	equal(env.TonalUIPadProbe, nil)
	equal(env.TonalUIDB.padProbe, nil)
	equal(stub.hooks, 0)
	env.SlashCmdList.TONALUI("pad")
	equal(env.TonalUIPadProbe:IsShown(), true)
	-- The one exception: DisplayInterfaceActionBlockedMessage, to see what the game refuses.
	equal(stub.hooks, 1)
	try(client, 1)
	equal(stub.hooks, 1 + #stub.buttons * 4 + stub.bars * 2)
	-- Tried twice is not hooked twice.
	try(client, 1)
	equal(stub.hooks, 1 + #stub.buttons * 4 + stub.bars * 2)
	equal(client.errors[1], nil)
end)

test("the hooks take the bronze off again after every change of shape, and stop when the probe is off", function()
	local client, _, env, stub = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 1)
	local b = stub.buttons[1]
	local function flat()
		for _, picture in ipairs({ b:GetNormalTexture(), b:GetPushedTexture(), b.CheckedTexture, b.HighlightTexture, b.SpellHighlightTexture, b.Border, b.SlotArt }) do
			equal(picture.texture, "Color")
		end
		-- What the design needs in a fight: a place of a picture, a cut of the icon, a swipe.
		equal(b:GetNormalTexture().points.TOPLEFT.x, 1)
		equal(b.icon.cut > 0, true)
		equal(b.cooldown.swipe ~= "bronze", true)
	end
	b:SetShapeToCircle()
	flat()
	-- Our mask in place of the game's.
	equal(b.icon.mask ~= nil and b.icon.mask ~= b.SquareMask and b.icon.mask ~= b.CircleMask, true)
	local widgets = #client.widgets
	client.combat = true
	b:SetShapeToSquare()
	b:Expand()
	b.CheckedTexture:SetAtlas("bronze")
	b:GetParent():ExpandActionButtons()
	client.combat = false
	equal(#client.widgets, widgets, "objects made in a hook")
	flat()
	env.SlashCmdList.TONALUI("pad")
	equal(env.TonalUIPadProbe:IsShown(), false)
	b:SetShapeToCircle()
	equal(b:GetNormalTexture().texture, "bronze")
	equal(client.errors[1], nil)
end)

test("/tonal pad opens the controller probe without a controller, and every question says what is missing", function()
	local client, T, env = startPad()
	-- What the stand-in client has for other tests is no part of this one.
	for _, name in ipairs({ "GamepadMainActionBarFrame", "GamepadMode", "BuffFrame", "EditModeManagerFrame", "SettingsPanel" }) do env[name] = nil end
	env.SlashCmdList.TONALUI("pad")
	equal(env.TonalUIPadProbe:IsShown(), true)
	equal(T.Settings.Get("dev.pad"), true)
	for _, question in ipairs({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }) do
		local before = #env.TonalUIDB.padProbe.lines
		try(client, question)
		client:update(0.1)
		local said = table.concat(env.TonalUIDB.padProbe.lines, "\n", before + 1)
		assert(said:find("is not there", 1, true), "question " .. question .. " says: " .. said)
		equal(answer(env, question), nil, "answer to " .. question)
	end
	press(client, "Measure")
	client:update(1)
	equal(client.errors[1], nil)
end)

test("every question of the controller probe runs on the game's frames without an error", function()
	local client, _, env, stub = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	stub.windows()
	for _, question in ipairs({ 1, 2, 3, 4, 5, 6, 7, 8, 9 }) do
		try(client, question)
		client:update(0.1)
		equal(env.TonalUIDB.padProbe.answers[tostring(question)] ~= nil, true, "asked " .. question)
	end
	equal(stub.legend.promptContainerFrame.backgroundSlot.texture, "Color")
	equal(stub.buff.DebuffBorder.painted[2], 0.2)
	-- The ring lies below the icon, in the same layer.
	local ring = stub.buff.children[#stub.buff.children]
	equal(ring.layer .. ring.sub, "BACKGROUND-1")
	equal(env.EditModeManagerFrame.Border.Bg.texture, "Color")
	equal(env.SettingsPanel.NineSlice.Text.painted[1], 0.3)
	press(client, "Measure")
	for _ = 1, 200 do client:update(0.25) end
	assert(logged(env):find("topBar, active", 1, true), logged(env))
	assert(logged(env):find("leftBar, small", 1, true), logged(env))
	assert(not logged(env):find("ERROR", 1, true), logged(env))
	equal(client.errors[1], nil)
end)

test("one question that fails does not stop the next", function()
	local client, _, env, stub = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	env.GamepadMode.FrameControlsManager.FrameShown = function() error("broken") end
	try(client, 3)
	assert(logged(env):find("ERROR", 1, true), logged(env))
	equal(answer(env, 3), nil)
	try(client, 7)
	equal(stub.legend.promptContainerFrame.backgroundSlot.texture, "Color")
	equal(client.errors[1], nil)
end)

test("wheel buttons are dressed when they first show, also in a fight, and once", function()
	local client, _, env, stub = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 2)
	client.combat = true
	local b = stub.openWheel()
	equal(b.icon.mask ~= nil, true)
	-- The game puts its own pictures behind the icon of a wheel button, so there is one before it.
	local green
	for _, part in ipairs(b.children) do
		if part.kind == "Texture" and part.layer == "OVERLAY" and part.texture == "Color" then green = part end
	end
	equal(green ~= nil, true)
	local widgets = #client.widgets
	env.GamepadSpellFlyout:UpdateLayout()
	equal(#client.widgets, widgets)
	client.combat = false
	-- Only eyes can say whether it looks right.
	equal(answer(env, 2), nil)
	equal(env.GamepadSpellFlyout.Background.texture, "Color")
	-- The game's own changes of the button and the plate are answered too, in and out of a fight.
	b:UpdateMouseState()
	equal(b:GetNormalTexture().texture, "Color")
	client.combat = true
	b:UpdateButtonArt()
	client.combat = false
	equal(b:GetNormalTexture().texture, "Color")
	-- Once on the wheel for each of its two functions and once on the button for each of its two.
	equal(stub.hooks, 1 + 2 + 2)
	judge(client, 2, "Works")
	assert(logged(env):find("wheel runs: layout 2 (2 in combat), background 2 (2), art 2 (2), mouse 2 (1)", 1, true), logged(env))
	equal(client.errors[1], nil)
end)

test("only clicks without the mouse count as clicks of the controller", function()
	local client, _, env = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 3)
	press(client, "One")
	press(client, "Two")
	equal(answer(env, 3), nil)
	padPress(client, "One")
	equal(answer(env, 3), nil)
	padPress(client, "Two")
	equal(answer(env, 3), "works")
	equal(client.errors[1], nil)
end)

test("the focus goes back when a fight begins, and the player says whether the buttons work", function()
	local client, _, env, stub = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 4)
	equal(stub.active, env.TonalUIPadProbeFocus)
	stub.fight()
	client:update(1)
	equal(stub.active, nil)
	equal(answer(env, 4), nil)
	judge(client, 4, "Works")
	equal(answer(env, 4), "works")
	equal(client.errors[1], nil)
end)

test("a refusal without any event is still seen", function()
	local client, _, env, stub = startPad(nil, true)
	stub.late = true
	env.SlashCmdList.TONALUI("pad")
	try(client, 4)
	stub.fight()
	client:update(1)
	equal(answer(env, 4), "failed")
	assert(logged(env):find("REFUSED", 1, true), logged(env))
	-- The player saw it too and may know better.
	judge(client, 4, "Works")
	equal(answer(env, 4), "works")
	equal(client.errors[1], nil)
end)

test("a window closed in a fight is only hidden after it", function()
	local client, _, env, stub = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 5)
	local window = env.TonalUIPadProbeFocus
	-- Too short a fight tests nothing.
	stub.fight()
	client:update(0.5)
	stub.peace()
	for _ = 1, 20 do client:update(0.25) end
	equal(answer(env, 5), nil)
	try(client, 5)
	stub.fight()
	for _ = 1, 12 do client:update(0.25) end
	equal(window:GetAlpha(), 0)
	equal(window:IsShown(), true)
	equal(answer(env, 5), nil)
	stub.peace()
	for _ = 1, 20 do client:update(0.25) end
	equal(window:IsShown(), false)
	equal(answer(env, 5), "works")
	judge(client, 5, "Failed")
	equal(answer(env, 5), "failed")
	judge(client, 5, "Works")
	equal(answer(env, 5), "works")
	try(client, 3)
	equal(window:GetAlpha(), 1)
	equal(client.errors[1], nil)
end)

test("the item stands in the window for the controller, with nothing written into it", function()
	local client, _, env = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 6)
	local found
	for _, w in ipairs(client.widgets) do
		if w.template == "ContainerFrameItemButtonTemplate" and w:IsVisible() then found = w end
	end
	equal(found:GetBagID(), 0)
	equal(found:GetID(), 1)
	equal(found.bagID, nil)
	equal(found.icon.texture, 134400)
	equal(answer(env, 6), nil)
	equal(client.errors[1], nil)
end)

test("a blocked action is logged with what was tried, and blames no question", function()
	local client, _, env = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 1)
	try(client, 7)
	client.combat = true
	client:event("ADDON_ACTION_BLOCKED", "TonalUI", "Button:SetSize()")
	client.combat = false
	local text = logged(env)
	assert(text:find("BLOCKED", 1, true) and text:find("TonalUI", 1, true) and text:find("Button:SetSize()", 1, true), text)
	assert(text:find("tried so far: 1, 7", 1, true), text)
	judge(client, 1, "Works")
	assert(logged(env):find("blocked or refused so far: 1", 1, true), logged(env))
	env.TonalUIDB.padProbe.answers["1"] = nil
	equal(answer(env, 1), nil)
	equal(answer(env, 7), nil)
	equal(client.errors[1], nil)
end)

test("an answer needs a try first", function()
	local client, _, env = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	judge(client, 1, "Works")
	equal(answer(env, 1), nil)
	try(client, 1)
	judge(client, 1, "Failed")
	equal(answer(env, 1), "failed")
	-- Everything can be asked again after starting over, though the hooks are on already.
	press(client, "Start over")
	try(client, 1)
	judge(client, 1, "Works")
	equal(answer(env, 1), "works")
	equal(client.errors[1], nil)
end)

test("the log and the answers of the controller probe outlive a reload, its hooks do not", function()
	local client, _, env = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 1)
	judge(client, 1, "Works")
	local kept = env.TonalUIDB
	local before = logged(env)
	client = Fake.new({ saved = kept })
	env = prepare(client)
	local stub = pad(client)
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	equal(env.TonalUIPadProbe:IsShown(), true)
	stub.buttons[1]:SetShapeToCircle()
	equal(stub.buttons[1]:GetNormalTexture().texture, "bronze")
	equal(answer(env, 1), "works")
	equal(logged(env):sub(1, #before), before)
	-- The box to copy from holds the same.
	local shown
	for _, w in ipairs(client.widgets) do
		if w.kind == "EditBox" and w.text == logged(env) then shown = true end
	end
	equal(shown, true)
	equal(client.errors[1], nil)
end)

test("one blocked action counts once, in whichever order the game tells it", function()
	local client, _, env = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	local function shows(count)
		equal(env.TonalUIPadProbe.blocked.text, "Blocked or refused: " .. count)
	end
	client:event("ADDON_ACTION_BLOCKED", "TonalUI", "a()")
	env.DisplayInterfaceActionBlockedMessage()
	shows(1)
	client:update(0.1)
	env.DisplayInterfaceActionBlockedMessage()
	client:event("ADDON_ACTION_BLOCKED", "TonalUI", "b()")
	shows(2)
	-- A refusal comes without an event, a forbidden action without that message.
	client:update(0.1)
	env.DisplayInterfaceActionBlockedMessage()
	env.DisplayInterfaceActionBlockedMessage()
	client:event("ADDON_ACTION_FORBIDDEN", "TonalUI", "c()")
	shows(5)
end)

test("a click on the world before the fight leaves question 4 without an answer", function()
	local client, _, env, stub = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 4)
	stub.clickWorld()
	stub.fight()
	client:update(1)
	stub.peace()
	judge(client, 4, "Works")
	equal(answer(env, 4), nil)
	assert(logged(env):find("the focus was lost before the fight", 1, true), logged(env))
	-- Tried again, with the focus kept.
	try(client, 4)
	judge(client, 4, "Works")
	equal(answer(env, 4), nil)
	stub.fight()
	client:update(1)
	stub.peace()
	judge(client, 4, "Works")
	equal(answer(env, 4), "works")
	equal(client.errors[1], nil)
end)

test("Try gives a window that lost the focus back to the controller", function()
	local client, _, env, stub = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 3)
	stub.clickWorld()
	try(client, 4)
	equal(env.GamepadMode.FrameControlsManager.isUIFocused, true)
	equal(table.concat(stub.calls, " "), "shown hidden shown")
	-- It has the focus, so nothing is handed over again.
	try(client, 5)
	equal(#stub.calls, 3)
	equal(client.errors[1], nil)
end)

test("the pet button flashes without the wheel of the pet, and with it once it is there", function()
	local client, _, env = startPad(nil, true)
	local function flash() local f = { shown = false } function f:IsShown() return self.shown end function f:SetShown(on) self.shown = on end return f end
	local attacking = false
	local pet = { Flash = flash(), SetFlashing = function(self) return self.popup.AttackButton end }
	function pet:IsPetAttacking() return attacking end
	function pet:UpdateFlash() self:SetFlashing(self:IsPetAttacking()) end
	env.GamepadMainActionBarFrame.PageUnit.LeftClassAction = pet
	env.SlashCmdList.TONALUI("pad")
	equal(pcall(pet.UpdateFlash, pet), false)
	try(client, 10)
	attacking = true
	pet:UpdateFlash()
	equal(pet.Flash.shown, true)
	pet.popup = { AttackButton = { Flash = flash() } }
	client:update(0.5)
	equal(pet.Flash.shown, false)
	client:update(0.5)
	equal(pet.popup.AttackButton.Flash.shown, true)
	attacking = false
	pet:UpdateFlash()
	equal(pet.Flash.shown, false)
	equal(pet.popup.AttackButton.Flash.shown, false)
	equal(pet.flashTicker, nil)
	equal(client.errors[1], nil)
end)

test("the probe never adds to the game's list of controller keys", function()
	local client, _, env, stub = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	for _, line in ipairs({ 3, 4, 5, 6 }) do try(client, line) end
	equal(stub.bound, nil)
	equal(client.errors[1], nil)
end)

test("an error in a hook is told at the next answer, not only after a fight", function()
	local client, _, env, stub = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 1)
	stub.buttons[1].icon.SetTexCoord = function() error("no cut") end
	stub.buttons[1]:Expand()
	judge(client, "1b", "Works")
	assert(logged(env):find("ERROR in a hook", 1, true), logged(env))
	equal(answer(env, "1b"), "works")
	equal(answer(env, 1), nil)
	equal(client.errors[1], nil)
end)

test("a fight without the event fails question 4, and the player can still correct it", function()
	local client, _, env = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 4)
	client.combat = true
	client:event("PLAYER_REGEN_DISABLED")
	client:update(1.1)
	equal(answer(env, 4), "failed")
	judge(client, 4, "Works")
	equal(answer(env, 4), "works")
	equal(client.errors[1], nil)
end)

-- As after /reload: the saved settings stay, everything else is new.
local function reload(env)
	local client = Fake.new({ saved = env.TonalUIDB })
	local fresh = prepare(client)
	local stub = pad(client)
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, fresh, stub
end

test("Failed is taken after a reload in the middle of the fight, without a new Try", function()
	for _, id in ipairs({ "4", "5" }) do
		local client, _, env, stub = startPad(nil, true)
		env.SlashCmdList.TONALUI("pad")
		env.GamepadSpellFlyout:Hide()
		try(client, id)
		stub.fight()
		client:update(0.3)
		client, env = reload(env)
		if id ~= "4" then
			judge(client, id, "Works")
			equal(answer(env, id), nil, id)
		end
		judge(client, id, "Failed")
		equal(answer(env, id), "failed", id)
		assert(logged(env):match("ANSWER " .. id .. ": failed[^\n]*"):find("a fight began after the Try", 1, true), logged(env))
		equal(client.errors[1], nil)
	end
end)

test("Failed is taken when the game does not even take the window, Works is not", function()
	for _, id in ipairs({ "3", "4", "5" }) do
		local client, _, env = startPad(nil, true)
		env.SlashCmdList.TONALUI("pad")
		env.GamepadMode.FrameControlsManager.FrameShown = function() return false end
		judge(client, id, "Failed")
		equal(answer(env, id), nil, id)
		try(client, id)
		judge(client, id, "Works")
		equal(answer(env, id), nil, id)
		judge(client, id, "Failed")
		equal(answer(env, id), "failed", id)
		equal(client.errors[1], nil)
	end
end)

test("question 5 needs the end of the fight for Works, and starting over in between is no error", function()
	local client, _, env, stub = startPad(nil, true)
	env.SlashCmdList.TONALUI("pad")
	try(client, 5)
	stub.fight()
	for _ = 1, 12 do client:update(0.25) end
	judge(client, 5, "Works")
	equal(answer(env, 5), nil)
	press(client, "Start over")
	stub.peace()
	for _ = 1, 20 do client:update(0.25) end
	equal(answer(env, 5), nil)
	equal(client.errors[1], nil)
end)
