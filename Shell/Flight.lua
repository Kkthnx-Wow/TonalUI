--[[-----------------------------------------------------------------------------
	How long a flight still takes. The game does not say, so every route is measured on the first
	flight and remembered. A card shows it on the way, the flight map before it.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Shell, Controls, Theme, Settings, dp = T.L, T.HUD, T.Shell, T.Controls, T.Theme, T.Settings, T.dp
local max, min, floor, ceil, type, wipe = math.max, math.min, math.floor, math.ceil, type, wipe
local strmatch, GetTime, UnitOnTaxi = string.match, GetTime, UnitOnTaxi

-- In dp. SHARE: how much of the card the words at the right may take.
local SHARE = 0.6
-- As wide as the castbar, and ABOVE: its middle over the middle of that, with 8 between them.
local WIDTH, HEIGHT, RADIUS, ABOVE = HUD.CARD, 48, 16, 56
-- In seconds: how often it looks, how long a flight has to begin, and what is too short to be one.
local BEAT, WAIT, SHORT = 0.5, 10, 5

local card
-- Places by their number on the open map, and the one the player is at.
local names, here = {}, nil
-- from, to, asked and began: times, takes: seconds if known, early: the player wants to get off before the end,
-- landed: when the game first said so, as it may say it for a moment at a stop on the way.
local flight
local clock

-- "from > to" in the language of the game.
local function known(from, to)
	local takes = Settings.Flights()[from .. " > " .. to]
	return type(takes) == "number" and takes >= SHORT and takes or nil
end

local function span(seconds)
	seconds = max(0, seconds)
	return ("%d:%02d"):format(floor(seconds / 60), seconds % 60)
end

-- ---------------------------------------------------------------------------
-- The card
-- ---------------------------------------------------------------------------

-- Without a bar the words stand in the middle.
local function placeWords()
	local bar = card.bar:IsShown()
	card.note:ClearAllPoints()
	card.title:ClearAllPoints()
	if bar then
		card.note:SetPoint("TOPRIGHT", card, "TOPRIGHT", -dp(16), -dp(9))
		card.title:SetPoint("TOPLEFT", card, "TOPLEFT", dp(16), -dp(8))
	else
		card.note:SetPoint("RIGHT", card, "RIGHT", -dp(16), 0)
		card.title:SetPoint("LEFT", card, "LEFT", dp(16), 0)
	end
	card.title:SetPoint("RIGHT", card.note, "LEFT", -dp(8), 0)
end

local function draw()
	local passed = GetTime() - flight.began
	local takes = not flight.early and flight.takes
	if card.bar:IsShown() ~= (takes and true or false) then
		card.bar:SetShown(takes and true or false)
		placeWords()
	end
	if flight.early then
		card.note:SetText(L["Landing early"])
	elseif not takes then
		card.note:SetText(L["In the air for %s"]:format(span(passed)))
	elseif passed < takes then
		card.note:SetText(L["Landing in %s"]:format(span(ceil(takes - passed))))
	else
		card.note:SetText(L["Landing soon"])
	end
	card.note:SetWidth(0)
	card.note:SetWidth(min(ceil(card.note:GetStringWidth()) + 1, dp(WIDTH * SHARE)))
	if takes then
		card.bar:SetEmpty(passed <= 0)
		card.bar:SetMinMaxValues(0, takes)
		card.bar:SetValue(passed < takes and passed or takes, card.bar.smoothing)
	end
end

local function finish()
	clock:Cancel()
	clock, flight = nil, nil
	card:Hide()
end

local function beat()
	local time, flies = GetTime(), UnitOnTaxi("player")
	if not flight.began then
		if flies then
			flight.began = time
			-- Without the zone, which stands behind a comma.
			card.title:SetText(strmatch(flight.to, "^(.-),%s") or flight.to)
			card.bar:SetGlide(false)
			draw()
			card.bar:SetGlide(true)
			card:Show()
		elseif time - flight.asked > WAIT then
			finish()
		end
	elseif flies then
		flight.landed = nil
		draw()
	elseif not flight.landed then
		flight.landed = time
	else
		local took = flight.landed - flight.began
		if not flight.early and took >= SHORT then
			Settings.Flights()[flight.from .. " > " .. flight.to] = floor(took + 0.5)
		end
		finish()
	end
end

-- ---------------------------------------------------------------------------
-- The map
-- ---------------------------------------------------------------------------

local function read()
	here = nil
	wipe(names)
	for i = 1, NumTaxiNodes() do
		names[i] = TaxiNodeName(i)
		if TaxiNodeGetType(i) == "CURRENT" then
			here = names[i]
		end
	end
end

local function onTake(index)
	local to = names[index]
	if here and to and to ~= here and not (flight and flight.began) then
		flight = { from = here, to = to, asked = GetTime(), takes = known(here, to) }
		clock = clock or C_Timer.NewTicker(BEAT, function()
			T.SafeCall(beat)
		end)
	end
end

-- Below what the game wrote about a place, while its tooltip is open.
local function tell(index)
	local to = names[index]
	local takes = here and to and to ~= here and known(here, to)
	if takes and GameTooltip:IsShown() then
		Shell.Pair(GameTooltip, L["Flight time"], span(takes))
		GameTooltip:Show()
	end
end

-- ---------------------------------------------------------------------------

local function inside(self)
	placeWords()
	self.bar:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", dp(16), dp(11))
	self.bar:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -dp(16), dp(11))
end

local function paint(bar)
	bar:SetLook(Theme.Color("primary"))
end

-- The two maps for flights (Windows/Trainer.lua). Both call this to fly.
local function listen()
	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("TAXIMAP_OPENED")
	watcher:SetScript("OnEvent", function()
		T.SafeCall(read)
	end)
	hooksecurefunc("TakeTaxiNode", function(index)
		T.SafeCall(onTake, index)
	end)
	hooksecurefunc("TaxiRequestEarlyLanding", function()
		if flight then
			flight.early = true
		end
	end)
	hooksecurefunc("TaxiNodeOnButtonEnter", function(button)
		T.SafeCall(tell, button:GetID())
	end)
	EventUtil.ContinueOnAddOnLoaded("Blizzard_FlightMap", function()
		hooksecurefunc(_G.FlightMap_FlightPointPinMixin, "OnMouseEnter", function(pin)
			T.SafeCall(tell, pin.taxiNodeData.slotIndex)
		end)
	end)
end

HUD.Part(function()
	if not Settings.Get("flight.on") then
		return
	end
	card = CreateFrame("Frame", "TonalUIFlight", HUD.Root)
	card:Hide()
	HUD.Backdrop(card, RADIUS)
	card.title = Controls.Label(card, "titleSmall", "onSurface")
	card.title:SetWordWrap(false)
	card.note = Controls.Label(card, "labelMedium", "onSurfaceVariant")
	card.note:SetWordWrap(false)
	card.bar = T.Bar.New(card, 8)
	Theme.Bind(card.bar, paint)
	HUD.Movable(card, {
		id = "flight",
		words = L["Flight time"],
		x = 0,
		upwards = function()
			return HUD.CastPlace() + ABOVE
		end,
		width = WIDTH,
		height = HEIGHT,
		radius = RADIUS,
		inside = inside,
	})
	T.Pad.OnMoved(card.mover.update)
	listen()
end)
