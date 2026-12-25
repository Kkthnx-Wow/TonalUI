--[[-----------------------------------------------------------------------------
	Movement: a value that goes to its target in a fixed time on a fixed curve. One frame moves
	all of them and is hidden while nothing moves.
	Times and curves are Material's (Compose Material3 1.3.2). Where a component of its own has
	them, the component is named: they are shorter than the general tokens.
-----------------------------------------------------------------------------]]

local _, T = ...

local abs = math.abs
local setmetatable, error = setmetatable, error
local SafeCall = T.SafeCall

-- The two inner points of each curve. LEGACY is what Compose uses when a component names no
-- curve, and LEGACY_OUT its LinearOutSlowIn (MotionTokens.kt). LINEAR stays nil: no curve is a straight line.
local LINEAR
local LEGACY, LEGACY_OUT = { 0.4, 0, 0.2, 1 }, { 0, 0, 0.2, 1 }
local STANDARD, STANDARD_IN, STANDARD_OUT = { 0.2, 0, 0, 1 }, { 0.3, 0, 1, 1 }, { 0, 0, 0, 1 }
local EMPHASIZED_OUT = { 0.05, 0.7, 0.1, 1 }

-- Seconds and curve on the way up, and on the way down where that differs.
local KINDS = {
	-- The layer of hover, focus and press (material-ripple, Ripple.kt).
	state = { 0.015, LINEAR },
	-- The ripple: its circle, and its strength (RippleAnimation.kt).
	ripple = { 0.225, LINEAR },
	rippleFade = { 0.075, LINEAR, 0.15, LINEAR },
	-- Switch.kt.
	switch = { 0.1, LEGACY },
	-- The label of a text field (TextFieldImpl.kt).
	label = { 0.15, LEGACY },
	-- The pill behind the open page (NavigationRail.kt).
	indicator = { 0.15, LEGACY },
	-- What appears over the rest: a message, a panel, a notification (SnackbarHost.kt, Tooltip.kt).
	appear = { 0.15, LINEAR, 0.075, LINEAR },
	-- No component of Material does the following, so these are the general tokens.
	-- A panel or a card that slides to its place: medium2.
	enter = { 0.3, EMPHASIZED_OUT },
	-- Cards that make room for each other: medium2.
	move = { 0.3, STANDARD },
	-- Bars that show and hide with the pointer: short4.
	reveal = { 0.2, STANDARD },
	-- Each turn of the wheel starts it again, so it has to start fast: short4.
	scroll = { 0.2, STANDARD_OUT },
	-- The mark on a search result has to be noticed, so it stays for a while: extraLong4.
	mark = { 1, STANDARD_IN },
	-- Only for the sky behind the version (Settings/Egg.lua). No tokens: the time the logo is held
	-- on a phone and, let go, medium2. drift is a clock that starts over.
	warp = { 5, LINEAR, 0.3, STANDARD },
	drift = { 10, LINEAR },
}

local Tween = { LEGACY = LEGACY, LEGACY_OUT = LEGACY_OUT, KINDS = KINDS }
T.Tween = Tween

local function bezier(a, b, s)
	local r = 1 - s
	return 3 * r * r * s * a + 3 * r * s * s * b + s * s * s
end

-- How far the value is after a share of the time. No curve is a straight line.
function Tween.Ease(curve, share)
	if not curve or share <= 0 or share >= 1 then
		return share <= 0 and 0 or share >= 1 and 1 or share
	end
	-- Halving always arrives, also where a curve starts level. 20 steps are finer than a pixel.
	local low, high, s = 0, 1, share
	for _ = 1, 20 do
		local x = bezier(curve[1], curve[3], s)
		if abs(x - share) < 0.00001 then
			break
		elseif x < share then
			low = s
		else
			high = s
		end
		s = (low + high) / 2
	end
	return bezier(curve[2], curve[4], s)
end
local ease = Tween.Ease

local listed, count = {}, 0
local driver = CreateFrame("Frame")
driver:Hide()

local function halt(tween)
	if tween.moving then
		tween.moving = false
		count = count - 1
	end
end

driver:SetScript("OnUpdate", function(self, elapsed)
	for i = 1, #listed do
		local tween = listed[i]
		if tween.moving then
			local passed = tween.passed + elapsed
			tween.passed = passed
			if passed >= tween.time then
				tween.value = tween.target
				halt(tween)
			else
				tween.value = tween.from + (tween.target - tween.from) * ease(tween.curve, passed / tween.time)
			end
			if not SafeCall(tween.fn, tween.value) then
				halt(tween)
			end
		end
	end
	-- Callbacks may start or stop others, so the list is tidied only afterwards.
	local kept = 0
	for i = 1, #listed do
		local tween = listed[i]
		listed[i] = nil
		if tween.moving then
			kept = kept + 1
			listed[kept] = tween
		else
			tween.listed = false
		end
	end
	if kept == 0 then
		self:Hide()
	end
end)

local methods = {}
local meta = { __index = methods }

-- fn(value) runs on every step.
function Tween.New(kind, value, fn)
	return setmetatable({
		kind = KINDS[kind] or error("TonalUI: unknown movement: " .. tostring(kind), 2),
		value = value,
		target = value,
		fn = fn,
	}, meta)
end

function Tween.Active()
	return count
end

-- A new target on the way starts from where the value is.
function methods:To(target)
	if T.Settings.Get("motion.reduce") then
		return self:Snap(target)
	end
	if self.target == target and (self.moving or self.value == target) then
		return
	end
	local kind = self.kind
	local down = target < self.value and kind[3]
	self.time, self.curve = down or kind[1], kind[2]
	if down then
		self.curve = kind[4]
	end
	self.from, self.target, self.passed = self.value, target, 0
	if self.moving then
		return
	end
	self.moving = true
	count = count + 1
	if not self.listed then
		self.listed = true
		listed[#listed + 1] = self
	end
	driver:Show()
end

function methods:Snap(value)
	halt(self)
	self.value, self.target = value, value
	self.fn(value)
end

function methods:Stop()
	halt(self)
end
