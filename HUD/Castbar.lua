--[[-----------------------------------------------------------------------------
	Castbars for the player, target and focus. oUF starts and stops them, the game
	moves the bar and writes the time. What others cast is hidden from addons.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Controls, Theme, Media, dp = T.HUD, T.Controls, T.Theme, T.Media, T.dp
local max, min, select, pcall = math.max, math.min, select, pcall
local GetNetStats, UnitCastingInfo, UnitChannelInfo = GetNetStats, UnitCastingInfo, UnitChannelInfo
local issecretvalue, IsInGroup, UnitExists, UnitCanAttack = issecretvalue, IsInGroup, UnitExists, UnitCanAttack

local WIDTH, HEIGHT, RADIUS, ABOVE = T.HUD.CARD, 48, 16, 8
local Y = -284
-- How long a cast that ended badly stays, in seconds. NAMED: long enough to read who stopped it.
local HOLD, NAMED = 0.6, 1.5
-- Where the cards of player and target end, in dp from the middle of the screen.
local CARDS = -172

local function paint(bar)
	bar:SetLook(Theme.Color(bar.role))
end

local function look(bar, role, textRole)
	bar.role = role
	paint(bar)
	Controls.Paint(bar.Text, textRole)
end

-- The end of a cast that is already on its way to the server, as wide as the delay.
local function showLatency(bar, channel)
	local late = bar.late
	local from, to = select(4, (channel and UnitChannelInfo or UnitCastingInfo)("player"))
	local delay = select(4, GetNetStats())
	late:Hide()
	if not T.Settings.Get("cast.latency") or issecretvalue(from) or issecretvalue(to) or not from or delay < 1 or to <= from then
		return
	end
	local side = channel and "LEFT" or "RIGHT"
	late:ClearAllPoints()
	late:SetPoint("TOP" .. side, bar, "TOP" .. side, 0, 0)
	late:SetPoint("BOTTOM" .. side, bar, "BOTTOM" .. side, 0, 0)
	late:SetWidth(max(1, min(1, delay / (to - from)) * bar:GetWidth()))
	late:Show()
end

-- Gray and with a lock when the cast cannot be interrupted. The game may hide whether it can.
local function showLock(bar, _, _, locked)
	if not bar.lock then
		return
	end
	if not issecretvalue(locked) and not locked then
		locked = false
	end
	bar:ShowOver(locked)
	bar.lock:SetAlphaFromBoolean(locked, 1, 0)
end

-- Alone, everything is meant for you and the line would say nothing. Nameplates show it all the same.
local function hasCompany(bar)
	if bar.alert ~= "cast.alert" or IsInGroup() then
		return true
	end
	local pet = UnitExists("pet")
	return issecretvalue(pet) or pet
end

-- Whom the cast is meant for and how dangerous it is. The game hides both, so the answers go to
-- text and lines as they are.
local function showAim(bar, unit, spell)
	if not bar.aimed then
		return
	end
	bar.aimed:SetAlpha(0)
	bar.grave:SetAlpha(0)
	if unit and T.Settings.Get(bar.alert) then
		-- Not for the heal of a friend.
		local foe = UnitCanAttack("player", unit)
		if issecretvalue(foe) or foe then
			if hasCompany(bar) then
				bar.aimed:SetAlphaFromBoolean(PlayerIsSpellTarget(unit), 1, 0)
			end
			if issecretvalue(spell) or spell then
				bar.grave:SetAlphaFromBoolean(C_Spell.IsSpellImportant(spell), 1, 0)
			end
		end
	end
	if not bar.whom then
		return
	end
	if unit and T.Settings.Get("plate.castTarget") and UnitShouldDisplaySpellTargetName(unit) then
		bar.whom:SetText((UnitSpellTargetName(unit)))
		local class = UnitSpellTargetClass(unit)
		-- Creatures have a class too. Without one the text keeps its own color.
		local color = (issecretvalue(class) or class) and C_ClassColor.GetClassColor(class)
		if color then
			bar.whom:SetTextColor(color:GetRGB())
		else
			bar.whom:SetTextColor(Theme.Color("onNight"))
		end
	else
		bar.whom:SetText("")
	end
end

-- The words end before the time, or where that ends while there is none.
local function endText(bar, alone)
	bar.alone = alone
	if alone then
		bar.Text:SetPoint("RIGHT", bar.Time, "RIGHT", 0, 0)
	else
		bar.Text:SetPoint("RIGHT", bar.Time, "LEFT", -dp(8), 0)
	end
end

local function onStart(bar, unit, spell, locked)
	-- The id of the cast is the only part of it that is never hidden.
	local channel = select(11, UnitChannelInfo(unit)) ~= nil
	bar.timeToHold = HOLD
	-- A failed cast switched the clock off.
	bar.Time.binding:SetEnabled(true)
	if bar.alone then
		endText(bar, false)
	end
	look(bar, channel and "tertiary" or "primary", "onSurface")
	showLock(bar, unit, spell, locked)
	showAim(bar, unit, spell)
	if bar.late then
		showLatency(bar, channel)
	end
end

local function onFail(bar)
	bar.Time.binding:SetEnabled(false)
	bar.Time:SetText("")
	if bar.late then
		bar.late:Hide()
	end
	showLock(bar)
	showAim(bar)
	look(bar, "danger", "danger")
end

-- The name for the id of whoever interrupted a cast, which can be hidden as the id can, and whether there is one.
local function nameOf(who)
	if not issecretvalue(who) and (not who or who == "") then
		return nil, false
	end
	-- Whether the game takes every hidden id is not known, and without an answer the plain word has to do.
	local ok, name = pcall(UnitNameFromGUID, who)
	if not ok then
		return nil, false
	end
	return name, issecretvalue(name) or name ~= nil and name ~= "" and name ~= UNKNOWNOBJECT
end

-- Runs before oUF, which reads there how long the bar stays (see HUD.Castbar).
local function hearWho(self, _, _, _, _, who)
	local bar = self.Castbar
	bar.who, bar.named = nameOf(who)
	bar.timeToHold = bar.named and NAMED or HOLD
end

local function onInterrupt(bar)
	onFail(bar)
	if bar.named then
		if T.Settings.Get("cast.time") then
			endText(bar, true)
		end
		bar.Text:SetFormattedText(T.L["Interrupted by %s"], bar.who)
	end
end

local function arrange(holder)
	local bar = holder.bar
	local icon = 2 * dp(16)
	local showIcon, showTime = T.Settings.Get("cast.icon"), T.Settings.Get("cast.time")
	-- in: from the edge to the icon. near and far: from the edge to the words, at its side and at
	-- the other one. Over a card with a portrait all of it stands over what the card shows.
	local card, inner, near, far = holder.card, dp(8), dp(8) + icon + dp(10), dp(12)
	if card and T.Settings.Get("frame.portrait") then
		inner, near = HUD.FaceRoom(card, icon)
	end
	if not showIcon then
		near = far
	end
	local mirrored = card and card.mirrored
	local side = mirrored and "RIGHT" or "LEFT"
	local left, right = mirrored and far or near, mirrored and near or far
	bar.picture:SetShown(showIcon)
	bar.Time:SetShown(showTime)
	bar.picture:SetSize(icon, icon)
	bar.picture:ClearAllPoints()
	bar.picture:SetPoint(side, holder, side, mirrored and -inner or inner, 0)
	bar:SetPoint("TOPLEFT", holder, "TOPLEFT", left, -dp(30))
	bar:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -right, -dp(30))
	bar.Time:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -right, -dp(8))
	bar.Text:SetPoint("TOPLEFT", holder, "TOPLEFT", left, -dp(7))
	if showTime then
		endText(bar, false)
	else
		bar.alone = nil
		bar.Text:SetPoint("RIGHT", holder, "RIGHT", -right, 0)
	end
	if bar.late and not T.Settings.Get("cast.latency") then
		bar.late:Hide()
	end
	if bar.lock then
		bar.lock:SetSize(2 * dp(8), 2 * dp(8))
		bar.lock:ClearAllPoints()
		if showIcon then
			bar.lock:SetPoint("CENTER", bar.picture, "BOTTOMRIGHT", -dp(3), dp(3))
		else
			bar.lock:SetPoint("CENTER", holder, "BOTTOMLEFT", dp(8), dp(8))
		end
	end
