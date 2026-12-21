--[[-----------------------------------------------------------------------------
	The parts around the playing field: status bar, quick settings, minimap and experience.
	This file knows which of them run, and how much room they take at the edges.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, dp = T.HUD, T.dp
local Get = T.Settings.Get

local Shell = {}
T.Shell = Shell

-- In dp. MARGIN is what parts keep from the edge and from each other, PAD what the map keeps
-- from the edge of its card.
Shell.High, Shell.MARGIN, Shell.PAD = 28, 8, 4

-- What ran when the HUD was built. These options need a reload.
local on = {}

-- Runs before the other parts, because the action bars ask how much room is left.
HUD.Part(function()
	-- The game has another interface for a controller.
	local mouse = not InputUtil.IsGamepadUIEnabled()
	on.status = mouse and Get("status.on")
	on.map = mouse and Get("map.on")
	on.tracker = mouse and Get("tracker.on") and Get("tracker.card")
	on.experience = Get("xp.on") and T.Bars.Wanted()
end)

-- For a part that can only tell once it stands.
function Shell.TurnOn(part)
	on[part] = true
end

-- part: status, map, experience, buffs or tracker.
function Shell.IsOn(part)
	return on[part] or false
end

-- The height of the status bar in pixels.
function Shell.Top()
	return on.status and dp(Shell.High) or 0
end

-- The side of the minimap's card in pixels.
function Shell.MapSize()
	return dp(Get("map.size")) + 2 * dp(Shell.PAD)
end

local function mapInCorner()
	return on.map and not T.Settings.Position("minimap")
end

-- How far the map in its corner reaches to the left and down, in pixels.
function Shell.MapReach()
	if not mapInCorner() then
		return 0, 0
	end
	local size = Shell.MapSize() + dp(Shell.MARGIN)
	return size, Shell.Top() + size
end

-- A place for what the game should keep but not show.
local attic
function Shell.PutAway(frame)
	if not attic then
		attic = CreateFrame("Frame", nil, UIParent)
		attic:Hide()
	end
	frame:SetParent(attic)
end

-- Shows the game's tooltip under a part. fill(tooltip) writes it.
function Shell.ShowTip(owner, fill)
	local tip = GameTooltip
	tip:SetOwner(owner, "ANCHOR_NONE")
	tip:ClearAllPoints()
	local low = owner:GetBottom() < HUD.Root:GetHeight() / 2
	local right = owner:GetLeft() > HUD.Root:GetWidth() / 2
	local side = right and "RIGHT" or "LEFT"
	tip:SetPoint((low and "BOTTOM" or "TOP") .. side, owner, (low and "TOP" or "BOTTOM") .. side, 0, low and dp(4) or -dp(4))
	fill(tip)
	tip:Show()
end

function Shell.HideTip(owner)
	if GameTooltip:IsOwned(owner) then
		GameTooltip:Hide()
	end
end
