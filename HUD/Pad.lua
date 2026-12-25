--[[-----------------------------------------------------------------------------
	Whether the game shows its interface for a controller. The parts for it are in T.Pad, and
	how its buttons look is in Bars/Pad.lua.
-----------------------------------------------------------------------------]]

local _, T = ...

T.Pad = T.Pad or {}

local HUD, L, dp = T.HUD, T.L, T.dp
local ipairs, issecretvalue = ipairs, issecretvalue

local on

-- The answer of the first time after login, for as long as nobody reloads: the parts are built only
-- once. Never call this while files load, the game may not know it yet.
function T.Pad.On()
	if on == nil then
		on = InputUtil.IsGamepadUIEnabled() and true or false
	end
	return on
end

-- ---------------------------------------------------------------------------
-- Switching between mouse and controller
-- ---------------------------------------------------------------------------

-- Whether the game shows the other interface by now. Our parts stay what they are until a reload.
function T.Pad.Switched()
	return T.Pad.On() ~= (InputUtil.IsGamepadUIEnabled() and true or false)
end

-- What the reload is for after a switch.
function T.Pad.ReloadWords()
	return T.Pad.On() and L["Reload for mouse and keyboard"] or L["Reload for a controller"]
end

-- Once a session: the player can switch again and again. entry: the card, as long as it is of use.
local told, entry = false, nil

local function offer()
	if told or not T.Pad.Switched() then
		return
	end
	told = true
	-- A card, not a chat line: the player did not ask. A click reloads.
	entry = { kind = "reload", icon = "restart_alt", title = T.Pad.ReloadWords(), text = L["Bars, bags and places change with /reload."], open = ReloadUI }
	T.Notify.Post(entry)
end

-- Back at the interface of the login there is nothing to reload for.
local function withdraw()
	if entry and not T.Pad.Switched() then
		T.Notify.Remove(entry)
		entry = nil
	end
end

HUD.Part(function()
	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION")
	watcher:SetScript("OnEvent", function()
		T.Fire("InterfaceSwitched")
		withdraw()
		HUD.WhenSafe(offer)
	end)
end)

-- ---------------------------------------------------------------------------
-- Room for the game's buttons
-- ---------------------------------------------------------------------------

-- Left, bottom, right and top of what the game draws around the middle of its cluster frame, in its
-- own units and measured in the game (section 4.4 of the design): the active clusters above, left,
-- right and below, LB and RB, the page display, and the class buttons with their signs.
local PARTS = {
	{ -139, 15, 139, 101 },
	{ -334, -47, -56, 43 },
	{ 56, -47, 334, 43 },
	{ -139, -105, 139, -15 },
	{ -158, 100, -108, 145 },
	{ 108, 100, 158, 145 },
	{ -64, 103, 64, 143 },
	{ -174, -150, 174, -89 },
}
-- How far our parts stay away, in dp.
local GAP = 8

-- A shaman's totems. Without a stack of bars the game leaves them in their own place, which is among the
-- clusters until the player moves them (EditModePresetLayouts.lua:767-778, Camelot/EditModeUtil.lua:5-9).
-- They count from the first totem on, also while a vehicle hides them.
local function totems(list)
	local bar = _G.MultiCastActionBarFrame
	if not bar or (bar.numActiveSlots or 0) == 0 then
		return
	end
	local left, bottom, right, top = bar:GetLeft(), bar:GetBottom(), bar:GetRight(), bar:GetTop()
	if issecretvalue(left) or issecretvalue(bottom) or issecretvalue(right) or issecretvalue(top) or not (left and top) then
		return
	end
	local scale = T.Bars.Scaled(bar)
	list[#list + 1] = { left * scale, bottom * scale, right * scale, top * scale }
end

-- The same in pixels from the lower left corner. Always for clusters of full size, also hidden ones, so
-- nothing moves in a fight. Read from the live frame, because the player can move it in Edit Mode.
function T.Pad.Areas()
	local list, frame = {}, T.Pad.On() and _G.GamepadMainActionBarFrame
	if not frame then
		return list
	end
	local x, y = frame:GetCenter()
	if issecretvalue(x) or issecretvalue(y) or not (x and y) then
		return list
	end
	local scale = T.Bars.Scaled(frame)
	for i, part in ipairs(PARTS) do
		list[i] = { (x + part[1]) * scale, (y + part[2]) * scale, (x + part[3]) * scale, (y + part[4]) * scale }
	end
	totems(list)
	return list
end

-- How far a box must rise to keep clear of the areas, in pixels. rise: how far it rises anyway.
function T.Pad.Rise(areas, left, bottom, right, top, rise)
	local gap = dp(GAP)
	local again = true
	while again do
		again = false
		for _, area in ipairs(areas) do
			if left < area[3] + gap and right > area[1] - gap and bottom + rise < area[4] + gap and top + rise > area[2] - gap then
				rise, again = area[4] + gap - bottom, true
			end
		end
	end
	return rise
end

-- fn runs out of combat whenever the game may have put its buttons elsewhere.
function T.Pad.OnMoved(fn)
	if not T.Pad.On() then
		return
	end
	local function run()
		HUD.WhenSafe(fn)
	end
	hooksecurefunc(EditModeManagerFrame, "UpdateLayoutInfo", run)
	EventRegistry:RegisterCallback("EditMode.Exit", run, {})
	-- The first totem learned brings the bar.
	local bar = _G.MultiCastActionBarFrame
	local had = bar and (bar.numActiveSlots or 0) > 0
	if bar then
		hooksecurefunc("MultiCastActionBarFrame_Update", function()
			local has = (bar.numActiveSlots or 0) > 0
			if has ~= had then
				had = has
				run()
			end
		end)
	end
end
