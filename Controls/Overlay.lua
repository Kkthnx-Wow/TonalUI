--[[-----------------------------------------------------------------------------
	Menu, dialog and snackbar. One of each, shown inside the settings window, and
	all of them close with it. A menu or dialog can also be shown inside another window of ours
	that Escape closes (its name is in UISpecialFrames).
	Sizes: Menu.kt, AlertDialog.kt, Snackbar.kt and their tokens in Compose Material3 1.3.2.
	Material also lets them grow from 80%. The game would draw every letter anew at each size on
	the way, so here they only fade.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, Tween, dp = T.Controls, T.Tween, T.dp
local ipairs, ceil, max, min = ipairs, math.ceil, math.max, math.min

local host, menu, dialog, snack, snackTimer

-- Escape closes what is on top: an open menu or dialog first, then the window. Only one
-- of them is in the game's list at a time, because Escape closes everything in it. Found by
-- name, since other addons may take entries out of the list and move ours. Another window of ours
-- that is open as well closes with the menu, as two of the game's own would.
local function swapEscape(from, to)
	-- escape: the frame that stands there for a window with a step to go back (Messages/Select.lua).
	from, to = from.escape or from:GetName(), to.escape or to:GetName()
	for i = #UISpecialFrames, 1, -1 do
		if UISpecialFrames[i] == from then
			UISpecialFrames[i] = to
			return
		end
	end
	UISpecialFrames[#UISpecialFrames + 1] = to
end

-- A layer over the whole window that takes every click.
local function cover(name)
	local frame = CreateFrame("Button", name)
	frame:Hide()
	frame:EnableMouseWheel(true)
	frame:SetScript("OnMouseWheel", T.Nothing)
	-- Hides itself, so it does not come back when the window is opened again.
	frame:SetScript("OnShow", function(self)
		swapEscape(self.window, self)
	end)
	T.Steer.Add(frame, { popup = true })
	T.Steer.OnHide(frame, function(self)
		swapEscape(self, self.window)
		self:Hide()
	end)
	return frame
end

-- Puts a hidden layer over a window.
local function putOver(frame, window, level)
	if frame.window ~= window then
		frame.window = window
		frame:SetParent(window)
		frame:ClearAllPoints()
		frame:SetAllPoints(window)
	end
	frame:SetFrameLevel(window:GetFrameLevel() + level)
	frame.panel:SetFrameLevel(frame:GetFrameLevel() + 5)
end

-- ---------------------------------------------------------------------------
-- Menu
-- ---------------------------------------------------------------------------

local function closeMenu()
	if menu then
		menu:Hide()
	end
end

local function newMenuRow()
	local row = CreateFrame("Button", nil, menu.panel)
	row.label = Controls.Label(row, "labelLarge", "onSurface")
	row.check = Controls.Glyph(row, "check", 24, "onSurface")
	Controls.Interactive(row, 4, "onSurface")
	row:SetScript("OnClick", function(self)
		closeMenu()
		menu.onPick(self.value)
	end)
	return row
end

local function buildMenu()
	menu = cover("TonalUIMenu")
	menu:SetScript("OnClick", closeMenu)
	menu.rows = {}
	menu.panel = CreateFrame("Frame", nil, menu)
	menu.panel:EnableMouse(true)
	Controls.Shape(menu.panel, "surfaceContainer", 4)
	Controls.Elevate(menu.panel, 2)
end

-- items: { { value, text }, ... }. Opens under the anchor, or above it when there is no room.
-- current: the value with the check mark; without one the texts start where the mark would.
-- window: the one it opens in, or nil for the settings window.
function Controls.OpenMenu(anchor, items, current, onPick, window)
	if not menu then
		buildMenu()
	end
	closeMenu()
	local host = window or host
	putOver(menu, host, 100)
	local start = dp(current ~= nil and 48 or 12)
	menu.onPick = onPick
	local width, height, pad = dp(112), dp(48), dp(8)
	for i, item in ipairs(items) do
		local row = menu.rows[i] or newMenuRow()
		menu.rows[i] = row
		row.value = item[1]
		row.label:SetText(item[2])
		row.check:SetShown(item[1] == current)
		width = max(width, start + ceil(row.label:GetStringWidth()) + dp(12))
	end
	width = min(width, dp(280))
	for i, row in ipairs(menu.rows) do
		row:SetShown(i <= #items)
		row:SetSize(width, height)
		row:SetPoint("TOPLEFT", 0, -pad - (i - 1) * height)
		row.check:SetPoint("LEFT", dp(12), 0)
		row.label:SetPoint("LEFT", start, 0)
	end
	local total = #items * height + 2 * pad
	local x = min(anchor:GetLeft() - host:GetLeft(), host:GetWidth() - width - dp(8))
	local y = anchor:GetBottom() - host:GetBottom() - dp(4)
	if y - total < dp(8) then
		y = min(host:GetHeight() - dp(8), y + anchor:GetHeight() + 2 * dp(4) + total)
	end
	menu.panel:SetSize(width, total)
	menu.panel:ClearAllPoints()
	menu.panel:SetPoint("TOPLEFT", host, "BOTTOMLEFT", max(dp(8), x), max(total + dp(8), y))
	menu:Show()
end

-- ---------------------------------------------------------------------------
-- Dialog
-- ---------------------------------------------------------------------------

local function closeDialog()
	if dialog then
		dialog:Hide()
	end
end

local function confirm()
	local options = dialog.options
	local problem = options.onConfirm(options.field and dialog.field:GetText() or nil)
	if problem then
		dialog.field:SetProblem(problem)
	else
		closeDialog()
	end
end

local function buildDialog()
	dialog = cover("TonalUIDialog")
	dialog.scrim = Controls.Shape(dialog, "scrim", 28)
	dialog.scrim:SetAlpha(Controls.ScrimOpacity)
	local panel = CreateFrame("Frame", nil, dialog)
	panel:EnableMouse(true)
	Controls.Shape(panel, "surfaceContainerHigh", 28)
	Controls.Elevate(panel, 3, 28)
	dialog.panel = panel
	dialog.title = Controls.Label(panel, "headlineSmall", "onSurface")
	dialog.text = Controls.Label(panel, "bodyMedium", "onSurfaceVariant")
	dialog.field = Controls.TextField(panel, { label = T.L["Name"], surface = "surfaceContainerHigh", letters = 32, onCommit = confirm, onEscape = closeDialog })
	dialog.cancel = Controls.Button(panel, "text", T.L["Cancel"], closeDialog)
	dialog.yes = Controls.Button(panel, "text", "", confirm)
	dialog.rise = Tween.New("appear", 0, function(value)
		dialog:SetAlpha(value)
	end)
	T.Steer.OnHide(dialog, function(self)
		self.field.box:ClearFocus()
		self.rise:Snap(0)
	end)
end

-- options: title, text, yes (button text), danger (the button is red), field (starting text of an input, or nil),
-- letters: the most that fit in it, 32 when not given. label: over it, "Name" when not given.
-- onConfirm(text) -> nil to close, or a message shown under the input.
-- window and radius: the window it opens in and its corners in dp, or nil for the settings window.
function Controls.OpenDialog(options)
	if not dialog then
		buildDialog()
	end
	closeMenu()
	closeDialog()
	local host = options.window or host
	putOver(dialog, host, 200)
	dialog.scrim.radius = options.radius or 28
	T.Media.Round(dialog.scrim, dp(dialog.scrim.radius))
	dialog.options = options
	local pad = dp(24)
	local title, text, field = dialog.title, dialog.text, dialog.field
	dialog.yes:SetLabel(options.yes)
	-- As wide as what is in it, between the two widths Material allows.
	title:SetWidth(0)
	title:SetText(options.title)
	text:SetWidth(0)
	text:SetText(options.text or "")
	local wanted = max(title:GetStringWidth(), text:GetStringWidth(), dialog.cancel:GetWidth() + dp(8) + dialog.yes:GetWidth())
	local width = min(max(dp(280), ceil(wanted) + 1 + 2 * pad), dp(560), host:GetWidth() - 2 * pad)
	local inner = width - 2 * pad
	title:SetWidth(inner)
	title:SetPoint("TOPLEFT", pad, -pad)
	local y = pad + ceil(title:GetStringHeight()) + dp(16)
	text:SetShown(options.text ~= nil)
	if options.text then
		text:SetWidth(inner)
		text:SetPoint("TOPLEFT", pad, -y)
		y = y + ceil(text:GetStringHeight()) + dp(16)
	end
	field:SetShown(options.field ~= nil)
	if options.field then
		field:SetProblem(nil)
		field.box:SetMaxLetters(options.letters or 32)
		field.small:SetText(options.label or T.L["Name"])
		field.large:SetText(options.label or T.L["Name"])
		field:SetText(options.field)
		local height = field:Arrange(inner)
		field:ClearAllPoints()
		field:SetPoint("TOPLEFT", pad, -y)
		field:SetSize(inner, height)
		y = y + height
	end
	y = y + dp(8)
	Controls.Paint(dialog.yes.label, options.danger and "error" or "primary")
	dialog.yes:SetPoint("TOPRIGHT", -pad, -y)
	dialog.cancel:SetPoint("RIGHT", dialog.yes, "LEFT", -dp(8), 0)
	dialog.panel:SetSize(width, y + T.dpEven(40) + pad)
	dialog.panel:SetPoint("CENTER")
	dialog:Show()
	dialog.rise:Snap(0)
	dialog.rise:To(1)
	-- With a controller A begins to write.
	if options.field and not T.Steer.On() then
		field.box:SetFocus()
	end
end

-- ---------------------------------------------------------------------------
-- Snackbar
-- ---------------------------------------------------------------------------

local function closeSnack()
	if snack then
		snack:Hide()
	end
end

local function fadeSnack()
	snack.leaving = true
	snack.rise:To(0)
end

local function buildSnack(window)
	snack = CreateFrame("Frame", nil, window)
	-- What lies below it is not clicked through it.
	snack:EnableMouse(true)
	Controls.Shape(snack, "inverseSurface", 4)
	Controls.Elevate(snack, 3)
	snack.label = Controls.Label(snack, "bodyMedium", "inverseOnSurface")
	snack.action = Controls.Button(snack, "text", "", function()
		local act = snack.onAction
		closeSnack()
		act()
	end)
	snack.rise = Tween.New("appear", 0, function(value)
		snack:SetAlpha(value)
		if value == 0 and snack.leaving then
			snack:Hide()
		end
	end)
	snack:SetScript("OnHide", function(self)
		if snackTimer then
			snackTimer:Cancel()
			snackTimer = nil
		end
		self.leaving = false
		self.rise:Stop()
		self:Hide()
		T.Steer.Changed()
	end)
end

-- options: action (the words of a button) and onAction; window: the one it shows in, or nil for the
-- settings window; at: the part of it above whose lower edge it stands, or nil for the whole window.
function Controls.Snack(words, options)
	local window = options and options.window or host
	if not snack then
		buildSnack(window)
	end
	closeSnack()
	local at, action = options and options.at or window, options and options.action
	snack:SetParent(window)
	snack:SetFrameLevel(window:GetFrameLevel() + 90)
	snack:ClearAllPoints()
	snack:SetPoint("BOTTOM", at, "BOTTOM", 0, dp(12))
	local label, button, beside = snack.label, snack.action, 0
	button:SetShown(action ~= nil)
	if action then
		snack.onAction = options.onAction
		button:SetFrameLevel(snack:GetFrameLevel() + 2)
		button:SetLabel(action)
		Controls.Paint(button.label, "inversePrimary")
		button:ClearAllPoints()
		button:SetPoint("RIGHT", -dp(8), 0)
		-- Its own 12 inside, and 8 to the edge in place of 16.
		beside = button:GetWidth() - dp(8)
	end
	local room = min(dp(600), at:GetWidth() - 2 * dp(12)) - 2 * dp(16) - beside
	label:ClearAllPoints()
	label:SetPoint("LEFT", dp(16), 0)
	label:SetWidth(0)
	label:SetText(words)
	local width = min(room, ceil(label:GetStringWidth()) + 1)
	label:SetWidth(width)
	-- 48 for one line, 68 for two. A line is less than 24 high.
	local high = ceil(label:GetStringHeight())
	snack:SetSize(width + 2 * dp(16) + beside, max(dp(high > dp(24) and 68 or 48), high + 2 * dp(14)))
	snack:Show()
	-- Left over when it went while its window was not visible, as OnHide does not run then.
	snack.leaving = false
	snack.rise:Snap(0)
	snack.rise:To(1)
	-- SnackbarDuration: Short, and Long when there is something to press.
	snackTimer = C_Timer.NewTimer(action and 10 or 4, fadeSnack)
end

-- ---------------------------------------------------------------------------

-- A layer of another kind over the whole settings window: made once, with a panel for what lies on
-- it, and closed by Escape like a menu.
local covers = {}

function Controls.Cover(name)
	local frame = cover(name)
	covers[#covers + 1] = frame
	return frame
end

function Controls.OpenCover(frame)
	closeMenu()
	putOver(frame, host, 100)
	frame:Show()
end

function Controls.CloseOverlays()
	for _, frame in ipairs(covers) do
		frame:Hide()
	end
	closeMenu()
	closeDialog()
	closeSnack()
end

-- The window that overlays belong to.
function Controls.SetOverlayHost(frame)
	host = frame
	UISpecialFrames[#UISpecialFrames + 1] = frame:GetName()
end
