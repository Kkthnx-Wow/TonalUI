--[[-----------------------------------------------------------------------------
	Outlined text field and search bar.
	Sizes: OutlinedTextFieldTokens.kt and SearchBarTokens.kt of Compose Material3 1.3.2.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, Size, Tween, Theme, dp = T.Controls, T.Size, T.Tween, T.Theme, T.dp

local pairs = pairs

local function styleInput(self)
	T.Media.Text(self, "bodyLarge")
end

local function paintInput(self)
	self:SetTextColor(Theme.Color("onSurface"))
end

local function newInput(parent)
	local box = CreateFrame("EditBox", nil, parent)
	box:SetAutoFocus(false)
	Size.Bind(box, styleInput)
	Theme.Bind(box, paintInput)
	box:SetScript("OnEscapePressed", box.ClearFocus)
	return box
end

-- ---------------------------------------------------------------------------
-- Outlined text field
-- ---------------------------------------------------------------------------

local function settle(self)
	local focused = self.focused
	local up = (focused or self.box:GetText() ~= "") and 1 or 0
	-- A hidden field loses its focus too, and must not start to move.
	if self:IsVisible() then
		self.lift:To(up)
	else
		self.lift:Snap(up)
	end
	self.thin:SetShown(not focused)
	self.thick:SetShown(focused)
	local over, off = self.over, self.off
	local label = self.problem and (over and not focused and "errorUnderPointer" or "error") or focused and "primary"
		or (over or off) and "onSurface" or "onSurfaceVariant"
	Controls.Paint(self.thin, off and "onSurface" or self.problem and (over and "errorUnderPointer" or "error") or over and "onSurface" or "outline",
		off and Controls.DisabledContainer or 1)
	Controls.Paint(self.thick, self.problem and "error" or "primary")
	Controls.Paint(self.small, label)
	Controls.Paint(self.large, label)
	Controls.Paint(self.help, off and "onSurface" or self.problem and "error" or "onSurfaceVariant", off and Controls.DisabledContent or 1)
	self.help:SetText(self.problem or self.hint or "")
end

local function arrange(self, width)
	local height, pad = dp(56), dp(16)
	self.frame:ClearAllPoints()
	self.frame:SetPoint("TOPLEFT", 0, -dp(8))
	self.frame:SetSize(width, height)
	self.box:ClearAllPoints()
	self.box:SetPoint("TOPLEFT", self.frame, "TOPLEFT", pad, 0)
	self.box:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -pad, 0)
	self.large:SetPoint("LEFT", self.frame, "LEFT", pad, 0)
	self.small:SetPoint("LEFT", self.frame, "TOPLEFT", pad, 0)
	self.gap:ClearAllPoints()
	self.gap:SetPoint("TOPLEFT", self.small, "TOPLEFT", -dp(4), 0)
	self.gap:SetPoint("BOTTOMRIGHT", self.small, "BOTTOMRIGHT", dp(4), 0)
	self.help:SetPoint("TOPLEFT", self.frame, "BOTTOMLEFT", pad, -dp(4))
	self.help:SetWidth(width - 2 * pad)
	-- A line of help is always kept free, so nothing jumps when a message appears.
	return dp(8) + height + dp(4) + dp(16)
end

local function setProblem(self, words)
	self.problem = words
	settle(self)
end

local function setText(self, words)
	self.box:SetText(words)
	self.box:SetCursorPosition(0)
	settle(self)
	self.lift:Snap(self.lift.target)
end

local function getText(self)
	return self.box:GetText()
end

local function setUsable(self, usable)
	self.off = not usable
	self.box:SetEnabled(usable)
	self.box:SetAlpha(usable and 1 or Controls.DisabledContent)
	if not usable then
		self.box:ClearFocus()
	end
	settle(self)
	self.lift:Snap(self.lift.target)
end

-- options: label, hint, letters, surface (color role behind the field), onCommit(text) on Enter,
-- onLeave(text) when the cursor leaves the field, onEscape() in place of leaving it.
function Controls.TextField(parent, options)
	local field = CreateFrame("Frame", nil, parent)
	local frame = CreateFrame("Frame", nil, field)
	field.frame, field.hint = frame, options.hint
	field.thin = Controls.Outline(frame, "outline", 4, 1)
	field.thick = Controls.Outline(frame, "primary", 4, 2)
	field.box = newInput(frame)
	field.box:SetMaxLetters(options.letters or 64)
	T.Steer.Box(field.box, frame, 4)
	if options.onEscape then
		field.box:SetScript("OnEscapePressed", options.onEscape)
	end
	field.large = Controls.Label(frame, "bodyLarge", "onSurfaceVariant", options.label)
	-- Covers the outline behind the small label.
	field.gap = Controls.Line(frame, options.surface)
	field.gap:SetDrawLayer("ARTWORK")
	field.small = Controls.Label(frame, "bodySmall", "onSurfaceVariant", options.label)
	field.help = Controls.Label(field, "bodySmall", "onSurfaceVariant", options.hint)
	field.lift = Tween.New("label", 0, function(value)
		local strength = field.off and Controls.DisabledContent or 1
		field.large:SetAlpha((1 - value) * strength)
		field.small:SetAlpha(value * strength)
		field.gap:SetAlpha(value)
	end)
	field.Arrange, field.SetProblem, field.SetText, field.GetText, field.SetUsable = arrange, setProblem, setText, getText, setUsable

	for script, over in pairs({ OnEnter = true, OnLeave = false }) do
		field.box:SetScript(script, function()
			field.over = over
			settle(field)
		end)
	end
	-- HasFocus() can answer with a secret value (seen in the game 2026-12-24), so the two events tell.
	field.focused = false
	field.box:SetScript("OnEditFocusGained", function(self)
		field.focused = true
		self:HighlightText()
		settle(field)
	end)
	field.box:SetScript("OnEditFocusLost", function(self)
		field.focused = false
		self:HighlightText(0, 0)
		if options.onLeave then
			options.onLeave(self:GetText())
		end
		settle(field)
	end)
	field.box:SetScript("OnTextChanged", function(_, typed)
		if typed then
			field.problem = nil
			settle(field)
		end
	end)
	field.box:SetScript("OnEnterPressed", function(self)
		if options.onCommit then
			options.onCommit(self:GetText())
		end
	end)
	field.lift:Snap(0)
	settle(field)
	return field
end

-- ---------------------------------------------------------------------------
-- Search bar
-- ---------------------------------------------------------------------------

local function placeSearch(self)
	self:SetHeight(T.dpEven(56))
	self.glyph:SetPoint("LEFT", dp(16), 0)
	self.box:ClearAllPoints()
	self.box:SetPoint("TOPLEFT", dp(56), 0)
	self.box:SetPoint("BOTTOMRIGHT", -dp(56), 0)
	self.words:ClearAllPoints()
	self.words:SetPoint("LEFT", dp(56), 0)
	self.words:SetPoint("RIGHT", -dp(self.trailing and 56 or 16), 0)
	self.clear:SetPoint("RIGHT", -dp(8), 0)
	if self.trailing then
		self.trailing:SetPoint("RIGHT", -dp(8), 0)
	end
end

-- onType(text) runs on every change. trailing: an icon at the end while nothing is typed, with
-- icon, tip and onClick.
function Controls.Search(parent, words, onType, trailing)
	local bar = CreateFrame("Frame", nil, parent)
	Controls.Shape(bar, "surfaceContainerHigh", 28)
	bar.glyph = Controls.Glyph(bar, "search", 24, "onSurface")
	bar.words = Controls.Label(bar, "bodyLarge", "onSurfaceVariant", words)
	bar.words:SetWordWrap(false)
	bar.box = newInput(bar)
	bar.box:SetMaxLetters(40)
	T.Steer.Box(bar.box, bar, 28)
	T.Steer.Through(bar)
	bar.clear = Controls.IconButton(bar, "close", function()
		bar.box:SetText("")
		bar.box:ClearFocus()
	end, T.L["Clear"])
	bar.clear:SetFrameLevel(bar.box:GetFrameLevel() + 2)
	bar.clear:Hide()
	if trailing then
		bar.trailing = Controls.IconButton(bar, trailing.icon, trailing.onClick, trailing.tip)
		bar.trailing:SetFrameLevel(bar.box:GetFrameLevel() + 2)
	end
	bar.box:SetScript("OnTextChanged", function(self)
		local text = self:GetText()
		bar.words:SetShown(text == "")
		bar.clear:SetShown(text ~= "")
		if bar.trailing then
			bar.trailing:SetShown(text == "")
		end
		onType(text)
	end)
	bar.box:SetScript("OnEnterPressed", bar.box.ClearFocus)
	bar:EnableMouse(true)
	bar:SetScript("OnMouseDown", function()
		bar.box:SetFocus()
	end)
	Size.Bind(bar, placeSearch)
	return bar
end
