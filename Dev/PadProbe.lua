--[[-----------------------------------------------------------------------------
	Throwaway probe for the controller plan
	(docs/superpowers/specs/2026-12-23-tonalui-controller-design.md, section 8).
	/tonal pad opens it. It answers in the game what Blizzard's code cannot tell:
	ten questions, one function each, and one line more where one answer would mix
	two things: 1b. Two more were dropped on 2026-12-24: using an item from our code is
	blocked, and an item with a hint bar of our own spoiled every controller button until the
	next reload. Which of those two did it is not known, so question 6 needs a reload after it. The steps for the player are in
	docs/controller-test.md.

	It only claims what it saw itself. Everything else the player answers.
	Nothing runs and nothing is hooked while dev.pad is off. A hook waits until its
	question is tried, with one exception: DisplayInterfaceActionBlockedMessage is hooked
	when the probe opens, or refusals could not be seen. No field of ours goes into the
	game's frames, except in question 10, which asks about just that.
-----------------------------------------------------------------------------]]

local _, T = ...

local format, tostring, select, ipairs, pairs, type = string.format, tostring, select, ipairs, pairs, type
local concat, remove, wipe, pcall, min, max = table.concat, table.remove, wipe, pcall, math.min, math.max

T.Options.Register({ key = "dev.pad", type = "toggle", default = false, name = "Probe controller", desc = "" })

local WIDTH, ROW, PAD, LOG, KEEP = 480, 22, 8, 130, 600
local CLAMP = "CLAMPTOBLACKADDITIVE"
-- The game's own round mask, as on its controller buttons (ActionBarButton.xml).
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
-- How long after a fight begins question 5 closes the window, and after its Hide() still listens.
local CLOSE_AFTER, LISTEN_FOR = 2, 1

local on, window, focus, logBox, logScroll, listener, hookedRefusals
local place, lines, answers
local rows, tried, order, armed = {}, {}, {}, {}
-- How often the game blocked or refused something since the last reload.
local count = 0
-- The first error inside a hook and its question, until it is written down.
local failure, failedIn

-- ---------------------------------------------------------------------------
-- The log: kept in the saved settings, so a reload does not lose it
-- ---------------------------------------------------------------------------

local waiting

local function showLog()
	waiting = false
	if not logBox then return end
	logBox:SetText(concat(lines, "\n"))
	logScroll:SetVerticalScroll(logScroll:GetVerticalScrollRange())
end

local function log(text, ...)
	if select("#", ...) > 0 then text = format(text, ...) end
	-- "!" marks a line written in combat.
	lines[#lines + 1] = format("%.2f%s %s", GetTime() % 10000, InCombatLockdown() and "!" or "", text)
	if #lines > KEEP then remove(lines, 1) end
	if logBox and not waiting then
		waiting = true
		C_Timer.After(0, showLog)
	end
end

local function missing(what)
	log("%s is not there (is the controller interface on?)", what)
end

local function triedText()
	return #order > 0 and concat(order, ", ") or "nothing"
end

local function hidden(value)
	return issecretvalue and issecretvalue(value) or false
end

-- A hook writes nothing itself, so this is asked at the next chance.
local function tellFailure()
	if not failure then return end
	log("%s: ERROR in a hook: %s", failedIn, tostring(failure))
	failure = nil
end

-- ---------------------------------------------------------------------------
-- Answers. Besides state and by, an answer keeps what a reload must not lose:
--   asked   the Try got going
--   fought  a fight began after it
--   tested  the probe saw in a fight what "Works" would claim
--   saw     what it saw there, in words
-- Only "Works" asks for these. Who saw something fail can always say so.
-- ---------------------------------------------------------------------------

local COLORS = { works = { 0.4, 0.9, 0.4 }, failed = { 1, 0.4, 0.35 }, open = { 1, 0.8, 0.3 }, none = { 0.6, 0.6, 0.6 } }

local function showState(question)
	local row = rows[question]
	if not row then return end
	local answer = answers[question]
	local words, color = "not tried", COLORS.none
	if answer and answer.state then
		words, color = answer.state .. (answer.by == "probe" and " (seen)" or " (you)"), COLORS[answer.state]
	elseif answer then
		words, color = "tried, no answer", COLORS.open
	end
	row.state:SetText(words)
	row.state:SetTextColor(color[1], color[2], color[3])
end

local function decide(question, state, by, why)
	-- The rest of it stays: the player may correct what the probe decided.
	local answer = answers[question] or {}
	answer.state, answer.by = state, by
	answers[question] = answer
	log("ANSWER %s: %s (%s)%s; blocked or refused so far: %d; tried so far: %s", question, state, by, why and ": " .. why or "", count, triedText())
	showState(question)
end

-- ---------------------------------------------------------------------------
-- Refusals. When the game refuses a call to its controller code there is no event and
-- no red text: it only calls DisplayInterfaceActionBlockedMessage, which writes one line
-- into the chat, once (SecureHelper.lua:17, ChatFrameUtilOverrides.lua:3).
-- ---------------------------------------------------------------------------

-- A blocked action comes twice, as ADDON_ACTION_BLOCKED and as a call of that function by the
-- game's own handler (EventImplementation.lua:375-378), in the same frame and in an order we do
-- not know. The first of the two counts. A refusal has no event, a forbidden action no call.
local pairAt, openCalls, openEvents = 0, 0, 0

local function showBlocked()
	if window then window.blocked:SetText(format("Blocked or refused: %d", count)) end
end

local function newFrame()
	if GetTime() ~= pairAt then pairAt, openCalls, openEvents = GetTime(), 0, 0 end
end

local function onRefusal()
	if not on then return end
	newFrame()
	if openEvents > 0 then
		openEvents = openEvents - 1
		return
	end
	openCalls, count = openCalls + 1, count + 1
	log("REFUSED, the game called its message for blocked actions; tried so far: %s; %s", triedText(),
		debugstack and (debugstack(3, 4, 0):gsub("%s*\n%s*", " < ")) or "")
	showBlocked()
end

local function onBlocked(what, addon, fn)
	newFrame()
	local same = what == "BLOCKED" and openCalls > 0
	if same then
		openCalls = openCalls - 1
	else
		count = count + 1
		if what == "BLOCKED" then openEvents = openEvents + 1 end
	end
	log("%s: addon %s, function %s, in combat %s; tried so far: %s%s", what, tostring(addon), tostring(fn),
		tostring(InCombatLockdown()), triedText(), same and "; the same one as the line before" or "")
	showBlocked()
end

-- Calls fn and tells whether the game refused something during that very call.
local function watched(what, fn, ...)
	local before = count
	local ok, answer = pcall(fn, ...)
	local refused = count - before
	log("%s: %s, refused %d", what, ok and "returned " .. tostring(answer) or "ERROR " .. tostring(answer), refused)
	return ok, answer, refused
end

-- ---------------------------------------------------------------------------
-- Question 1: hooks on the shape and size functions of every button
-- ---------------------------------------------------------------------------

-- button -> our mask on it. Made once, and for question 1 never in a hook.
local art, tints, wheels = {}, {}, {}
local runs = { circle = 0, square = 0, expand = 0, collapse = 0, cluster = 0, combat = 0 }

-- What a change of shape sets besides the normal and the pushed picture (ActionBarButton.lua:235-326).
local PARTS_FLAT = { "SlotArt", "Border", "SpellHighlightTexture" }
local PARTS_LIGHT = { "CheckedTexture", "HighlightTexture" }

local function flatten(button, round)
	art[button]:SetTexture(round and ROUND or T.Media.IconShape, CLAMP, CLAMP)
	local r, g, b = 0.15, 0.75, 0.35
	if round then r, g, b = 0.2, 0.45, 1 end
	local normal, pushed = button:GetNormalTexture(), button:GetPushedTexture()
	if normal then normal:SetColorTexture(r, g, b, 0.4) end
	if pushed then pushed:SetColorTexture(1, 1, 1, 0.4) end
	for i = 1, #PARTS_FLAT do
		local part = button[PARTS_FLAT[i]]
		if part then part:SetColorTexture(r, g, b, 0.4) end
	end
	for i = 1, #PARTS_LIGHT do
		local part = button[PARTS_LIGHT[i]]
		if part then part:SetColorTexture(1, 1, 1, 0.25) end
	end
end

-- Flat colors in the game's own pictures. Where its bronze shows again, the hook came too late.
-- Then the other three things the design does in a fight (spec 4.3): a place of a picture, a cut
-- of the icon and the swipe of the cooldown.
local function paint(button, round)
	flatten(button, round)
	local normal = button:GetNormalTexture()
	if normal then normal:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1) end
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	button.cooldown:SetSwipeTexture(round and ROUND or T.Media.IconShape, 0, 0, 0, 0.8)
end

