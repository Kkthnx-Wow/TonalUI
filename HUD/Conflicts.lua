--[[-----------------------------------------------------------------------------
	Other addons that also replace the unit frames. Two at once would fight over the
	same frames, so TonalUI asks once per character which one should run.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Controls, Size, dp = T.L, T.HUD, T.Controls, T.Size, T.dp
local ceil, concat, ipairs = math.ceil, table.concat, ipairs

local OTHERS = { "KkthnxUI", "ElvUI", "ShadowedUnitFrames", "PitBull4", "gUI4_UnitFrames", "gUI-v3", "GUIS-gUI" }

local panel

local function running()
	local found = {}
	for _, name in ipairs(OTHERS) do
		if C_AddOns.IsAddOnLoaded(name) then
			found[#found + 1] = name
		end
	end
	return found
end

local function keepOther()
	T.Settings.SetKept(true)
	panel:Hide()
	T.Fire("ConflictAnswered")
end

local function useTonal()
	T.Settings.SetKept(false)
	local character = UnitGUID("player")
	for _, name in ipairs(running()) do
		C_AddOns.DisableAddOn(name, character)
	end
	ReloadUI()
end

local function arrange(self)
	local pad, width = dp(24), dp(440)
	local inner = width - 2 * pad
	self.title:SetWidth(inner)
	self.title:SetPoint("TOPLEFT", pad, -pad)
	local y = pad + ceil(self.title:GetStringHeight()) + dp(16)
	self.text:SetWidth(inner)
	self.text:SetPoint("TOPLEFT", pad, -y)
	y = y + ceil(self.text:GetStringHeight()) + dp(24)
	self.use:SetPoint("TOPRIGHT", -pad, -y)
	self.keep:SetPoint("RIGHT", self.use, "LEFT", -dp(8), 0)
	self:SetSize(width, y + T.dpEven(40) + pad)
end

local function ask(names)
	if not panel then
		panel = CreateFrame("Frame", "TonalUIConflict", Size.Root)
		panel:Hide()
		panel:SetFrameStrata("DIALOG")
		panel:EnableMouse(true)
		panel:SetPoint("CENTER")
		Controls.Shape(panel, "surfaceContainerHigh", 28)
		Controls.Elevate(panel, 3, 28)
		panel.title = Controls.Label(panel, "headlineSmall", "onSurface", L["Which interface should run?"])
		panel.text = Controls.Label(panel, "bodyMedium", "onSurfaceVariant")
		panel.keep = Controls.Button(panel, "text", "", keepOther)
		panel.use = Controls.Button(panel, "filled", L["Use TonalUI"], useTonal)
	end
	panel.keep:SetLabel(#names == 1 and L["Keep %s"]:format(names[1]) or L["Keep them"])
	panel.text:SetText(L["The unit frames and the castbar are also replaced by %s. If you use TonalUI, that is turned off for this character and the interface reloads. Type /tonal hud to choose again."]:format(concat(names, ", ")))
	Size.Bind(panel, arrange)
	panel:Show()
end

-- Whether the question is open.
function HUD.IsAsking()
	return panel ~= nil and panel:IsShown()
end

-- For /tonal hud. Returns a line to print when there is nothing to choose.
function HUD.Choose()
	local names = running()
	if #names == 0 then
		return L["No other unit frames are running, so TonalUI's are on."]
	end
	ask(names)
end

T.Listen("Ready", function()
	local names = running()
	if #names == 0 then
		HUD.Start()
	elseif not T.Settings.IsKept() then
		ask(names)
	end
end)
