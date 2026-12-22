--[[-----------------------------------------------------------------------------
	Throwaway probe for the inventory plan, phase 0
	(docs/superpowers/specs/2026-12-21-tonalui-inventory-design.md, section 9).
	/tonal probe opens it. It answers in the game what Blizzard's code cannot:
	whether item buttons of our own still use, split and deposit items, in and out
	of combat, and how the game's bag and bank windows can be put away.

	Nothing runs until the probe is opened or one of its modes is on. Removed
	once phase 2.5 is done.
-----------------------------------------------------------------------------]]

local _, T = ...

local format, tostring, select, ipairs, pairs = string.format, tostring, select, ipairs, pairs
local concat, remove, wipe, pcall = table.concat, table.remove, wipe, pcall
local C_Container = C_Container

-- Modes outlive a reload: the bank one only works if set before the bank first shows.
T.Options.Register({ key = "dev.probeBank", type = "choice", values = { "off", "tiny", "hidden" }, default = "off", name = "Probe bank", desc = "" })
T.Options.Register({ key = "dev.probeBags", type = "toggle", default = false, name = "Probe bags", desc = "" })
T.Options.Register({ key = "dev.probeHelpers", type = "toggle", default = false, name = "Probe helpers", desc = "" })

local SIZE, STEP, COLUMNS, PAD, LOG = 30, 32, 16, 8, 180

local window, logBox, logScroll, armed, bankOpen, helpers
local lines, holders, buttons, mine, homes, labels = {}, {}, {}, {}, {}, {}

-- ---------------------------------------------------------------------------
-- The log: one line per thing that happened, copyable, the last 300 kept
-- ---------------------------------------------------------------------------

local function showEnd()
	if logScroll then logScroll:SetVerticalScroll(logScroll:GetVerticalScrollRange()) end
end