-- Makes no table, no function and no object: this runs at every press of a trigger.
local function run(button, round, which)
	if not on or not art[button] then return end
	runs[which] = runs[which] + 1
	if InCombatLockdown() then runs.combat = runs.combat + 1 end
	local ok, problem = pcall(paint, button, round)
	if not ok and not failure then failure, failedIn = problem, "1" end
end

local function onCircle(button) run(button, true, "circle") end
local function onSquare(button) run(button, false, "square") end
local function onExpand(button) run(button, button.activeButtonShape == "Circle", "expand") end
local function onCollapse(button) run(button, button.activeButtonShape == "Circle", "collapse") end
local function onCluster(bar)
	local list = bar.actionButtons
	for i = 1, #list do run(list[i], list[i].activeButtonShape == "Circle", "cluster") end
end

local GAME_MASKS = { "CircleMask", "SquareMask", "IconMask" }

-- Our mask on the icon in place of the game's, and on every picture that gets a flat color.
local function addMask(button)
	local mask = button:CreateMaskTexture()
	mask:SetAllPoints(button)
	mask:SetTexture(T.Media.IconShape, CLAMP, CLAMP)
	for _, name in ipairs(GAME_MASKS) do
		if button[name] then button.icon:RemoveMaskTexture(button[name]) end
	end
	button.icon:AddMaskTexture(mask)
	local normal, pushed = button:GetNormalTexture(), button:GetPushedTexture()
	if normal then normal:AddMaskTexture(mask) end
	if pushed then pushed:AddMaskTexture(mask) end
	for _, list in ipairs({ PARTS_FLAT, PARTS_LIGHT }) do
		for _, name in ipairs(list) do
			if button[name] then button[name]:AddMaskTexture(mask) end
		end
	end
	art[button] = mask
end

-- Runs fn(name, bar) for each cluster of the game. false without a controller.
local function eachBar(fn)
	local cluster = GamepadMainActionBarFrame
	local bars = cluster and cluster.PageUnit and cluster.PageUnit.actionBars
	if not bars then return false end
	for name, bar in pairs(bars) do fn(name, bar) end
	return true
end

local hooked

local function runText()
	return format("hook runs: circle %d, square %d, expand %d, collapse %d, cluster %d, in combat %d", runs.circle, runs.square,
		runs.expand, runs.collapse, runs.cluster, runs.combat)
end

local function askHooks()
	if hooked then
		log("1: the hooks are on already. %s", runText())
		return true
	end
	local dressed, odd, clusters = 0, 0, 0
	local there = eachBar(function(_, bar)
		for _, button in pairs(bar.actionButtons or {}) do
			if button.SetShapeToCircle and button.SetShapeToSquare and button.Expand and button.Collapse and button.icon and button.cooldown then
				addMask(button)
				hooksecurefunc(button, "SetShapeToCircle", onCircle)
				hooksecurefunc(button, "SetShapeToSquare", onSquare)
				hooksecurefunc(button, "Expand", onExpand)
				hooksecurefunc(button, "Collapse", onCollapse)
				paint(button, button.activeButtonShape == "Circle")
				dressed = dressed + 1
			else
				odd = odd + 1
			end
		end
		if bar.actionButtons and bar.ExpandActionButtons and bar.CollapseActionButtons then
			hooksecurefunc(bar, "ExpandActionButtons", onCluster)
			hooksecurefunc(bar, "CollapseActionButtons", onCluster)
			clusters = clusters + 1
		end
	end)
	if not there then return missing("GamepadMainActionBarFrame.PageUnit.actionBars") end
	if dressed == 0 then return log("1: no button with these functions was found, %d others. Nothing was tested", odd) end
	hooked = true
	log("1: %d buttons and %d clusters hooked, %d buttons without these functions. Green = square, blue = round. Now press triggers and fight",
		dressed, clusters, odd)
	return true
