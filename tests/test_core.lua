local Fake = require("fake")

test("listeners run in order and survive an error", function()
	local client = Fake.new()
	client:load("Core/Init.lua")
	local T, seen = client.ns, ""
	T.Listen("X", function(v) seen = seen .. "a" .. v end)
	T.Listen("X", function() error("broken") end)
	T.Listen("X", function(v) seen = seen .. "b" .. v end)
	T.Fire("X", 1)
	equal(seen, "a1b1")
	equal(#client.errors, 1)
end)

test("a missing translation returns its key", function()
	local client = Fake.new()
	client:load("Core/Init.lua")
	equal(client.ns.L["Dark theme"], "Dark theme")
end)
