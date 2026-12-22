--[[-----------------------------------------------------------------------------
	Bind mode: point at a button and press its key. The keys are the game's own bindings,
	so they also work with TonalUI turned off. Every way out keeps the new keys, except
	Cancel and Escape. Ends by itself when combat starts.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, Bars, HUD, Controls, Size, dp = T.L, T.Bars, T.HUD, T.Controls, T.Size, T.dp
local ipairs, pairs, ceil, max = ipairs, pairs, math.ceil, math.max
local InCombatLockdown = InCombatLockdown
local GetBindingKey, GetBindingAction, SetBinding = GetBindingKey, GetBindingAction, SetBinding

local TEXT = 320

local overlay, toolbar
-- command -> box
local boxes = {}
-- The box under the pointer. changed: there is something to save. leaving: Escape was
-- pressed once.
local current, changed, leaving, reopen

-- ---------------------------------------------------------------------------
-- What the toolbar says
-- ---------------------------------------------------------------------------

local function arrangeToolbar()
	local side, gap = dp(24), dp(8)
	local save, cancel, text = toolbar.save, toolbar.cancel, toolbar.text
	text:SetWidth(dp(TEXT))
	text:SetPoint("LEFT", side, 0)
	save:SetPoint("RIGHT", -dp(12), 0)
	cancel:SetPoint("RIGHT", save, "LEFT", -gap, 0)
	local high = max(dp(64), ceil(text:GetStringHeight()) + 2 * dp(16))
	toolbar:SetSize(side + dp(TEXT) + side + ceil(cancel:GetWidth()) + gap + ceil(save:GetWidth()) + dp(12), high + high % 2)
	toolbar:SetPoint("TOP", 0, -dp(40))
end

local function say(words, role)
	toolbar.text:SetText(words)
	Controls.Paint(toolbar.text, role or "onSurface")
	arrangeToolbar()
end

-- ---------------------------------------------------------------------------
-- Keys
-- ---------------------------------------------------------------------------

local function keysOf(command, context)
	return GetBindingKey(command, nil, context)
end

local function unbind(command)
	local context = C_KeyBindings.GetBindingContextForAction(command)
	local first, second = keysOf(command, context)
	if first then
		SetBinding(first, nil, context)
	end
	if second then
		SetBinding(second, nil, context)
	end
	return first, second
end

-- The new key takes the place of the first one. A second one stays.
local function bind(command, key)
	local context = C_KeyBindings.GetBindingContextForAction(command)
	local before = GetBindingAction(key, nil, context)
	local first, second = unbind(command)
	local done = SetBinding(key, command, context)
	if not done and first then
		SetBinding(first, command, context)
	end
	if second and second ~= key then
		SetBinding(second, command, context)
	end
	changed = true

	local keyName, name = GetBindingText(key), GetBindingName(command)
	if not done then
		say(L["%s cannot be used here."]:format(keyName), "error")
	elseif before and before ~= "" and before ~= command then
		say(L["%s: %s. Before, this key was for: %s."]:format(keyName, name, GetBindingName(before)))
	else
		say(("%s: %s"):format(keyName, name))
	end
end

local function clear(command)
	if unbind(command) then
		changed = true
	end
	say(L["No key: %s"]:format(GetBindingName(command)))
end

local function press(input)
	local key = GetConvertedKeyOrButton(input)
	if not current or IsKeyPressIgnoredForBinding(key) then
		return
	end
	key = CreateKeyChordStringUsingMetaKeyState(key)
	-- As in the game's own window for keys, this one keeps its use.
	if GetBindingAction(key) ~= "SCREENSHOT" then
		leaving = false
		bind(current.command, key)
	end
end

-- ---------------------------------------------------------------------------
-- A box over every button
-- ---------------------------------------------------------------------------

local function paintBox(box)
	local on = box == current
	box.line:SetShown(on)
	-- The key on the button would show through beside the one in the middle.
	box.fill:SetAlpha(on and 0.95 or 0.9)
end

local function showKeys(box)
	local first, second = keysOf(box.command, C_KeyBindings.GetBindingContextForAction(box.command))
	local words = first and Bars.ShortKey(first) or ""
	if second then
		words = words .. "\n" .. Bars.ShortKey(second)
	end
	box.label:SetText(words)
end

local function point(box, on)
	local last = current
	if on then
		current = box
	elseif current == box then
		current = nil
	end
	if last and last ~= box then
		paintBox(last)
	end
	paintBox(box)
end

local function newBox(command)
	local box = CreateFrame("Button", nil, overlay)
	box.command = command
	-- 5: the corners of the button below it, which are those of the game's pictures.
	box.fill = Controls.Shape(box, "surfaceContainer", 5)
	box.line = Controls.Outline(box, "primary", 5, 2)
	box.label = Controls.Label(box, "labelMedium", "onSurface")
	box.label:SetPoint("CENTER")
	box:RegisterForClicks("AnyUp")
	box:SetScript("OnEnter", function(self)
		point(self, true)
	end)
	box:SetScript("OnLeave", function(self)
		point(self, false)
	end)
	box:SetScript("OnClick", function(self, button)
		point(self, true)
		if button == "RightButton" then
			leaving = false
			clear(self.command)
		else
			press(button)
		end
	end)
	box:SetScript("OnMouseWheel", function(_, delta)
		press(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")
	end)
	box:EnableMouseWheel(true)
	paintBox(box)
	return box
end

local function cover(frame, command)
	if frame:IsVisible() then
		local box = boxes[command] or newBox(command)
		boxes[command] = box
		box:ClearAllPoints()
		box:SetAllPoints(frame)
		box:Show()
		showKeys(box)
	end
end

local function coverAll()
	for _, box in pairs(boxes) do
		box:Hide()
	end
	for _, bar in pairs(Bars.List) do
		for i, button in ipairs(bar.buttons) do
			cover(button, bar.def.binding .. i)
		end
	end
	for i, button in ipairs(_G.PetActionBar.actionButtons) do
		-- The place of the button, because the game hides an empty one.
		cover(button:GetParent(), "BONUSACTIONBUTTON" .. i)
	end
	for i, button in ipairs(_G.StanceBar.actionButtons) do
		cover(button, "SHAPESHIFTBUTTON" .. i)
	end
end

-- ---------------------------------------------------------------------------
-- Coming and going
-- ---------------------------------------------------------------------------

local function save()
	overlay:Hide()
end

local function cancel()
	if changed then
		LoadBindings(GetCurrentBindingSet())
		changed = false
	end
	overlay:Hide()
end

local function onKeyDown(_, key)
	if key == "ESCAPE" then
		if changed and not leaving then
			leaving = true
			say(L["Press Escape again to lose the new keys, or click Save."], "error")
		else
			cancel()
		end
	elseif key == "DELETE" then
		if current then
			leaving = false
			clear(current.command)
		end
	else
		press(key)
	end
end

local function arrange()
	if overlay:IsShown() then
		arrangeToolbar()
		coverAll()
	end
end

local function onShow(self)
	-- It was opened while the interface was hidden, and a new fight began before it came back.
	if InCombatLockdown() then
		reopen = false
		self:Hide()
		return
	end
	self:RegisterEvent("PLAYER_REGEN_DISABLED")
	self:RegisterEvent("UPDATE_BINDINGS")
	changed, leaving, current = false, false, nil
	say(L["Point at a button and press a key, a mouse button or the wheel. Delete or a right click clears it."])
	arrange()
end

local function onHide(self)
	self:UnregisterAllEvents()
	if changed then
		changed = false
		SaveBindings(GetCurrentBindingSet())
	end
	self:Hide()
	if reopen then
		reopen = false
		C_Timer.NewTimer(0, function()
			T.Window.Open("bars")
		end)
	end
end

local function onEvent(self, event)
	if event == "PLAYER_REGEN_DISABLED" then
		reopen = false
		self:Hide()
	else
		for _, box in pairs(boxes) do
			showKeys(box)
		end
	end
end

local function build()
	overlay = CreateFrame("Frame", nil, Size.Root)
	overlay:Hide()
	overlay:SetAllPoints(Size.Root)
	overlay:SetFrameStrata("DIALOG")
	overlay:EnableMouse(true)
	overlay:EnableKeyboard(true)
	local dim = Controls.Line(overlay, "scrim")
	dim:SetAllPoints(overlay)
	dim:SetAlpha(0.32)

	toolbar = CreateFrame("Frame", nil, overlay)
	toolbar:SetFrameLevel(overlay:GetFrameLevel() + 50)
	toolbar:EnableMouse(true)
	Controls.Shape(toolbar, "surfaceContainer", 28)
	Controls.Elevate(toolbar, 3, 28)
	toolbar.text = Controls.Label(toolbar, "bodyMedium", "onSurface", "")
	toolbar.text:SetJustifyH("LEFT")
	toolbar.cancel = Controls.Button(toolbar, "text", L["Cancel"], cancel)
	toolbar.save = Controls.Button(toolbar, "filled", L["Save"], save)

	overlay:SetScript("OnShow", onShow)
	overlay:SetScript("OnHide", onHide)
	overlay:SetScript("OnEvent", onEvent)
	overlay:SetScript("OnKeyDown", onKeyDown)
	HUD.Bind(overlay, arrange)
	-- A profile can have other bars.
	T.Listen("HudChanged", arrange)
end

local function open()
	if not overlay then
		build()
	end
	HUD.StopMoving()
	if T.Window.IsOpen() then
		T.Window.Toggle()
		reopen = true
	end
	overlay:Show()
end

-- Closes bind mode for another mode, without the window that opened it. New keys are kept, as
-- when a fight ends it.
function Bars.StopBinding()
	if overlay then
		reopen = false
		overlay:Hide()
	end
end

-- Returns a line for the player when bind mode cannot open now.
function Bars.BindMode()
	if not Bars.List[1] then
		return L["TonalUI's action bars are off."]
	end
	HUD.WhenSafe(open)
	if InCombatLockdown() then
		return L["You can bind keys when combat ends."]
	end
end
