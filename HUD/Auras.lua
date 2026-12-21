--[[-----------------------------------------------------------------------------
	Debuffs and buffs, at a card or on their own. The game finds, sorts and fills them in its own
	container, because addons may not read auras. Only the look is made here. While
	auras are hidden the game also locks the icons against addons, so a new size has
	to wait for that to end, and for combat to end.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Media, dp = T.HUD, T.Media, T.dp
local ipairs, pairs, InCombatLockdown, issecretvalue = ipairs, pairs, InCombatLockdown, issecretvalue

local GAP, LINE = 4, 2
local DEBUFFS, BUFFS = { key = "debuffs", filter = "HARMFUL", harmful = true }, { key = "buffs", filter = "HELPFUL" }

-- What a kind of card shows. count: how many of each group, which is also the length of a row.
-- point, to, x and y: where the icons start on the card. A slot is one icon in a fixed place.
-- size, count and radius can be changed by refresh(kind), which runs before every new layout.
-- leftwards: icons go from right to left. cancel: a right click removes one. enchants: those
-- of weapons come first. max: how many icons, if that is more than a row. All sizes in dp.
local KINDS = {
	large = { size = 28, radius = 4, count = 8, groups = { DEBUFFS, BUFFS }, point = "TOPLEFT", to = "BOTTOMLEFT", x = 0, y = -8 },
	party = { size = 28, radius = 4, count = 4, groups = { DEBUFFS }, point = "TOPLEFT", to = "TOPRIGHT", x = 8, y = -12 },
	-- RAID leaves only what the player can remove.
	raid = { size = 18, radius = 3, slot = "HARMFUL|RAID", groups = {}, point = "TOPRIGHT", to = "TOPRIGHT", x = -4, y = -4 },
}

local skins, containers = {}, {}

-- ---------------------------------------------------------------------------
-- Sizes
-- ---------------------------------------------------------------------------

local function paintTile(tile)
	tile:SetVertexColor(T.Theme.Color("surfaceContainerHighest"))
end

local function fitSkin(skin)
	local size, radius = dp(skin.kind.size), dp(skin.kind.radius)
	skin:SetSize(size, size)
	Media.Round(skin.tile, radius)
	paintTile(skin.tile)
	if skin.ring then
		Media.Ring(skin.ring, radius, dp(LINE))
	end
	Media.Text(skin.count, "labelSmall", "OUTLINE")
	if skin.time then
		Media.Text(skin.time, "labelSmall", "OUTLINE")
	end
end

-- The button itself only matters to the mouse. Its size is protected.
local function fitButton(skin)
	local size = dp(skin.kind.size)
	skin.button:SetSize(size, size)
	if skin.kind.cancel then
		-- The game's own click, so it works in combat too.
		skin.button:SetCancelAuraButtons("RightButtonUp")
	else
		skin.button:SetMouseClickEnabled(false)
	end
end

local function layout(kind)
	return { elementWidth = dp(kind.size), elementHeight = dp(kind.size), elementSpacing = dp(GAP), lineSpacing = dp(GAP) }
end

-- T.dp is for sizes and never gives 0.
local function offset(n)
	return n < 0 and -dp(-n) or n > 0 and dp(n) or 0
end

local function fitContainer(container)
	local kind = container.kind
	local from = kind
	if kind == KINDS.party and T.Settings.Get("group.stack") == "side" then
		-- Beside the card is the next card.
		from = KINDS.large
	elseif kind == KINDS.large then
		container:SetShown(T.Settings.Get("frame.auras"))
	end
	container:SetPoint(from.point, container.card, from.to, offset(from.x), offset(from.y))
	if not kind.slot then
		container:SetFlowLayoutMaximumLineSize(kind.count * (dp(kind.size) + dp(GAP)))
	end
end

local function locked()
	local hidden = C_Secrets.ShouldAurasBeSecret()
	return InCombatLockdown() or issecretvalue(hidden) or hidden
end

local waiter = CreateFrame("Frame")

-- What waits for combat to end: everything, or only the icons made meanwhile.
local everything, fresh = false, {}

local function wait()
	waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
	waiter:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
end

local function fitAll()
	if locked() then
		everything = true
		return wait()
	end
	waiter:UnregisterAllEvents()
	everything, fresh = false, {}
	for _, container in ipairs(containers) do
		if container.kind.refresh then
			container.kind:refresh()
		end
	end
	for _, container in ipairs(containers) do
		fitContainer(container)
		for _, group in ipairs(container.kind.groups) do
			container:SetAuraGroupLayout(group.key, layout(container.kind))
		end
		if container.kind.enchants then
			container:SetItemEnchantmentLayout(layout(container.kind))
		end
	end
	for _, skin in ipairs(skins) do
		fitSkin(skin)
		fitButton(skin)
	end
end

local function catchUp()
	if everything then
		return fitAll()
	elseif not locked() then
		waiter:UnregisterAllEvents()
		local list = fresh
		fresh = {}
		for _, skin in ipairs(list) do
			fitButton(skin)
		end
	end
end

-- A restriction only ends after its event.
waiter:SetScript("OnEvent", function()
	C_Timer.NewTimer(0, catchUp)
end)

-- ---------------------------------------------------------------------------
-- The icons
-- ---------------------------------------------------------------------------

-- The game runs this once for each button it makes, sometimes in the middle of a fight.
-- What is drawn sits on a frame of its own, which may be sized then, unlike the button.
local function build(button, kind, harmful)
	local skin = CreateFrame("Frame", nil, button)
	skin.button, skin.kind = button, kind
	skin:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
	local icon = skin:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(skin)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Media.ClipIcon(icon, skin)
	skin.tile = skin:CreateTexture(nil, "BACKGROUND")
	skin.tile:SetAllPoints(skin)
	local top = skin
	if not kind.slot then
		-- The icon fades clockwise as its time runs out.
		skin.sweep = CreateFrame("Cooldown", nil, skin)
		skin.sweep:SetAllPoints(skin)
		skin.sweep:SetSwipeTexture(Media.IconShape, 0, 0, 0, 0.6)
		skin.sweep:SetReverse(true)
		skin.sweep:SetDrawEdge(false)
		skin.sweep:SetDrawBling(false)
		skin.sweep:SetHideCountdownNumbers(true)
		top = CreateFrame("Frame", nil, skin)
		top:SetAllPoints(skin)
		top:SetFrameLevel(skin.sweep:GetFrameLevel() + 1)
	end
	if harmful then
		skin.ring = top:CreateTexture(nil, "ARTWORK", nil, 2)
		skin.ring:SetAllPoints(skin)
	end
	skin.count = top:CreateFontString(nil, "OVERLAY")
	skin.count:SetPoint("TOPRIGHT", skin, "TOPRIGHT", 1, 1)
	if not kind.slot then
		skin.time = top:CreateFontString(nil, "OVERLAY")
		skin.time:SetPoint("BOTTOM", skin, "BOTTOM", 0, 1)
	end
	fitSkin(skin)
	skins[#skins + 1] = skin
	if InCombatLockdown() then
		fresh[#fresh + 1] = skin
		wait()
	else
		fitButton(skin)
	end

	button:SetIcon(icon)
	button:SetApplicationCount(skin.count, {})
	if skin.time then
		button:SetDurationCooldown(skin.sweep)
		button:SetDurationText(skin.time, {})
	end
	if harmful then
		-- The game's own color for magic, poison and so on.
		button:AddDispelTypeTexture(skin.ring, {
			style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
			showWhenHarmful = true,
			showWithoutDispelType = true,
		})
	end
end

local function create(card, unit, kind)
	local container = CreateFrame("AuraContainer", nil, card, "CustomAuraContainerTemplate")
	container.card, container.kind = card, kind
	if kind.refresh then
		kind:refresh()
	end
	container:SetFlowLayoutAnchorPoint(kind.leftwards and "TOPRIGHT" or "TOPLEFT")
	container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection[kind.leftwards and "Left" or "Right"], AnchorUtil.FlowDirection.Down)
	fitContainer(container)
	for _, group in ipairs(kind.groups) do
		container:AddAuraGroup(group.key, group.filter, {
			maxFrameCount = kind.max or kind.count,
			initializeFrame = function(button)
				build(button, kind, group.harmful)
			end,
			layout = layout(kind),
		})
	end
	if kind.enchants then
		for _, slot in pairs(AuraContainerItemEnchantmentSlot) do
			container:AddItemEnchantment(slot, {
				initializeFrame = function(button)
					build(button, kind, false)
				end,
				hidePermanent = true,
			})
		end
		container:SetItemEnchantmentLayout(layout(kind))
	end
	if kind.slot then
		-- Groups make ten buttons each, a slot only one. With 40 cards that matters.
		container:AddAuraSlot("removable", kind.slot, {
			initializeFrame = function(button)
				build(button, kind, true)
				button:SetPoint(kind.point, container, kind.point, 0, 0)
			end,
		})
	end
	container.follows = unit
	container:SetUnit(unit)
	-- It starts switched off.
	container:SetEnabled(true)
	containers[#containers + 1] = container
	card.auras = container
end

HUD.AuraGroups = { buffs = BUFFS, debuffs = DEBUFFS }

-- Adds the icons to a card. kind is large, party, raid or a table like those in KINDS. If the
-- game refuses, the card stays without them, and card.auras is nil.
function HUD.Auras(card, unit, kind)
	T.SafeCall(create, card, unit, KINDS[kind] or kind)
end

-- A card in a group can stand for someone else at any time, and a name such as "target" can
-- mean someone else without the container noticing.
function HUD.UpdateAuras(card)
	local container = card.auras
	if container.follows ~= card.unit then
		container.follows = card.unit
		container:SetUnit(card.unit)
	else
		container:UpdateAllAuras()
	end
end

local function refit()
	if containers[1] then
		fitAll()
	end
end

T.Listen("SizeChanged", refit)
T.Listen("HudChanged", refit)
T.Listen("ThemeChanged", function()
	if locked() then
		-- The game may refuse new colors too, so they wait like sizes do.
		refit()
	else
		for _, skin in ipairs(skins) do
			paintTile(skin.tile)
		end
	end
end)