end

-- ---------------------------------------------------------------------------
-- Question 2: the first pictures on a wheel button, also in a fight
-- ---------------------------------------------------------------------------

local WHEELS = { "GamepadSpellFlyout", "GamepadPetActionFlyout", "GamepadPetSpellFlyout" }

-- The game puts its own pictures behind the icon of these buttons (FlyoutRadial.lua:69-76), so
-- the green lies on a picture of ours before it.
local function addTint(button)
	addMask(button)
	local tint = button:CreateTexture(nil, "OVERLAY")
	tint:SetAllPoints(button.icon)
	tint:SetColorTexture(0.15, 0.75, 0.35, 0.5)
	tint:AddMaskTexture(art[button])
	tints[button] = tint
end

local wheelRuns = { layout = 0, background = 0, art = 0, mouse = 0 }
local wheelFights = { layout = 0, background = 0, art = 0, mouse = 0 }

local function wheelText()
	return format("wheel runs: layout %d (%d in combat), background %d (%d), art %d (%d), mouse %d (%d)", wheelRuns.layout, wheelFights.layout,
		wheelRuns.background, wheelFights.background, wheelRuns.art, wheelFights.art, wheelRuns.mouse, wheelFights.mouse)
end

local function countWheel(which)
	wheelRuns[which] = wheelRuns[which] + 1
	if InCombatLockdown() then wheelFights[which] = wheelFights[which] + 1 end
end

-- The game sets its pictures again in these two of a button and in one of the wheel itself
-- (FlyoutRadial.lua:63, 144, 322). Shared by all wheels, and they make no object.
local function runWheel(button, which)
	if not on or not tints[button] then return end
	countWheel(which)
	local ok, problem = pcall(flatten, button, false)
	if not ok and not failure then failure, failedIn = problem, "2" end
end

local function onWheelArt(button) runWheel(button, "art") end
local function onWheelMouse(button) runWheel(button, "mouse") end

local function paintPlate(flyout) flyout.Background:SetColorTexture(0.02, 0.25, 0.1, 0.9) end

local function onWheelBackground(flyout)
	if not on or not wheels[flyout] then return end
	countWheel("background")
	local ok, problem = pcall(paintPlate, flyout)
	if not ok and not failure then failure, failedIn = problem, "2" end
end

-- Once for each new button, so for its first time in a fight as well: also part of the question.
local function followButton(button)
	hooksecurefunc(button, "UpdateButtonArt", onWheelArt)
	hooksecurefunc(button, "UpdateMouseState", onWheelMouse)
end

-- Here objects are made inside a hook on purpose: that is the question.
local function onWheel(flyout)
	if not on or not wheels[flyout] then return end
	countWheel("layout")
	local made, problem, refused = 0
	for _, button in pairs(flyout.buttons or {}) do
		if button.icon then
			if not tints[button] then
				local ok, err = pcall(addTint, button)
				if ok then
					made = made + 1
					ok, err = pcall(followButton, button)
				end
				if not ok then problem, refused = err, true end
			end
			if tints[button] then
				local ok, err = pcall(flatten, button, false)
				if not ok then problem = err end
			end
		end
	end
	if made > 0 then log("2: %s: made a mask and a picture on %d new buttons and hooked them, in combat %s", wheels[flyout], made, tostring(InCombatLockdown())) end
	if problem then
		log("2: ERROR %s", tostring(problem))
	end
	if refused then decide("2", "failed", "probe", "no mask, picture or hook could be made on a wheel button") end
end

local function askWheel()
	local found = 0
	for _, name in ipairs(WHEELS) do
		local flyout = _G[name]
		if not flyout or not flyout.UpdateLayout or not flyout.UpdateBackground or not flyout.Background then
			missing(name)
		else
			found = found + 1
			if not wheels[flyout] then
				wheels[flyout] = name
				hooksecurefunc(flyout, "UpdateLayout", onWheel)
				hooksecurefunc(flyout, "UpdateBackground", onWheelBackground)
			end
		end
	end
	if found == 0 then return end
	log("2: waiting for a wheel. Open one for the first time in a fight")
	return true
end

-- ---------------------------------------------------------------------------
-- The window for questions 3 to 6, handed over to the controller
-- ---------------------------------------------------------------------------

-- handed: the game took the window. Set back only when it gave it back.
local handed, pendingHide, item, itemHolder
local clicked = {}

local function manager()
	return GamepadMode and GamepadMode.FrameControlsManager
end

-- Two things, because a click on the world takes the controller away from the window but leaves
-- it as the active one (FrameControlsManager.lua:667-696, 712-719). Only read here.
local function hasFocus()
	local controls = manager()
	return controls and controls.isUIFocused == true and controls.GetActiveFrame and controls:GetActiveFrame() == focus or false
end

local function setMouse(yes)
	focus:EnableMouse(yes)
	for _, button in ipairs(focus.buttons) do button:EnableMouse(yes) end
	if item then item:EnableMouse(yes) end
end

local function giveBack(why)
	local controls = manager()
	if not handed or not controls then return end
	local ok, answer, refused = watched("FrameHidden, " .. why, controls.FrameHidden, controls, focus)
	-- false means that the game had let go of it already.
	if ok and answer ~= nil and refused == 0 then handed = false end
	return ok, answer, refused
end

-- Out of combat: give the focus back, then hide. In combat neither is allowed.
local function closeFocus()
	if not focus or not focus:IsShown() then return end
	if InCombatLockdown() then
		focus:SetAlpha(0)
		setMouse(false)
		pendingHide = true
		log("window made invisible, it is hidden after the fight")
		return
	end
	giveBack("window closed")
	focus:Hide()
end

local function onFocusClick(button)
	local mouse = button:IsMouseOver()
	log("OnClick on \"%s\", mouse pointer on it: %s", button:GetText(), tostring(mouse))
	if not tried["3"] or mouse then return end
	clicked[button] = true
	if clicked[focus.buttons[1]] and clicked[focus.buttons[2]] and handed and not (answers["3"] and answers["3"].state) then
		decide("3", "works", "probe", "the game took the window, and One and Two were clicked without the mouse")
	end
end

