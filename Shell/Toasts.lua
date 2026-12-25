--[[-----------------------------------------------------------------------------
	The game's toasts (loot, achievements, recipes, mounts and the like) on our card, in one
	column below our notifications. The game still makes, fills and times them; only their look
	and their place are ours. None of these frames is protected.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Media, Notify, dp = T.HUD, T.Media, T.Notify, T.dp
local ipairs, max = ipairs, math.max
local hooksecurefunc = hooksecurefunc
local Get = T.Settings.Get

-- In dp.
local RADIUS, GAP = 12, 8

-- Pictures the game shows again on every toast (its setup and its intro both call Show), so
-- they move to a frame that never shows. Keys as the game's templates name them.
local ART = {
	"Background", "PvPBackground", "RatedPvPBackground", "BGAtlas", "glow", "shine", "Sheen",
	"BaseQualityBorder", "UpgradeQualityBorder", "BorderGlow", "GuildBanner", "GuildBorder",
	"Arrow1", "Arrow2", "Arrow3", "Arrow4", "Arrow5",
}

local hidden
-- Whether one of the toasts in our column is on the screen.
local shown = false
local dressed = setmetatable({}, { __mode = "k" })

local function away(region)
	if region and region.SetParent and region.IsObjectType and region:IsObjectType("Texture") then
		region:SetParent(hidden)
	end
end

-- The main picture of a toast, wherever its template keeps it.
local function iconOf(frame)
	local icon = frame.Icon
	if icon and icon.Texture then
		return icon.Texture
	elseif frame.lootItem and frame.lootItem.Icon then
		return frame.lootItem.Icon
	end
	return icon or frame.dungeonTexture
end

local function dress(frame)
	if dressed[frame] then
		return
	end
	dressed[frame] = true
	for _, key in ipairs(ART) do
		away(frame[key])
	end
	if frame.glowFrame then
		away(frame.glowFrame.glow)
	end
	if frame.Icon and frame.Icon.Overlay then
		away(frame.Icon.Overlay)
	end
	-- Coins and honor have a ring around the picture; items keep theirs, it tells the quality.
	if frame.Amount then
		away(frame.IconBorder)
	end
	-- Other kinds: a picture that covers most of the toast is its background.
	local width = frame:GetWidth()
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType("Texture") and region:GetWidth() >= 0.8 * width then
			away(region)
		end
	end
	local icon = iconOf(frame)
	if icon and icon.IsObjectType and icon:IsObjectType("Texture") then
		Media.ClipIcon(icon, frame)
	end
	local card = HUD.Layer(frame)
	card:SetAllPoints(frame)
	card:SetFrameLevel(max(0, frame:GetFrameLevel() - 1))
	HUD.Backdrop(card, RADIUS, 2, "night")
end

-- The game stacks its toasts upward from the middle of the screen. Ours go downward from
-- below our cards. The game calls this on every toast that comes or goes.
local function stack()
	local holder = Notify.Holder()
	local column = holder and _G.AlertFrame
	if not column or not column.alertFrameSubSystems then
		return
	end
	local scale = HUD.Root:GetEffectiveScale()
	local y, any = Notify.Reach(), false
	for _, system in ipairs(column.alertFrameSubSystems) do
		local pool = system.alertFramePool
		if pool then
			for frame in pool:EnumerateActive() do
				if frame:IsShown() then
					-- Offsets count in the toast's own units, the reach in those of our root.
					local own = frame:GetEffectiveScale() / scale
					frame:ClearAllPoints()
					frame:SetPoint("TOP", holder, "TOP", 0, -y / own)
					y, any = y + frame:GetHeight() * own + dp(GAP), true
				end
			end
		end
	end
	shown = any
	if not any then
		Notify.PlaceLate()
	end
end

HUD.Part(function()
	if not Get("notify.on") or not Get("notify.toasts") or not Notify.Holder() then
		return
	end
	local column = _G.AlertFrame
	if not column or not column.UpdateAnchors or not _G.AlertFrame_ShowNewAlert then
		return
	end
	hidden = CreateFrame("Frame")
	hidden:Hide()
	-- Only toasts of the column in the middle. Those by the chat (friends, the world refresh
	-- warning, voice chat) have their own look in Chat/Alerts or keep the game's.
	hooksecurefunc("AlertFrame_ShowNewAlert", function(frame)
		local queue = frame.queue
		if queue and queue.GetAlertContainer and queue:GetAlertContainer() == column then
			dress(frame)
			stack()
		end
	end)
	hooksecurefunc(column, "UpdateAnchors", stack)
	for _, message in ipairs({ "NotificationsMoved", "HudChanged", "PlacesChanged", "SizeChanged" }) do
		T.Listen(message, stack)
	end
end)

T.Toasts = { Stack = stack, AnyShown = function()
	return shown
end, Dressed = function(frame)
	return dressed[frame] == true
end }
