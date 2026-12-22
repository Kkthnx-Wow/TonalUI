local Fake = require("fake")

local function start()
	local client = Fake.new()
	for _, file in ipairs({ "Core/Init.lua", "Core/Settings.lua", "Settings/Registry.lua", "Settings/Appearance.lua", "Motion/Tween.lua" }) do
		client:load(file)
	end
	client.ns.Settings.Init()
	return client.ns, client
end

test("the curves run through the points of their formula", function()
	local T = start()
	-- Bezier (0.4, 0, 0.2, 1) at s = 0.5: x = 0.35, y = 0.5.
	near(T.Tween.Ease(T.Tween.LEGACY, 0.35), 0.5, 0.0001)
	-- (0.2, 0, 0, 1) at s = 0.5: x = 0.2, y = 0.5.
	near(T.Tween.Ease(T.Tween.KINDS.move[2], 0.2), 0.5, 0.0001)
	-- (0, 0, 0, 1) at s = 0.1: x = 0.001, y = 0.028. The steepest start there is.
	near(T.Tween.Ease(T.Tween.KINDS.scroll[2], 0.001), 0.028, 0.001)
	equal(T.Tween.Ease(nil, 0.3), 0.3)
	for _, kind in pairs(T.Tween.KINDS) do
		equal(T.Tween.Ease(kind[2], 0), 0); equal(T.Tween.Ease(kind[2], 1), 1)
		local last = 0
		for i = 1, 100 do
			local now = T.Tween.Ease(kind[2], i / 100)
			assert(now >= last and now <= 1, "never back, never past the end")
			last = now
		end
	end
end)

test("every kind ends exactly on time and the driver stops", function()
	for name in pairs((start()).Tween.KINDS) do
		for _, way in ipairs({ 1, 0 }) do
			local T, client = start()
			local last
			local tween = T.Tween.New(name, 1 - way, function(value) last = value end)
			local kind = T.Tween.KINDS[name]
			local time = way == 0 and kind[3] or kind[1]
			tween:To(way)
			equal(T.Tween.Active(), 1)
			client:update(time * 0.9)
			assert(last ~= way, name .. " is not there early")
			client:update(time * 0.11)
			equal(last, way, name)
			equal(T.Tween.Active(), 0, name)
		end
	end
end)

test("the way does not depend on the frame rate", function()
	local function at(frames)
		local T, client = start()
		local last
		T.Tween.New("move", 0, function(value) last = value end):To(100)
		for _ = 1, frames do client:update(0.12 / frames) end
		return last
	end
	near(at(1), at(40), 0.001)
end)

test("a new target on the way starts from where the value is", function()
	local T, client = start()
	local last
	local tween = T.Tween.New("move", 0, function(value) last = value end)
	tween:To(1)
	client:update(0.05)
	local before = last
	tween:To(0)
	equal(T.Tween.Active(), 1)
	client:update(0.001)
	near(last, before, 0.02)
	client:update(0.3)
	equal(last, 0)
end)

test("asking for the same target again does not start it over", function()
	local T, client = start()
	local last
	local tween = T.Tween.New("move", 0, function(value) last = value end)
	for _ = 1, 10 do
		tween:To(1)
		client:update(0.031)
	end
	equal(last, 1)
	tween:To(1)
	equal(T.Tween.Active(), 0)
end)

test("reduced motion lands at once", function()
	local T = start()
	T.Settings.Set("motion.reduce", true)
	local last
	T.Tween.New("move", 0, function(value) last = value end):To(5)
	equal(last, 5)
	equal(T.Tween.Active(), 0)
end)

test("a broken callback ends only its own movement", function()
	local T, client = start()
	local last
	T.Tween.New("move", 0, function() error("broken") end):To(1)
	T.Tween.New("move", 0, function(value) last = value end):To(1)
	for _ = 1, 60 do client:update(1 / 60) end
	equal(#client.errors, 1)
	equal(last, 1)
	equal(T.Tween.Active(), 0)
end)

test("stopping or starting others inside a callback is safe", function()
	local T, client = start()
	local a, b, done
	a = T.Tween.New("move", 0, function() b:Stop() end)
	b = T.Tween.New("move", 0, function() end)
	local c = T.Tween.New("move", 0, function(value) done = value end)
	a:To(1); b:To(1); c:To(1)
	for _ = 1, 60 do client:update(1 / 60) end
	equal(done, 1); equal(T.Tween.Active(), 0); equal(#client.errors, 0)
end)
