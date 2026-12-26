--[[-----------------------------------------------------------------------------
	The game's inspect window: gear, PvP and guild of another player, in the look of the
	character window. The game loads it the first time someone is inspected, asks the server,
	fills it and turns its pages. Only pictures, fonts and the places of a few texts are ours.
	Names, classes and guilds stay the game's own text: they can be hidden values here.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look = T.HUD, T.Look
local ipairs, pairs, hooksecurefunc = ipairs, pairs, hooksecurefunc

-- The tabs beside the window, in the game's order: gear, PvP, guild.
local PAGES = { "person", "swords", "shield" }
-- The buttons over the model, by the end of their names, and the size of their discs.
local CONTROLS = { ZoomInButton = "zoom_in", ZoomOutButton = "zoom_out", PanButton = "open_with", RotateLeftButton = "undo", RotateRightButton = "redo",
	RotateResetButton = "restart_alt" }
local CONTROL = 18
-- Where the panel begins below the top of the window, and the slots inside it.
local TOP, SLOT = 56, 8
-- The guild's tabard: the card behind it, and its corners.
local TABARD_W, TABARD_H, TABARD = 118, 140, 12

local slots = {}

local function refreshSlot(button)
	if slots[button] then
		Look.RefreshItem(button, not button.hasItem)
	end
end

-- Beside the portrait: above the line with level and class on the gear page, alone elsewhere.
local function placeTitle()
	local window, C = _G.InspectFrame, T.Character
	local title, y = window.TitleContainer.TitleText, _G.InspectPaperDollFrame:IsShown() and -19 or -29
	title:ClearAllPoints()
	title:SetPoint("LEFT", window, "TOPLEFT", C.WORDS, y)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -40, y)
end

local function dressFrame(window)
	local C = T.Character
	T.Talk.Head(window)
	-- The game's inset goes. The panel is a picture of the window itself, as the game's rock was,
	-- so the pages lie over it as they did. The window does not change its size.
	Look.Hide(window.Inset)
	window.Inset.NineSlice:SetAlpha(0)
	local width, height = window:GetSize()
	local panel = Look.Shape(window, "nightRaised", C.PANEL, "BACKGROUND", 2)
	Look.Place(panel, width - 2 * C.EDGE, height - TOP - C.EDGE, window, 0, (C.EDGE - TOP) / 2)

	placeTitle()
	local doll = _G.InspectPaperDollFrame
	doll:HookScript("OnShow", placeTitle)
	doll:HookScript("OnHide", placeTitle)

	T.Talk.Close(window)

	T.SafeCall(C.Rail, window, PAGES, "UpdateTabs")
end

-- The game shows the sign of the faction where the model would be when the player is too far away.
local function swapLogo()
	local logo, unit = _G.InspectFaction, _G.InspectFrame.unit
	local faction = logo:IsShown() and unit and UnitFactionGroup(unit)
	if not issecretvalue(faction) and (faction == "Alliance" or faction == "Horde") then
		T.Media.Faction(logo, faction, logo:GetHeight() * logo:GetEffectiveScale() / T.Size.Root:GetEffectiveScale())
	end
end

local function dressGear(window)
	local C = T.Character
	-- Level and class below the name, as on the character window.
	local doll = _G.InspectPaperDollFrame
	local line, level = doll.LevelTextWrapper, _G.InspectLevelText
	line:ClearAllPoints()
	line:SetPoint("LEFT", window, "TOPLEFT", C.WORDS, -38)
	level:ClearAllPoints()
	level:SetPoint("LEFT")
	level:SetJustifyH("LEFT")
	Look.Words(level, "onNightVariant", false, C.LEVEL)
	if doll.ViewButton then
		Look.Button(doll.ViewButton, "nightLine", "onNight", 11)
	end

	swapLogo()
	doll:HookScript("OnShow", swapLogo)

	-- The model stands on the panel, before the faded picture of its race, with no frame around it.
	local model = _G.InspectModelFrame
	Look.Hide(model)
	-- The game sets the strength of the shade again each time; without a picture it stays away.
	model.BackgroundOverlay:SetTexture(nil)
	T.Gear.Room(model, window.unit)
	local controls = model.controlFrame
	Look.Hide(controls)
	local name = controls:GetName()
	for key, icon in pairs(CONTROLS) do
		local button = _G[name .. key]
		if button then
			T.Gear.ModelButton(button, icon, CONTROL)
		end
	end

	-- The two columns, as far inside the panel as the row of weapons, which the game already
	-- puts there. The others hang below them.
	_G.InspectHeadSlot:ClearAllPoints()
	_G.InspectHeadSlot:SetPoint("TOPLEFT", window, "TOPLEFT", C.EDGE + SLOT, -TOP - SLOT)
	_G.InspectHandsSlot:ClearAllPoints()
	_G.InspectHandsSlot:SetPoint("TOPRIGHT", window, "TOPRIGHT", -C.EDGE - SLOT, -TOP - SLOT)
	for _, slot in ipairs(_G.INSPECTPAPERDOLLFRAME_SLOTS) do
		local button = _G[slot]
		if button then
			T.Gear.Slot(button)
			slots[button] = true
			refreshSlot(button)
		end
	end
	hooksecurefunc("InspectPaperDollItemSlotButton_Update", refreshSlot)
end

local function dressHonor()
	local page = _G.InspectPVPFrame
	local info = page.MainInfoFrame
	info.Line:SetAlpha(0)
	Look.Words(page.SeasonTimerField, "onNightVariant")
	Look.Words(info.CurrentSeasonField, "onNightVariant")
	Look.Words(info.CurrentRankField, "onNight", false, 22)
	for _, key in ipairs({ "CurrentRankProgressField", "HonorableKillsField", "LifetimeHKsField", "TodayHKsField" }) do
		Look.Words(info[key], "onNightVariant")
	end
	T.Character.Dial(info)
end

local function dressGuild()
	local page = _G.InspectGuildFrame
	for _, name in ipairs({ "InspectGuildFrameBG", "InspectGuildFrameBanner", "InspectGuildFrameBannerBorder" }) do
		_G[name]:SetAlpha(0)
	end
	-- The tabard is the guild's own picture, on a card where the banner was.
	local banner = _G.InspectGuildFrameBanner
	local card = Look.Shape(page, "nightContainer", TABARD, "BACKGROUND", 1)
	Look.Place(card, TABARD_W, TABARD_H, banner)
	page.guildName:SetJustifyH("CENTER")
	Look.Words(page.guildName, "onNight", true, 16)
	Look.Words(page.guildLevel, "onNightVariant")
	Look.Words(page.guildNumMembers, "onNightVariant")
end

local function dress()
	local window = _G.InspectFrame
	if not (window and window.Inset and window.ModeTabs and T.Character) then
		return
	end
	dressFrame(window)
	-- Each page on its own: one that the game changes leaves the others alone.
	T.SafeCall(dressGear, window)
	T.SafeCall(dressHonor)
	T.SafeCall(dressGuild)
end

HUD.Part(function()
	if not T.Settings.Get("inspect.on") then
		return
	end
	if _G.InspectFrame then
		dress()
	else
		EventUtil.ContinueOnAddOnLoaded("Blizzard_InspectUI", dress)
	end
end)
