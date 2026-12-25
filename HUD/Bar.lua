--[[-----------------------------------------------------------------------------
	A bar drawn like Material's linear progress indicator: an active part, a gap
	and a track, all with round ends. The game's own status bar does the measuring
	and stays invisible. The visible parts hang on the edge of its fill, so this
	works with values the addon may not read.
-----------------------------------------------------------------------------]]

local _, T = ...

local Theme, Size, Media, dp = T.Theme, T.Size, T.Media, T.dp
local ipairs, UnitHealthPercent, UnitPowerPercent = ipairs, UnitHealthPercent, UnitPowerPercent

local WHITE = "Interface\\Buttons\\WHITE8X8"
local GAP, TRACK, COMING, LOW = 4, 0.3, 0.5, 0.25

local Bar = {}
T.Bar = Bar

local function layout(self)
	local radius = dp(self.thick / 2)
	local fill = self:GetStatusBarTexture()
	self:SetHeight(2 * radius)
	self.active:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
	self.active:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
	self.track:SetPoint("TOPLEFT", fill, "TOPRIGHT", self.empty and 0 or dp(GAP), 0)
	self.track:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
	Media.Round(self.activeShape, radius)
	Media.Round(self.trackShape, radius)
	if self.whole then
		Media.Round(self.whole, radius)
	end
	if self.over then
		Media.Round(self.over, radius)
	end
	if self.overTrack then
		Media.Round(self.overTrack, radius)
	end
	if self.coming then
		Media.Round(self.comingShape, radius)
		self.OverDamageAbsorbIndicator:SetWidth(dp(3))
	end
end

local function shape(frame, level)
	local texture = frame:CreateTexture(nil, "ARTWORK", nil, level)
	texture:SetAllPoints(frame)
	return texture
end

local function paintOver(self)
	self:SetVertexColor(Theme.Color(self.role))
end

local methods = {}

function methods:SetLook(r, g, b)
	self.activeShape:SetVertexColor(r, g, b)
	self.trackShape:SetVertexColor(r, g, b)
	if self.whole then
		self.whole:SetVertexColor(r, g, b)
	end
	if self.coming then
		self.comingShape:SetVertexColor(r, g, b)
	end
end

-- For a bar that is known to have nothing in it: the track takes the whole width, and no heal
-- shows on the dead.
function methods:SetEmpty(empty)
	if self.empty ~= empty then
		self.empty = empty
		self.track:SetPoint("TOPLEFT", self:GetStatusBarTexture(), "TOPRIGHT", empty and 0 or dp(GAP), 0)
		if self.coming then
			self.comingShape:SetAlpha(empty and 0 or COMING)
		end
	end
end

-- The fill changes at once, for a new unit, or glides.
function methods:SetGlide(glide)
	local ways = Enum.StatusBarInterpolation
	self.smoothing = glide and not T.Settings.Get("motion.reduce") and ways.ExponentialEaseOut or ways.Immediate
end

-- 1 below a quarter, 0 above. The game runs the percentage through it.
local lowCurve

-- Shows the red layer when the unit is low on health. nil hides it.
function methods:ShowLow(unit)
	if not lowCurve then
		lowCurve = C_CurveUtil.CreateCurve()
		lowCurve:SetType(Enum.LuaCurveType.Step)
		lowCurve:AddPoint(0, 1)
		lowCurve:AddPoint(LOW, 0)
	end
	-- The answer is hidden, so it must not pass through "and" or "or".
	if unit then
		self.over:SetAlpha(UnitHealthPercent(unit, true, lowCurve))
	else
		self.over:SetAlpha(0)
	end
end

-- For a bar that can change its color as a whole, by an answer that may be hidden: a second track in the role of over.
function methods:AddOverTrack()
	self.overTrack = shape(self.track, 1)
	self.overTrack.role = self.over.role
	self.overTrack:SetAlpha(0)
	Theme.Bind(self.overTrack, paintOver)
	Media.Round(self.overTrack, dp(self.thick / 2))
end

