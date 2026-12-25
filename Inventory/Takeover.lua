--[[-----------------------------------------------------------------------------
	Our bags open and close with the game's. Every way in (keys, the bag bar, merchant, mail,
	Escape) goes through the game's global functions, which secure code calls too, so they are
	only followed, never replaced (design, section 3).

	The game's bag windows are put under a hidden frame of ours. They stay shown in the game's
	eyes, so IsAnyBagOpen, OpenAllBags and Escape's CloseAllBags work as before
	(ContainerFrame.lua:2157, 2416). After each of those calls our window asks IsAnyBagOpen.
	Tried in the game with the probe (2026-12-21): a merchant opened and closed them, and the
	game's windows stayed out of sight.

	With the controller interface the game lays its bags out another way
	(ContainerFrame.lua:2178): then its windows come back and ours stay closed.
-----------------------------------------------------------------------------]]

local _, T = ...

local ipairs, pairs, wipe, hooksecurefunc, CreateFrame, InCombatLockdown = ipairs, pairs, wipe, hooksecurefunc, CreateFrame, InCombatLockdown

local HUD, Inventory = T.HUD, T.Inventory
local Takeover = {}
Inventory.Takeover = Takeover

local OPENERS = { "ToggleBackpack", "ToggleBag", "ToggleAllBags", "OpenAllBags", "CloseAllBags",
	"OpenBag", "CloseBag", "OpenBackpack", "CloseBackpack" }

local park           -- the hidden frame the game's bag windows wait under
local homes = {}     -- window -> its parent before we took it
local fullscreen     -- where the game puts its bag windows now, when a fullscreen frame did
local started, open = false, false

local function controller()
	return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() or false
end

-- The game's bag windows: one for all bags, and one for each.
local function windows()
	local list = { _G.ContainerFrameCombinedBags }
	for i = 1, NUM_CONTAINER_FRAMES or 0 do list[#list + 1] = _G["ContainerFrame" .. i] end
	return list
end

local function putAway()
	park = park or CreateFrame("Frame")
	park:Hide()
	for _, window in ipairs(windows()) do
		if window:GetParent() ~= park then
			homes[window] = window:GetParent()
			window:SetParent(park)
		end
	end
end

-- Back where the game wants them now: a fullscreen frame may have taken them meanwhile
-- (ContainerFrame.lua:137-161). Closed, or a shown one would run the game's OnShow below this call. Under our
-- hidden frame closing runs nothing of the game.
local function giveBack()
	for window, home in pairs(homes) do
		window:Hide()
		home = fullscreen or home
		if FrameUtil and FrameUtil.SetParentMaintainRenderLayering then
			FrameUtil.SetParentMaintainRenderLayering(window, home)
		else
			window:SetParent(home)
		end
	end
	wipe(homes)
end

function Takeover.IsOpen()
	return open
end

-- Asks the game whether its bags are open, and tells our window when that changed.
function Takeover.Follow()
	local now
	if controller() then
		if next(homes) then
			if InCombatLockdown() then
				-- Until the fight is over there are no bags to see.
				HUD.WhenSafe(Takeover.Follow)
			else
				giveBack()
			end
		end
		now = false
	else
		if not next(homes) then putAway() end
		now = IsAnyBagOpen() and true or false
	end
	if now ~= open then
		open = now
		T.Fire("InventoryOpen", open)
	end
end

function Takeover.Start()
	if started then return end
	started = true
	for _, name in ipairs(OPENERS) do
		if _G[name] then hooksecurefunc(name, Takeover.Follow) end
	end
	-- Given back at once when the player turns to the controller. At the next opening it would be our call that
	-- shows the window, and the game's navigation takes none from an addon in a fight.
	local listener = CreateFrame("Frame")
	listener:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION")
	listener:SetScript("OnEvent", Takeover.Follow)
	-- The game parents its bag windows to a fullscreen frame (the world map) and back.
	if ContainerFrame_SetFullScreenFrame then
		hooksecurefunc("ContainerFrame_SetFullScreenFrame", function(frame)
			-- Without a frame the game changes nothing (ContainerFrame.lua:150).
			if not frame then return end
			fullscreen = frame
			wipe(homes)
			Takeover.Follow()
		end)
	end
	if ContainerFrame_ClearFullScreenFrame then
		hooksecurefunc("ContainerFrame_ClearFullScreenFrame", function()
			fullscreen = nil
			wipe(homes)
			Takeover.Follow()
		end)
	end
	Takeover.Follow()
end