local function log(text, ...)
	if select("#", ...) > 0 then text = format(text, ...) end
	-- "!" marks a line written in combat.
	lines[#lines + 1] = format("%.1f%s %s", GetTime() % 1000, InCombatLockdown() and "!" or "", text)
	if #lines > 300 then remove(lines, 1) end
	if logBox then
		logBox:SetText(concat(lines, "\n"))
		C_Timer.After(0, showEnd)
	end
end

local function name(value)
	if type(value) == "table" and value.GetName then return value:GetName() or "(frame)" end
	return tostring(value)
end

-- A probe must not break, so every answer of the game is asked through pcall.
local function ask(fn, ...)
	if not fn then return "missing" end
	local ok, a, b = pcall(fn, ...)
	if not ok then return "error: " .. tostring(a) end
	if b ~= nil then return tostring(a) .. ", " .. tostring(b) end
	return tostring(a)
end

-- ---------------------------------------------------------------------------
-- Slots: the game's own item button, under a frame of ours whose ID is the bag
-- ---------------------------------------------------------------------------

-- The button finds its bag through its parent's ID (ContainerFrame.lua:1845)
-- when no bag was set on it, so the clean mode writes nothing into the button.
local function holder(bag)
	local h = holders[bag]
	if not h then
		h = CreateFrame("Frame", nil, window)
		h:SetID(bag)
		holders[bag], buttons[bag] = h, {}
		labels[bag] = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		labels[bag]:SetPoint("TOPLEFT")
	end
	return h
end

local function slotButton(bag, slot)
	local b = buttons[bag][slot]
	if b or InCombatLockdown() then return b end
	local h = holders[bag]
	b = CreateFrame("ItemButton", nil, h, "ContainerFrameItemButtonTemplate")
	b:SetSize(SIZE, SIZE)
	b:SetID(slot)
	if helpers then b:SetBagID(bag) end
	local back = h:CreateTexture(nil, "BACKGROUND")
	back:SetColorTexture(1, 1, 1, 0.08)
	back:SetAllPoints(b)
	buttons[bag][slot], mine[b] = b, true
	return b
end

local function draw(b)
	local bag, slot = b:GetBagID(), b:GetID()
	local info = C_Container.GetContainerItemInfo(bag, slot)
	if helpers then
		-- Blizzard's helpers write fields into the button (button.count, hasItem).
		SetItemButtonTexture(b, info and info.iconFileID)
		SetItemButtonCount(b, info and info.stackCount)
		SetItemButtonDesaturated(b, info and info.isLocked)
		SetItemButtonQuality(b, info and info.quality, info and info.hyperlink)
		b:UpdateCooldown(info and info.iconFileID)
		return
	end
	b.icon:SetTexture(info and info.iconFileID or nil)
	b.icon:SetDesaturated(info and info.isLocked or false)
	local count = info and info.stackCount or 0
	b.Count:SetText(count > 1 and count or "")
	b.Count:SetShown(count > 1)
	local color = info and info.quality and info.quality > 1 and ITEM_QUALITY_COLORS[info.quality]
	if color then
		b.IconBorder:SetVertexColor(color.r, color.g, color.b)
	end
	b.IconBorder:SetShown(color and true or false)
	if info then
		CooldownFrame_Set(b.Cooldown, C_Container.GetContainerItemCooldown(bag, slot))
	else
		b.Cooldown:Hide()
	end
end

local function shownBags()
	local list = { 0, 1, 2, 3, 4, 5, -1 }
	if bankOpen then
		for bag = 6, 14 do list[#list + 1] = bag end
	end
	return list
end

-- Bags on the left, bank bags in a second column, so a full bank stays on screen.
local function layout()
	if not window or not window:IsShown() then return end
	local top, y = -40, { -40, -40 }
	local seen = {}
	for _, bag in ipairs(shownBags()) do
		local size = C_Container.GetContainerNumSlots(bag) or 0
		if size > 0 then
			seen[bag] = true
			local column = bag >= 6 and 2 or 1
			local h = holder(bag)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", window, "TOPLEFT", PAD + (column - 1) * (COLUMNS * STEP + PAD), y[column])
			local rows = math.ceil(size / COLUMNS)
			h:SetSize(COLUMNS * STEP, 14 + rows * STEP)
			h:Show()
			labels[bag]:SetText(format("bag %d: %d slots", bag, size))
			local made = 0
			for slot = 1, size do
				local b = slotButton(bag, slot)
				if b then
					made = made + 1
					local i = slot - 1
					b:ClearAllPoints()
					b:SetPoint("TOPLEFT", h, "TOPLEFT", (i % COLUMNS) * STEP, -14 - math.floor(i / COLUMNS) * STEP)
					b:Show()
					draw(b)
				end
			end
			if made < size then log("bag %d: %d slots not made in combat", bag, size - made) end
			for slot = size + 1, #buttons[bag] do buttons[bag][slot]:Hide() end
			y[column] = y[column] - 20 - rows * STEP
		end
	end
	for bag, h in pairs(holders) do
		if not seen[bag] then h:Hide() end
	end
	local columns = bankOpen and 2 or 1
	window:SetWidth(columns * COLUMNS * STEP + (columns + 1) * PAD)
	window:SetHeight(-math.min(y[1], y[2], top) + LOG + PAD * 2)
end

local function redraw()
	for b in pairs(mine) do
		if b:IsVisible() then draw(b) end
	end
end

-- ---------------------------------------------------------------------------
-- Putting the game's bag windows away. They stay shown in the game's eyes, so
-- IsAnyBagOpen and Escape's CloseAllBags still count them (ContainerFrame.lua:2416).
-- ---------------------------------------------------------------------------

local park
-- Where Blizzard puts the bag windows now: UIParent, or a fullscreen frame (ContainerFrame.lua:137-161).
local fullscreen

local function bagFrames()
	local list = { ContainerFrameCombinedBags }
	for i = 1, NUM_CONTAINER_FRAMES or 0 do list[#list + 1] = _G["ContainerFrame" .. i] end
	return list
end

local function parkBags()
	park = park or CreateFrame("Frame")
	park:Hide()
	for _, frame in ipairs(bagFrames()) do
		if frame:GetParent() ~= park then
			homes[frame] = homes[frame] or frame:GetParent()
			frame:SetParent(park)
		end
	end
end

local function unparkBags()
	for frame, home in pairs(homes) do
		home = fullscreen or home
		if FrameUtil and FrameUtil.SetParentMaintainRenderLayering then
			FrameUtil.SetParentMaintainRenderLayering(frame, home)
		else
			frame:SetParent(home)
		end
	end
	wipe(homes)
end

-- The window follows the game's bags only while they are parked.
local function follow()
	if not T.Settings.Get("dev.probeBags") or not window then return end
	window:SetShown(IsAnyBagOpen() or bankOpen)
	layout()
end

-- ---------------------------------------------------------------------------
-- Keeping the bank visit open without the game's window on screen
-- ---------------------------------------------------------------------------

local function applyBank()
	local mode = T.Settings.Get("dev.probeBank")
	if mode == "off" or not BankFrame then return end
	local sink = CreateFrame("Frame", nil, UIParent)
	if mode == "tiny" then
		-- Shown, so BankFrame's OnShow still runs; too small and clear to see or click.
		sink:SetPoint("TOPLEFT")
		sink:SetSize(1, 1)
		sink:SetScale(0.001)
		sink:SetAlpha(0)
	else
		sink:Hide()
	end
	BankFrame:SetParent(sink)
	log("bank mode %s: BankFrame parked", mode)
end

-- ---------------------------------------------------------------------------
-- What the game says
-- ---------------------------------------------------------------------------

local function report()
	local version, build = GetBuildInfo()
	log("build %s.%s, project %s, combat %s", tostring(version), tostring(build), tostring(WOW_PROJECT_ID), tostring(InCombatLockdown()))
	log("keyring: ShouldShowKeyring %s, cvar showKeyring %s, slots %s",
		ask(C_ActionBar and C_ActionBar.ShouldShowKeyring), ask(GetCVar, "showKeyring"), ask(C_Container.GetContainerNumSlots, -1))
	log("reagent bag slots in the game: %s", tostring(Constants.InventoryConstants.NumReagentBagSlots))
	for bag = -3, 23 do
		local size = C_Container.GetContainerNumSlots(bag) or 0
		if size > 0 then
			local used = 0
			for slot = 1, size do
				if C_Container.GetContainerItemInfo(bag, slot) then used = used + 1 end
			end
			log("bag %d: %d slots, %d used, free %s", bag, size, used, ask(C_Container.GetContainerNumFreeSlots, bag))
		end
	end
	if C_Bank then
		log("bank: ShouldUsePlayerBagsInBank %s, AreAnyBankTypesViewable %s",
			ask(C_Bank.ShouldUsePlayerBagsInBank), ask(C_Bank.AreAnyBankTypesViewable))
		for kind, value in pairs(Enum.BankType or {}) do
			log("bank %s: view %s, use %s, tabs %s", kind, ask(C_Bank.CanViewBank, value), ask(C_Bank.CanUseBank, value),
				ask(C_Bank.FetchNumPurchasedBankTabs, value))
		end
	end
	if BankFrame then
		log("BankFrame shown %s, visible %s, parent %s, active type %s; BankPanel shown %s",
			tostring(BankFrame:IsShown()), tostring(BankFrame:IsVisible()), name(BankFrame:GetParent()),
			ask(BankFrame.GetActiveBankType, BankFrame), tostring(BankPanel and BankPanel:IsShown()))
	end
	log("bags: IsAnyBagOpen %s; ContainerFrame1 shown %s, visible %s, parent %s", tostring(IsAnyBagOpen()),
		tostring(ContainerFrame1:IsShown()), tostring(ContainerFrame1:IsVisible()), name(ContainerFrame1:GetParent()))
end

-- ---------------------------------------------------------------------------
-- Listening, only once armed
-- ---------------------------------------------------------------------------

local interactions = {}

local events = {
	BAG_UPDATE_DELAYED = function() layout() end,
	BAG_CONTAINER_UPDATE = function() layout() end,
	PLAYERBANKSLOTS_CHANGED = function() redraw() end,
	BAG_UPDATE_COOLDOWN = redraw,
	ITEM_LOCK_CHANGED = function(bag, slot)
		local b = slot and buttons[bag] and buttons[bag][slot]
		if b and b:IsVisible() then draw(b) end
	end,
	BANKFRAME_OPENED = function()
		bankOpen = true
		log("BANKFRAME_OPENED")
		-- Right-click deposit needs this type (ContainerFrame.lua:1611); a parked window may never set it.
		C_Timer.After(0.2, function()
			if BankFrame then
				log("bank window: shown %s, visible %s, active type %s, BankPanel shown %s", tostring(BankFrame:IsShown()),
					tostring(BankFrame:IsVisible()), ask(BankFrame.GetActiveBankType, BankFrame), tostring(BankPanel and BankPanel:IsShown()))
			end
		end)
		if window then window:Show() end
		layout()
	end,
	BANKFRAME_CLOSED = function()
		bankOpen = false
		log("BANKFRAME_CLOSED")
		follow()
		layout()
	end,
	PLAYER_INTERACTION_MANAGER_FRAME_SHOW = function(kind) log("interaction show %s", interactions[kind] or tostring(kind)) end,
	PLAYER_INTERACTION_MANAGER_FRAME_HIDE = function(kind) log("interaction hide %s", interactions[kind] or tostring(kind)) end,
	ADDON_ACTION_BLOCKED = function(addon, fn) log("BLOCKED %s: %s", tostring(addon), tostring(fn)) end,
	ADDON_ACTION_FORBIDDEN = function(addon, fn) log("FORBIDDEN %s: %s", tostring(addon), tostring(fn)) end,
	PLAYER_REGEN_DISABLED = function() log("combat starts") end,
	PLAYER_REGEN_ENABLED = function() log("combat ends") layout() end,
}

local OPENERS = { "ToggleBackpack", "ToggleBag", "ToggleAllBags", "OpenAllBags", "CloseAllBags",
	"OpenBag", "CloseBag", "OpenBackpack", "CloseBackpack" }

local function arm()
	if armed then return end
	armed = true
	helpers = T.Settings.Get("dev.probeHelpers")
	for kind, value in pairs(Enum.PlayerInteractionType or {}) do interactions[value] = kind end
	local listener = CreateFrame("Frame")
	for event in pairs(events) do listener:RegisterEvent(event) end
	listener:SetScript("OnEvent", function(_, event, ...) events[event](...) end)
	for _, fn in ipairs(OPENERS) do
		if _G[fn] then
			hooksecurefunc(fn, function(a)
				log("%s(%s): bags open %s", fn, name(a), tostring(IsAnyBagOpen()))
				follow()
			end)
		end
	end
	-- Blizzard parents the bag windows to UIParent again around fullscreen frames.
	if ContainerFrame_SetFullScreenFrame then
		hooksecurefunc("ContainerFrame_SetFullScreenFrame", function(frame)
			if frame then fullscreen = frame end
			if T.Settings.Get("dev.probeBags") then parkBags() end
		end)
	end
	if ContainerFrame_ClearFullScreenFrame then
		hooksecurefunc("ContainerFrame_ClearFullScreenFrame", function()
			fullscreen = UIParent
			if T.Settings.Get("dev.probeBags") then parkBags() end
		end)
	end
	-- A parked bank window gets no OnHide, the only place that ends the visit
	-- (BankFrameTemplates.lua:104-108): log whoever hides it.
	if HideUIPanel then
		hooksecurefunc("HideUIPanel", function(frame)
			if frame == BankFrame then
				log("HideUIPanel(BankFrame): shown %s, visible %s", tostring(BankFrame:IsShown()), tostring(BankFrame:IsVisible()))
			end
		end)
	end
	if CloseSpecialWindows then
		hooksecurefunc("CloseSpecialWindows", function() log("CloseSpecialWindows (Escape)") end)
	end
	-- The last line of the game's click (ContainerFrame.lua:1621): the click went all the way through.
	EventRegistry:RegisterCallback("ContainerFrameItemButton.OnItemClicked", function(_, b)
		log("click done: bag %s slot %s (%s)", tostring(b:GetBagID()), tostring(b:GetID()), mine[b] and "probe" or "game")
	end, events)
	log("clean = nothing written into a button after it is made; the template's OnLoad still runs as our code")
	log("armed; draw mode %s, bags %s, bank %s", helpers and "helpers" or "clean",
		T.Settings.Get("dev.probeBags") and "parked" or "game", T.Settings.Get("dev.probeBank"))
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local function modeText()
	return format("Bags: %s", T.Settings.Get("dev.probeBags") and "parked" or "game"),
		format("Bank: %s (reload)", T.Settings.Get("dev.probeBank")),
		format("Draw: %s (reload)", T.Settings.Get("dev.probeHelpers") and "helpers" or "clean")
end

local function build()
	window = CreateFrame("Frame", "TonalUIProbe", UIParent)
	window:SetFrameStrata("MEDIUM")
	window:SetSize(COLUMNS * STEP + PAD * 2, 400)
	window:SetPoint("RIGHT", -60, 0)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	-- A carried item dropped on the window goes to the backpack.
	window:SetScript("OnMouseUp", function()
		if CursorHasItem() then PutItemInBackpack() end
	end)
	window:Hide()
	local back = window:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0.05, 0.05, 0.06, 0.92)

	local x = PAD
	local modes = {}
	local function button(words, width, fn)
		local b = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
		b:SetSize(width, 22)
		b:SetPoint("TOPLEFT", x, -PAD)
		b:SetText(words)
		b:SetScript("OnClick", fn)
		x = x + width + 4
		return b
	end
	local function refreshModes()
		local bags, bank, draw = modeText()
		modes[1]:SetText(bags)
		modes[2]:SetText(bank)
		modes[3]:SetText(draw)
	end
	button("Report", 60, report)
	button("Clear", 50, function() wipe(lines) log("cleared") end)
	modes[1] = button("", 100, function()
		local on = not T.Settings.Get("dev.probeBags")
		T.Settings.Set("dev.probeBags", on)
		if on then parkBags() else unparkBags() end
		log("bags %s", on and "parked" or "back with the game")
		refreshModes()
	end)
	modes[2] = button("", 116, function()
		local order = { off = "tiny", tiny = "hidden", hidden = "off" }
		T.Settings.Set("dev.probeBank", order[T.Settings.Get("dev.probeBank")])
		log("bank mode %s after /reload", T.Settings.Get("dev.probeBank"))
		refreshModes()
	end)
	modes[3] = button("", 116, function()
		T.Settings.Set("dev.probeHelpers", not T.Settings.Get("dev.probeHelpers"))
		log("draw mode %s after /reload", T.Settings.Get("dev.probeHelpers") and "helpers" or "clean")
		refreshModes()
	end)
	button("x", 22, function() window:Hide() end)
	refreshModes()

	logScroll = CreateFrame("ScrollFrame", "TonalUIProbeLog", window, "UIPanelScrollFrameTemplate")
	logScroll:SetPoint("BOTTOMLEFT", PAD, PAD)
	logScroll:SetPoint("BOTTOMRIGHT", -PAD - 22, PAD)
	logScroll:SetHeight(LOG)
	logBox = CreateFrame("EditBox", nil, logScroll)
	logBox:SetMultiLine(true)
	logBox:SetAutoFocus(false)
	logBox:SetFontObject(ChatFontSmall)
	logBox:SetWidth(COLUMNS * STEP - 22)
	logBox:SetScript("OnEscapePressed", logBox.ClearFocus)
	logScroll:SetScrollChild(logBox)
	logBox:SetText(concat(lines, "\n"))

	window:SetScript("OnShow", layout)
	window:SetScript("OnHide", function()
		-- The game clears new items when its own window hides (ContainerFrame.lua:393).
		for b in pairs(mine) do
			if b:IsVisible() then C_NewItems.RemoveNewItem(b:GetBagID(), b:GetID()) end
		end
	end)
end

function T.ToggleProbe()
	if not window then
		if InCombatLockdown() then
			print("TonalUI: the probe opens out of combat.")
			return
		end
		arm()
		build()
	end
	window:SetShown(not window:IsShown())
end

-- A mode left on keeps working after a reload, before the probe is opened.
T.Listen("Ready", function()
	local bags, bank = T.Settings.Get("dev.probeBags"), T.Settings.Get("dev.probeBank")
	-- The inventory follows and puts away the game's bags itself; two of them would fight. And
	-- without it later, there would be no bags at all.
	if T.Settings.Get("inventory.on") then T.Settings.Set("dev.probeBags", false) end
	if (not bags and bank == "off") or T.Settings.Get("inventory.on") then return end
	T.HUD.WhenSafe(function()
		arm()
		build()
		if bags then parkBags() end
		applyBank()
	end)
end)