end

-- ---------------------------------------------------------------------------
-- The small one below a nameplate, and on the card of a boss
-- ---------------------------------------------------------------------------

local function placePlate(holder)
	local down = dp(2) + (holder.room or 0)
	holder:SetPoint("TOPLEFT", holder.card, "BOTTOMLEFT", 0, -down)
	holder:SetPoint("TOPRIGHT", holder.card, "BOTTOMRIGHT", 0, -down)
end

local function arrangePlate(holder)
	local bar = holder.bar
	local icon = 2 * dp(8)
	-- The same room at the edge as in the card above.
	local left = dp(10) + icon + dp(6)
	-- A boss card has no room for more than 24.
	local high = holder.always and 24 or 26
	local text, line = holder.always and 2 or 3, holder.always and 17 or 18
	holder:SetHeight(T.dpEven(high))
	placePlate(holder)
	bar.picture:SetSize(icon, icon)
	bar.picture:SetPoint("LEFT", holder, "LEFT", dp(10), 0)
	bar:SetPoint("TOPLEFT", holder, "TOPLEFT", left, -dp(line))
	bar:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -dp(10), -dp(line))
	bar.Time:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -dp(10), -dp(text))
	bar.Text:SetPoint("TOPLEFT", holder, "TOPLEFT", left, -dp(text))
	bar.Text:SetPoint("RIGHT", bar.Time, "LEFT", -dp(4), 0)
	bar.lock:SetSize(2 * dp(6), 2 * dp(6))
	bar.lock:SetPoint("CENTER", bar.picture, "BOTTOMRIGHT", -dp(2), dp(2))
	if bar.whom then
		Media.Text(bar.whom, "labelSmall", "OUTLINE")
		bar.whom:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", dp(10), -dp(2))
		bar.whom:SetPoint("TOPRIGHT", holder, "BOTTOMRIGHT", -dp(10), -dp(2))
	end
	holder:SetShown(holder.always or T.Settings.Get("plate.cast"))
