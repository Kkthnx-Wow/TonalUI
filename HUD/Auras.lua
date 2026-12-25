--[[-----------------------------------------------------------------------------
	Debuffs and buffs, at a card or on their own. The game finds, sorts and fills them in its own
	container, because addons may not read auras. Only the look is made here. While
	auras are hidden the game also locks the icons against addons, so a new size has
	to wait for that to end, and for combat to end.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Media, dp = T.HUD, T.Media, T.dp
local ipairs, pairs, select, floor, InCombatLockdown, issecretvalue = ipairs, pairs, select, math.floor, InCombatLockdown, issecretvalue

local GAP, LINE = 4, 2
local DEBUFFS, BUFFS = { key = "debuffs", filter = "HARMFUL", harmful = true }, { key = "buffs", filter = "HELPFUL" }
-- The game's own filter for the heals over time you cast yourself.
local HOTS = { key = "hots", filter = "HELPFUL|PLAYER|RAID_IN_COMBAT", option = "group.hots" }
-- Buffs of anybody that a healer has to know of: whom a shield protects already, and who is safe from fear or gets
-- mana back. The container compares IDs, so every rank is here. Where they come from: tests/test_signs.lua.
local SHIELDS = { [17] = true, [592] = true, [600] = true, [3747] = true, [6065] = true, [6066] = true, [10898] = true, [10899] = true, [10900] = true, [10901] = true }
local WARDS = { [6346] = true, [29166] = true }
HUD.Watched = { shield = SHIELDS, ward = WARDS }
-- While those show, your own are not shown a second time among your heals.
HOTS.except = { "group.watch", {} }
for _, list in pairs(HUD.Watched) do
	for id in pairs(list) do
		HOTS.except[2][id] = true
	end
end
-- The line around a card in the color of a debuff: how thick, and how far it reaches past the card.
-- The line for threat is as large and lies on it, so only one of the two is seen (addThreat in States.lua).
local EDGE, PAST = 3, 2
HUD.EDGE, HUD.PAST = EDGE, PAST

-- What a kind of card shows. count: how many of each group, which is also the length of a row.
-- point, to, x and y: where the icons start on the card. slots: single icons in a place of their
-- own on the card, with the same fields. A slot with edge, the radius of its card, also colors the
-- line around the card, and with bare it does only that. faceless: the slot stands on the portrait,
-- and this is its place on a card without one. plain: no texts, for small icons.
-- without, in a group: an option, and what its filter also leaves out while that is on. except: the same with IDs of
-- spells. spells, in a slot: the only IDs it shows, and only for those who heal.
-- ringRole: a line around the icon in a color of ours, for a slot that is no debuff.
-- timed: a slot with the seconds left on it. asRow: a slot as large as the icons of the row. spare():
-- how many places at the end of the row are left for slots.
-- size, count and radius can be changed by refresh(kind), which runs before every new layout.
-- leftwards: icons go from right to left. cancel: a right click removes one. enchants: those
-- of weapons come first. max: how many icons, if that is more than a row. across: how wide the card
-- is, for a row that reaches from one end of it to the other. Then size is only what the icons come
-- close to, and count follows from it. All sizes in dp.
local KINDS = {
	large = { size = 28, radius = 4, across = HUD.CARD, groups = { DEBUFFS, BUFFS }, point = "TOPLEFT", to = "BOTTOMLEFT", x = 0, y = -8 },
	-- Two rows of two: beside them is the column of the focus card, and two rows with their gap are
	-- as high as a card.
	party = { size = 26, radius = 4, count = 2, max = 4, groups = { DEBUFFS }, point = "TOPLEFT", to = "TOPRIGHT", x = 8, y = 0,
		slots = { { key = "removable", filter = "HARMFUL|RAID", harmful = true, edge = 16, bare = true } } },
	-- Side by side, the next card stands beside a card, so they go below it.
	partyBelow = { size = 28, radius = 4, across = HUD.PARTY, groups = { DEBUFFS }, point = "TOPLEFT", to = "BOTTOMLEFT", x = 0, y = -8 },
	-- RAID leaves only what the player can remove. Radius 3: the corners that Media.ClipIcon cuts
	-- are 9/64 of the icon, which is 2.5 here. y: it ends where the health bar begins on a card with a line
	-- of mana (arrangeCompact in Card.lua).
	raid = { groups = {}, slots = {
		{ key = "removable", filter = "HARMFUL|RAID", harmful = true, edge = 8, size = 18, radius = 3, point = "TOPRIGHT", to = "TOPRIGHT", x = -4, y = -3 },
	} },
	-- What helps a member: your heals over time across the lower edge of the card, and a big
	-- defensive. They end before the next card begins.
	-- partyHelp: the watched buffs stand in the same row, from where the bars begin. Without a portrait they stand
	-- right of the place that the raid marker of the next card takes.
	partyHelp = { size = 16, radius = 3, count = 4, plain = true, leftwards = true, groups = { HOTS }, point = "TOPRIGHT", to = "TOPRIGHT", x = -16, y = -42, slots = {
		{ key = "defensive", filter = "HELPFUL|BIG_DEFENSIVE", option = "group.defensive", size = 24, radius = 3, point = "CENTER", to = "CENTER", x = 0, y = 0,
			-- Left of the health number, above the bar.
			faceless = { size = 18, radius = 3, point = "TOPRIGHT", to = "TOPRIGHT", x = -48, y = -4 } },
		{ key = "shield", filter = "HELPFUL", spells = SHIELDS, option = "group.watch", size = 16, radius = 3, point = "TOPLEFT", to = "TOPRIGHT", x = 10, y = -34,
			faceless = { size = 16, radius = 3, point = "TOPLEFT", to = "TOPLEFT", x = 44, y = -42 } },
		{ key = "ward", filter = "HELPFUL", spells = WARDS, option = "group.watch", size = 16, radius = 3, point = "TOPLEFT", to = "TOPRIGHT", x = 30, y = -34,
			faceless = { size = 16, radius = 3, point = "TOPLEFT", to = "TOPLEFT", x = 64, y = -42 } },
	} },
	-- The defensive stands left of the debuff, where it hides the end of a long name and no health. The heals
	-- hang on the lower edge, because raid cards differ in height. Across from them the watched buffs, each always
	-- in the same place. The raid marker of the next card just fits between the two (HUD.GroupStates).
	raidHelp = { size = 12, radius = 2, count = 3, plain = true, leftwards = true, groups = { HOTS }, point = "TOPRIGHT", to = "BOTTOMRIGHT", x = -4, y = 10, slots = {
		{ key = "defensive", filter = "HELPFUL|BIG_DEFENSIVE", option = "group.defensive", size = 18, radius = 3, point = "TOPRIGHT", to = "TOPRIGHT", x = -24, y = -3 },
		{ key = "shield", filter = "HELPFUL", spells = SHIELDS, option = "group.watch", size = 12, radius = 2, point = "TOPLEFT", to = "BOTTOMLEFT", x = 4, y = 10 },
		{ key = "ward", filter = "HELPFUL", spells = WARDS, option = "group.watch", size = 12, radius = 2, point = "TOPLEFT", to = "BOTTOMLEFT", x = 18, y = 10 },
	} },
}

-- Who can heal, and heal over time. A group costs ten buttons for every card, so nobody else gets them.
local HEALERS = { PRIEST = true, DRUID = true, SHAMAN = true, PALADIN = true }

-- Whether raid cards show watched buffs now.
function HUD.Watches()
	return T.Settings.Get("group.watch") and HEALERS[select(2, UnitClass("player"))] or false
end

local skins, containers = {}, {}

-- ---------------------------------------------------------------------------
-- Sizes
-- ---------------------------------------------------------------------------

local function paintTile(tile)
	tile:SetVertexColor(T.Theme.Color("surfaceContainerHighest"))
end

-- How the kind is drawn now: the size of an icon, the gap and the number in a row, in pixels.
-- Whole icons, and what is left over goes into the gaps. The game puts each icon on a whole
-- pixel, so gaps differ by one at most and the last icon ends where the card ends.
local function measure(kind)
	local size, gap = dp(kind.size), dp(GAP)
	if not kind.across then
		return size, gap, kind.count
	end
	local wide = T.dpEven(kind.across)
	local count = floor((wide + gap) / (size + gap) + 0.5)
	size = floor((wide - (count - 1) * gap) / count)
	return size, (wide - count * size) / (count - 1), count
end

-- The height of a row, in pixels.
function HUD.AuraSize(kind)
	if kind.refresh then
		kind:refresh()
	end
	return (measure(kind))
end

-- How far rows of icons below a large card reach, in pixels. One row, unless rows says more.
function HUD.FirstRow(rows)
	rows = rows or 1
	return dp(-KINDS.large.y) + rows * measure(KINDS.large) + (rows - 1) * dp(GAP)
end

local function kindOf(container)
	local kind = container.kind
	return kind == KINDS.party and T.Settings.Get("group.stack") == "side" and KINDS.partyBelow or kind
end

-- T.dp is for sizes and never gives 0.
local function offset(n)
	return n < 0 and -dp(-n) or n > 0 and dp(n) or 0
end

-- Where a slot stands now, and on what.
local function slotOf(skin)
	local slot, card = skin.slot, skin.container.card
	if slot and slot.faceless then
		if card.ring and T.Settings.Get("group.portrait") then
			return slot, card.ring
		end
		return slot.faceless, card
	end
	return slot, card
end

local function sizeOf(skin)
	local slot = slotOf(skin)
	return slot and not slot.asRow and dp(slot.size or 1) or (measure(kindOf(skin.container)))
end

local function fitEdge(skin)
	local edge, card = skin.edge, skin.container.card
	edge:SetPoint("TOPLEFT", card, "TOPLEFT", -dp(PAST), dp(PAST))
	edge:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", dp(PAST), -dp(PAST))
	Media.Ring(edge.line, dp(skin.slot.edge) + dp(PAST), dp(EDGE))
	edge:SetShown(T.Settings.Get("group.dispel"))
end

local function fitSkin(skin)
	local slot, on = slotOf(skin)
	local kind = slot or kindOf(skin.container)
	local size = sizeOf(skin)
	skin:SetSize(size, size)
	if slot then
		-- Its button cannot be placed when it is made in a fight, but this can.
		skin:ClearAllPoints()
		skin:SetPoint(slot.point or "CENTER", on, slot.to or "CENTER", offset(slot.x or 0), offset(slot.y or 0))
	end
	if skin.edge then
		fitEdge(skin)
	end
	if not skin.tile then
		return
	end
	-- An icon that grew with its row keeps the same roundness.
	local radius = kind.across and size / 7 or dp(kind.radius)
	Media.Round(skin.tile, radius)
	paintTile(skin.tile)
	if skin.ring then
		Media.Ring(skin.ring, radius, dp(LINE))
	end
	if skin.mark then
		Media.Ring(skin.mark, radius, dp(LINE))
		skin.mark:SetVertexColor(T.Theme.Color(slot.ringRole))
	end
	if skin.count then
		Media.Text(skin.count, "labelSmall", "OUTLINE")
		-- A small icon has no room for both texts, so the number stands on its corner.
		local up = kind.lift and dp(kind.lift) or -1
		skin.count:SetPoint("TOPRIGHT", skin, "TOPRIGHT", up, up)
	end
	if skin.time then
		Media.Text(skin.time, "labelSmall", "OUTLINE")
	end
end

-- The button itself only matters to the mouse and as a place. Its size is protected.
local function fitButton(skin)
	local kind = kindOf(skin.container)
	local slot, on = slotOf(skin)
	local size = sizeOf(skin)
	skin.button:SetSize(size, size)
	if slot then
		skin.button:ClearAllPoints()
		skin.button:SetPoint(slot.point or "CENTER", on, slot.to or "CENTER", offset(slot.x or 0), offset(slot.y or 0))
	end
	if kind.cancel then
		-- The game's own click, so it works in combat too.
		skin.button:SetCancelAuraButtons("RightButtonUp")
	else
		skin.button:SetMouseClickEnabled(false)
	end
	if slot or kind.plain then
		-- It lies on the card, which has to stay under the pointer for macros with @mouseover.
		skin.button:SetMouseMotionEnabled(false)
	end
end

local function layout(kind)
	local size, gap = measure(kind)
	return { elementWidth = size, elementHeight = size, elementSpacing = gap, lineSpacing = dp(GAP) }
end

local function most(kind)
	return kind.max or select(3, measure(kind)) - (kind.spare and kind.spare() or 0)
end

local function fitContainer(container)
	local kind = kindOf(container)
	if kind == KINDS.large then
		container:SetShown(T.Settings.Get("frame.auras"))
	end
	container:SetPoint(kind.point or "TOPLEFT", container.card, kind.to or "TOPLEFT", offset(kind.x or 0), offset(kind.y or 0))
	if container.shows[1] then
		-- With room for the rounding of the gaps, but not for one more icon.
		local size, gap, count = measure(kind)
		container:SetFlowLayoutMaximumLineSize(count * (size + gap))
	end
end

local function filterOf(group)
	local without = group.without
	return without and T.Settings.Get(without[1]) and group.filter .. without[2] or group.filter
end

-- The IDs a group leaves out now, as the container wants them. nil for none: an empty table would make the game
-- look at every aura once more.
local function exceptOf(group)
	local except = group.except
	return except and T.Settings.Get(except[1]) and { excludeSpellIDs = except[2] } or nil
end

-- What the player turned off.
local function fitOptions(container)
	for _, group in ipairs(container.shows) do
		if group.option then
			container:SetAuraGroupEnabled(group.key, T.Settings.Get(group.option))
		end
		if group.without then
			container:SetAuraGroupFilterString(group.key, filterOf(group))
		end
		if group.except then
			container:SetAuraGroupCandidateFilters(group.key, exceptOf(group))
		end
		if group == BUFFS and container.brief ~= nil then
			container:SetAuraGroupEnabled(group.key, not container.brief)
		end
	end
	for _, slot in ipairs(container.slotted) do
		if slot.option then
			container:SetAuraSlotEnabled(slot.key, T.Settings.Get(slot.option))
		end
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
		fitOptions(container)
		local kind = kindOf(container)
		for _, group in ipairs(container.shows) do
			container:SetAuraGroupLayout(group.key, layout(kind))
			container:SetAuraGroupMaxFrameCount(group.key, most(kind))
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
-- slot: what kind.slots says about it, or nil for a button of a group.
local function build(button, container, harmful, slot)
	local skin = CreateFrame("Frame", nil, button)
	skin.button, skin.container, skin.slot = button, container, slot
	skin:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
	local icon, words
	if not (slot and slot.bare) then
		icon = skin:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints(skin)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		Media.ClipIcon(icon, skin)
		skin.tile = skin:CreateTexture(nil, "BACKGROUND")
		skin.tile:SetAllPoints(skin)
		-- The icon fades clockwise as its time runs out.
		skin.sweep = CreateFrame("Cooldown", nil, skin)
		skin.sweep:SetAllPoints(skin)
		skin.sweep:SetSwipeTexture(Media.IconShape, 0, 0, 0, 0.6)
		skin.sweep:SetReverse(true)
		skin.sweep:SetDrawEdge(false)
		skin.sweep:SetDrawBling(false)
		skin.sweep:SetHideCountdownNumbers(true)
		words = not container.kind.plain
	end
	if words or icon and harmful then
		local top = CreateFrame("Frame", nil, skin)
		top:SetAllPoints(skin)
		top:SetFrameLevel(skin.sweep:GetFrameLevel() + 1)
		if harmful then
			skin.ring = top:CreateTexture(nil, "ARTWORK", nil, 2)
			skin.ring:SetAllPoints(skin)
		end
		if slot and slot.ringRole then
			skin.mark = top:CreateTexture(nil, "ARTWORK", nil, 2)
			skin.mark:SetAllPoints(skin)
		end
		if words then
			skin.count = top:CreateFontString(nil, "OVERLAY")
		end
		if words and (not slot or slot.timed) then
			skin.time = top:CreateFontString(nil, "OVERLAY")
			skin.time:SetPoint("BOTTOM", skin, "BOTTOM", 0, 1)
		end
	end
	if slot and slot.edge then
		-- The game only colors what belongs to the button, but it may stand around the card. The
		-- frame is there to turn it off: whether the line itself shows is up to the game.
		skin.edge = CreateFrame("Frame", nil, skin)
		-- Below all icons, also those that reach over from the card beside it.
		skin.edge:SetFrameLevel(container.card:GetFrameLevel() + 1)
		skin.edge.line = skin.edge:CreateTexture(nil, "ARTWORK")
		skin.edge.line:SetAllPoints(skin.edge)
	end
	fitSkin(skin)
	skins[#skins + 1] = skin
	if InCombatLockdown() then
		fresh[#fresh + 1] = skin
		wait()
	else
		fitButton(skin)
	end

	if icon then
		button:SetIcon(icon)
		button:SetDurationCooldown(skin.sweep)
	end
	if skin.count then
		button:SetApplicationCount(skin.count, {})
	end
	if skin.time then
		button:SetDurationText(skin.time, {})
	end
	-- The game's own color for magic, poison and so on.
	local style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset
	if skin.ring then
		button:AddDispelTypeTexture(skin.ring, { style = style, showWhenHarmful = true, showWithoutDispelType = true })
	end
	if skin.edge then
		button:AddDispelTypeTexture(skin.edge.line, { style = style, showWhenHarmful = true, showWithoutDispelType = false })
	end
end

-- Without those the player's class can never fill.
local function usable(parts)
	local list, heals = {}, HEALERS[select(2, UnitClass("player"))]
	for _, part in ipairs(parts or {}) do
		if heals or part ~= HOTS and not part.spells then
			list[#list + 1] = part
		end
	end
	return list
end

local function create(card, unit, kind, name)
	local container = CreateFrame("AuraContainer", nil, card, "CustomAuraContainerTemplate")
	container.card, container.kind, container.shows = card, kind, usable(kind.groups)
	container.slotted = usable(kind.slots)
	if kind.refresh then
		kind:refresh()
	end
	container:SetFlowLayoutAnchorPoint(kind.leftwards and "TOPRIGHT" or "TOPLEFT")
	container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection[kind.leftwards and "Left" or "Right"], AnchorUtil.FlowDirection.Down)
	fitContainer(container)
	for _, group in ipairs(container.shows) do
		container:AddAuraGroup(group.key, filterOf(group), {
			maxFrameCount = most(kindOf(container)),
			initializeFrame = function(button)
				build(button, container, group.harmful)
			end,
			layout = layout(kindOf(container)),
			candidateFilters = exceptOf(group),
		})
	end
	if kind.enchants then
		for _, slot in pairs(AuraContainerItemEnchantmentSlot) do
			container:AddItemEnchantment(slot, {
				initializeFrame = function(button)
					build(button, container, false)
				end,
				hidePermanent = true,
			})
		end
		container:SetItemEnchantmentLayout(layout(kind))
	end
	-- Groups make ten buttons each, a slot only one. With 40 cards that matters.
	for _, slot in ipairs(container.slotted) do
		container:AddAuraSlot(slot.key, slot.filter, {
			candidateFilters = slot.spells and { includeSpellIDs = slot.spells } or nil,
			initializeFrame = function(button)
				build(button, container, slot.harmful, slot)
			end,
		})
	end
	fitOptions(container)
	container.follows = unit
	container:SetUnit(unit)
	-- It starts switched off.
	container:SetEnabled(true)
	containers[#containers + 1] = container
	card[name] = container
end

HUD.AuraGroups = { buffs = BUFFS, debuffs = DEBUFFS }

-- Adds the icons to a card. kind is large, party, raid or a table like those in KINDS. If the
-- game refuses, the card stays without them, and card.auras is nil.
function HUD.Auras(card, unit, kind)
	T.SafeCall(create, card, unit, KINDS[kind] or kind, "auras")
end

-- Heals over time and defensives, on a party or raid card: card.help, if the game does not refuse.
function HUD.Help(card, unit, kind)
	T.SafeCall(create, card, unit, KINDS[kind .. "Help"], "help")
end

-- A card in a group can stand for someone else at any time, and a name such as "target" can
-- mean someone else without the container noticing.
local function follow(container, unit)
	if container.follows ~= unit then
		container.follows = unit
		container:SetUnit(unit)
	else
		container:UpdateAllAuras()
	end
end

function HUD.UpdateAuras(card)
	if card.auras then
		follow(card.auras, card.unit)
	end
	if card.help then
		follow(card.help, card.unit)
	end
end

-- Whether a large card shows its debuffs only, which never fill more than one row.
function HUD.DebuffsOnly(card, only)
	local container = card.auras
	if container and (container.brief or false) ~= only then
		container.brief = only
		if locked() then
			everything = true
			wait()
		else
			fitOptions(container)
		end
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
			if skin.tile then
				paintTile(skin.tile)
			end
		end
	end
end)
