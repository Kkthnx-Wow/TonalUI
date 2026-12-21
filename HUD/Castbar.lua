--[[-----------------------------------------------------------------------------
	Castbars for the player, target and focus. oUF starts and stops them, the game
	moves the bar and writes the time. What others cast is hidden from addons.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Controls, Theme, Media, dp = T.HUD, T.Controls, T.Theme, T.Media, T.dp
local max, min, select = math.max, math.min, select
local GetNetStats, UnitCastingInfo, UnitChannelInfo = GetNetStats, UnitCastingInfo, UnitChannelInfo
local issecretvalue = issecretvalue

local WIDTH, HEIGHT, RADIUS, ABOVE = 300, 48, 16, 8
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

local function onStart(bar, unit, spell, locked)
	-- The id of the cast is the only part of it that is never hidden.
	local channel = select(11, UnitChannelInfo(unit)) ~= nil
	-- A failed cast switched the clock off.
	bar.Time.binding:SetEnabled(true)
	look(bar, channel and "tertiary" or "primary", "onSurface")
	showLock(bar, unit, spell, locked)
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
	look(bar, "danger", "danger")
end

local function arrange(holder)
	local bar = holder.bar
	local icon = 2 * dp(16)
	local showIcon, showTime = T.Settings.Get("cast.icon"), T.Settings.Get("cast.time")
	local left = showIcon and dp(8) + icon + dp(10) or dp(12)
	bar.picture:SetShown(showIcon)
	bar.Time:SetShown(showTime)
	bar.picture:SetSize(icon, icon)
	bar.picture:SetPoint("LEFT", holder, "LEFT", dp(8), 0)
	bar:SetPoint("TOPLEFT", holder, "TOPLEFT", left, -dp(30))
	bar:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -dp(12), -dp(30))
	bar.Time:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -dp(12), -dp(8))
	bar.Text:SetPoint("TOPLEFT", holder, "TOPLEFT", left, -dp(7))
	if showTime then
		bar.Text:SetPoint("RIGHT", bar.Time, "LEFT", -dp(8), 0)
	else
		bar.Text:SetPoint("RIGHT", holder, "RIGHT", -dp(12), 0)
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
-- The small one below a nameplate
-- ---------------------------------------------------------------------------

local function arrangePlate(holder)
	local bar = holder.bar
	local icon = 2 * dp(8)
	local left = dp(4) + icon + dp(6)
	holder:SetHeight(T.dpEven(24))
	holder:SetPoint("TOPLEFT", holder.card, "BOTTOMLEFT", 0, -dp(2))
	holder:SetPoint("TOPRIGHT", holder.card, "BOTTOMRIGHT", 0, -dp(2))
	bar.picture:SetSize(icon, icon)
	bar.picture:SetPoint("LEFT", holder, "LEFT", dp(4), 0)
	bar:SetPoint("TOPLEFT", holder, "TOPLEFT", left, -dp(17))
	bar:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -dp(10), -dp(17))
	bar.Time:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -dp(10), -dp(2))
	bar.Text:SetPoint("TOPLEFT", holder, "TOPLEFT", left, -dp(2))
	bar.Text:SetPoint("RIGHT", bar.Time, "LEFT", -dp(4), 0)
	bar.lock:SetSize(2 * dp(6), 2 * dp(6))
	bar.lock:SetPoint("CENTER", bar.picture, "BOTTOMRIGHT", -dp(2), dp(2))
	holder:SetShown(T.Settings.Get("plate.cast"))
end

function HUD.ArrangePlateCast(self)
	arrangePlate(self.Castbar.holder)
end

-- As wide as the card it belongs to, and moves with it.
local function attach(holder)
	holder:SetHeight(T.dpEven(HEIGHT))
	holder:SetPoint("BOTTOMLEFT", holder.card, "TOPLEFT", 0, dp(ABOVE))
	holder:SetPoint("BOTTOMRIGHT", holder.card, "TOPRIGHT", 0, dp(ABOVE))
	arrange(holder)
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
	HUD.Backdrop(card, radius, 0.5)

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

function HUD.PlateCast(self, body)
	local holder = CreateFrame("Frame", nil, body)
	local bar = T.Bar.New(holder, 4, "outline")
	holder.bar, holder.card, bar.holder = bar, body, holder
	bar.role, bar.timeToHold = "primary", HOLD
	local top = addGround(holder, bar, 8)
	addLock(bar, top, 6)
	addTexts(bar, top, "labelSmall", "labelSmall")
	self.Castbar = bar
	T.Size.Bind(holder, arrangePlate)
end

-- oUF shows and hides the bar, so the whole card hangs on the bar.
function HUD.Castbar(unitFrame, unit)
	local own = unit == "player"
	local holder = CreateFrame("Frame", own and "TonalUICastbar" or nil, own and HUD.Root or unitFrame)
	local bar = T.Bar.New(holder, 8, not own and "outline" or nil)
	holder.bar, bar.role, bar.timeToHold = bar, "primary", HOLD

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
	HUD.Movable(holder, { id = "castbar", words = T.L["Your castbar"], x = 0, upwards = default, width = WIDTH, height = HEIGHT, radius = RADIUS, inside = arrange })
end