end

function HUD.ArrangePlateCast(self)
	arrangePlate(self.Castbar.holder)
end

-- room: what stands between the card and the castbar, in pixels.
function HUD.LowerPlateCast(self, room)
	local holder = self.Castbar.holder
	if holder.room ~= room then
		holder.room = room
		placePlate(holder)
	end
end

-- As wide as the card it belongs to, and moves with it.
local function attach(holder)
	holder:SetHeight(T.dpEven(HEIGHT))
	holder:SetPoint("BOTTOMLEFT", holder.card, "TOPLEFT", 0, dp(ABOVE))
	holder:SetPoint("BOTTOMRIGHT", holder.card, "TOPRIGHT", 0, dp(ABOVE))
	arrange(holder)
end

-- How much a castbar takes above its card, in pixels.
function HUD.CastRoom()
	return dp(ABOVE) + T.dpEven(HEIGHT)
end

-- Once it is known on which side the card has its portrait.
function HUD.ArrangeCast(card)
	arrange(card.Castbar.holder)
end

-- The upper edge of the controller buttons that the castbar has to stand on, in pixels. 0 when it
-- stands clear of them where it is, as with a mouse.
function T.Pad.Top()
	local across, down = HUD.Root:GetSize()
	local half, high = dp(WIDTH / 2), T.dpEven(HEIGHT)
	local bottom = (down - high) / 2 + dp(Y)
	local rise = T.Pad.Rise(T.Pad.Areas(), across / 2 - half, bottom, across / 2 + half, bottom + high, 0)
	return rise > 0 and bottom + rise - dp(ABOVE) or 0
end

-- At a large UI size the action bars reach further up, and the castbar makes room.
local function default()
	local pad = T.Pad.Top()
	if pad > 0 then
		local down, factor = T.Size.Screen()
		return (pad + dp(ABOVE) + T.dpEven(HEIGHT) / 2 - down / 2) / factor
	end
	local bars = T.Bars.Top()
	local low = bars + ABOVE + HEIGHT / 2
	if low <= Y then
		return Y
	end
	return min(low, (bars + CARDS) / 2)
end

-- For what stands above it: Shell/Flight.lua.
HUD.CastPlace = default

-- The ground, the icon and a frame above the bar, which it returns.
local function addGround(holder, bar, radius)
	local card = CreateFrame("Frame", nil, bar)
	card:SetAllPoints(holder)
	card:SetFrameLevel(holder:GetFrameLevel())
	HUD.Backdrop(card, radius)
	bar.ground = card

	bar.picture = CreateFrame("Frame", nil, bar)
	bar.Icon = bar.picture:CreateTexture(nil, "ARTWORK")
	bar.Icon:SetAllPoints(bar.picture)
	bar.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Media.ClipIcon(bar.Icon, bar.picture)

	local top = CreateFrame("Frame", nil, bar)
	top:SetAllPoints(bar)
	top:SetFrameLevel(bar:GetFrameLevel() + 5)
	return top
end

