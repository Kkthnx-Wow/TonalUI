--[[-----------------------------------------------------------------------------
	Springs. One frame moves all of them and is hidden while nothing moves.
	Damping and stiffness are Material's motion tokens (_md-sys-motion.scss).
-----------------------------------------------------------------------------]]

local _, T = ...

local abs, cos, exp, sin, sqrt = math.abs, math.cos, math.exp, math.sin, math.sqrt
local setmetatable, error = setmetatable, error
local SafeCall = T.SafeCall

local KINDS = {
	spatial = { 0.9, 700 },
	spatialFast = { 0.9, 1400 },
	spatialSlow = { 0.9, 300 },
	effects = { 1, 1600 },
	effectsFast = { 1, 3800 },
	effectsSlow = { 1, 800 },
}

local Spring = {}
T.Spring = Spring

local methods = {}
local meta = { __index = methods }

-- Exact solution, so the result does not depend on the frame rate.
function Spring.Step(x, v, target, damping, stiffness, dt)
	local w = sqrt(stiffness)
	local d = x - target
	local decay = exp(-damping * w * dt)
	if damping >= 1 then
		local c = v + w * d
		return target + decay * (d + c * dt), decay * (v - w * c * dt)
	end
	local wd = w * sqrt(1 - damping * damping)
	local co, si = cos(wd * dt), sin(wd * dt)
	return target + decay * (d * co + (v + damping * w * d) / wd * si), decay * (v * co - (damping * w * v + stiffness * d) / wd * si)
end
local step = Spring.Step

local listed, count = {}, 0
local driver = CreateFrame("Frame")
driver:Hide()

local function halt(spring)
	if spring.moving then
		spring.moving = false
		count = count - 1
	end
end

driver:SetScript("OnUpdate", function(self, elapsed)
	local total = #listed
	for i = 1, total do
		local spring = listed[i]
		if spring.moving then
			local target = spring.target
			local x, v = step(spring.value, spring.speed, target, spring.damping, spring.stiffness, elapsed)
			if abs(x - target) < spring.precision and abs(v) < spring.precision * 20 then
				x, v = target, 0
				halt(spring)
			end
			spring.value, spring.speed = x, v
			if not SafeCall(spring.fn, x) then
				halt(spring)
			end
		end
	end
	-- Callbacks may start or stop springs, so the list is tidied only afterwards.
	local kept = 0
	for i = 1, #listed do
		local spring = listed[i]
		listed[i] = nil
		if spring.moving then
			kept = kept + 1
			listed[kept] = spring
		else
			spring.listed = false
		end
	end
	if kept == 0 then
		self:Hide()
	end
end)

-- fn(value) runs on every step. precision is how close counts as arrived.
function Spring.New(kind, value, fn, precision)
	local numbers = KINDS[kind] or error("TonalUI: unknown spring: " .. tostring(kind), 2)
	return setmetatable({
		damping = numbers[1],
		stiffness = numbers[2],
		value = value,
		target = value,
		speed = 0,
		fn = fn,
		precision = precision or 0.001,
	}, meta)
end

function Spring.Active()
	return count
end

function methods:To(target)
	if T.Settings.Get("motion.reduce") then
		return self:Snap(target)
	end
	self.target = target
	if self.moving or (self.value == target and self.speed == 0) then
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
	self.value, self.target, self.speed = value, value, 0
	self.fn(value)
end

function methods:Stop()
	halt(self)
	self.speed = 0
end