local function buildFocus()
	focus = CreateFrame("Frame", "TonalUIPadProbeFocus", UIParent)
	focus:SetSize(300, 130)
	focus:SetPoint("TOP", 0, -120)
	focus:SetFrameStrata("HIGH")
	focus:EnableMouse(true)
	focus:Hide()
	local back = focus:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0.1, 0.08, 0.2, 0.95)
	local title = focus:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOP", 0, -8)
	title:SetText("Window for the controller")
	focus.buttons = {}
	for i, words in ipairs({ "One", "Two", "Three" }) do
		local button = CreateFrame("Button", nil, focus, "UIPanelButtonTemplate")
		button:SetSize(84, 24)
		button:SetPoint("TOPLEFT", 12 + (i - 1) * 96, -32)
		button:SetText(words)
		button:SetScript("OnClick", onFocusClick)
		focus.buttons[i] = button
	end
	-- The game asks this field when B is pressed (SmartNavigation.lua, AttemptClose).
	focus.SmartNavigationCloseHandler = function()
		log("B: the game asked the window to close")
		closeFocus()
		return true
	end
end

-- Opens the window and hands it over. true only when the game said so.
local function openFocus()
	local controls = manager()
	if not controls or not controls.FrameShown or not controls.FrameHidden then
		missing("GamepadMode.FrameControlsManager")
		return false
	end
	if not focus then buildFocus() end
	if handed and focus:IsShown() then
		if hasFocus() then return true end
		-- The game says false to a window it still has in its list, so it is taken out first.
		giveBack("the window had lost the controller")
	end
	pendingHide = false
	focus:SetAlpha(1)
	setMouse(true)
	focus:Show()
	local ok, answer, refused = watched("FrameShown", controls.FrameShown, controls, focus)
	handed = ok and answer == true and refused == 0
	if not handed then
		log("the game did not take the window, so this question could not be tested")
		focus:Hide()
	end
	log("window protected: %s, has the controller: %s", tostring((focus:IsProtected())), tostring(hasFocus()))
	return handed
end

-- Question 3
local function askFocus()
	wipe(clicked)
	if not openFocus() then return end
	log("3: move with the d-pad and press A on One, then on Two. The pointer of the mouse must not be on them")
	return true
end

-- Question 4: answered by the event ADDON_RESTRICTION_STATE_CHANGED below.
local function askStart()
	if not openFocus() then return end
	armed.start = true
	log("4: leave the window open, do not click the world, and let an enemy attack you. A click on the world takes the controller away, Try gives it back")
	return true
end

-- Question 5: closed in the fight, hidden after it.
local function askClose()
	if not openFocus() then return end
	armed.close = true
	log("5: leave the window open and start a fight of more than %d seconds", CLOSE_AFTER)
	return true
end

-- Question 6: the game's item button in the same window. Its bag is the ID of its parent
-- (ContainerFrame.lua:1845), so nothing is written into it. A picks it up.
local function showItem()
	local slot, info
	for i = 1, C_Container.GetContainerNumSlots(0) or 0 do
		info = C_Container.GetContainerItemInfo(0, i)
		if info then slot = i break end
	end
	if not slot then return log("6: the backpack is empty. Put something to eat into it and try again") end
	if not manager() then return missing("GamepadMode.FrameControlsManager") end
	if not focus then buildFocus() end
	-- Closed first: the game looks for buttons when it takes the window.
	closeFocus()
	if not item then
		itemHolder = CreateFrame("Frame", nil, focus)
		itemHolder:SetID(0)
		itemHolder:SetSize(37, 37)
		itemHolder:SetPoint("BOTTOMLEFT", 12, 16)
		item = CreateFrame("ItemButton", nil, itemHolder, "ContainerFrameItemButtonTemplate")
		item:ClearAllPoints()
		item:SetPoint("CENTER", itemHolder)
		-- What the game's own click ends in (ContainerFrame.lua:1513-1610).
		for _, name in ipairs({ "PickupContainerItem", "UseContainerItem" }) do
			if C_Container[name] then
				hooksecurefunc(C_Container, name, function(bag, at)
					if not on or bag ~= 0 or at ~= item:GetID() or not focus:IsShown() then return end
					log("6: %s(%s, %s) was called, mouse pointer on the button: %s, item on the pointer: %s", name, tostring(bag), tostring(at),
						tostring(item:IsMouseOver()), tostring(CursorHasItem()))
					C_Timer.After(1, function()
						local now = C_Container.GetContainerItemInfo(bag, at)
						log("6: one second later: count %s, locked %s, item on the pointer: %s",
							now and tostring(now.stackCount) or "empty slot", now and tostring(now.isLocked) or "-", tostring(CursorHasItem()))
					end)
				end)
			end
		end
	end
	item:SetID(slot)
	item.icon:SetTexture(info.iconFileID)
	item.Count:SetText((info.stackCount or 0) > 1 and info.stackCount or "")
	item:Show()
	if not openFocus() then return end
	log("6: slot %d, count %s, item button protected: %s", slot, tostring(info.stackCount), tostring((item:IsProtected())))
	return true
end

local function askItem()
	if not showItem() then return end
	log("6: A on the item picks it up, A again puts it down.")
	return true
end

local function yes(value) return value and "yes" or "no" end

-- ---------------------------------------------------------------------------
-- What a fight does to questions 4 and 5
-- ---------------------------------------------------------------------------

local activating

local function fightBegins()
	activating = true
	if not handed then
		if armed.start then
			answers["4"].saw = "the window was not with the controller any more"
			log("4: the window was not with the controller any more, nothing was tested. Try 4 again")
		end
		armed.start = false
		return
	end
	local held = hasFocus()
	log("the window has the controller just before the fight: %s", tostring(held))
	-- Always, also when nobody asked: else the action buttons stay with the window.
	local ok, answer, refused = giveBack("a fight begins")
	if not armed.start then return end
	armed.start = false
	answers["4"].saw = format("the window had the controller just before the fight: %s, FrameHidden said %s, refused %s", yes(held),
		tostring(answer), tostring(refused))
	if refused and refused > 0 then
		answers["4"].tested = true
		decide("4", "failed", "probe", "the game refused FrameHidden")
		return
	end
	if not held then return log("4: the focus was lost before the fight, try 4 again. Works is not taken") end
	if answer ~= true then return log("4: FrameHidden did not say true, so nothing is decided") end
	answers["4"].tested = true
	C_Timer.After(0.5, function()
		log("4: half a second later: our window has the controller: %s", tostring(hasFocus()))
		log("4: the game took it back. Do your action buttons work in this fight? Then press Works")
	end)
