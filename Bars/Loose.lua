--[[-----------------------------------------------------------------------------
	A place of their own for the bars for pet and stances. The game stacks its bars again in a fight, when
	we may not touch them, so the bar itself stays in the stack. Only its buttons, which the game never
	places again, hang on a frame of ours. They still show and hide with their bar.
-----------------------------------------------------------------------------]]

local _, T = ...

local Bars, HUD, Settings, L = T.Bars, T.HUD, T.Settings, T.L
local ipairs, pairs = ipairs, pairs
local scaled = Bars.Scaled

-- Bar -> our frame, and the bars whose buttons hang on it now.
local holders, away = {}, {}

-- In Edit Mode the buttons are at home, where the game's own box is.
local function isAway(bar)
	return Settings.Position(holders[bar].mover.id) ~= nil and not EditModeManagerFrame:IsEditModeActive()
end

local function hang(bar)
	local holder, out = holders[bar], isAway(bar)
	if not out and not away[bar] then
		return
	end
	for _, button in ipairs(bar.actionButtons) do
		local place = button:GetParent()
		local x, y = place:GetCenter()
		button:ClearAllPoints()
		if out and x and bar:GetLeft() then
			local ratio = bar:GetEffectiveScale() / place:GetEffectiveScale()
			button:SetPoint("CENTER", holder, "BOTTOMLEFT", x - bar:GetLeft() * ratio, y - bar:GetBottom() * ratio)
		else
			button:SetPoint("CENTER")
		end
	end
	if out ~= (away[bar] or false) then
		away[bar] = out
		-- What is left in the stack cannot be seen and would catch clicks.
		bar:EnableMouse(not out)
		Bars.FitExtra()
	end
end

-- The frame around the buttons of one of the game's bars.
function Bars.Around(bar)
	return away[bar] and holders[bar] or bar
end

function Bars.PlaceLoose()
	for _, holder in pairs(holders) do
		holder.mover.update()
	end
end

local function add(bar, id, words)
	local holder = CreateFrame("Frame", nil, HUD.Root)
	holders[bar] = holder
	local function fromEdge(side)
		return function()
			local _, factor = T.Size.Screen()
			return (bar[side](bar) or 0) * scaled(bar) / factor
		end
	end
	HUD.Movable(holder, {
		id = id,
		words = words,
		point = "BOTTOMLEFT",
		-- Where the game's bar is.
		inwards = fromEdge("GetLeft"),
		upwards = fromEdge("GetBottom"),
		measure = function()
			local scale = scaled(bar)
			return bar:GetWidth() * scale, bar:GetHeight() * scale
		end,
		off = function()
			return not bar:IsShown() and not Settings.Position(id)
		end,
		radius = 8,
		inside = function()
			hang(bar)
		end,
	})
end

function Bars.LoosenGame()
	add(_G.PetActionBar, "petbar", L["Pet bar"])
	add(_G.StanceBar, "stancebar", L["Stance bar"])
end
