--[[-----------------------------------------------------------------------------
	Bosses of a dungeon or raid: a column of cards for boss1 to boss5. The game shows
	and hides them itself, in combat too. An empty place stays empty, so a card never
	jumps while the player reaches for it.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Values, Controls, dp, dpEven = T.HUD, T.Values, T.Controls, T.dp, T.dpEven
local ipairs, select = ipairs, select

local COUNT = 5
-- In dp, x and y from the middle of the screen to that of the column. It begins where the target
-- card does, above its castbar, right of the raid and left of the quest tracker.
local WIDTH, HEIGHT, GAP, X, Y = 216, 56, 8, 244, 120
-- How far the column reaches to the right, from the middle of the screen in dp.
HUD.BOSS = X + WIDTH / 2
-- The castbar covers the row of the power bar: from the upper edge of the card to it, how far it
-- reaches towards the portrait, and how far it stays from the other edge.
local CAST, OUT, EDGE = 29, 4, 8

-- Only what the player put on the boss. Two rows of two are as high as the card.
local DEBUFFS = {
	size = 26,
	radius = 4,
	count = 2,
	max = 4,
	groups = { { key = "debuffs", filter = "HARMFUL|PLAYER", harmful = true } },
	leftwards = true,
	point = "TOPRIGHT",
	to = "TOPLEFT",
	x = -8,
	y = 0,
}

-- A bar of nothing says nothing, and one below the castbar would shine through.
local function showPower(power)
	power:SetAlpha((power.none or power.card.Castbar:IsShown()) and 0 or 1)
end

local function castChanged(bar)
	showPower(bar.card.Power)
end

-- Whether it is the target can be hidden, so the answer goes to the line as it is.
local function updateMark(self)
	self.mark:SetAlphaFromBoolean(Values.IsTarget(self.unit), 1, 0)
end
HUD.UpdateBossMark = updateMark

-- What a boss card has besides the parts of other cards.
function HUD.BossParts(self, unit)
	self.mark = Controls.Outline(self, "primary", 16, 2, 2)
	self.mark:SetAlpha(0)
	self:RegisterEvent("PLAYER_TARGET_CHANGED", updateMark, true)

	local slot = CreateFrame("Frame", nil, self)
	slot:SetFrameLevel(self:GetFrameLevel() + 10)
	self.castSlot = slot
	HUD.PlateCast(self, slot, true)
	local bar = self.Castbar
	bar.card = self
	bar:HookScript("OnShow", castChanged)
	bar:HookScript("OnHide", castChanged)
	self.Power.card, self.Power.fit = self, showPower
	HUD.Auras(self, unit, DEBUFFS)
end

local function arrange(holder)
	local width, height, gap = dpEven(WIDTH), dpEven(HEIGHT), dpEven(GAP)
	for i, card in ipairs(holder.cards) do
		card:ClearAllPoints()
		card:SetSize(width, height)
		card:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, (1 - i) * (height + gap))
		card:arrange()
		local left = dp(card.form.far)
		if T.Settings.Get("frame.portrait") then
			left = select(2, HUD.FaceRoom(card, 0))
		end
		card.castSlot:SetPoint("TOPLEFT", card, "TOPLEFT", left - dp(OUT), 0)
		card.castSlot:SetPoint("BOTTOMRIGHT", card, "TOPRIGHT", -dp(EDGE), -dp(CAST))
	end
end

HUD.Part(function()
	if not T.Settings.Get("boss.on") then
		return
	end
	local holder = CreateFrame("Frame", nil, HUD.Root)
	holder.cards = {}
	T.oUF:SetActiveStyle("TonalUIBoss")
	for i = 1, COUNT do
		-- This also puts the game's own boss frames away.
		local card = T.oUF:Spawn("boss" .. i, "TonalUIBoss" .. i)
		card:SetParent(holder)
		holder.cards[i] = card
	end
	HUD.Movable(holder, {
		id = "boss",
		words = T.L["Bosses"],
		x = X,
		-- Rises with the target card.
		upwards = function()
			return Y + HUD.CardLift()
		end,
		radius = 16,
		inside = arrange,
		measure = function()
			local gap = dpEven(GAP)
			return dpEven(WIDTH), COUNT * (dpEven(HEIGHT) + gap) - gap
		end,
	})
	HUD.BossCards = holder
	-- After a reload in the middle of a fight they are there already.
	for _, card in ipairs(holder.cards) do
		card:UpdateAllElements("Spawn")
	end
end)
