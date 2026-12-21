local Fake = require("fake")

local function start()
	local client = Fake.new()
	for _, file in ipairs({ "Core/Init.lua", "Core/Settings.lua", "Settings/Registry.lua", "Settings/Appearance.lua", "Motion/Spring.lua" }) do
		client:load(file)
	end
	client.ns.Settings.Init()
	return client.ns, client
end
local kinds = { "spatial", "spatialFast", "spatialSlow", "effects", "effectsFast", "effectsSlow" }

test("one long step equals many short ones", function()
	local T = start()
	for _, p in ipairs({ { 0.9, 700 }, { 1, 1600 } }) do
		local x, v = 0, 0
		for _ = 1, 100 do x, v = T.Spring.Step(x, v, 1, p[1], p[2], 0.001) end
		local y, w = T.Spring.Step(0, 0, 1, p[1], p[2], 0.1)
		near(x, y, 1e-9); near(v, w, 1e-6)
	end
end)

test("every kind settles on the target and the driver stops", function()
	for _, kind in ipairs(kinds) do
		local T, client = start()
		local last, highest = 0, 0
		local spring = T.Spring.New(kind, 0, function(value) last = value; highest = math.max(highest, value) end)
		spring:To(1)
		equal(T.Spring.Active(), 1)
		for _ = 1, 120 do client:update(1 / 60) end
		equal(last, 1, kind)
		equal(T.Spring.Active(), 0, kind)
		if kind:find("effects") then equal(highest, 1, kind .. " overshoot") end
		near(highest, 1, 0.01)
	end
end)

test("a very long frame lands on the target", function()
	local T, client = start()
	local last
	T.Spring.New("spatial", 0, function(value) last = value end):To(50)
	client:update(10)
	equal(last, 50)
end)

test("a new target mid-flight keeps the speed", function()
	local T, client = start()
	local last
	local spring = T.Spring.New("spatial", 0, function(value) last = value end)
	spring:To(1)
	client:update(0.03)
	local before = last
	spring:To(0)
	equal(T.Spring.Active(), 1)
	client:update(0.005)
	assert(last > before, "still moving up right after turning around")
end)

test("reduced motion lands at once", function()
	local T = start()
	T.Settings.Set("motion.reduce", true)
	local last
	T.Spring.New("spatial", 0, function(value) last = value end):To(5)
	equal(last, 5)
	equal(T.Spring.Active(), 0)
end)

test("a broken callback ends only its own spring", function()
	local T, client = start()
	local last
	T.Spring.New("spatial", 0, function() error("broken") end):To(1)
	T.Spring.New("spatial", 0, function(value) last = value end):To(1)
	for _ = 1, 120 do client:update(1 / 60) end
	equal(#client.errors, 1)
	equal(last, 1)
end)

test("stopping or starting springs inside a callback is safe", function()
	local T, client = start()
	local a, b, done
	a = T.Spring.New("spatial", 0, function() b:Stop() end)
	b = T.Spring.New("spatial", 0, function() end)
	local c = T.Spring.New("spatial", 0, function(value) done = value end)
	a:To(1); b:To(1); c:To(1)
	for _ = 1, 120 do client:update(1 / 60) end
	equal(done, 1); equal(T.Spring.Active(), 0); equal(#client.errors, 0)
end)
