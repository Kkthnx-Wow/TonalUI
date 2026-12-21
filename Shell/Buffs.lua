--[[-----------------------------------------------------------------------------
	The player's buffs and debuffs, left of the minimap. HUD/Auras.lua makes the icons. Debuffs
	that the game hides from addons are drawn by the game itself, in places that we give it.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Shell, Bars, L, dp = T.HUD, T.Shell, T.Bars, T.L, T.dp
local Get = T.Settings.Get
local max, ceil, ipairs, hooksecurefunc = math.max, math.ceil, ipairs, hooksecurefunc

-- GAP lies between two icons, as in HUD/Auras.lua. PRIVATE is how many hidden debuffs the game
-- shows at once. The others are how many icons there is room for.
local GAP, PRIVATE, BUFFS, DEBUFFS = 4, 6, 32, 16

local function refresh(kind)
	kind.size, kind.count = Get("buffs.size"), Get("buffs.row")
	-- As round as the icons on the cards.
	kind.radius = kind.size / 7
end

local function kind(group, most, cancel)
	return { max = most, groups = { group }, leftwards = true, cancel = cancel, enchants = cancel, refresh = refresh, point = "TOPRIGHT", to = "TOPRIGHT", x = 0, y = 0 }
end

local buffs, debuffs
local slots = {}

-- ---------------------------------------------------------------------------
-- Places
-- ---------------------------------------------------------------------------

local function step()
	return dp(Get("buffs.size")) + dp(GAP)
end

local function rows(most)
	return ceil(most / Get("buffs.row"))
end

local function wide()
	return Get("buffs.row") * step() - dp(GAP)
end

local function measureBuffs()
	return wide(), rows(BUFFS) * step() - dp(GAP)
end

-- The last row is for the hidden ones.
local function measureDebuffs()
	return wide(), (rows(DEBUFFS) + 1) * step() - dp(GAP)
end

-- Level with the upper edge of the minimap, in pixels from the top.
local function top()
	return Shell.Top() + dp(Shell.MARGIN)
end

local function below()
	return top() + select(2, measureBuffs()) + dp(Shell.MARGIN)
end

-- Beside the minimap, and beside the upright bars where those reach as high.
local function inwards()
	local _, factor = T.Size.Screen()
	local low = HUD.Root:GetHeight() - below() - select(2, measureDebuffs())
	return -(max((Shell.MapReach()), Bars.Side(low)) + dp(Shell.MARGIN)) / factor
end

local function fromTop(pixels)
	return function()
		local _, factor = T.Size.Screen()
		return -pixels() / factor
	end
end

-- ---------------------------------------------------------------------------
-- Debuffs that the game hides
-- ---------------------------------------------------------------------------

local function middle(frame)
	return { point = "CENTER", relativeTo = frame, relativePoint = "CENTER", offsetX = 0, offsetY = 0 }
end

-- The game keeps the size an anchor was made with, so a new size needs a new anchor.
local function fitSlots(holder)
	local size = dp(Get("buffs.size"))
	for i, slot in ipairs(slots) do
		slot:SetSize(size, size)
		slot:ClearAllPoints()
		slot:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -(i - 1) * step(), 0)
		if slot.anchor then
			C_UnitAuras.RemovePrivateAuraAnchor(slot.anchor)
		end
		local time = middle(slot)
		time.point, time.relativePoint = "BOTTOM", "BOTTOM"
		slot.anchor = C_UnitAuras.AddPrivateAuraAnchor({
			unitToken = "player",
			auraIndex = i,
			parent = slot,
			showCooldownFrame = false,
			showCooldownEdge = false,
			showCountdownNumbers = false,
			showDispelIcon = true,
			isContainer = false,
			iconInfo = { iconAnchor = middle(slot), iconWidth = size, iconHeight = size },
			durationAnchor = time,
		})
	end
end

local function addSlots(holder)
	for i = 1, PRIVATE do
		slots[i] = CreateFrame("Frame", nil, holder)
	end
end

-- ---------------------------------------------------------------------------
-- The game's own
-- ---------------------------------------------------------------------------

-- Only hidden. The game reads its own fields in them, and those must stay untouched.
local function putAway(frame)
	local function hide()
		if frame:IsShown() then
			frame:Hide()
		end
	end
	hooksecurefunc(frame, "Show", hide)
	hooksecurefunc(frame, "SetShown", hide)
	hide()
end

-- ---------------------------------------------------------------------------

local function holder(name, id, words, measure, y)
	local frame = CreateFrame("Frame", name, HUD.Root)
	HUD.Movable(frame, { id = id, words = words, point = "TOPRIGHT", x = 0, y = 0, inwards = inwards, upwards = fromTop(y), measure = measure, radius = 4 })
	return frame
end

local function place()
	buffs.mover.update()
	debuffs.mover.update()
end

HUD.Part(function()
	-- With a controller the game steers its own buffs.
	if not Get("buffs.on") or InputUtil.IsGamepadUIEnabled() then
		return
	end
	buffs = holder("TonalUIBuffs", "buffs", L["Buffs"], measureBuffs, top)
	HUD.Auras(buffs, "player", kind(HUD.AuraGroups.buffs, BUFFS, true))
	debuffs = holder("TonalUIDebuffs", "debuffs", L["Debuffs"], measureDebuffs, below)
	HUD.Auras(debuffs, "player", kind(HUD.AuraGroups.debuffs, DEBUFFS))
	if not buffs.auras or not debuffs.auras then
		-- The game refused, so its own stay, and the same debuffs must not show twice.
		for _, frame in ipairs({ buffs, debuffs }) do
			frame:Hide()
			frame.mover.off = function()
				return true
			end
		end
		return
	end
	Shell.TurnOn("buffs")
	addSlots(debuffs)
	HUD.Bind(debuffs, fitSlots)
	putAway(_G.BuffFrame)
	putAway(_G.DebuffFrame)
	T.Listen("PlacesChanged", function()
		HUD.WhenSafe(place)
	end)
end)
