--[[-----------------------------------------------------------------------------
	Bars that only show under the pointer or in combat. A faded bar is see-through and not
	hidden, because nothing may be hidden in combat, and so that it still casts.
-----------------------------------------------------------------------------]]

local _, T = ...

local Bars = T.Bars
local pairs, After = pairs, C_Timer.After

-- How often to look whether the pointer is still there, in seconds.
local LOOK = 0.2

-- bar -> its spring, and the bars under the pointer.
local springs, under = {}, {}
local fighting, dragging = false, false

local function wanted(bar)
	local mode = T.Settings.Get(bar.def.id .. ".show")
	if mode == "always" or dragging or under[bar] or (mode == "combat" and fighting) then
		return 1
	end
	return 0
end

local function update(bar)
	springs[bar]:To(wanted(bar))
end

function Bars.UpdateFades()
	for bar in pairs(springs) do
		update(bar)
	end
end

-- The spells of an open flyout belong to its bar.
local function holds(bar)
	local opener = Bars.Kit:GetFlyoutOpener()
	return bar:IsMouseOver() or (opener and opener:GetParent() == bar and Bars.Kit:IsMouseOverFlyout())
end

local function look(bar)
	if holds(bar) then
		After(LOOK, function()
			look(bar)
		end)
	else
		under[bar] = nil
		update(bar)
	end
end

local function onEnter(button)
	local bar = button:GetParent()
	if not under[bar] then
		under[bar] = true
		update(bar)
		After(LOOK, function()
			look(bar)
		end)
	end
end

function Bars.AddFade(bar)
	springs[bar] = T.Spring.New("effectsSlow", 1, function(value)
		bar:SetAlpha(value)
	end)
	for _, button in pairs(bar.buttons) do
		button:HookScript("OnEnter", onEnter)
	end
	springs[bar]:Snap(wanted(bar))
end

local EVENTS = {
	PLAYER_REGEN_DISABLED = function()
		fighting = true
	end,
	PLAYER_REGEN_ENABLED = function()
		fighting = false
	end,
	ACTIONBAR_SHOWGRID = function()
		dragging = true
	end,
	ACTIONBAR_HIDEGRID = function()
		dragging = false
	end,
}

function Bars.WatchFades()
	-- After a reload in a fight nothing announces it.
	fighting = UnitAffectingCombat("player")
	local watcher = CreateFrame("Frame")
	for event in pairs(EVENTS) do
		watcher:RegisterEvent(event)
	end
	watcher:SetScript("OnEvent", function(_, event)
		EVENTS[event]()
		Bars.UpdateFades()
	end)
	Bars.UpdateFades()
end