function methods:ShowOver(on)
	self.over:SetAlphaFromBoolean(on, 1, 0)
	self.overTrack:SetAlphaFromBoolean(on, TRACK, 0)
	self.trackShape:SetAlphaFromBoolean(on, 0, TRACK)
end

-- One curve for the whole track, one for the track behind a gap.
local noneCurve

-- For power whose amount the game hides: an empty bar has no gap before its track. unit nil
-- goes back to the plain track. kind: which power, or nil for the one the unit uses now.
function methods:ShowNone(unit, kind)
	if not self.whole then
		self.whole = shape(self.clip)
		self.whole:SetVertexColor(self.trackShape:GetVertexColor())
		Media.Round(self.whole, dp(self.thick / 2))
		noneCurve = noneCurve or {}
		for i, ends in ipairs({ { TRACK, 0 }, { 0, TRACK } }) do
			if not noneCurve[i] then
				local curve = C_CurveUtil.CreateCurve()
				curve:SetType(Enum.LuaCurveType.Step)
				curve:AddPoint(0, ends[1])
				curve:AddPoint(0.001, ends[2])
				noneCurve[i] = curve
			end
		end
	end
	-- The answer is hidden, so it must not pass through "and" or "or".
	if unit then
		self.whole:SetAlpha(UnitPowerPercent(unit, kind, true, noneCurve[1]))
		self.trackShape:SetAlpha(UnitPowerPercent(unit, kind, true, noneCurve[2]))
	else
		self.whole:SetAlpha(0)
		self.trackShape:SetAlpha(TRACK)
	end
end

-- Shows heals on their way as a lighter part behind the active one, and a mark at the end when
-- a shield reaches past full health. oUF fills both, under the names it looks for.
function methods:AddHeal()
	local fill = self:GetStatusBarTexture()
	local heal = CreateFrame("StatusBar", nil, self)
	heal:SetStatusBarTexture(WHITE)
	heal:GetStatusBarTexture():SetAlpha(0)
	heal:SetPoint("TOPLEFT", fill, "TOPRIGHT", 0, 0)
	heal:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT", 0, 0)
	self.HealingAll = heal

	self.coming = CreateFrame("Frame", nil, self.clip)
	self.coming:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
	self.coming:SetPoint("BOTTOMRIGHT", heal:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
	self.comingShape = shape(self.coming)
	self.comingShape:SetAlpha(COMING)
	self.active:SetFrameLevel(self.coming:GetFrameLevel() + 1)

	local mark = CreateFrame("Frame", nil, self)
	mark:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, 0)
	mark:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
	mark:SetFrameLevel(self.active:GetFrameLevel() + 1)
	T.Controls.Line(mark, "onSurface"):SetAllPoints(mark)
	mark:SetAlpha(0)
	self.OverDamageAbsorbIndicator = mark
	Size.Bind(self, layout)
end

-- thick is in dp. over is a color role for a layer on top of the active part, which starts
-- invisible. ShowLow uses it.
function Bar.New(parent, thick, over)
	local self = CreateFrame("StatusBar", nil, parent)
	self.thick = thick
	for name, method in pairs(methods) do
		self[name] = method
	end
	self:SetStatusBarTexture(WHITE)
	self:GetStatusBarTexture():SetAlpha(0)
	self:SetMinMaxValues(0, 1)

	-- Cuts off the track when the bar is full and there is no room left for it.
	local clip = CreateFrame("Frame", nil, self)
	clip:SetAllPoints(self)
	clip:SetClipsChildren(true)
	self.clip = clip
	self.track = CreateFrame("Frame", nil, clip)
	self.active = CreateFrame("Frame", nil, clip)
	self.trackShape = shape(self.track)
	self.trackShape:SetAlpha(TRACK)
	self.activeShape = shape(self.active)
	if over then
		self.over = shape(self.active, 1)
		self.over.role = over
		self.over:SetAlpha(0)
		Theme.Bind(self.over, paintOver)
	end
	self:SetGlide(false)
	Size.Bind(self, layout)
	return self
end
