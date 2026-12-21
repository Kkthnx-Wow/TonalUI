-- Run from the addon folder: luajit tests/run.lua, or with names for only those: luajit tests/run.lua chat bars
package.path = "tests/?.lua;" .. package.path

local files = { "core", "settings", "color", "spring", "media", "boot", "window", "hud", "movers", "states", "group", "options", "bars", "shell", "tooltip", "class", "chat", "extras", "plates", "windows", "bags", "bank", "inspect", "notify", "setup", "locales", "probe", "inventory", "messages" }
if arg[1] then files = { unpack(arg) } end
local passed, failed = 0, 0

function test(name, fn)
	local ok, err = xpcall(fn, debug.traceback)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL  " .. name .. "\n      " .. err)
	end
end

function equal(actual, expected, what)
	if actual ~= expected then
		error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
	end
end

function near(actual, expected, tolerance, what)
	if math.abs(actual - expected) > tolerance then
		error((what or "value") .. ": expected about " .. expected .. ", got " .. actual, 2)
	end
end

for _, name in ipairs(files) do
	local chunk, err = loadfile("tests/test_" .. name .. ".lua")
	if chunk then
		chunk()
	else
		failed = failed + 1
		print("FAIL  " .. err)
	end
end

print(passed .. " passed, " .. failed .. " failed")
os.exit(failed == 0 and 0 or 1)