end

local closing

local function closeInFight()
	if not armed.close or not focus or not focus:IsShown() then return end
	if not InCombatLockdown() then
		return log("5: the fight was too short, nothing was tested. Try 5 again and fight longer")
	end
	armed.close = false
	answers["5"].saw = "the window was made invisible in the fight"
	closing = { before = count, returned = not handed }
	log("5: closing now; the focus was given back before: %s", tostring(closing.returned))
	closeFocus()
end

local function judgeClose()
	local test = closing
	closing = nil
	local answer = answers["5"]
	if not test or not answer then return end
	answer.saw = format("invisible in the fight, hidden after it: %s", yes(not focus:IsShown()))
	-- Works is about the hiding, so not before it.
	if not focus:IsShown() then answer.tested = true end
	if test.refused then
		decide("5", "failed", "probe", "the game refused something during Hide() after the fight")
	elseif not test.returned then
		log("5: the focus had not been given back, so this says nothing about closing. Answer it only if you saw an error")
	elseif count > test.before then
		log("5: something was blocked meanwhile, but not by closing itself. See the lines above, then answer")
	elseif focus:IsShown() then
		log("5: the window is still shown, nothing is decided")
	else
		decide("5", "works", "probe", "invisible in the fight, hidden after it, and nothing was refused")
	end
end

-- Hides once neither the fight nor the restriction is left. Ends itself.
local function hideAfter(left)
	if not pendingHide or InCombatLockdown() then return end
	local ok, still = pcall(function()
		return C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Combat)
	end)
	if ok and still then
		if left > 0 then
			C_Timer.After(0.25, function() hideAfter(left - 1) end)
		else
			log("the restriction for combat did not end, the window stays invisible")
		end
		return
	end
	pendingHide = false
	local _, _, refused = watched("Hide after the fight", focus.Hide, focus)
	if closing then closing.refused = refused > 0 end
	if handed then giveBack("after the fight") end
	C_Timer.After(LISTEN_FOR, judgeClose)
end

-- ---------------------------------------------------------------------------
-- Questions 7 to 9: colors on other parts of the game
-- ---------------------------------------------------------------------------

local function paintBar(owner, name)
	local legend = owner and owner.footer and owner.footer.inputLegend
	local box = legend and legend.promptContainerFrame
	if not box then return false end
	if box.backgroundSlot then box.backgroundSlot:SetColorTexture(0.05, 0.1, 0.4, 1) end
	if box.backgroundBorder then box.backgroundBorder:SetVertexColor(0.3, 1, 0.5) end
	local words = 0
	for _, prompt in pairs(legend.promptFrames or {}) do
		local text = prompt.ControlDescText and prompt.ControlDescText.FontString
		if text then
			text:SetTextColor(0.3, 1, 0.5)
			words = words + 1
		end
	end
	log("7: %s: background and %d words colored", name, words)
	return true
end

local function askHints()
	local found = 0
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		if paintBar(_G["ChatFrame" .. i], "ChatFrame" .. i) then found = found + 1 end
	end
	if paintBar(GENERAL_CHAT_DOCK, "the row of chat tabs") then found = found + 1 end
	if found == 0 then return missing("the hint bar of the chat") end
	log("7: go into the chat with the controller. Dark blue with green words, and its buttons must still work")
	return true
end

local rings = {}

local function askBuffs()
	local frames = BuffFrame and BuffFrame.auraFrames
	if not frames then return missing("BuffFrame.auraFrames") end
	if not BuffFrame:IsVisible() then return log("8: the game's buffs are not on the screen, nothing was tested (BuffFrame is hidden)") end
	for i, frame in ipairs(frames) do
		if not frame.isAuraAnchor and frame.Icon and frame:IsVisible() then
			local border = frame.DebuffBorder and frame.DebuffBorder:IsShown() and "DebuffBorder"
				or frame.TempEnchantBorder and frame.TempEnchantBorder:IsShown() and "TempEnchantBorder"
			if border then frame[border]:SetVertexColor(1, 0.2, 1) end
			-- An ordinary buff has no border of the game, so there is one of ours as well. The icon
			-- lies in BACKGROUND at 0 (BuffFrameTemplates.xml:7-8), ours below it.
			if not rings[frame] then
				rings[frame] = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
				rings[frame]:SetPoint("TOPLEFT", frame.Icon, "TOPLEFT", -4, 4)
				rings[frame]:SetPoint("BOTTOMRIGHT", frame.Icon, "BOTTOMRIGHT", 4, -4)
				rings[frame]:SetColorTexture(1, 0.2, 1, 1)
			end
			log("8: buff %d has a pink border of ours; border of the game: %s", i, border or "none on this one")
			return true
		end
	end
	log("8: you have no buff now, nothing was tested. Get one and try again")
end

local function askWindows()
	local found = 0
	local border = EditModeManagerFrame and EditModeManagerFrame.Border
	if border then
		local pictures = 0
		for _, region in ipairs({ border:GetRegions() }) do
			if region:IsObjectType("Texture") then
				region:SetVertexColor(0.3, 1, 0.5)
				pictures = pictures + 1
			end
		end
		if border.Bg then border.Bg:SetColorTexture(0.05, 0.1, 0.4, 0.9) end
		log("9: Edit Mode: border colored, %d pictures", pictures)
		found = found + 1
	else
		missing("EditModeManagerFrame.Border")
	end
	local label = SettingsPanel and SettingsPanel.NineSlice and SettingsPanel.NineSlice.Text
	if label then
		label:SetTextColor(0.3, 1, 0.5)
		log("9: settings: the title is colored")
		found = found + 1
	else
		missing("SettingsPanel.NineSlice.Text")
	end
	if found == 0 then return end
	if found == 1 then log("9: only one of the two could be tested") end
	return true
end

-- ---------------------------------------------------------------------------
-- Measuring: every part of the table in section 4.4, from the middle of the cluster frame
-- ---------------------------------------------------------------------------

local PARTS = { "LeftShoulderBackground", "RightShoulderBackground", "PageTracker", "LeftIcon", "RightIcon", "CenteredIcons",
	"LeftClassAction", "RightClassAction", "LeftInputPrompt", "RightInputPrompt" }
