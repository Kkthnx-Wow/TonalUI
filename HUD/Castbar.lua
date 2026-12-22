--[[-----------------------------------------------------------------------------
	Castbars for the player, target and focus. oUF starts and stops them, the game
	moves the bar and writes the time. What others cast is hidden from addons.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Controls, Theme, Media, dp = T.HUD, T.Controls, T.Theme, T.Media, T.dp
local max, min, select = math.max, math.min, select
local GetNetStats, UnitCastingInfo, UnitChannelInfo = GetNetStats, UnitCastingInfo, UnitChannelInfo
local issecretvalue = issecretvalue

local WIDTH, HEIGHT, RADIUS, ABOVE = T.HUD.CARD, 48, 16, 8
local Y = -284
local HOLD = 0.6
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
	if not T.Settings.Get("cast.latency") or not from or issecretvalue(from) or issecretvalue(to) or delay < 1 or to <= from then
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
	if not bar.over then
		return
	end
	if not issecretvalue(locked) and not locked then
		locked = false
	end
	bar.over:SetAlphaFromBoolean(locked, 1, 0)
	bar.lock:SetAlphaFromBoolean(locked, 1, 0)
end

-- Whom the cast is meant for and how dangerous it is. The game hides both, so the answers go to
-- text and lines as they are.
local function showAim(bar, unit, spell)
	if not bar.aimed then
		return
	end
	bar.aimed:SetAlpha(0)
	bar.grave:SetAlpha(0)
	if unit and T.Settings.Get("plate.castAlert") then
		bar.aimed:SetAlphaFromBoolean(PlayerIsSpellTarget(unit), 1, 0)
		if issecretvalue(spell) or spell then
			bar.grave:SetAlphaFromBoolean(C_Spell.IsSpellImportant(spell), 1, 0)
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

local function onStart(bar, unit, spell, locked)
	-- The id of the cast is the only part of it that is never hidden.
	local channel = select(11, UnitChannelInfo(unit)) ~= nil
	-- A failed cast switched the clock off.
	bar.Time.binding:SetEnabled(true)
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
		bar.Text:SetPoint("RIGHT", bar.Time, "LEFT", -dp(8), 0)
	else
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

-- Once it is known on which side the card has its portrait.
function HUD.ArrangeCast(card)
	arrange(card.Castbar.holder)
end

-- At a large UI size the action bars reach further up, and the castbar makes room.
local function default()
	local bars = T.Bars.Top()
	local low = bars + ABOVE + HEIGHT / 2
	if low <= Y then
		return Y
	end
	return min(low, (bars + CARDS) / 2)
end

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

-- always: it does not follow the option of the nameplates.
function HUD.PlateCast(self, body, always)
	local holder = CreateFrame("Frame", nil, body)
	local bar = T.Bar.New(holder, 4, "outline")
	holder.bar, holder.card, holder.always, bar.holder = bar, body, always, holder
	bar.role, bar.timeToHold = "primary", HOLD
	local top = addGround(holder, bar, 8)
	addLock(bar, top, 6)
	addTexts(bar, top, "labelSmall", "labelSmall")
	-- Inside its edge, so it stays apart from the line around the card above it. The dangerous one
	-- is thicker and stays in sight inside the other.
	bar.grave = Controls.Outline(bar.ground, "tertiary", 8, 3, 1)
	bar.aimed = Controls.Outline(bar.ground, "danger", 8, 2, 2)
	bar.grave:SetAlpha(0)
	bar.aimed:SetAlpha(0)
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
	end
	addTexts(bar, top, "titleSmall", "labelMedium")
	unitFrame.Castbar = bar
	if not own then
		holder.card = unitFrame
		HUD.Bind(holder, attach)
		return
	end
	HUD.Movable(holder, { id = "castbar", words = T.L["Your castbar"], x = 0, upwards = default, stacked = true, width = WIDTH, height = HEIGHT, radius = RADIUS, inside = arrange })
end
