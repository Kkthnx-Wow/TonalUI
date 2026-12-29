--[[-----------------------------------------------------------------------------
	Unit frames as cards: portrait, level, name, health and power. oUF makes the
	protected button and follows the unit, everything drawn is made here.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Values, Controls, Theme, Media, dp = T.HUD, T.Values, T.Controls, T.Theme, T.Media, T.dp
local UnitExists = UnitExists
local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min
local issecretvalue = issecretvalue
local Get = T.Settings.Get

local L = T.L
local RING = 2

-- Where things sit on a card, in dp. pad, face, gap and far go from the portrait's side to the
-- other, the rest is the distance from the upper edge.
-- mana: that of a druid in a form, below the other two.
local LARGE = { pad = 12, face = 48, gap = 12, far = 12, name = 9, text = 11, health = 32, power = 50, mana = 60 }
local PARTY = { pad = 8, face = 36, gap = 10, far = 12, name = 6, text = 7, health = 26, power = 38 }
-- A little higher than a party card, because the castbar of a boss covers its lower half.
local BOSS = { pad = 8, face = 36, gap = 10, far = 12, name = 5, text = 6, health = 22, power = 38 }
-- AWAY: a member of your group who is too far to heal. Fainter than FADED, for in a raid it has to be seen at a glance.
local FADED, AWAY = 0.6, 0.45
-- The corners of the large and party cards, of the small ones, and of those of a raid.
local LARGE_RADIUS, SMALL, RAID = 16, 12, 8

-- small: only a name and health. x and y: from the middle of
-- the screen to the middle of the card.
local CARDS = {
	{ unit = "player", name = "TonalUIPlayer", words = L["Player"], x = -268, y = -136 },
	{ unit = "target", name = "TonalUITarget", words = L["Target"], x = 268, y = -136, mirrored = true },
	{ unit = "targettarget", name = "TonalUITargetTarget", words = L["Target of target"], x = 474, y = -122, small = true },
	{ unit = "pet", name = "TonalUIPet", words = L["Pet"], x = -490, y = -134, small = true },
	{ unit = "focus", name = "TonalUIFocus", words = L["Focus"], x = -268, y = 24 },
}

-- ---------------------------------------------------------------------------
-- Keeping up with the unit
-- ---------------------------------------------------------------------------

local cards = {}

local function updateName(self)
	if self.compact then
		Values.FirstName(self.nameText, self.unit)
	else
		Values.Name(self.nameText, self.unit)
	end
end

-- Where the name ends: at the number, or at the sign for a missing buff. A raid card has no number beside it.
function HUD.EndName(self)
	local sign = self.missing
	if self.compact then
		self.nameText:SetPoint("RIGHT", self, "RIGHT", -dp(sign and sign:IsShown() and sign.room or HUD.CORNER), 0)
	elseif sign and sign:IsShown() then
		self.nameText:SetPoint("RIGHT", sign, "LEFT", -dp(4), 0)
	else
		self.nameText:SetPoint("RIGHT", self.healthText, "LEFT", -dp(8), 0)
	end
end

-- Offline and too far away do not add up.
local function updateFade(self)
	if self.missing then
		HUD.WatchSight(self)
	end
	if not UnitIsConnected(self.unit) then
		self:SetAlpha(FADED)
	elseif self.grouped and Get("group.fade") then
		self:SetAlpha(Values.RangeAlpha(self.unit, AWAY))
	else
		self:SetAlpha(1)
	end
end

local function updateLevel(self)
	Values.Level(self.levelText, self.unit)
end

local function levelUp(self, _, level)
	self.levelText:SetText(level)
end

local function updateLife(self)
	self.Health:ForceUpdate()
end

local function updateHealth(health, unit, current)
	local self = health.__owner
	local state = Values.State(unit)
	health:SetEmpty(state ~= nil)
	if state then
		health:SetValue(0, health.smoothing)
		health:ShowLow(nil)
	else
		health:ShowLow(unit)
	end
	if self.compact then
		-- The word takes the place of the bars.
		self.healthText:SetText(state)
		health:SetAlpha(state and 0 or 1)
		self.Power:SetAlpha(state and 0 or 1)
	elseif not self.healthText then
		-- Small cards have no room for it.
	elseif state then
		self.healthText:SetText(state)
	elseif self.grouped and Values.Away(unit) then
		self.healthText:SetText(L["Away"])
	else
		Values.Health(self.healthText, unit, current, Get(self.healthKey))
	end
	-- Range has its own event and a full update ends in afterAll: here only going offline or
	-- coming back counts, not every hit.
	local online = state == nil or UnitIsConnected(unit)
	if online ~= self.online then
		self.online = online
		updateFade(self)
	end
end

local function updatePower(power, unit, current, _, most)
	-- A creature without mana has a bar of nothing, which would look full. The game hides the
	-- most it can have, but it only shows the current amount when there is no such power.
	local none = not issecretvalue(current) and current == 0 and (issecretvalue(most) or most == 0)
	none = none or not UnitIsConnected(unit)
	power.none = none
	power:SetEmpty(none)
	if none then
		power:SetMinMaxValues(0, 1)
		power:SetValue(0, power.smoothing)
		power:ShowNone(nil)
	else
		power:ShowNone(unit, power.__owner.compact and Enum.PowerType.Mana or nil)
	end
	local label = power.__owner.powerText
	if label then
		if none then
			label:SetText("")
		else
			Values.Power(label, current)
		end
	end
	if power.fit then
		power:fit()
	end
end

local function colorHealth(self, event, unit)
	if unit == self.unit and not HUD.ONLY_HEALTH[event] then
		local r, g, b = Values.Color(unit)
		self.Health:SetLook(r, g, b)
		if self.ring then
			self.ring:SetVertexColor(r, g, b)
			HUD.PaintClass(self, r, g, b)
		end
	end
end

local function colorPower(self, _, unit)
	if unit ~= self.unit then
		return
	elseif self.compact then
		self.Power:SetLook(Values.ManaColor())
	else
		self.Power:SetLook(Values.PowerColor(unit))
	end
end

-- A full update means a new unit, or a first look at it. Gliding there from the values of
-- the last one would be a lie.
local function setGlide(self, glide)
	self.Health:SetGlide(glide)
	if self.Power then
		self.Power:SetGlide(glide)
	end
end

local function beforeAll(self)
	if self.compact then
		HUD.FitMana(self)
	end
	setGlide(self, false)
	-- oUF keeps "Interrupted" on the screen for a moment, which is about the last unit.
	if self.Castbar and self.unit ~= "player" then
		self.Castbar:Hide()
	end
end

local function afterAll(self)
	updateName(self)
	if self.levelText then
		updateLevel(self)
	end
	HUD.UpdateStates(self)
	if self.ring then
		HUD.UpdateClass(self)
	end
	if self.mood then
		HUD.UpdateMood(self)
	end
	HUD.UpdateAuras(self)
	if self.mark then
		HUD.UpdateBossMark(self)
	end
	updateFade(self)
	setGlide(self, true)
end

-- The game resets the part of the picture that is shown with every new face.
local function cropFace(face)
	face:SetTexCoord(0.15, 0.85, 0.15, 0.85)
end

local function repaint(self)
	if self.unit and UnitExists(self.unit) then
		colorHealth(self, nil, self.unit)
		if self.Power then
			colorPower(self, nil, self.unit)
		end
	end
end

-- The class of a player can arrive as late as the name (CompactUnitFrame_OnEvent says the same).
local function onName(self)
	updateName(self)
	colorHealth(self, nil, self.unit)
end

-- ---------------------------------------------------------------------------
-- The mouse
-- ---------------------------------------------------------------------------

local function onEnter(self)
	self.hover:To(0.08)
	if self.unit and UnitExists(self.unit) then
		UnitFrame_OnEnter(self)
	end
end

local function onLeave(self)
	self.hover:To(0)
	UnitFrame_OnLeave(self)
end

-- ---------------------------------------------------------------------------
-- Drawing
-- ---------------------------------------------------------------------------

-- For a castbar: from the edge of a large card to an icon under the middle of the portrait, and
-- to what stands beside the portrait.
function HUD.FaceRoom(card, icon)
	local form = card.form
	local pad, face = dp(form.pad), T.dpEven(form.face)
	return pad + (face - icon) / 2, pad + face + dp(form.gap)
end

-- The button is protected and waits for the end of combat, so what is inside waits with it.
local function arrange(self)
	local form = self.form
	local pad, edge, face, ring = dp(form.pad), dp(form.far), T.dpEven(form.face), dp(RING)
	local near, far = self.mirrored and "RIGHT" or "LEFT", self.mirrored and "LEFT" or "RIGHT"
	local out = self.mirrored and -1 or 1
	local beside = pad + face + dp(form.gap)

	local faced = Get(self.grouped and "group.portrait" or "frame.portrait")
	self.ring:ClearAllPoints()
	self.ring:SetAlpha(faced and 1 or 0)
	self.Portrait:SetAlpha(faced and 1 or 0)
	if faced then
		self.ring:SetSize(face, face)
		Media.Disc(self.ring, face)
		self.ring:SetPoint(near, self, near, out * pad, 0)
	else
		-- The signs hang on the ring, so it stays as a place for them on the upper edge.
		beside = edge
		self.ring:SetSize(dp(60), dp(28))
		self.ring:SetPoint("TOP" .. near, self, "TOP" .. near, out * pad, dp(8))
	end
	self.Portrait:SetSize(face - 2 * ring, face - 2 * ring)
	if self.faceMask then
		Media.Disc(self.faceMask, face - 2 * ring)
	end
	Media.Disc(self.classDisc, face - 2 * ring)
	self.Portrait:SetPoint("CENTER", self.ring, "CENTER", 0, 0)
	if self.chip then
		self.chip:SetSize(dp(24), 2 * dp(8))
		self.chip:ClearAllPoints()
		if faced then
			self.chip:SetPoint("BOTTOMRIGHT", self.ring, "BOTTOMRIGHT", dp(5), -dp(2))
		else
			self.chip:SetPoint("TOPLEFT", self, "TOPLEFT", edge, -dp(form.name + 1))
		end
	end

	self.nameText:ClearAllPoints()
	self.healthText:ClearAllPoints()
	local left, right = self.mirrored and edge or beside, self.mirrored and beside or edge
	self.healthText:SetPoint("TOPRIGHT", self, "TOPRIGHT", -right, -dp(form.text))
	HUD.PlaceName(self, left + (self.chip and not faced and dp(30) or 0), -dp(form.name))
	HUD.EndName(self)
	for _, bar in ipairs({ self.Health, self.Power, self.Mana }) do
		bar:ClearAllPoints()
		bar:SetPoint("TOP" .. near, self, "TOP" .. near, out * beside, -dp(form[bar.row]))
		bar:SetPoint("TOP" .. far, self, "TOP" .. far, -out * edge, -dp(form[bar.row]))
	end
	if self.powerText then
		local shown = Get("frame.power")
		self.powerText:SetShown(shown)
		if shown then
			self.powerText:SetPoint("RIGHT", self, "TOPRIGHT", -right, -dp(form.power + 3))
			self.Power:SetPoint("TOPRIGHT", self, "TOPRIGHT", -right - dp(38), -dp(form.power))
			if self.Mana then
				self.Mana:SetPoint("TOPRIGHT", self, "TOPRIGHT", -right - dp(38), -dp(form.mana))
			end
		end
	end
	HUD.UpdateClass(self)
	if self.notice then
		HUD.MakeRoom(self)
	end
end

local function circle(mask)
	Media.Disc(mask, 64)
end

local function arrangeSmall(self)
	local pad = dp(12)
	self.nameText:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -dp(7))
	if self.mood then
		self.mood:SetPoint("TOPRIGHT", self, "TOPRIGHT", -pad, -dp(6))
		self.nameText:SetPoint("RIGHT", self.mood, "LEFT", -dp(4), 0)
	else
		self.nameText:SetPoint("RIGHT", self, "RIGHT", -pad, 0)
	end
	self.Health:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -dp(26))
	self.Health:SetPoint("TOPRIGHT", self, "TOPRIGHT", -pad, -dp(26))
