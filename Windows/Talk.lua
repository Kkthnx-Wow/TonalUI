--[[-----------------------------------------------------------------------------
	Talking to someone and reading: the game's gossip window, its quest window with four pages,
	and letters and books. First the parts that merchant, trade and mail share with them.
	The texts and rewards of a quest are lent: the game moves the same ones into its quest log.
	So they look like ours only while the quest window shows them, and are given back after.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Look, Media, Theme = T.HUD, T.Bars, T.Look, T.Media, T.Theme
local ipairs, pairs, next, hooksecurefunc, CreateFrame = ipairs, pairs, next, hooksecurefunc, CreateFrame

-- In the units of the window. TOP, FOOT: where the panel begins and ends. RING: around an item.
-- CARD, ROW: the corners of the card beside an icon, and of a line to click.
local TOP, FOOT, RING, CARD, ROW, WORDS = 60, 28, 2, 8, 4, 12
-- The title: alone beside the portrait, or above a second line.
local ALONE, ABOVE = -29, -17

local Talk = { ALONE = ALONE, ABOVE = ABOVE, RING = RING, CARD = CARD, WORDS = WORDS }
T.Talk = Talk

-- ---------------------------------------------------------------------------
-- Parts for all these windows
-- ---------------------------------------------------------------------------

-- The close button stands on the line of the title, wherever that is.
function Talk.Title(window, y)
	local title, C = window.TitleContainer.TitleText, T.Character
	title:ClearAllPoints()
	title:SetPoint("LEFT", window, "TOPLEFT", C.WORDS, y)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -40, y)
	window.CloseButton:ClearAllPoints()
	window.CloseButton:SetPoint("RIGHT", window, "TOPRIGHT", -C.EDGE, y)
end

-- A panel inside a window. Its place comes from a frame, because a shape would count its scale.
function Talk.Panel(window, left, top, right, bottom)
	local spot = CreateFrame("Frame", nil, window)
	spot:SetPoint("TOPLEFT", left, top)
	spot:SetPoint("BOTTOMRIGHT", right, bottom)
	Look.Shape(window, "nightRaised", T.Character.PANEL, "BACKGROUND", 2):SetAllPoints(spot)
	return spot
end

-- The card, the round picture and the title, which is returned and still needs its place.
-- keep: a picture of the window that stays.
function Talk.Head(window, keep)
	local C = T.Character
	window.NineSlice:SetAlpha(0)
	Look.Hide(window, keep)
	Look.Card(window, C.RADIUS)
	C.Portrait(window)
	local title = window.TitleContainer.TitleText
	title:SetJustifyH("LEFT")
	title:SetHeight(C.TITLE + 4)
	Look.Words(title, "onNight", true, C.TITLE)
	return title
end

-- The close button in the corner, for windows whose title stands lower.
function Talk.Close(window)
	Look.IconButton(window.CloseButton, "close", 16)
	window.CloseButton:ClearAllPoints()
	window.CloseButton:SetPoint("TOPRIGHT", -T.Character.EDGE, -2)
end

-- Card, title and close button of a window. keep: as above.
function Talk.Window(window, y, keep)
	Talk.Head(window, keep)
	Look.Hide(window.Inset)
	window.Inset.NineSlice:SetAlpha(0)
	Talk.Title(window, y)
	Look.IconButton(window.CloseButton, "close", 16)
end

-- For a map, which has square corners and reaches the sides of its window. So the card reaches a
-- little further, or the corners would show outside its round ones.
function Talk.MapCard(window)
	local C = T.Character
	local spot = CreateFrame("Frame", nil, window)
	spot:SetPoint("TOPLEFT", -C.EDGE, 0)
	spot:SetPoint("BOTTOMRIGHT", C.EDGE, -C.EDGE)
	spot:SetFrameLevel(window:GetFrameLevel())
	Look.Card(spot, C.RADIUS, window)
end

function Talk.Texts(role, ...)
	for _, name in ipairs({ ... }) do
		Look.Words(_G[name], role)
	end
end

function Talk.Main(button)
	Look.Button(button, "nightPrimary", "night", WORDS)
end

function Talk.Side(button)
	Look.Button(button, "nightLine", "onNight", WORDS)
end

-- The arrows that turn pages, with the game's words beside them.
function Talk.Pager(back, forward)
	for button, icon in pairs({ [back] = "chevron_left", [forward] = "chevron_right" }) do
		for _, region in ipairs({ button:GetRegions() }) do
			if region:IsObjectType("FontString") then
				Look.Words(region, "onNightVariant")
			end
		end
		Look.IconButton(button, icon, 20)
	end
end

-- Coins in our font. The game shows red and gray for what cannot be paid, and those stay.
local coins = {}

local function paintCoins(money, color)
	if coins[money] and (color == nil or color == "white") then
		local font = Look.Font("onNight", WORDS)
		money.GoldButton:SetNormalFontObject(font)
		money.SilverButton:SetNormalFontObject(font)
		money.CopperButton:SetNormalFontObject(font)
	end
end

function Talk.Coins(money)
	if not next(coins) then
		hooksecurefunc("SetMoneyFrameColorByFrame", paintCoins)
	end
	coins[money] = true
	paintCoins(money)
end

-- A button with an icon and a name beside it, as the game makes them for quests. It can be
-- turned back, for the ones that are lent.
local large = {}
local PICTURES = { "Icon", "IconOverlay", "IconOverlay2", "QuestRewardContextIcon", "CircleBackground", "CircleBackgroundGlow", "Overlay" }

-- Call it after the game has filled the button: its colors bring its pictures back.
function Talk.RefreshLarge(button)
	local parts = large[button]
	if parts and parts.on then
		for _, art in ipairs(parts.art) do
			art:SetAlpha(0)
		end
		button.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		local border = button.IconBorder
		if border then
			parts.ring:SetShown(border:IsShown())
			local r, g, b = border:GetVertexColor()
			parts.ring:SetVertexColor(r, g, b)
		end
	end
end

function Talk.SetLarge(button, on)
	local parts, icon = large[button], button.Icon
	if parts.on == on then
		return
	end
	parts.on = on
	parts.card:SetShown(on)
	parts.light:SetShown(on)
	parts.ring:Hide()
	if parts.mask then
		icon[on and "AddMaskTexture" or "RemoveMaskTexture"](icon, parts.mask)
	end
	if on then
		Talk.RefreshLarge(button)
	else
		for _, art in ipairs(parts.art) do
			art:SetAlpha(1)
		end
		icon:SetTexCoord(0, 1, 0, 1)
	end
end

function Talk.Large(button)
	if large[button] then
		return
	end
	local icon, kept, parts = button.Icon, {}, { art = {} }
	for _, key in ipairs(PICTURES) do
		if button[key] then
			kept[button[key]] = true
		end
	end
	for _, region in ipairs({ button:GetRegions() }) do
		if region:IsObjectType("Texture") and not kept[region] then
			parts.art[#parts.art + 1] = region
		end
	end
	-- The card begins behind the middle of the icon, so only the icon's corners show there.
	local card = Look.Shape(button, "nightLine", CARD, "BACKGROUND", -1)
	local wide = button:GetRight() and icon:GetLeft() and button:GetRight() - icon:GetLeft() or button:GetWidth()
	local scale = card:GetScale()
	card:ClearAllPoints()
	card:SetPoint("LEFT", icon, "CENTER")
	card:SetSize((wide - icon:GetWidth() / 2) / scale, icon:GetHeight() / scale)
	parts.card, parts.light = card, Look.Light(button, CARD, card)
	parts.ring = button:CreateTexture(nil, "OVERLAY", nil, 4)
	parts.ring:SetAllPoints(icon)
	Bars.Ring(parts.ring, icon:GetWidth(), RING)
	parts.mask = Media.ClipIcon(icon, button)
	if parts.mask then
		parts.mask:SetAllPoints(icon)
		icon:RemoveMaskTexture(parts.mask)
	end
	large[button] = parts
	Talk.SetLarge(button, true)
end

-- ---------------------------------------------------------------------------
-- Gossip
-- ---------------------------------------------------------------------------

-- Lines on paper: greeting -> true, button -> true.
local lines = {}

-- The game writes these in brown, with darker colors inside the text. A fixed color covers
-- both, as the game does it itself for its dark paper. Gray icons mark what is not worth it.
local function paintLine(line)
	local text = line.GreetingText or line:GetFontString()
	local faint = line.Icon and line.Icon:GetVertexColor() < 0.9
	text:SetFixedColor(true)
	text:SetTextColor(Theme.Color(faint and "onNightVariant" or "onNight"))
end

local function dressLine(line)
	if line.GreetingText or line.Icon then
		lines[line] = true
		Look.Face(line.GreetingText or line:GetFontString())
		if line.Icon then
			Look.Relight(line:GetHighlightTexture(), ROW, line)
		end
	end
end

local function refreshLine(line)
	if lines[line] then
		paintLine(line)
	end
end

local function refreshLines()
	for line in pairs(lines) do
		paintLine(line)
	end
end

-- The friendship bar of some people lies below the title. Its colors say how far it is.
local function followBar(window)
	local bar = window.FriendshipStatusBar
	local function place()
		Talk.Title(window, bar:IsShown() and ABOVE or ALONE)
	end
	bar:HookScript("OnShow", place)
	bar:HookScript("OnHide", place)
	place()
end

local function dressGossip()
	local window = _G.GossipFrame
	local pane = window.GreetingPanel
	Talk.Window(window, ALONE)
	Talk.Panel(window, 8, -TOP, -8, FOOT)
	followBar(window)
	Look.Hide(pane)
	Talk.Side(pane.GoodbyeButton)
	Look.Rows(pane, dressLine, refreshLine)
	hooksecurefunc(window, "UpdateFontStrings", refreshLines)
	T.Listen("ThemeChanged", refreshLines)
end

-- ---------------------------------------------------------------------------
-- What the quest window borrows
-- ---------------------------------------------------------------------------

local borrowing = false
-- The line around the chosen reward, and the game's picture it stands for.
local choice, glows = nil, {}

-- Only what is on the page: the others have no place yet, so their size is not known.
local function borrowButton(button)
	if button and button:IsShown() then
		Talk.Large(button)
		Talk.SetLarge(button, true)
		Talk.RefreshLarge(button)
		-- The game's name for the bonus of war mode is green, which says something.
		if button ~= _G.QuestInfoRewardsFrame.WarModeBonusFrame then
			T.QuestTexts.Borrow(button.Name, "onNight")
		end
	end
end

local function borrowRewards()
	if not borrowing then
		return
	end
	local rewards = _G.QuestInfoRewardsFrame
	T.QuestTexts.TakeRewards()
	for _, button in ipairs(rewards.RewardButtons) do
		borrowButton(button)
	end
	for _, key in ipairs(T.QuestTexts.SINGLES) do
		borrowButton(rewards[key])
	end
	for _, key in ipairs(T.QuestTexts.POOLS) do
		for button in rewards[key]:EnumerateActive() do
			borrowButton(button)
		end
	end
	borrowButton(_G.QuestInfoSpellObjectiveFrame)
	-- The mark on the chosen reward.
	local mark = rewards.ItemHighlight
	if not choice then
		glows = { mark:GetRegions() }
		choice = Look.Shape(mark, "nightPrimary", CARD, "OVERLAY")
		Media.Ring(choice, CARD, RING)
		-- The game puts the mark 8 left of the reward and 7 above it.
		local spot = CreateFrame("Frame", nil, mark)
		spot:SetPoint("TOPLEFT", 8, -7)
		spot:SetSize(rewards.RewardButtons[1]:GetWidth(), rewards.RewardButtons[1].Icon:GetHeight())
		choice:SetAllPoints(spot)
	end
	for _, glow in ipairs(glows) do
		glow:SetAlpha(0)
	end
	choice:Show()
end

-- After the quest window has shown a page.
local function borrowAll()
	borrowing = true
	T.QuestTexts.Take(Talk, "onNightVariant")
	borrowRewards()
end

local function giveBack()
	if not borrowing then
		return
	end
	borrowing = false
	T.QuestTexts.Give(Talk)
	local rewards = _G.QuestInfoRewardsFrame
	for button in pairs(large) do
		if button:GetParent() == rewards or button == _G.QuestInfoSpellObjectiveFrame then
			Talk.SetLarge(button, false)
		end
	end
	for _, glow in ipairs(glows) do
		glow:SetAlpha(1)
	end
	if choice then
		choice:Hide()
	end
end

-- The quest log took them while the quest window was still open.
local function shownElsewhere(_, parent)
	if parent ~= _G.QuestDetailScrollChildFrame and parent ~= _G.QuestRewardScrollChildFrame then
		giveBack()
	end
end

-- ---------------------------------------------------------------------------
-- The quest window
-- ---------------------------------------------------------------------------

-- Texts of the page for handing in and of the greeting, which no other window shows.
local own = {}

local function paintOwn(text)
	if own[text] then
		text:SetTextColor(Theme.Color(own[text]))
	end
end

local function dressQuest()
	local window, portrait = _G.QuestFrame, _G.QuestFramePortrait
	Talk.Window(window, ALONE, portrait)
	Talk.Panel(window, 8, -TOP, -8, FOOT)
	followBar(window)
	portrait:ClearAllPoints()
	portrait:SetPoint("TOPLEFT", T.Character.EDGE, -9)
	portrait:SetSize(T.Character.PORTRAIT, T.Character.PORTRAIT)

	for _, page in ipairs({ "Reward", "Progress", "Detail", "Greeting" }) do
		Look.Hide(_G["QuestFrame" .. page .. "Panel"])
		Look.ScrollBar(_G["Quest" .. page .. "ScrollFrame"].ScrollBar)
	end
	for _, name in ipairs({ "QuestFrameCompleteQuestButton", "QuestFrameCompleteButton", "QuestFrameAcceptButton" }) do
		Talk.Main(_G[name])
	end
	for _, name in ipairs({ "QuestFrameGoodbyeButton", "QuestFrameDeclineButton", "QuestFrameGreetingGoodbyeButton" }) do
		Talk.Side(_G[name])
	end

	for role, names in pairs({
		onNight = { "QuestProgressTitleText", "QuestProgressRequiredItemsText", "CurrentQuestsText", "AvailableQuestsText" },
		onNightVariant = { "QuestProgressText", "QuestProgressRequiredMoneyText", "GreetingText" },
	}) do
		for _, name in ipairs(names) do
			own[_G[name]] = role
			Look.Words(_G[name], role)
		end
	end
	hooksecurefunc("QuestFrame_SetTitleTextColor", paintOwn)
	hooksecurefunc("QuestFrame_SetTextColor", paintOwn)
	hooksecurefunc("QuestFrameProgressItems_Update", function()
		paintOwn(_G.QuestProgressRequiredMoneyText)
	end)
	for i = 1, 6 do
		local button = _G["QuestProgressItem" .. i]
		Talk.Large(button)
		Look.Words(button.Name, "onNight")
	end
	Talk.Coins(_G.QuestProgressRequiredMoneyFrame)

	-- The greeting of someone with several quests.
	local greeting = _G.QuestFrameGreetingPanel
	_G.QuestGreetingFrameHorizontalBreak:SetAlpha(0)
	local function greet()
		for line in greeting.titleButtonPool:EnumerateActive() do
			if not lines[line] then
				dressLine(line)
			end
			paintLine(line)
		end
	end
	greeting:HookScript("OnShow", greet)
	hooksecurefunc("QuestFrameGreetingPanel_OnShow", greet)
end

local function dressRewards()
	-- Items can arrive later than the page. The game then fills the button once more.
	hooksecurefunc("SetItemButtonTexture", Talk.RefreshLarge)
	hooksecurefunc("SetItemButtonNameFrameVertexColor", Talk.RefreshLarge)
	hooksecurefunc("QuestInfo_ShowRewards", borrowRewards)
	hooksecurefunc("QuestInfo_Display", shownElsewhere)
	for _, page in ipairs({ _G.QuestFrameDetailPanel, _G.QuestFrameRewardPanel }) do
		page:HookScript("OnShow", borrowAll)
		page:HookScript("OnHide", function()
			giveBack()
		end)
	end
	-- Closing the window hides its pages when they are already out of sight, so they may not say so.
	_G.QuestFrame:HookScript("OnHide", function()
		giveBack()
	end)
	T.Listen("ThemeChanged", function()
		if borrowing then
			borrowAll()
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Letters and books
-- ---------------------------------------------------------------------------

local TAGS = { "P", "H1", "H2", "H3" }

local function paintPage(page)
	for _, tag in ipairs(TAGS) do
		page:SetTextColor(tag, Theme.Color("onNight"))
	end
end

-- Text of the game with headings in it. The game gives it fonts and colors for each paper.
function Talk.Page(page)
	for _, tag in ipairs(TAGS) do
		local _, size = page:GetFont(tag)
		if size and size > 0 then
			page:SetFont(tag, Media.Regular, size, "")
		end
	end
	Theme.Bind(page, paintPage)
end

local function dressBook()
	local window, picture = _G.ItemTextFrame, nil
	for _, region in ipairs({ window:GetRegions() }) do
		if region:IsObjectType("Texture") and region:GetDrawLayer() == "OVERLAY" then
			picture = region
		end
	end
	Talk.Window(window, ABOVE, picture)
	Talk.Panel(window, 8, -TOP, -8, 8)
	if picture then
		picture:ClearAllPoints()
		picture:SetPoint("TOPLEFT", T.Character.EDGE, -9)
		picture:SetSize(T.Character.PORTRAIT, T.Character.PORTRAIT)
	end
	Talk.Texts("onNightVariant", "ItemTextCurrentPage")
	Talk.Pager(_G.ItemTextPrevPageButton, _G.ItemTextNextPageButton)
	Look.ScrollBar(_G.ItemTextScrollFrame.ScrollBar)
	Look.Hide(_G.ItemTextStatusBar, _G.ItemTextStatusBar:GetStatusBarTexture())
	Look.Shape(_G.ItemTextStatusBar, "night", ROW)
	Talk.Page(_G.ItemTextPageText)
	window:HookScript("OnEvent", function(_, event)
		if event == "ITEM_TEXT_BEGIN" then
			Talk.Page(_G.ItemTextPageText)
		end
		-- Pages are turned in the line below the title. A single page has none.
		Talk.Title(window, _G.ItemTextCurrentPage:IsShown() and ABOVE or ALONE)
	end)
end

HUD.Part(function()
	if not (T.Settings.Get("talk.on") and T.Character) then
		return
	end
	-- Each window on its own: one that the game changes leaves the others alone.
	T.SafeCall(dressGossip)
	T.SafeCall(dressQuest)
	T.SafeCall(dressRewards)
	T.SafeCall(dressBook)
end)