local function addLock(bar, top, radius)
	bar.lock = CreateFrame("Frame", nil, top)
	Controls.Shape(bar.lock, "surfaceContainerHighest", radius)
	Controls.Glyph(bar.lock, "lock", radius + 4, "onSurface", true):SetPoint("CENTER")
	bar.lock:SetAlpha(0)
	bar:AddOverTrack()
	bar.PostCastInterruptible = showLock
end

local function addTexts(bar, top, style, timeStyle)
	bar.Text = Controls.Label(top, style, "onSurface")
	bar.Text:SetWordWrap(false)
	bar.Time = Controls.Label(top, timeStyle, "onSurfaceVariant")
	bar.Time:SetJustifyH("RIGHT")

	bar.PostCastStart = onStart
	bar.PostCastFail, bar.PostCastInterrupted = onFail, onFail
	Theme.Bind(bar, paint)
end

local INSIDE = 3

local function arrangeInner(inner)
	local ground, off = inner:GetParent(), dp(INSIDE)
	inner:SetPoint("TOPLEFT", ground, "TOPLEFT", off, -off)
	inner:SetPoint("BOTTOMRIGHT", ground, "BOTTOMRIGHT", -off, off)
end

-- The lines for what is meant for you and for what is dangerous, which stays in sight inside the other. On a large
-- card it lies apart: there both can get the same picture, and one would cover the other. The small one has no room
-- for that between bar and edge, so there it is only thicker. option: the key that turns them on.
local function addAlert(bar, radius, option, apart)
	bar.alert = option
	if apart then
		local inner = CreateFrame("Frame", nil, bar.ground)
		inner:SetFrameLevel(bar.ground:GetFrameLevel())
		T.Size.Bind(inner, arrangeInner)
		bar.grave = Controls.Outline(inner, "tertiary", radius - INSIDE, 2, 1)
	else
		bar.grave = Controls.Outline(bar.ground, "tertiary", radius, 3, 1)
	end
	bar.aimed = Controls.Outline(bar.ground, "danger", radius, 2, 2)
	bar.grave:SetAlpha(0)
	bar.aimed:SetAlpha(0)
end

-- always: it does not follow the option of the nameplates.
function HUD.PlateCast(self, body, always)
	local holder = CreateFrame("Frame", nil, body)
	local bar = T.Bar.New(holder, 4, "outline")
	holder.bar, holder.card, holder.always, bar.holder = bar, body, always, holder
	bar.role, bar.timeToHold = "primary", HOLD
	local top = addGround(holder, bar, 8)
	addLock(bar, top, 6)
	addTexts(bar, top, "labelSmall", "labelSmall")
	-- Inside its edge, so it stays apart from the line around the card above it.
	addAlert(bar, 8, "plate.castAlert")
	-- The card of a boss has no room below its castbar.
	if not always then
		bar.whom = bar:CreateFontString(nil, "OVERLAY")
		bar.whom:SetWordWrap(false)
	end
	self.Castbar = bar
	T.Size.Bind(holder, arrangePlate)
end

-- oUF shows and hides the bar, so the whole card hangs on the bar.
function HUD.Castbar(unitFrame, unit)
	local own = unit == "player"
	local holder = CreateFrame("Frame", own and "TonalUICastbar" or nil, own and HUD.Root or unitFrame)
	local bar = T.Bar.New(holder, 8, not own and "outline" or nil)
	holder.bar, bar.holder, bar.role, bar.timeToHold = bar, holder, "primary", HOLD

	local top = addGround(holder, bar, RADIUS)
	if own then
		bar.late = CreateFrame("Frame", nil, top)
		Controls.Shape(bar.late, "danger", 4):SetAlpha(0.5)
		bar.late:Hide()
	else
		addLock(bar, top, 8)
		addAlert(bar, RADIUS, "cast.alert", true)
	end
	addTexts(bar, top, "titleSmall", "labelMedium")
	unitFrame.Castbar = bar
	if not own then
		holder.card = unitFrame
		bar.PostCastInterrupted = onInterrupt
		-- oUF listens only after the card is built, so this comes first.
		unitFrame:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED", hearWho)
		unitFrame:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", hearWho)
		HUD.Bind(holder, attach)
		return
	end
	HUD.Movable(holder, { id = "castbar", words = T.L["Your castbar"], x = 0, upwards = default, stacked = true, width = WIDTH, height = HEIGHT, radius = RADIUS, inside = arrange })
	T.Pad.OnMoved(holder.mover.update)
end
