--[[-----------------------------------------------------------------------------
	Menu, dialog and snackbar. One of each, shown inside the settings window, and
	all of them close with it.
	Sizes: _md-comp-menu.scss, _md-comp-dialog.scss, _md-comp-snackbar.scss.
	unconfirmed: menu and dialog width, scrim strength, how long a snackbar stays.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, Spring, dp = T.Controls, T.Spring, T.dp
local ipairs, ceil, max, min = ipairs, math.ceil, math.max, math.min

local host, menu, dialog, snack, snackTimer
local escapeName

-- Escape closes what is on top: an open menu or dialog first, then the window. Only one
-- of them is in the game's list at a time, because Escape closes everything in it. Found by
-- name, since other addons may take entries out of the list and move ours.
local function setEscape(frame)
	local name = frame:GetName()
	for i = #UISpecialFrames, 1, -1 do
		if UISpecialFrames[i] == escapeName then
			UISpecialFrames[i] = name
			escapeName = name
			return
		end
	end
	UISpecialFrames[#UISpecialFrames + 1] = name
	escapeName = name
end

-- A layer over the whole window that takes every click.
local function cover(name, level)
	local frame = CreateFrame("Button", name, host)
	frame:SetAllPoints(host)
	frame:SetFrameLevel(host:GetFrameLevel() + level)
	frame:EnableMouseWheel(true)
	frame:SetScript("OnMouseWheel", T.Nothing)
	-- Hides itself, so it does not come back when the window is opened again.
	frame:SetScript("OnShow", setEscape)
	frame:SetScript("OnHide", function(self)
		setEscape(host)
		self:Hide()
	end)
	frame:Hide()
	return frame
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
	menu = cover("TonalUIMenu", 100)
	menu:SetScript("OnClick", closeMenu)
	menu.rows = {}
	menu.panel = CreateFrame("Frame", nil, menu)
	menu.panel:SetFrameLevel(menu:GetFrameLevel() + 5)
	menu.panel:EnableMouse(true)
	Controls.Shape(menu.panel, "surfaceContainer", 4)
	Controls.Shadow(menu.panel, 0.4)
end

-- items: { { value, text }, ... }. Opens under the anchor, or above it when there is no room.
function Controls.OpenMenu(anchor, items, current, onPick)
	if not menu then
		buildMenu()
	end
	menu.onPick = onPick
	local width, height, pad = dp(112), dp(48), dp(8)
	for i, item in ipairs(items) do
		local row = menu.rows[i] or newMenuRow()
		menu.rows[i] = row
		row.value = item[1]
		row.label:SetText(item[2])
		row.check:SetShown(item[1] == current)
		width = max(width, dp(48) + ceil(row.label:GetStringWidth()) + dp(16))
	end
	width = min(width, dp(280))
	for i, row in ipairs(menu.rows) do
		row:SetShown(i <= #items)
		row:SetSize(width, height)
		row:SetPoint("TOPLEFT", 0, -pad - (i - 1) * height)
		row.check:SetPoint("LEFT", dp(12), 0)
		row.label:SetPoint("LEFT", dp(48), 0)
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
	dialog = cover("TonalUIDialog", 200)
	Controls.Shape(dialog, "scrim", 28):SetAlpha(0.32)
	local panel = CreateFrame("Frame", nil, dialog)
	panel:SetFrameLevel(dialog:GetFrameLevel() + 5)
	panel:EnableMouse(true)
	Controls.Shape(panel, "surfaceContainerHigh", 28)
	Controls.Shadow(panel, 0.5)
	dialog.panel = panel
	dialog.title = Controls.Label(panel, "headlineSmall", "onSurface")
	dialog.text = Controls.Label(panel, "bodyMedium", "onSurfaceVariant")
	dialog.field = Controls.TextField(panel, { label = T.L["Name"], surface = "surfaceContainerHigh", letters = 32, onCommit = confirm, onEscape = closeDialog })
	dialog.cancel = Controls.Button(panel, "text", T.L["Cancel"], closeDialog)
	dialog.yes = Controls.Button(panel, "text", "", confirm)
	dialog.rise = Spring.New("effects", 0, function(value)
		dialog:SetAlpha(value)
	end)
	dialog:HookScript("OnHide", function(self)
		self.field.box:ClearFocus()
		self.rise:Snap(0)
	end)
end

-- options: title, text, yes (button text), danger (the button is red), field (starting text of an input, or nil),
-- onConfirm(text) -> nil to close, or a message shown under the input.
function Controls.OpenDialog(options)
	if not dialog then
		buildDialog()
	end
	closeMenu()
	dialog.options = options
	local pad = dp(24)
	local width = min(dp(400), host:GetWidth() - 2 * pad)
	local inner = width - 2 * pad
	local title, text, field = dialog.title, dialog.text, dialog.field
	title:SetWidth(inner)
	title:SetText(options.title)
	title:SetPoint("TOPLEFT", pad, -pad)
	local y = pad + ceil(title:GetStringHeight()) + dp(16)
	text:SetShown(options.text ~= nil)
	if options.text then
		text:SetWidth(inner)
		text:SetText(options.text)
		text:SetPoint("TOPLEFT", pad, -y)
		y = y + ceil(text:GetStringHeight()) + dp(16)
	end
	field:SetShown(options.field ~= nil)
	if options.field then
		field:SetProblem(nil)
		field:SetText(options.field)
		local height = field:Arrange(inner)
		field:ClearAllPoints()
		field:SetPoint("TOPLEFT", pad, -y)
		field:SetSize(inner, height)
		y = y + height
	end
	y = y + dp(8)
	dialog.yes:SetLabel(options.yes)
	Controls.Paint(dialog.yes.label, options.danger and "error" or "primary")
	dialog.yes:SetPoint("TOPRIGHT", -pad, -y)
	dialog.cancel:SetPoint("RIGHT", dialog.yes, "LEFT", -dp(8), 0)
	dialog.panel:SetSize(width, y + T.dpEven(40) + pad)
	dialog.panel:SetPoint("CENTER")
	dialog:Show()
	dialog.rise:Snap(0)
	dialog.rise:To(1)
	if options.field then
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

local function buildSnack()
	snack = CreateFrame("Frame", nil, host)
	snack:SetFrameLevel(host:GetFrameLevel() + 90)
	Controls.Shape(snack, "inverseSurface", 4)
	snack.label = Controls.Label(snack, "bodyMedium", "inverseOnSurface")
	snack.label:SetPoint("CENTER")
	snack.rise = Spring.New("spatialFast", 0, function(value)
		snack:SetPoint("BOTTOM", host, "BOTTOM", 0, dp(24) - dp(16) * (1 - value))
	end)
	snack:SetScript("OnHide", function(self)
		if snackTimer then
			snackTimer:Cancel()
			snackTimer = nil
		end
		self.rise:Stop()
		self:Hide()
	end)
end

function Controls.Snack(words)
	if not snack then
		buildSnack()
	end
	closeSnack()
	local label = snack.label
	local room = min(dp(560), host:GetWidth() - 2 * dp(24)) - 2 * dp(16)
	label:SetWidth(0)
	label:SetText(words)
	local width = min(room, ceil(label:GetStringWidth()) + 1)
	label:SetWidth(width)
	snack:SetSize(width + 2 * dp(16), max(dp(48), ceil(label:GetStringHeight()) + 2 * dp(14)))
	snack:Show()
	snack.rise:Snap(0)
	snack.rise:To(1)
	snackTimer = C_Timer.NewTimer(4, closeSnack)
end

-- ---------------------------------------------------------------------------

function Controls.CloseOverlays()
	closeMenu()
	closeDialog()
	closeSnack()
end

-- The window that overlays belong to.
function Controls.SetOverlayHost(frame)
	host = frame
	setEscape(frame)
end