end

-- The card of one raid member. LEAST: its smallest height, which leaves the name 6 above it and the bar 8
-- below. A higher card has a quarter of the rest above the name and half of it between the two. With a
-- line of mana the bar gives way by 3, and the line stands 2 below it, or higher where rounding would take it
-- into the line for your target. All in dp.
local LEAST, UP, DOWN = 40, 6, 24
local function arrangeCompact(self)
	local pad, more = dp(8), max(0, floor((self:GetHeight() - T.dpEven(LEAST)) / dp(100) * 100 + 0.5))
	local down = DOWN + more * 0.75 - (self.mana and 3 or 0)
	HUD.PlaceName(self, pad, -dp(UP + more / 4))
	HUD.EndName(self)
	self.Health:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -dp(down))
	self.Health:SetPoint("TOPRIGHT", self, "TOPRIGHT", -pad, -dp(down))
	local mana = min(dp(down + 10), self:GetHeight() - HUD.ChosenRoom() - self.Power:GetHeight())
	self.Power:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -mana)
	self.Power:SetPoint("TOPRIGHT", self, "TOPRIGHT", -pad, -mana)
	-- The word in place of the bars stands clear of the row of signs, also where the bar is lower.
	self.healthText:SetPoint("LEFT", self.Health, "LEFT", 0, self.mana and 0 or dp(3))
	if self.notice then
		HUD.MakeRoom(self)
	end
