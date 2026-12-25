--[[-----------------------------------------------------------------------------
	TonalUI: shared table, messages between parts, and texts.
-----------------------------------------------------------------------------]]

local _, T = ...
_G.TonalUI = T

local ipairs, setmetatable, xpcall, geterrorhandler = ipairs, setmetatable, xpcall, geterrorhandler
local CreateFrame = CreateFrame

local function onError(err)
	return geterrorhandler()(err)
end

function T.Nothing() end

function T.SafeCall(fn, ...)
	return xpcall(fn, onError, ...)
end

-- Messages: "Ready", "SettingChanged" (key, value), "ProfileChanged", "ThemeChanged", "SizeChanged",
-- "HudChanged" (an option drew the HUD again), "PlacesChanged" (a part of it was moved),
-- "InterfaceSwitched" (from mouse to controller or back, while playing), "NotificationsChanged", "NotificationsMoved", "ConflictAnswered", "GameLacks" (name: a function of the
-- game that we use and that is gone). Inventory and Messages have their own, which begin with their
-- names, and "RecordsChanged" (Inventory/Records.lua).
local listeners = {}

function T.Listen(message, fn)
	local list = listeners[message]
	if not list then
		list = {}
		listeners[message] = list
	end
	list[#list + 1] = fn
end

function T.Fire(message, ...)
	local list = listeners[message]
	if list then
		for _, fn in ipairs(list) do
			T.SafeCall(fn, ...)
		end
	end
end

-- Keeps functions that bring objects up to date. They run in the order they were bound,
-- so a control bound after its parts can measure them. One function per object.
-- fn must use its argument and not hold on to the object, or it can never be freed.
function T.NewBinder()
	local objects = setmetatable({}, { __mode = "v" })
	local functions = setmetatable({}, { __mode = "k" })
	local count, live = 0, false

	local function bind(object, fn)
		if not functions[object] then
			count = count + 1
			objects[count] = object
		end
		functions[object] = fn
		if live then
			fn(object)
		end
	end

	local function run()
		live = true
		for i = 1, count do
			local object = objects[i]
			if object then
				T.SafeCall(functions[object], object)
			end
		end
		local kept = 0
		for i = 1, count do
			local object = objects[i]
			objects[i] = nil
			if object then
				kept = kept + 1
				objects[kept] = object
			end
		end
		count = kept
	end

	return bind, run
end

-- The English text is the key, so a missing translation shows English.
T.L = setmetatable({}, {
	__index = function(_, key)
		return key
	end,
})

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self, event)
	self:UnregisterEvent(event)
	T.Settings.Init()
	T.Fire("Ready")
end)
