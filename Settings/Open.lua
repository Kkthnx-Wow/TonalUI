--[[-----------------------------------------------------------------------------
	Ways to open the settings window: /tonal, the addon compartment, and a button
	in Blizzard's options.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local L = T.L

SLASH_TONALUI1, SLASH_TONALUI2 = "/tonal", "/tonalui"
SlashCmdList.TONALUI = function(words)
	words = words:lower():match("^%s*(.-)%s*$")
	if words == "setup" then
		T.Setup.Start()
	elseif words == "gallery" then
		local show = not T.Settings.Get("dev.gallery")
		T.Settings.Set("dev.gallery", show)
		T.Window.Open(show and "gallery" or "appearance")
	elseif words == "test" and T.ToggleDrawTest then
		T.ToggleDrawTest()
	elseif words == "probe" and T.ToggleProbe then
		T.ToggleProbe()
	elseif words == "pad" and T.TogglePadProbe then
		T.TogglePadProbe()
	elseif words == "frames" and T.ToggleFramesProbe then
		T.ToggleFramesProbe()
	elseif words == "messages" then
		if T.Messages.IsOn() then
			T.Messages.Window.Toggle()
		elseif T.Messages.MissiveNote() then
			print("TonalUI: " .. T.Messages.MissiveNote())
		else
			print("TonalUI: " .. L["Turn on the conversations window on the Chat page first."])
		end
	elseif words == "items" then
		T.Inventory.Browse.Toggle()
	elseif words == "inventory" then
		-- Typed alone it only tells; on and off change it.
		local on = T.Settings.Get("inventory.on")
		print("TonalUI: " .. (on and L["Inventory is on. /tonal inventory off turns it off."] or L["Inventory is off. /tonal inventory on turns it on."]))
	elseif words == "inventory on" or words == "inventory off" then
		local on = words == "inventory on"
		T.Inventory.Window.Turn(on)
		print("TonalUI: " .. (on and L["Inventory on. It takes effect after /reload."] or L["Inventory off. It takes effect after /reload."]))
	elseif words == "hud" or words == "move" or words == "bind" then
		local answer
		if words == "hud" then
			answer = T.HUD.Choose()
		elseif words == "bind" then
			answer = T.Bars.BindMode()
		else
			answer = T.HUD.MoveMode()
		end
		if answer then
			print("TonalUI: " .. answer)
		end
	else
		T.Window.Toggle()
	end
end

-- Named in the .toc.
function TonalUI_OnCompartmentClick()
	T.Window.Toggle()
end

T.Listen("Ready", function()
	local panel = CreateFrame("Frame")
	panel:Hide()
	local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	button:SetText(L["Open TonalUI settings"])
	button:SetSize(240, 28)
	button:SetPoint("TOPLEFT", 16, -16)
	button:SetScript("OnClick", function()
		T.Window.Open()
	end)
	Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "TonalUI"))
end)
