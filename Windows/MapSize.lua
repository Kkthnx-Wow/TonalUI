--[[-----------------------------------------------------------------------------
	The large world map as a window: smaller than the screen, moved by its title, and without
	the shade that covers the rest. The small map stays where the game puts its windows.
	The game still sizes the map as large as the screen, and only a scale makes it smaller. So
	none of its functions or layout values are touched, which would break the map in combat.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Settings, Controls = T.HUD, T.Settings, T.Controls
local hooksecurefunc, CreateFrame, UIParent = hooksecurefunc, CreateFrame, UIParent

local ID = "worldmap"
-- The line with the title: as high as down to the path of zones, and how far it ends before the buttons at its right.
local TITLE, BUTTONS = 25, 64

local function setUp(window)
	local shade, border = window.BlackoutFrame, window.BorderFrame
	local grip = CreateFrame("Button", nil, border)
	-- Whether the map stands where we put it, and whether it hangs on the pointer.
	local ours, held = false, false

	local function refresh()
		-- A key can make the map small while it hangs on the pointer.
		if held and window:IsMaximized() then
			return
		end
		local share = Settings.Get("worldmap.size") / 100
		local wanted = window:IsMaximized() and share < 1
		if not wanted and not ours then
			return
		end
		if not HUD.MayMove(window) then
			return HUD.WhenSafe(refresh)
		end
		shade:SetAlpha(wanted and 0 or 1)
		shade:EnableMouse(not wanted)
		window:SetScale(wanted and share or 1)
		window:SetClampedToScreen(wanted)
		grip:SetShown(wanted)
		if wanted then
			local point, x, y = Settings.Position(ID)
			window:ClearAllPoints()
			window:SetPoint(point or "CENTER", UIParent, point or "CENTER", (x or 0) / share, (y or 0) / share)
		elseif window:IsMaximized() then
			-- Where the game puts it.
			window:ClearAllPoints()
			window:SetPoint("TOP")
		end
		ours = wanted
	end

	grip:SetPoint("TOPLEFT")
	grip:SetPoint("TOPRIGHT", -BUTTONS, 0)
	grip:SetHeight(TITLE)
	grip:Hide()
	window:SetMovable(true)
	Controls.Drag(grip, window, function()
		held = false
		if window:IsMaximized() then
			local x, y = window:GetCenter()
			local middleX, middleY = UIParent:GetCenter()
			local share = window:GetScale()
			Settings.SetPosition(ID, "CENTER", x * share - middleX, y * share - middleY)
		end
		refresh()
	end, HUD.MayMove)
	grip:HookScript("OnDragStart", function()
		held = HUD.MayMove(window)
	end)
	grip:SetScript("OnDoubleClick", function()
		Settings.SetPosition(ID)
		refresh()
	end)

	hooksecurefunc(window, "SynchronizeDisplayState", refresh)
	hooksecurefunc(window, "Minimize", refresh)
	hooksecurefunc(window, "Maximize", refresh)
	-- The game places its windows again whenever one of them opens or closes.
	hooksecurefunc("UpdateUIPanelPositions", refresh)
	window:HookScript("OnShow", refresh)
	T.Listen("HudChanged", refresh)
	refresh()
end

HUD.Part(function()
	-- With a controller the game lays signs for its buttons around the large map.
	if not Settings.Get("worldmap.on") or T.Pad.On() then
		return
	end
	if _G.WorldMapFrame then
		T.SafeCall(setUp, _G.WorldMapFrame)
	else
		EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", function()
			T.SafeCall(setUp, _G.WorldMapFrame)
		end)
	end
end)
