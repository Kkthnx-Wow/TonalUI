--[[-----------------------------------------------------------------------------
	The game's windows that ask you to come along: a battleground that is ready, who else is
	ready for it, a challenge to a war game, and an invitation to a guild.
	The way into a battleground needs the player's own click on the game's own button, so all
	buttons only change their look and their place. Nothing is written into the game's frames.
	Dialog.kt and DialogTokens.kt in Compose Material3 1.3.2: corners of 28, level 3, 24 around.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look = T.HUD, T.Look
local ipairs, hooksecurefunc, max = ipairs, hooksecurefunc, math.max

-- RADIUS: for Look.Card, the corners of a dialog. The rest in the units of the windows. BESIDE: between
-- a picture and its words. LINE: between two lines that belong together.
local RADIUS, EDGE, GAP, BESIDE, LINE, WORDS, TITLE = 28, 24, 8, 12, 4, 12, 14
-- A picture that stands for the question, as large as the portrait in the ready check. The tabard
-- keeps the size of the game, because it is three pictures that fit each other.
local PICTURE, TABARD = 40, 62

local function place(frame, ...)
	frame:ClearAllPoints()
	frame:SetPoint(...)
end

-- Under each other, from the left. wide: how far the words may reach.
local function words(text, role, wide, medium, size)
	text:SetSize(wide, 0)
	text:SetJustifyH("LEFT")
	Look.Words(text, role, medium, size)
end

local function under(text, above, gap)
	place(text, "TOPLEFT", above, "BOTTOMLEFT", 0, -(gap or LINE))
end

-- How high a text is. At the first login the fonts may not be read yet, so it is one line at least.
local function tall(text, size)
	local says = text:GetText()
	return says and says ~= "" and max(text:GetStringHeight(), size) or 0
end

-- high: how far down the content reaches. Below it the padding of a dialog, the buttons, and the padding again.
local function fit(window, high, button)
	window:SetHeight(high + 2 * EDGE + button:GetHeight())
end

local function quiet(button)
	Look.Button(button, "nightRaised", "nightPrimary", WORDS)
end

-- equal: for words of about the same length. The others share the row by their words.
local function pair(window, yes, no, equal)
	local room = window:GetWidth() - 2 * EDGE - GAP
	if equal then
		yes:SetWidth(room / 2)
		no:SetWidth(room / 2)
	else
		Look.Share(yes, no, room)
	end
	place(yes, "BOTTOMLEFT", EDGE, EDGE)
	place(no, "BOTTOMRIGHT", -EDGE, EDGE)
end

local function close(button)
	Look.IconButton(button, "close", 16)
	place(button, "TOPRIGHT", -10, -10)
end

-- ---------------------------------------------------------------------------
-- A battleground is ready
-- ---------------------------------------------------------------------------

-- The game sets the picture of the role, the place of the button and the height each time, and never reads the
-- height again (PVPHelper.lua:355-448). Its height leaves a hole where there is no role.
local function refreshMatch(window)
	T.Roles.Swap(window.roleIcon.texture)
	pair(window, window.enterButton, window.leaveButton)
	if not window.leaveButton:IsShown() then
		place(window.enterButton, "BOTTOMRIGHT", -EDGE, EDGE)
	end
	local info = window.instanceInfo
	local high = EDGE + tall(window.label, TITLE)
	if info:IsShown() then
		high = high + GAP + tall(info.name, TITLE) + LINE + tall(info.statusText, WORDS)
	end
	if window.roleIcon:IsShown() then
		high = high + BESIDE + PICTURE
	end
	fit(window, high, window.enterButton)
end

local function dressMatch()
	local window = _G.PVPReadyDialog
	local info, wide = window.instanceInfo, window:GetWidth() - 2 * EDGE
	Look.Hide(window)
	Look.Hide(window.Border)
	Look.Hide(info)
	Look.Card(window, RADIUS)
	close(window.closeButton)
	place(window.label, "TOPLEFT", EDGE, -EDGE)
	words(window.label, "onNight", wide - EDGE, true, TITLE)
	words(info.name, "onNight", wide, false, TITLE)
	under(info.name, window.label, GAP)
	words(info.statusText, "onNightVariant", wide, false, WORDS)
	under(info.statusText, info.name)

	local icon = window.roleIcon
	icon:SetSize(PICTURE, PICTURE)
	under(icon, info.statusText, BESIDE)
	Look.Words(window.roleDescription, "onNightVariant", false, WORDS)
	place(window.roleDescription, "BOTTOMLEFT", icon, "RIGHT", BESIDE, LINE / 2)
	Look.Words(window.roleLabel, "onNight", true, WORDS)
	place(window.roleLabel, "TOPLEFT", icon, "RIGHT", BESIDE, -LINE / 2)

	-- Entering is what the player has waited for, and it takes nothing away.
	Look.Button(window.enterButton, "nightPrimary", "night", WORDS)
	quiet(window.leaveButton)
	hooksecurefunc("PVPReadyDialog_Display", refreshMatch)
end

-- ---------------------------------------------------------------------------
-- Who is ready for it
-- ---------------------------------------------------------------------------

local function dressCount(button)
	T.Roles.Swap(button.Texture)
	Look.Words(button.Count, "onNight", false, WORDS)
end

-- What the player sees is a frame in the window, which is much higher.
local function dressGroup()
	local window, status = _G.PVPReadyPopup, _G.ReadyStatus
	Look.Hide(status.Border)
	Look.Card(status, RADIUS)
	Look.Words(status.ReadyCheck, "onNight", true, TITLE)
	close(status.CloseButton)
	Look.Words(window.RolelessButton.Count, "onNight", false, WORDS)
	-- The game makes a button when it first needs one, and that takes this over.
	hooksecurefunc(_G.PvpRoleButtonWithCountMixin, "Setup", dressCount)
end

-- ---------------------------------------------------------------------------
-- A challenge to a war game
-- ---------------------------------------------------------------------------

-- The game colors the names in the question.
local function dressChallenge()
	local window = _G.PVPFramePopup
	local icon = window.ringIcon
	Look.Hide(window, icon)
	Look.Hide(window.Border)
	Look.Card(window, RADIUS)
	icon:SetSize(PICTURE, PICTURE)
	place(icon, "TOPLEFT", EDGE, -EDGE)
	local button = window.minimizeButton
	button:SetSize(20, 20)
	close(button)
	place(window.title, "TOPLEFT", icon, "TOPRIGHT", BESIDE, 0)
	words(window.title, "onNight", window:GetWidth() - 3 * EDGE - PICTURE - BESIDE, false, WORDS)
	words(window.timer, "onNightVariant", 0, false, WORDS)
	under(window.timer, window.title, GAP)
	local accept, decline = _G.PVPFramePopupAcceptButton, _G.PVPFramePopupDeclineButton
	quiet(accept)
	quiet(decline)
	pair(window, accept, decline, true)
end

-- ---------------------------------------------------------------------------
-- An invitation to a guild
-- ---------------------------------------------------------------------------

-- The game sets the height before it shows the window (GuildInviteFrame.lua:19-36). Without points and warning
-- that leaves a hole.
local function onGuild(window)
	local join = _G.GuildInviteFrameJoinButton
	pair(window, join, _G.GuildInviteFrameDeclineButton)
	if not window.Points:IsShown() and tall(_G.GuildInviteFrameWarningText, WORDS) == 0 then
		local beside = TITLE + LINE + tall(_G.GuildInviteFrameInviteText, WORDS) + LINE + tall(_G.GuildInviteFrameGuildName, TITLE)
		fit(window, EDGE + max(TABARD, beside), join)
	end
end

local function dressGuild()
	local window = _G.GuildInviteFrame
	local cloth = _G.GuildInviteFrameTabardBackground
	Look.Hide(window)
	-- The other two hang on the first. Their colors are those of the guild.
	for _, part in ipairs({ cloth, _G.GuildInviteFrameTabardEmblem, _G.GuildInviteFrameTabardBorder }) do
		part:SetAlpha(1)
	end
	Look.Card(window, RADIUS)
	place(cloth, "TOPLEFT", EDGE, -EDGE)

	local wide = window:GetWidth() - 2 * EDGE - TABARD - BESIDE
	local inviter, question, guild = _G.GuildInviteFrameInviterName, _G.GuildInviteFrameInviteText, _G.GuildInviteFrameGuildName
	place(inviter, "TOPLEFT", cloth, "TOPRIGHT", BESIDE, 0)
	words(inviter, "onNight", wide, true, TITLE)
	-- One line, because the game shows the whole name on a tooltip when it had to cut it.
	inviter:SetHeight(TITLE)
	words(question, "onNightVariant", wide, false, WORDS)
	under(question, inviter)
	words(guild, "onNight", wide, true, TITLE)
	under(guild, question)

	-- Guilds only have these points where the game has achievements for them.
	local points = window.Points
	Look.Words(points.Title, "onNightVariant", false, WORDS)
	Look.Words(points.Text, "onNight", true, TITLE)
	points.Icon:SetSize(24, 24)
	-- One line below the tabard, above the warning.
	place(points, "LEFT", window, "TOPLEFT", EDGE, -103)
	place(points.Title, "LEFT")
	place(points.Text, "LEFT", points.Title, "RIGHT", GAP, 0)
	local warning = _G.GuildInviteFrameWarningText
	place(warning, "TOPLEFT", EDGE, -120)
	words(warning, "onNight", window:GetWidth() - 2 * EDGE, false, WORDS)
	warning:SetHeight(50)
	warning:SetJustifyV("TOP")

	quiet(_G.GuildInviteFrameJoinButton)
	quiet(_G.GuildInviteFrameDeclineButton)
	window:HookScript("OnShow", onGuild)
end

-- ---------------------------------------------------------------------------

HUD.Part(function()
	if T.Settings.Get("dialogs.on") then
		T.SafeCall(dressMatch)
		T.SafeCall(dressGroup)
		T.SafeCall(dressChallenge)
		T.SafeCall(dressGuild)
	end
end)