local TICK, TICKS = 0.2, 150
local measuring

local function corners(frame)
	local l, r, t, b = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
	if not (l and r and t and b) or hidden(l) then return end
	local by = frame:GetEffectiveScale()
	return l * by, r * by, t * by, b * by
end

-- The box around these frames, in the units of the cluster frame, as text.
local function box(frames)
	local cluster = GamepadMainActionBarFrame
	local L, R, U, D
	for _, frame in pairs(frames) do
		if frame:IsVisible() then
			local l, r, t, b = corners(frame)
			if l then L, R, U, D = min(L or l, l), max(R or r, r), max(U or t, t), min(D or b, b) end
		end
	end
	local l, r, t, b = corners(cluster)
	if not L or not l then return end
	local by, x, y = cluster:GetEffectiveScale(), (l + r) / 2, (t + b) / 2
	return format("left %.1f, right %.1f, top %.1f, bottom %.1f", (L - x) / by, (R - x) / by, (U - y) / by, (D - y) / by)
end

-- Written once it stood still for two looks, because the clusters grow and shrink with a movement.
local function note(name, frames)
	local now = box(frames)
	if now and measuring.last[name] == now and not measuring.done[name] then
		measuring.done[name] = true
		log("size of %s: %s", name, now)
	end
	measuring.last[name] = now
end

local function look()
	eachBar(function(name, bar)
		local state = name .. (bar.actionBarScaledUp and ", active" or ", small")
		note(state .. ", buttons", bar.actionButtons or {})
		note(state .. ", frame", { bar })
		if bar.IdentifierIcon then note(state .. ", mark", { bar.IdentifierIcon }) end
	end)
	local unit = GamepadMainActionBarFrame.PageUnit
	for _, name in ipairs(PARTS) do
		if unit[name] then note(name, { unit[name] }) end
	end
end

