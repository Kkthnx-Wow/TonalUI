--[[-----------------------------------------------------------------------------
	Recruit a Friend: the window with the rewards, and the one that makes the link for a friend.
	The page in the friends window is in Friends.lua.
	The window with the rewards measures what lies on it, so our card hangs on its border.
	The colors of the rewards are the game's.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Look, Theme = T.HUD, T.Bars, T.Look, T.Theme
local ipairs, hooksecurefunc, CreateFrame = ipairs, hooksecurefunc, CreateFrame

-- RADIUS: for Look.Card, the corners of a dialog. TITLE in the units of the window.
local RADIUS, TITLE = 28, 16
-- The pill and the icon of a tab, as in the guild bank.
local PILL_W, PILL_H, PAGE = 52, 32, 24
-- The box with the link is as high as the button beside it. Look.Field adds 4 above and below.
local FIELD = 20

-- ---------------------------------------------------------------------------
-- Rewards
-- ---------------------------------------------------------------------------

local rewards, tabs = {}, {}

local function dressReward(reward)
	rewards[reward] = true
	local button = reward.Button
	Look.Picture(button.Icon, button)
	Bars.Hover(button)
	-- The brown veil over what you have not earned yet. Its icon is gray as well.
	button.IconOverlay:SetTexture(nil)
	Bars.Ring(button.IconBorder, button:GetWidth(), 2)
	Look.Sign(button.CheckMark)
end

local function refreshRewards(window)
	for reward in window.rewardPool:EnumerateActive() do
		if not rewards[reward] then
			dressReward(reward)
		end
		local months, border = reward.Months.Text, reward.Button.IconBorder
		local r, g, b = months:GetTextColor()
		Look.Face(months)
		if r == g and g == b and r < 0.99 then
			-- Not earned yet: the game's gray is too dark on our ground, and its ring white.
			Look.Words(months, "onNightVariant")
			border:SetVertexColor(Theme.Color("nightLine"))
		else
			Look.Calm(months)
		end
	end
end

local function dressTab(tab)
	tabs[tab] = true
	Look.Hide(tab, tab.Icon)
	local glow = tab.BorderGlow
	local spot = CreateFrame("Frame", nil, tab)
	spot:SetSize(PILL_W, PILL_H)
	spot:SetPoint("CENTER", 2, 0)
	local chosen, icon = tab:GetCheckedTexture(), tab.Icon
	Look.Reuse(chosen, "nightContainer", PILL_H / 2, spot)
	chosen:SetDrawLayer("BACKGROUND", 1)
	Look.Press(tab, Look.Light(tab, PILL_H / 2, spot))
	-- The game lets it pulse by its opacity while a reward waits there. It becomes a ring.
	Look.Reuse(glow, "onNight", PILL_H / 2, spot, 0)
	T.Media.Ring(glow, PILL_H / 2, 2)
	icon:ClearAllPoints()
	icon:SetSize(PAGE, PAGE)
	icon:SetPoint("CENTER", spot)
end

-- The rail reaches from the first tab to the last. The game places them again from the top.
local function refreshTabs(window, rail)
	local first, last
	for tab in window.rewardTabPool:EnumerateActive() do
		if not tabs[tab] then
			dressTab(tab)
		end
		if not first or tab:GetTop() > first:GetTop() then
			first = tab
		end
		if not last or tab:GetTop() < last:GetTop() then
			last = tab
		end
	end
	rail:SetShown(first ~= nil)
	if first then
		rail:ClearAllPoints()
		rail:SetPoint("TOP", first, "TOP", 2, 8)
		rail:SetPoint("BOTTOM", last, "BOTTOM", 2, -8)
	end
end

local function dressRewards()
	local window = _G.RecruitAFriendRewardsFrame
	local claim, help = window.ClaimLegacyRewardsButton, window.VersionInfoButton
	Look.Hide(window)
	Look.Hide(window.Border)
	Look.Card(window, RADIUS, window.Border)
	Look.Words(window.Title.Text, "onNight", true, TITLE)
	Look.Words(window.Description.Text, "onNightVariant")
	Look.IconButton(window.CloseButton, "close", 16)
	Look.IconButton(help, "info", 24)

	T.Talk.Main(claim)
	-- What the game lets pulse while something waits for you becomes a ring.
	local glow, radius = claim.YellowGlow, claim:GetHeight() / 2
	Look.Hide(glow)
	local ring = Look.Shape(glow, "onNight", radius)
	T.Media.Ring(ring, radius, 2)
	ring:SetAllPoints(claim)

	local rail = T.Social.Rail(window.Border)
	hooksecurefunc(window, "Refresh", refreshRewards)
	hooksecurefunc(window, "SetUpTabs", function()
		refreshTabs(window, rail)
	end)
	refreshRewards(window)
	refreshTabs(window, rail)
end

-- ---------------------------------------------------------------------------
-- The link for a friend
-- ---------------------------------------------------------------------------

-- White becomes ours. Red says that the link is used up or that you have no room.
local function refreshLink(window)
	for _, text in ipairs({ window.InfoText1, window.InfoText2 }) do
		Look.Calm(text)
	end
end

local function dressLink()
	local window = _G.RecruitAFriendRecruitmentFrame
	local box = window.EditBox
	Look.Hide(window.Border)
	Look.Card(window, RADIUS, window.Border)
	Look.Words(window.Title, "onNight", true, TITLE)
	Look.Words(window.Description, "onNightVariant")
	Look.Words(window.FactionAndRealm, "onNight")
	Look.Face(window.InfoText1)
	Look.Face(window.InfoText2)
	Look.IconButton(window.CloseButton, "close", 16)
	T.Talk.Main(window.GenerateOrCopyLinkButton)
	box:SetHeight(FIELD)
	Look.Field(box, 8, 0)
	Look.Words(box.Instructions, "onNightVariant")
	hooksecurefunc(window, "UpdateRecruitmentInfo", refreshLink)
	refreshLink(window)
end

HUD.Part(function()
	if T.Settings.Get("recruit.on") then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_RecruitAFriend", function()
			T.SafeCall(dressRewards)
			T.SafeCall(dressLink)
		end)
	end
end)
