--[[-----------------------------------------------------------------------------
	A fault of the game with a controller, for hunters and warlocks. From Core/BlizzardFixes.lua of KkthnxUI.

	The button of the pet flashes while the pet attacks, and the attack button on its wheel with it
	(Blizzard_GamepadActionBars/Camelot/PetActionFlyout.lua:149-173, SetFlashing). The button only knows its
	wheel after the game has asked for it once. Before that every flash is an error.

	This is the one place where TonalUI writes a function into a button of the game: a hook cannot stop the
	error. It is that button alone, only SetFlashing reads flashTicker, and nothing here is protected. The game
	calls it from OnShow, OnHide and OnEvent. Whether that ever blocks something after it was not measured.

	Seen on build 1.60.1.71619. To be removed once the game asks whether there is a wheel.
-----------------------------------------------------------------------------]]

local C_Timer = C_Timer

local function setFlashing(button, enabled)
	local function flash(shown)
		if shown == nil then
			shown = not button.Flash:IsShown()
		end
		local attack = button.popup and button.popup.AttackButton
		if attack then
			attack.Flash:SetShown(shown)
		end
		button.Flash:SetShown(shown)
	end
	if enabled then
		if not button.flashTicker then
			button.flashTicker = C_Timer.NewTicker(ATTACK_BUTTON_FLASH_TIME, function()
				flash()
			end)
			flash(true)
		end
	elseif button.flashTicker then
		button.flashTicker:Cancel()
		button.flashTicker = nil
		flash(false)
	end
end

local done = false

local function fix()
	local bar = _G.GamepadMainActionBarFrame
	local button = bar and bar.PageUnit and bar.PageUnit.LeftClassAction
	-- Other classes have no SetFlashing on it.
	if done or not (button and button.SetFlashing and button.UpdateFlash and button.Flash) then
		return
	end
	done = true
	-- One that already runs would go on with the old function.
	if button.flashTicker then
		button.flashTicker:Cancel()
		button.flashTicker = nil
	end
	button.SetFlashing = setFlashing
	button:UpdateFlash()
end

-- The game prepares the button in its own function for the login, which comes before ours. Not later than that,
-- because after a reload in a fight the pet attacks at once. The second look is for another order.
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_LOGIN")
	fix()
	C_Timer.After(0, fix)
end)