local function tick()
	if not on or not measuring then return end
	local ok, problem = pcall(look)
	measuring.left = measuring.left - 1
	if not ok then
		log("ERROR while measuring: %s", tostring(problem))
	elseif measuring.left > 0 then
		return C_Timer.After(TICK, tick)
	end
	local unseen = {}
	eachBar(function(name)
		for _, state in ipairs({ ", active", ", small" }) do
			if not measuring.done[name .. state .. ", buttons"] then unseen[#unseen + 1] = name .. state end
		end
	end)
	for _, name in ipairs(PARTS) do
		if not measuring.done[name] then unseen[#unseen + 1] = name end
	end
	measuring = nil
	log("measuring is done. Never on the screen: %s", #unseen > 0 and concat(unseen, "; ") or "nothing")
end

local function measure()
	local cluster = GamepadMainActionBarFrame
	if not cluster or not cluster.PageUnit then return missing("GamepadMainActionBarFrame.PageUnit") end
	if measuring then return log("measuring is running already") end
	log("scale: Bars.Scaled %.4f, cluster frame %.1f x %.1f, effective scale %.4f, UIParent %.4f", T.Bars.Scaled(cluster),
		cluster:GetWidth(), cluster:GetHeight(), cluster:GetEffectiveScale(), UIParent:GetEffectiveScale())
	log("measuring for %d seconds. Hold each trigger, both triggers and LB for two seconds each", TICK * TICKS)
	measuring = { left = TICKS, last = {}, done = {} }
	tick()
end

-- ---------------------------------------------------------------------------
-- The list of questions
-- ---------------------------------------------------------------------------

-- A line without a function hangs on the one above: its Try counts for both.
-- Question 10, for hunters and warlocks: PetActionFlyoutButtonMixin:SetFlashing reads self.popup,
-- which is nil until the wheel of the pet was opened once (Camelot/PetActionFlyout.lua:156), so an
-- attacking pet gives an error at every flash. The way out comes from KkthnxUI: our own function on
-- that one button. It runs inside the game's OnShow, OnHide and OnEvent, so the question is whether
-- the game blocks something afterwards. The one place where the probe writes into a frame of the game.
local petFixed

local function flashPet(button, enabled)
	local function both(shown)
		if shown == nil then shown = not button.Flash:IsShown() end
		local attack = button.popup and button.popup.AttackButton
		if attack and attack.Flash then attack.Flash:SetShown(shown) end
		button.Flash:SetShown(shown)
	end
	if enabled then
		if button.flashTicker then return end
		button.flashTicker = C_Timer.NewTicker(ATTACK_BUTTON_FLASH_TIME or 0.4, function() both() end)
		both(true)
	elseif button.flashTicker then
		button.flashTicker:Cancel()
		button.flashTicker = nil
		both(false)
	end
end

local function askPet()
	local cluster = GamepadMainActionBarFrame
	local button = cluster and cluster.PageUnit and cluster.PageUnit.LeftClassAction
	if not button or not button.SetFlashing or not button.UpdateFlash or not button.IsPetAttacking or not button.Flash then
		return missing("the pet button of a hunter or warlock")
	end
	if InCombatLockdown() then return end
	if not petFixed then
		petFixed = true
		log("10: the wheel of the pet was opened before: %s", tostring(button.popup ~= nil))
		if button.flashTicker then
			button.flashTicker:Cancel()
			button.flashTicker = nil
		end
		button.SetFlashing = flashPet
		button:UpdateFlash()
	end
	log("10: do not open the wheel of the pet. Let the pet attack, then cast, jump and use the triggers")
	return true
end

local QUESTIONS = {
	{ "1", "Buttons stay in flat colors", askHooks, also = "1b" },
	{ "1b", "Buttons cast their spells" },
	{ "2", "Wheel icons and plate green", askWheel },
	{ "3", "Window with controller", askFocus },
	{ "4", "Fight begins, window open", askStart },
	{ "5", "Window closed in a fight", askClose },
	{ "6", "Item: A picks it up", askItem },
	{ "7", "Hint bar of the chat", askHints },
	{ "8", "Border of a buff", askBuffs },
	{ "9", "Edit Mode and settings", askWindows },
	{ "10", "Pet attacks, no error", askPet },
}

local function try(entry)
	local id = entry[1]
	tellFailure()
	if InCombatLockdown() then return log("%s: try it out of combat", id) end
	log("TRY %s: %s", id, entry[2])
	-- An answer already given stays until there is a new one, but it needs its proof again. The
	-- entry is there even when the question does not get going: then Failed is still an answer.
	for _, line in ipairs({ id, entry.also }) do
		local answer = answers[line] or {}
		answer.asked, answer.fought, answer.tested, answer.saw = nil, nil, nil, nil
		answers[line] = answer
	end
	local ok, asked = pcall(entry[3])
	if not ok then
		log("ERROR in question %s: %s", id, tostring(asked))
	elseif asked then
		if not tried[id] then
			tried[id] = true
			order[#order + 1] = id
		end
		answers[id].asked = true
		if entry.also then answers[entry.also].asked = true end
	end
	showState(id)
	if entry.also then showState(entry.also) end
end

local FIGHT = { ["4"] = true, ["5"] = true }

-- At the beginning of a fight, not at its end: the player may have to reload in the middle.
local function noteFight()
	for id in pairs(FIGHT) do
		if answers[id] and answers[id].asked then answers[id].fought = true end
	end
end

-- What stands behind a Failed of the player, so that nobody has to guess later.
local function behind(id, answer)
	if not answer.asked then return "the Try did not get going, see the lines above" end
	if not FIGHT[id] then return end
	return format("%s; the probe saw: %s", answer.fought and "a fight began after the Try" or "no fight since the Try", answer.saw or "nothing")
end

local function judge(id, state)
	tellFailure()
	local answer = answers[id]
	if not answer then return log("%s: press Try first", id) end
	if state == "works" then
		if not answer.asked then return log("%s: the Try did not get going, so Works is not taken. See the lines above", id) end
		if FIGHT[id] and not answer.tested then
			return log("%s: Works is not taken, the probe has not seen it in a fight (seen: %s). Failed is taken", id, answer.saw or "nothing")
		end
	end
	if id == "2" then log("2: %s", wheelText()) end
	decide(id, state, "player", state == "failed" and behind(id, answer) or nil)
end

-- ---------------------------------------------------------------------------
-- What the game says
-- ---------------------------------------------------------------------------

local lastError, lastErrorAt

local events = {
	ADDON_ACTION_BLOCKED = function(addon, fn) onBlocked("BLOCKED", addon, fn) end,
	ADDON_ACTION_FORBIDDEN = function(addon, fn) onBlocked("FORBIDDEN", addon, fn) end,
	UI_ERROR_MESSAGE = function(_, text)
		if hidden(text) then return log("red text (hidden)") end
		-- Fights repeat the same one many times a second.
		if text == lastError and GetTime() - lastErrorAt < 2 then return end
		lastError, lastErrorAt = text, GetTime()
		log("red text: %s", tostring(text))
	end,
	ADDON_RESTRICTION_STATE_CHANGED = function(kind, state)
		if kind ~= Enum.AddOnRestrictionType.Combat then return end
		log("restriction for combat: state %s", tostring(state))
		if state == Enum.AddOnRestrictionState.Activating then fightBegins() end
	end,
	PLAYER_REGEN_DISABLED = function()
		log("fight begins (PLAYER_REGEN_DISABLED), Activating came before: %s", tostring(activating or false))
		noteFight()
		C_Timer.After(1, function()
			if armed.start and InCombatLockdown() and not activating then
				armed.start = false
				log("4: one second into the fight there was no Activating. The window may still hold the controller")
				answers["4"].tested = true
				decide("4", "failed", "probe", "the event did not come")
			end
		end)
		if armed.close then C_Timer.After(CLOSE_AFTER, closeInFight) end
	end,
	PLAYER_REGEN_ENABLED = function()
		activating = false
		log("fight ends; %s; %s", runText(), wheelText())
		tellFailure()
		if pendingHide then C_Timer.After(0.5, function() hideAfter(40) end) end
	end,
	INPUT_DEVICE_INTERFACE_TRANSITION = function(new, old) log("interface changed from %s to %s", tostring(old), tostring(new)) end,
}

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local function button(parent, words, width, fn)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, ROW - 2)
	b:SetText(words)
	b:SetScript("OnClick", fn)
	return b
end

local function fold(small)
	window.body:SetShown(not small)
	window:SetHeight(small and ROW * 2 + PAD * 2 or ROW * (#QUESTIONS + 2) + LOG + PAD * 4)
end

local function build()
	window = CreateFrame("Frame", "TonalUIPadProbe", UIParent)
	window:SetFrameStrata("MEDIUM")
	window:SetWidth(WIDTH)
	-- Upper left: the controller buttons stand in the middle of the lower edge.
	window:SetPoint("TOPLEFT", 20, -60)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	window:Hide()
	local back = window:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0.05, 0.05, 0.06, 0.92)

	local x = PAD
	local function top(words, width, fn)
		local b = button(window, words, width, fn)
		b:SetPoint("TOPLEFT", x, -PAD)
		x = x + width + 4
	end
	local small = false
	top("Measure", 76, measure)
	top("Select log", 84, function()
		showLog()
		logBox:SetFocus()
		logBox:HighlightText()
	end)
	top("Close window", 104, closeFocus)
	top("Start over", 84, function()
		wipe(lines)
		wipe(answers)
		armed.start, armed.close = false, false
		log("log and answers cleared; tried since the last reload: %s", triedText())
		for _, entry in ipairs(QUESTIONS) do showState(entry[1]) end
	end)
	top("Fold", 48, function()
		small = not small
		fold(small)
	end)
	top("x", 24, function() T.TogglePadProbe() end)
	window.blocked = window:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	window.blocked:SetPoint("TOPLEFT", PAD, -PAD - ROW - 4)

	local body = CreateFrame("Frame", nil, window)
	body:SetPoint("TOPLEFT", 0, -PAD - ROW * 2)
	body:SetPoint("BOTTOMRIGHT")
	window.body = body
	for i, entry in ipairs(QUESTIONS) do
		local id, y = entry[1], -(i - 1) * ROW
		local words = body:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		words:SetPoint("TOPLEFT", PAD, y - 4)
		words:SetText(id .. ". " .. entry[2])
		local state = body:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		state:SetPoint("TOPLEFT", 204, y - 4)
		rows[id] = { state = state }
		if entry[3] then button(body, "Try", 40, function() try(entry) end):SetPoint("TOPLEFT", 312, y) end
		button(body, "Works", 54, function() judge(id, "works") end):SetPoint("TOPLEFT", 356, y)
		button(body, "Failed", 54, function() judge(id, "failed") end):SetPoint("TOPLEFT", 414, y)
		showState(id)
	end

	logScroll = CreateFrame("ScrollFrame", "TonalUIPadProbeLog", body, "UIPanelScrollFrameTemplate")
	logScroll:SetPoint("BOTTOMLEFT", PAD, PAD)
	logScroll:SetPoint("BOTTOMRIGHT", -PAD - 22, PAD)
	logScroll:SetHeight(LOG)
	logBox = CreateFrame("EditBox", nil, logScroll)
	logBox:SetMultiLine(true)
	logBox:SetAutoFocus(false)
	logBox:SetFontObject(ChatFontSmall)
	logBox:SetWidth(WIDTH - PAD * 2 - 22)
	logBox:SetScript("OnEscapePressed", logBox.ClearFocus)
	logScroll:SetScrollChild(logBox)
	fold(false)
	showBlocked()
	showLog()
end

local function warnOverlap()
	local cluster = GamepadMainActionBarFrame
	if not cluster or not cluster:IsVisible() then return end
	local l, r, t, b = corners(cluster)
	local L, R, U, D = corners(window)
	if l and L and L < r and R > l and D < t and U > b then
		log("this window lies on the controller buttons. Drag it away before you begin")
	end
end

local function turnOn()
	on = true
	if not place then
		place = T.Settings.Place("padProbe")
		place.lines, place.answers = place.lines or {}, place.answers or {}
		lines, answers = place.lines, place.answers
	end
	if not listener then
		listener = CreateFrame("Frame")
		listener:SetScript("OnEvent", function(_, event, ...) events[event](...) end)
	end
	local version, number = GetBuildInfo()
	log("---- probe on, build %s.%s, controller interface %s, hooks since the last reload: %s", tostring(version), tostring(number),
		tostring(InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled()), triedText())
	for event in pairs(events) do
		if not pcall(listener.RegisterEvent, listener, event) then log("the game does not know the event %s", event) end
	end
	if not hookedRefusals then
		if DisplayInterfaceActionBlockedMessage then
			hookedRefusals = true
			hooksecurefunc("DisplayInterfaceActionBlockedMessage", onRefusal)
		else
			missing("DisplayInterfaceActionBlockedMessage: refusals cannot be seen,")
		end
	end
	if not window then build() end
	window:Show()
	warnOverlap()
end

-- The hooks stay in the game until a reload, but do nothing any more.
local function turnOff()
	log("---- probe off. The colors go with /reload")
	closeFocus()
	listener:UnregisterAllEvents()
	armed.start, armed.close, measuring = false, false, nil
	window:Hide()
	on = false
end

function T.TogglePadProbe()
	if InCombatLockdown() then
		print("TonalUI: the controller probe opens and closes out of combat.")
		return
	end
	T.Settings.Set("dev.pad", not on)
	if on then turnOff() else turnOn() end
end

-- Left on, it is there again after a reload. Nothing is tried by itself.
T.Listen("Ready", function()
	if T.Settings.Get("dev.pad") then T.HUD.WhenSafe(turnOn) end
end)

-- ---------------------------------------------------------------------------
-- The pointer of windows, noted by itself: once after login and once with the menu of the game open.
-- Kept as TonalUIDB.padPointer. This runs without the probe, because the player saw a pointer that was
-- far too large (2026-12-24) and only the game can say what it really shows.
-- ---------------------------------------------------------------------------

local function number(value)
	if type(value) ~= "number" or hidden(value) then return tostring(value) end
	return format("%.3f", value)
end

local function describe(name, pointer)
	local icon = pointer and pointer.Icon
	local cursor = icon and icon.Cursor
	if not cursor then return name .. ": not there" end
	local x, y = icon:GetCenter()
	return format("%s: visible %s, scale of icon %s, size %s x %s, own scale %s, atlas %s, file %s, opacity %s, of icon %s, of the frame above %s, turned %s, icon at %s %s, pictures %d",
		name, tostring(pointer:IsVisible()), number(icon:GetEffectiveScale()), number(cursor:GetWidth()), number(cursor:GetHeight()), number(cursor:GetScale()),
		tostring(cursor:GetAtlas()), tostring(cursor:GetTexture()), number(cursor:GetAlpha()), number(icon:GetAlpha()), number(pointer:GetParent():GetAlpha()),
		tostring(cursor.rotationDegrees), number(x), number(y), select("#", icon:GetRegions()))
end

local function notePointer(when)
	local notes = {}
	notes[1] = format("%s, HUD scale %s, screen %s", date("%Y-%m-%d %H:%M:%S"), number(T.HUD.Root:GetEffectiveScale()), number(UIParent:GetEffectiveScale()))
	notes[2] = describe("windows", SmartNavigation.Pointer)
	notes[3] = describe("parts", GamepadHudMode and GamepadHudMode.GamepadHudCursor)
	for _, name in ipairs({ "GamepadSpellFlyout", "GamepadPetActionFlyout", "GamepadPetSpellFlyout" }) do
		local arrow = _G[name] and _G[name].SelectionArrow
		notes[#notes + 1] = format("arrow of %s: %s", name, arrow and "visible " .. tostring(arrow:IsVisible()) or "not there")
	end
	T.Settings.Place("padPointer")[when] = notes
end

T.Listen("Ready", function()
	if not SmartNavigation or not SmartNavigation.SetCursorArtHorizontal then return end
	local noted, waits = {}, false
	-- A moment later, when the movement at the beginning is over.
	local function note()
		waits = false
		if not SmartNavigation:IsVisible() then return end
		local when = GameMenuFrame and GameMenuFrame:IsShown() and "menu" or not noted.first and "first"
		if when and not noted[when] then
			noted[when] = true
			T.SafeCall(notePointer, when)
		end
	end
	-- The game calls this whenever it places its pointer (SmartNavigation.lua:772).
	hooksecurefunc(SmartNavigation, "SetCursorArtHorizontal", function()
		if waits or noted.first and (noted.menu or not (GameMenuFrame and GameMenuFrame:IsShown())) then return end
		waits = true
		C_Timer.After(1, note)
	end)
end)