end

-- What every card has.
local function base(self, radius, style, thick)
	cards[#cards + 1] = self
	HUD.Backdrop(self, radius)
	local glow = Controls.Shape(self, "onSurface", radius, "BORDER")
	glow:SetAlpha(0)
	self.hover = T.Tween.New("state", 0, function(value)
		glow:SetAlpha(value)
	end)
	self.nameText = Controls.Label(self, style, "onSurface")
	self.nameText:SetWordWrap(false)

	local health = T.Bar.New(self, thick, "nightDanger")
	health.colorTapping, health.colorReaction = true, true
	health.UpdateColor, health.PostUpdate = colorHealth, updateHealth
	self.Health = health

	self.PreUpdate, self.PostUpdate = beforeAll, afterAll
	self:RegisterForClicks("AnyUp")
	self:SetScript("OnEnter", onEnter)
	self:SetScript("OnLeave", onLeave)
end

local function buildSmall(self, unit)
	base(self, SMALL, "labelMedium", 8)
	if unit == "pet" then
		HUD.Mood(self)
	end
	self:RegisterEvent("UNIT_NAME_UPDATE", onName)
end

-- The portrait in a ring of the unit's color.
local function addFace(self)
	self.ring = self:CreateTexture(nil, "ARTWORK", nil, 1)
	self.ring:SetTexture(Media.Circle)
	local face = self:CreateTexture(nil, "ARTWORK", nil, 2)
	local mask = Media.Clip(face, self)
	if mask then
		mask:ClearAllPoints()
		mask:SetAllPoints(face)
		circle(mask)
		self.faceMask = mask
		face.PostUpdate = cropFace
	end
	self.Portrait = face
	HUD.ClassIcon(self)
end

local function addHealthText(self, style)
	self.healthText = Controls.Label(self, style, "onSurfaceVariant")
	self.healthText:SetJustifyH("RIGHT")
end

local function addPower(self, thick)
	self.Health.row = "health"
	local power = T.Bar.New(self, thick)
	power.row = "power"
	power.UpdateColor, power.PostUpdate = colorPower, updatePower
	-- Makes its picture now, and not with the first unit, which may come in a fight.
	power:ShowNone(nil)
	self.Power = power
end

local function buildLarge(self, unit)
	self.form, self.healthKey = LARGE, unit == "player" and "frame.health" or "frame.healthTarget"
	base(self, LARGE_RADIUS, "titleSmall", 12)
	addFace(self)
	self.chip = CreateFrame("Frame", nil, self)
	Controls.Shape(self.chip, "secondaryContainer", 8)
	self.levelText = Controls.Label(self.chip, "labelSmall", "onSecondaryContainer")
	self.levelText:SetPoint("CENTER")

	addHealthText(self, "labelMedium")
	self.Health:AddHeal()
	addPower(self, 6)
	self.powerText = Controls.Label(self, "labelSmall", "onSurfaceVariant")
	self.powerText:SetJustifyH("RIGHT")

	self:RegisterEvent("UNIT_NAME_UPDATE", onName)
	self:RegisterEvent("UNIT_LEVEL", updateLevel)
	HUD.States(self, unit, LARGE_RADIUS)
	if Get("cast." .. unit) then
		HUD.Castbar(self, unit)
	end
	if unit == "player" then
		self:RegisterEvent("PLAYER_LEVEL_UP", levelUp, true)
		self:RegisterEvent("PLAYER_DEAD", updateLife, true)
		self:RegisterEvent("PLAYER_ALIVE", updateLife, true)
		self:RegisterEvent("PLAYER_UNGHOST", updateLife, true)
	else
		HUD.Auras(self, unit, "large")
	end
end

-- What party and raid cards share. Who they stand for can change at any time.
local function joinGroup(self, unit, kind, radius, place)
	self.grouped, self.arrange = true, place
	self.Health:AddHeal()
	HUD.GroupStates(self, radius)
	HUD.Auras(self, unit, kind)
	HUD.Help(self, unit, kind)
	self:RegisterEvent("UNIT_NAME_UPDATE", onName)
	self:RegisterEvent("UNIT_IN_RANGE_UPDATE", updateFade)
	self:RegisterEvent("UNIT_FLAGS", updateLife)
	self:RegisterEvent("PARTY_MEMBER_ENABLE", updateLife)
	self:RegisterEvent("PARTY_MEMBER_DISABLE", updateLife)
	if not self.compact then
		-- For the word "Away". A raid card has no number whose place it could take. The event names a unit, but
		-- comes seldom, and whether it can be asked for by unit is not known.
		self:RegisterEvent("PLAYER_FLAGS_CHANGED", updateLife, true)
	end
	Theme.Bind(self, repaint)
end

local function buildParty(self, unit)
	self.form, self.healthKey = PARTY, "group.health"
	base(self, LARGE_RADIUS, "labelMedium", 8)
	addFace(self)
	addHealthText(self, "labelSmall")
	addPower(self, 4)
	joinGroup(self, unit, "party", LARGE_RADIUS, arrange)
end

-- Whether a raid card has a line of mana. It follows its unit, so it is decided with every full update.
-- Nothing in it is protected, so that works in a fight too.
function HUD.FitMana(self)
	local shown = Values.ShowsMana(self.unit, Get("raid.power"))
	if shown ~= self.mana then
		self.mana = shown
		-- Without the line its events stay away too.
		if shown then
			self:EnableElement("Power")
		else
			self:DisableElement("Power")
		end
		arrangeCompact(self)
	end
end

local function refitMana(self)
	local before = self.mana
	HUD.FitMana(self)
	if self.mana and not before then
		self.Power:ForceUpdate()
	end
end

-- A healer in a form has mana too, and that is what counts here.
local function onlyMana()
	return Enum.PowerType.Mana, 0
end

local function buildRaid(self, unit)
	self.compact, self.mana = true, true
	base(self, RAID, "labelSmall", 8)
	addHealthText(self, "labelSmall")
	addPower(self, 4)
	self.Power.displayAltPower, self.Power.GetDisplayPower = true, onlyMana
	self:RegisterEvent("UNIT_DISPLAYPOWER", refitMana)
	-- The class comes as late as the name (onName).
	self:RegisterEvent("UNIT_NAME_UPDATE", refitMana)
	self:RegisterEvent("PLAYER_ROLES_ASSIGNED", refitMana, true)
	joinGroup(self, unit, "raid", RAID, arrangeCompact)
end

local function buildBoss(self, unit)
	self.form, self.healthKey, self.arrange = BOSS, "frame.healthTarget", arrange
	base(self, LARGE_RADIUS, "labelMedium", 8)
	addFace(self)
	addHealthText(self, "labelSmall")
	addPower(self, 4)
	self:RegisterEvent("UNIT_NAME_UPDATE", onName)
	HUD.States(self, unit, LARGE_RADIUS, true)
	HUD.BossParts(self, unit)
	Theme.Bind(self, repaint)
end

local frames = {}
HUD.Frames = frames

local function sizeOf(card)
	return card.small and 132 or HUD.CARD, card.small and 44 or 72
end

-- With a large UI or a large chat, the cards on the left would lie on the chat. Then all of them
-- move up together, in dp. HIGHEST: further than that they would stand before the character. With a
-- controller the chat itself stands higher, and at 1080 pixels and the largest size that takes 113.
local ROOM, HIGHEST, PAD_HIGHEST = 8, 96, 116
-- Higher than this the cards go aside before they rise, and so far the focus card can follow before its
-- castbar lies below the raid. In dp.
local CROWDED, BELOW_RAID = 40, 20
-- lifted: how far the cards stand above their places, in dp. aside: how far from the middle. room: what
-- the combo points take above the player's card.
local lifted, aside, room = 0, 0, 0

-- Where a card stands without a lift, in pixels, if that is for us to say.
local function home(card, out)
	if not frames[card.unit] or card.y >= 0 or T.Settings.Position(card.unit) then
		return
	end
	local across, down = HUD.Root:GetSize()
	local width, height = sizeOf(card)
	width, height = T.dpEven(width), T.dpEven(height)
	local x = card.x < 0 and -dp(-card.x + out) or dp(card.x + out)
	return (across - width) / 2 + x, (down - height) / 2 - dp(-card.y), width, height
end

local function highest()
	return T.Pad.On() and PAD_HIGHEST or HIGHEST
end

local function percent(pixels)
	return ceil(pixels / dp(100) * 100)
end

-- For the chat, out dp further from the middle than usual.
local function overChat(out)
	local chat = _G.TonalUIChat
	if not (chat and chat.mover) then
		return 0
	end
	local left, low, wide, high = HUD.Rect(chat.mover)
	local need = 0
	for _, card in ipairs(CARDS) do
		local x, y, width, height = home(card, out)
		if x and card.x < 0 and x < left + wide and x + width > left and y < low + high and y + height > low then
			need = max(need, low + high - y)
		end
	end
	return need > 0 and percent(need) + ROOM or 0
end

-- What has to stay clear of the controller buttons: a card without a lift, and at the target also the
-- first row of auras below it.
local function reach(card, out)
	local x, y, width, height = home(card, out)
	if x then
		return x, card.unit == "target" and y - HUD.FirstRow() or y, x + width, y + height
	end
end

-- For the controller buttons. least: how far the cards rise anyway.
local function overPad(areas, out, least)
	local rise = dp(least)
	-- Raised for one card, another one can come to lie on something.
	for _ = 1, #CARDS do
		for _, card in ipairs(CARDS) do
			local left, bottom, right, top = reach(card, out)
			if left then
				rise = T.Pad.Rise(areas, left, bottom, right, top, rise)
			end
		end
	end
	return max(least, percent(rise))
end

-- The ways aside: past which edges of the buttons the cards could go, as steps from the middle in dp.
local function waysAside(areas)
	local across, ways, free = HUD.Root:GetSize(), {}, nil
	for _, card in ipairs(CARDS) do
		local left, _, right = reach(card, 0)
		if left then
			for _, area in ipairs(areas) do
				if left < area[3] + dp(ROOM) and right > area[1] - dp(ROOM) then
					ways[#ways + 1] = percent(card.x < 0 and right + dp(ROOM) - area[1] or area[3] + dp(ROOM) - left)
				end
			end
			-- The outer cards stay on the screen.
			free = min(free or across, left - dp(ROOM), across - right - dp(ROOM))
		end
	end
	return ways, floor((free or 0) / dp(100) * 100)
end

-- Up is the first way out. Where that is too far, the cards leave the middle to LB and RB, because
-- the character and the raid stand above. A step aside counts half as much as one up.
local function measure()
	local up, areas, most = overChat(0), T.Pad.Areas(), highest()
	-- What does not get clear of the chat stays where it is.
	up = up <= most and up or 0
	if #areas == 0 then
		return up, 0
	end
	-- A raised castbar stands between the two cards, as far from them as cards from each other.
	local least = T.Pad.Top() > 0 and ROOM / 2 or 0
	local out = least
	local best = overPad(areas, out, overChat(out))
	if best > CROWDED then
		local ways, free = waysAside(areas)
		for _, way in ipairs(ways) do
			local rise = way > least and way <= free and overPad(areas, way, overChat(way))
			if rise and rise <= most and rise + way / 2 < best + out / 2 then
				best, out = rise, way
			end
		end
	end
	return min(best, most), out
end

function HUD.CardLift()
	return lifted
end

-- How far the cards rise for the controller buttons and the chat, in dp. For the tests.
function T.Pad.Lift()
	return T.Pad.On() and lifted or 0
end

-- The focus card stands between the player's card and the raid. It follows until its castbar reaches the
-- raid, which leaves room for two rows of its auras as far as CROWDED. Above that one row keeps its room,
-- and the buffs of the focus go, see fitRows.
-- Combo points stand between those auras and the player's card. FREE: what two rows leave of that gap.
local FREE, ROW = 18, 32
local function focusLift()
	local need = lifted + room
	return max(min(max(lifted, need - FREE), BELOW_RAID), need - FREE - ROW)
end

-- What the card of the focus takes with its castbar: left, bottom, right and top in pixels, or nil.
function HUD.FocusSpace()
	local focus = frames.focus
	if focus then
		local left, bottom, width, height = HUD.Rect(focus.mover)
		return left, bottom, left + width, bottom + height + (focus.Castbar and HUD.CastRoom() or 0)
	end
end

-- Whether what reaches so far lies on a part, or up to above pixels over it. Two pixels are for the rounding.
local function covers(left, low, right, high, mover, above)
	local x, y, width, height = HUD.Rect(mover)
	return left < x + width and right > x and low < y + height + above - 2 and high > y
end

-- The focus card shows buffs and debuffs in up to two rows. Where the second would lie on the player's
-- card or on the combo points, wherever the player put them, only the debuffs stay.
local function fitRows()
	local focus, player = frames.focus, frames.player
	if not (focus and player) then
		return
	end
	local left, bottom, width = HUD.Rect(focus.mover)
	local low, right = bottom - HUD.FirstRow(2), left + width
	local combo = player.combo and player.combo.mover
	HUD.DebuffsOnly(focus, covers(left, low, right, bottom, player.mover, dp(HUD.ComboRoom()))
		or combo ~= nil and HUD.IsUsed(combo) and covers(left, low, right, bottom, combo, 0))
end

local function relift()
	local now, out = measure()
	local player = frames.player
	-- The points only stand below the focus while the player's card does.
	local above = player and not T.Settings.Position("player") and HUD.ComboRoom() or 0
	if now ~= lifted or out ~= aside or above ~= room then
		lifted, aside, room = now, out, above
		for _, card in ipairs(CARDS) do
			if frames[card.unit] then
				frames[card.unit].mover.update()
			end
		end
		if HUD.PartyCards then
			HUD.PartyCards.mover.update()
		end
		if HUD.BossCards then
			HUD.BossCards.mover.update()
		end
	end
	-- A row of combo points on its own keeps clear of all these, and of the castbar, which may have moved too.
	local combo = player and player.combo and player.combo.mover
	if combo and HUD.IsUsed(combo) then
		combo.update()
	end
	fitRows()
	HUD.FitRaid()
end

local function checkLift()
	HUD.WhenSafe(relift)
end

local function spawn(card)
	T.oUF:SetActiveStyle(card.small and "TonalUISmall" or "TonalUI")
	local frame = T.oUF:Spawn(card.unit, card.name)
	local width, height = sizeOf(card)
	frame.mirrored = card.mirrored
	if frame.Castbar and card.unit ~= "player" then
		HUD.ArrangeCast(frame)
	end
	frame:SetParent(HUD.Root)
	HUD.Movable(frame, {
		id = card.unit,
		words = card.words,
		inwards = function()
			return card.x < 0 and card.x - aside or card.x + aside
		end,
		upwards = function()
			return card.y + (card.unit == "focus" and focusLift() or lifted)
		end,
		width = width,
		height = height,
		radius = card.small and SMALL or LARGE_RADIUS,
		inside = card.small and arrangeSmall or arrange,
	})
	Theme.Bind(frame, repaint)
	-- oUF fills its frames when the world loads, which is over if the HUD waited for combat.
	frame:UpdateAllElements("Spawn")
	frames[card.unit] = frame
end

HUD.Part(function()
	T.oUF:RegisterStyle("TonalUI", buildLarge)
	T.oUF:RegisterStyle("TonalUISmall", buildSmall)
	T.oUF:RegisterStyle("TonalUIParty", buildParty)
	T.oUF:RegisterStyle("TonalUIRaid", buildRaid)
	T.oUF:RegisterStyle("TonalUIBoss", buildBoss)
	for _, card in ipairs(CARDS) do
		-- The game shows its own target of target with its target frame.
		if Get("frame." .. card.unit) and (card.unit ~= "targettarget" or Get("frame.target")) then
			spawn(card)
		end
	end
	-- The chat is built after the cards.
	C_Timer.After(0, checkLift)
	for _, message in ipairs({ "HudChanged", "PlacesChanged", "SizeChanged" }) do
		T.Listen(message, checkLift)
	end
	T.Pad.OnMoved(checkLift)
	if not frames.targettarget then
		return
	end

	-- The game sends no events for the target's target, and oUF looks at it twice a second.
	-- This catches the moments that matter.
	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("PLAYER_TARGET_CHANGED")
	watcher:RegisterUnitEvent("UNIT_TARGET", "target")
	watcher:SetScript("OnEvent", function(_, event)
		frames.targettarget:UpdateAllElements(event)
	end)
end)

local function updateGlide()
	for _, card in ipairs(cards) do
		setGlide(card, true)
	end
end

T.Listen("SettingChanged", function(key)
	if key == "motion.reduce" then
		updateGlide()
	end
end)
T.Listen("ProfileChanged", updateGlide)
T.Listen("HudChanged", function()
	for _, card in ipairs(cards) do
		if card:IsVisible() then
			card:UpdateAllElements("HudChanged")
		end
	end
end)
