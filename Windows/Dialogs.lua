--[[-----------------------------------------------------------------------------
	The game's small windows: splitting a stack, a ready check, choosing a role, an invitation
	with roles, petitions, the guild registrar, the tabard designer, the way back from being a
	ghost, and what led to a death.
	Each answers something, so its buttons only change their look: no script is replaced and
	nothing is written into the game's frames. The dungeon's own ready windows belong to
	Blizzard_GroupFinder, which does not load on Forever.
	Dialog.kt and DialogTokens.kt in Compose Material3 1.3.2: corners of 28, level 3.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media = T.HUD, T.Look, T.Media
local ipairs, pairs, hooksecurefunc, CreateFrame = ipairs, pairs, hooksecurefunc, CreateFrame

-- RADIUS: for Look.Card, the corners of a dialog. The rest in the units of the windows. FIELD, ROW: a
-- field and a line to click.
local RADIUS, FIELD, ROW, WORDS, TITLE = 28, 4, 4, 12, 14
-- Between two buttons, and around the buttons below a panel: the game leaves 28 for 22 of button.
local GAP, FOOT = 8, 3
-- A role: its icon above and the mark below fill the game's button of 70. Material's radio button
-- is 20 wide, and 18 is the box to tick everywhere else in the game's windows.
local ROLE, MARK = 48, 18
-- The pictures of a mark are 20 for 18 of ring or box.
local PICTURE = MARK * 20 / 18

local function place(frame, ...)
	frame:ClearAllPoints()
	frame:SetPoint(...)
end

-- Not filled: no answer may look like the better one, as in Popups.
local function answer(button)
	Look.Button(button, "nightRaised", "nightPrimary", WORDS)
end

local function pair(left, right, width)
	for _, button in ipairs({ left, right }) do
		button:SetWidth(width)
		answer(button)
	end
end

-- ---------------------------------------------------------------------------
-- Splitting a stack
-- ---------------------------------------------------------------------------

-- The card is 172 wide. The arrows stand as far from its sides as the buttons.
local ARROW, NUMBER, SIDE, MIDDLE = 24, 28, 76, 48

-- The game puts everything back in its place each time the window opens. In whole stacks a
-- second line says how many items that makes.
local function placeSplit(window)
	local many = window.StackItemCountText:IsShown()
	local y = many and 30 or 18
	place(window.LeftButton, "LEFT", window, "CENTER", -SIDE, y)
	place(window.RightButton, "RIGHT", window, "CENTER", SIDE, y)
	place(window.StackSplitText, "CENTER", window, "CENTER", 0, y)
	place(window.StackItemCountText, "CENTER", window, "CENTER", 0, y - 26)
	place(window.OkayButton, "LEFT", window, "BOTTOM", -SIDE, 28)
	place(window.CancelButton, "RIGHT", window, "BOTTOM", SIDE, 28)
end

local function dressSplit()
	local window = _G.StackSplitFrame
	Look.Hide(window)
	Look.Card(window, RADIUS)
	local spot = CreateFrame("Frame", nil, window)
	spot:SetPoint("CENTER", window.StackSplitText)
	spot:SetSize(2 * MIDDLE, NUMBER)
	Look.Shape(window, "nightRaised", FIELD):SetAllPoints(spot)
	for button, icon in pairs({ [window.LeftButton] = "remove", [window.RightButton] = "add" }) do
		button:SetSize(ARROW, ARROW)
		Look.IconButton(button, icon, 18)
	end
	pair(window.OkayButton, window.CancelButton, SIDE - GAP / 2)
	Look.Words(window.StackSplitText, "onNight", true, TITLE)
	Look.Words(window.StackItemCountText, "onNightVariant")
	hooksecurefunc(window, "ChooseFrameType", placeSplit)
	placeSplit(window)
end

-- ---------------------------------------------------------------------------
-- Ready check
-- ---------------------------------------------------------------------------

-- The portrait of who asks stands 16 from the corner, and the words begin beside it.
local EDGE, PORTRAIT, BESIDE, ANSWER = 16, 40, 67, 116

local function shareReady(window)
	Look.Share(window.YesButton, window.NoButton, 2 * ANSWER)
end

local function dressReady()
	local window = _G.ReadyCheckListenerFrame
	local title, text = window.TitleContainer.TitleText, window.Text
	Look.Hide(window)
	window.NineSlice:SetAlpha(0)
	Look.Card(window, RADIUS)
	local portrait = window.PortraitContainer.Portrait
	portrait:SetSize(PORTRAIT, PORTRAIT)
	place(portrait, "TOPLEFT", EDGE, -EDGE)
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", window, "TOPLEFT", BESIDE, -EDGE)
	title:SetPoint("TOPRIGHT", window, "TOPRIGHT", -EDGE, -EDGE)
	title:SetJustifyH("LEFT")
	Look.Words(title, "onNight", true, TITLE)
	place(text, "TOPLEFT", BESIDE, -37)
	text:SetJustifyH("LEFT")
	Look.Words(text, "onNightVariant")
	pair(window.YesButton, window.NoButton, ANSWER)
	place(window.YesButton, "BOTTOMLEFT", BESIDE, EDGE)
	place(window.NoButton, "BOTTOMRIGHT", -EDGE, EDGE)
	-- With a controller a sign stands beside the words, and then halves are too short in some languages.
	if T.Pad.On() then
		window:HookScript("OnShow", shareReady)
	end
end

-- ---------------------------------------------------------------------------
-- Roles, in the role check and in an invitation
-- ---------------------------------------------------------------------------

local ROLES = { Tank = "TANK", Healer = "HEALER", DPS = "DAMAGER" }

-- The size of a picture in pixels, which decides the file.
local function drawRole(picture, button, role, faint)
	if picture then
		picture:ClearAllPoints()
		picture:SetPoint("TOP", button)
		picture:SetSize(ROLE, ROLE)
		Media.Role(picture, role, ROLE * button:GetEffectiveScale() / T.Size.Root:GetEffectiveScale())
		picture:SetAlpha(faint and T.Controls.DisabledContent or 1)
	end
end

local function drawMark(check, picture, role, file)
	if picture then
		-- The mark in an invitation has a scale of its own.
		local scale = check:GetScale()
		Look.Reuse(picture, role, FIELD, check)
		picture:SetTexture(file)
		picture:ClearTextureSlice()
		picture:SetScale(1)
		Look.Place(picture, PICTURE / scale, PICTURE / scale, check)
	end
end

-- radio: only one of them can be chosen.
local function drawCheck(check, radio)
	local box, tick = radio and Media.MenuRing or Media.MenuBox, radio and Media.MenuDot or Media.MenuTicked
	drawMark(check, check:GetNormalTexture(), "onNightVariant", box)
	drawMark(check, check:GetPushedTexture(), "onNight", box)
	drawMark(check, check:GetCheckedTexture(), "nightPrimary", tick)
	drawMark(check, check:GetDisabledCheckedTexture(), "nightFaint", tick)
	local light = check:GetHighlightTexture()
	if light then
		Look.Relight(light, check:GetHeight() / 2, check)
	end
end

-- Both windows call their buttons the same. The first one stands so that all three are centered.
local function eachRole(name, fn)
	for key, role in pairs(ROLES) do
		fn(_G[name .. "RoleButton" .. key], role)
	end
end

local function dressRole(button)
	Look.Light(button, 12)
	local check = button.checkButton
	place(check, "CENTER", button, "BOTTOM", 0, MARK / 2 / check:GetScale())
end

local function dressRoles(name, y)
	eachRole(name, dressRole)
	place(_G[name .. "RoleButtonTank"], "TOPLEFT", 33, y)
end

local function dressPoll()
	local popup = _G.RolePollPopup
	Look.Hide(popup.Border)
	Look.Card(popup, RADIUS, popup.Border)
	for _, region in ipairs({ popup:GetRegions() }) do
		if region:IsObjectType("FontString") then
			Look.Words(region, "onNight", true, TITLE)
		end
	end
	Look.IconButton(popup.CloseButton, "close", 16)
	place(popup.CloseButton, "TOPRIGHT", -10, -10)
	answer(popup.acceptButton)
	dressRoles("RolePollPopup", -39)
	eachRole("RolePollPopup", function(button, role)
		drawCheck(button.checkButton, true)
		drawRole(button:GetNormalTexture(), button, role)
	end)
	-- The game sets the picture again each time it asks. It is paler for a role that your class
	-- cannot have or is not made for.
	hooksecurefunc("RolePollPopupRoleButton_Enable", function(button, recommended)
		eachRole("RolePollPopup", function(one, role)
			if one == button then
				drawRole(button:GetNormalTexture(), button, role, not recommended)
			end
		end)
	end)
	hooksecurefunc("RolePollPopupRoleButton_Disable", function(button)
		eachRole("RolePollPopup", function(one, role)
			if one == button then
				drawRole(button:GetNormalTexture(), button, role, true)
			end
		end)
	end)
end

local function dressInvite()
	local popup = _G.LFGInvitePopup
	Look.Hide(popup.Border)
	Look.Card(popup, RADIUS, popup.Border)
	Look.Words(_G.LFGInvitePopupText, "onNight")
	Look.Words(popup.QueueWarningText, "onNightVariant")
	pair(_G.LFGInvitePopupAcceptButton, _G.LFGInvitePopupDeclineButton, 115)
	place(_G.LFGInvitePopupAcceptButton, "BOTTOMRIGHT", popup, "BOTTOM", -GAP / 2, 15)
	place(_G.LFGInvitePopupDeclineButton, "BOTTOMLEFT", popup, "BOTTOM", GAP / 2, 15)
	dressRoles("LFGInvitePopup", -55)
	eachRole("LFGInvitePopup", function(button, role)
		drawCheck(button.checkButton, false)
		drawRole(button:GetNormalTexture(), button, role)
		drawRole(button:GetDisabledTexture(), button, role, true)
	end)
	-- The game makes them boxes or rings for each invitation.
	hooksecurefunc("LFGInvitePopup_Update", function(_, _, _, _, several)
		eachRole("LFGInvitePopup", function(button)
			drawCheck(button.checkButton, not several)
		end)
	end)
end

-- ---------------------------------------------------------------------------
-- Papers: petition and guild registrar
-- ---------------------------------------------------------------------------

-- The game puts the name into a text of its own instead of the title. picture: the round one.
local function dressPaper(window, picture, name, y)
	local C, Talk = T.Character, T.Talk
	Talk.Window(window, y or Talk.ALONE, picture)
	picture:SetSize(C.PORTRAIT, C.PORTRAIT)
	place(picture, "TOPLEFT", C.EDGE, -9)
	name:ClearAllPoints()
	name:SetPoint("LEFT", window, "TOPLEFT", C.WORDS, y or Talk.ALONE)
	name:SetPoint("RIGHT", window, "TOPRIGHT", -40, y or Talk.ALONE)
	name:SetHeight(C.TITLE + 4)
	name:SetJustifyH("LEFT")
	name:SetWordWrap(false)
	Look.Words(name, "onNight", true, C.TITLE)
	Talk.Panel(window, C.EDGE, -60, -C.EDGE, 28)
	-- It only decorates in the game: nothing here scrolls.
	if window.ScrollBar then
		window.ScrollBar:SetAlpha(0)
	end
end

local function dressPetition()
	local window, Talk = _G.PetitionFrame, T.Talk
	dressPaper(window, _G.PetitionFramePortrait, _G.PetitionFrameNpcNameText)
	for _, name in ipairs({ "CharterTitle", "MasterTitle", "MemberTitle" }) do
		Look.Words(_G["PetitionFrame" .. name], "onNight", true, TITLE)
	end
	Talk.Texts("onNightVariant", "PetitionFrameCharterName", "PetitionFrameMasterName", "PetitionFrameInstructions")
	for i = 1, 9 do
		Look.Words(_G["PetitionFrameMemberName" .. i], "onNightVariant")
	end
	place(_G.PetitionFrameCharterTitle, "TOPLEFT", 20, -72)
	local sign, request, rename, cancel = _G.PetitionFrameSignButton, _G.PetitionFrameRequestButton, _G.PetitionFrameRenameButton, _G.PetitionFrameCancelButton
	Talk.Main(sign)
	Talk.Main(request)
	Talk.Side(rename)
	Talk.Side(cancel)
	place(sign, "BOTTOMLEFT", GAP, FOOT)
	place(request, "BOTTOMLEFT", GAP, FOOT)
	place(cancel, "BOTTOMRIGHT", -GAP, FOOT)
	place(rename, "LEFT", request, "RIGHT", GAP / 2, 0)
	rename:SetPoint("RIGHT", cancel, "LEFT", -GAP / 2, 0)
end

local function dressService(button)
	Look.Relight(button:GetHighlightTexture(), ROW, button)
	Look.Words(button:GetFontString(), "onNight")
end

local function dressRegistrar()
	local window, Talk = _G.GuildRegistrarFrame, T.Talk
	dressPaper(window, _G.GuildRegistrarFramePortrait, _G.GuildRegistrarFrameNpcNameText)
	Look.Words(_G.AvailableServicesText, "onNight", true, TITLE)
	Talk.Texts("onNightVariant", "GuildRegistrarText", "GuildRegistrarPurchaseText", "GuildRegistrarCostLabel")
	dressService(_G.GuildRegistrarButton1)
	dressService(_G.GuildRegistrarButton2)
	Talk.Coins(_G.GuildRegistrarMoneyFrame)

	-- On the panel a field needs a lighter ground than elsewhere.
	local box = _G.GuildRegistrarFrameEditBox
	Look.Hide(box)
	box:SetSize(180, 28)
	place(box, "TOPLEFT", _G.GuildRegistrarCostLabel, "BOTTOMLEFT", GAP, -GAP)
	local spot = CreateFrame("Frame", nil, box)
	spot:SetPoint("TOPLEFT", -GAP, 0)
	spot:SetPoint("BOTTOMRIGHT", GAP, 0)
	Look.Shape(box, "nightLine", FIELD):SetAllPoints(spot)
	Look.FocusRing(box, FIELD, spot)
	Look.Words(box, "onNight")

	Talk.Main(_G.GuildRegistrarFramePurchaseButton)
	place(_G.GuildRegistrarFramePurchaseButton, "BOTTOMLEFT", window, "BOTTOMLEFT", GAP, FOOT)
	for _, name in ipairs({ "GuildRegistrarFrameGoodbyeButton", "GuildRegistrarFrameCancelButton" }) do
		Talk.Side(_G[name])
		place(_G[name], "BOTTOMRIGHT", window, "BOTTOMRIGHT", -GAP, FOOT)
	end
end

-- ---------------------------------------------------------------------------
-- Tabard designer
-- ---------------------------------------------------------------------------

local EMBLEM = { "TopLeft", "TopRight", "BottomLeft", "BottomRight" }

-- One thing to choose: its name between two arrows, as high as the game lets them stand apart.
local function dressPart(name)
	Look.Hide(_G[name])
	local text = _G[name .. "Text"]
	text:SetSize(112, 16)
	text:SetWordWrap(false)
	Look.Words(text, "onNight", false, WORDS)
	place(text, "CENTER", _G[name], "CENTER")
	for side, icon in pairs({ Left = "chevron_left", Right = "chevron_right" }) do
		local arrow = _G[name .. side .. "Button"]
		arrow:SetSize(24, 24)
		place(arrow, side:upper(), _G[name], side:upper(), 0, 0)
		Look.IconButton(arrow, icon, 20)
	end
end

local function dressTabard()
	local window, C, Talk = _G.TabardFrame, T.Character, T.Talk
	-- The large emblem behind the model is the design itself, and the game gave it its strength.
	local strength = _G.TabardFrameEmblemTopLeft:GetAlpha()
	dressPaper(window, _G.TabardFramePortrait, _G.TabardFrameNameText, Talk.ABOVE)
	for _, part in ipairs(EMBLEM) do
		_G["TabardFrameEmblem" .. part]:SetAlpha(strength)
	end
	place(_G.TabardFrameEmblemTopRight, "TOPRIGHT", window, "TOPRIGHT", -10, -64)
	local greeting = _G.TabardFrameGreetingText
	place(greeting, "TOPLEFT", window, "TOPLEFT", C.WORDS, -28)
	greeting:SetWidth(264)
	greeting:SetJustifyH("LEFT")
	greeting:SetMaxLines(2)
	Look.Words(greeting, "onNightVariant", false, 11)

	T.Gear.ModelButton(_G.TabardCharacterModelRotateLeftButton, "undo")
	T.Gear.ModelButton(_G.TabardCharacterModelRotateRightButton, "redo")
	local cost = _G.TabardFrameCostFrame
	cost.NineSlice:SetAlpha(0)
	Look.Shape(cost, "night", 8)
	place(cost, "TOPRIGHT", window, "TOPRIGHT", -16, -68)
	place(_G.TabardFrameCostMoneyFrame, "RIGHT", cost, "RIGHT", -GAP, 0)
	Look.Words(_G.TabardFrameCostLabel, "onNightVariant")
	place(_G.TabardFrameCostLabel, "LEFT", cost, "LEFT", GAP, 0)
	Talk.Coins(_G.TabardFrameCostMoneyFrame)

	-- One card behind all five.
	local parts = _G.TabardFrameCustomizationFrame
	Look.Hide(parts)
	local spot = CreateFrame("Frame", nil, parts)
	spot:SetPoint("TOPLEFT", _G.TabardFrameCustomization1, "TOPLEFT", -2, 5)
	spot:SetPoint("BOTTOMRIGHT", _G.TabardFrameCustomization5, "BOTTOMRIGHT", 2, -5)
	Look.Shape(parts, "night", 12):SetAllPoints(spot)
	for i = 1, 5 do
		dressPart("TabardFrameCustomization" .. i)
	end

	local inset = _G.TabardFrameMoneyInset
	Look.Hide(inset)
	inset.NineSlice:SetAlpha(0)
	Look.Hide(_G.TabardFrameMoneyBg)
	Talk.Coins(_G.TabardFrameMoneyFrame)
	place(_G.TabardFrameMoneyFrame, "BOTTOMRIGHT", window, "BOTTOMLEFT", 166, GAP)
	local accept, cancel = _G.TabardFrameAcceptButton, _G.TabardFrameCancelButton
	Talk.Main(accept)
	Talk.Side(cancel)
	accept:SetWidth(76)
	cancel:SetWidth(76)
	place(cancel, "BOTTOMRIGHT", window, "BOTTOMRIGHT", -GAP, FOOT)
	place(accept, "RIGHT", cancel, "LEFT", -GAP / 2, 0)
end

-- ---------------------------------------------------------------------------
-- Ghost and death
-- ---------------------------------------------------------------------------

-- It is 1 wide until it shows, so nothing here is measured from it. Its icon needs a corner that
-- is less round than a full one.
local function dressGhost()
	local button = _G.GhostFrame
	Look.Hide(button)
	Look.Card(button, 12)
	Look.Press(button, Look.Light(button, 12))
	Look.Picture(_G.GhostFrameContentsFrameIcon, _G.GhostFrameContentsFrame)
	Look.Words(_G.GhostFrameContentsFrameText, "onNight", true)
end

local function dressBlow(row)
	local damage, spell = row.DamageInfo, row.SpellInfo
	spell.IconBorder:SetAlpha(0)
	Look.Picture(spell.Icon, spell)
	Look.Words(spell.Name, "onNight")
	Look.Words(spell.Caster, "onNightVariant")
	-- The game's dark red cannot be read on our ground.
	Look.Words(damage.Amount, "nightDanger")
	Look.Words(damage.AmountLarge, "nightDanger", true)
end

local function dressRecap()
	local window, C = _G.DeathRecapFrame, T.Character
	Look.Hide(window)
	Look.Card(window, C.RADIUS)
	place(window.Title, "LEFT", window, "TOPLEFT", EDGE, -18)
	Look.Words(window.Title, "onNight", true, C.TITLE)
	Look.Words(window.Unavailable, "onNightVariant")
	Look.IconButton(window.CloseXButton, "close", 16)
	place(window.CloseXButton, "TOPRIGHT", -C.EDGE, -2)
	T.Talk.Side(window.CloseButton)
	place(window.CloseButton, "BOTTOM", 0, 10)
	Look.Rows(window, dressBlow)
end

-- ---------------------------------------------------------------------------

HUD.Part(function()
	if not (T.Settings.Get("dialogs.on") and T.Character) then
		return
	end
	T.SafeCall(dressSplit)
	T.SafeCall(dressReady)
	T.SafeCall(dressPoll)
	T.SafeCall(dressInvite)
	T.SafeCall(dressPetition)
	T.SafeCall(dressRegistrar)
	T.SafeCall(dressTabard)
	T.SafeCall(dressGhost)
	if _G.DeathRecapFrame then
		T.SafeCall(dressRecap)
	else
		EventUtil.ContinueOnAddOnLoaded("Blizzard_DeathRecap", function()
			T.SafeCall(dressRecap)
		end)
	end
end)
