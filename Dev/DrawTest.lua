--[[-----------------------------------------------------------------------------
	Throwaway page that shows how the game draws shapes, masks, fonts and springs.
	/tonal test opens it. Removed when the real controls exist.
-----------------------------------------------------------------------------]]

local _, T = ...

local ipairs, format, max, sqrt = ipairs, string.format, math.max, math.sqrt
local Theme, Media, Spring, dp = T.Theme, T.Media, T.Spring, T.dp

local page

local function fill(frame, role, radius, layer)
	local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
	texture:SetAllPoints(frame)
	Media.Round(texture, radius)
	Theme.Bind(texture, function(self)
		self:SetVertexColor(Theme.Color(role))
	end)
	return texture
end

local function text(frame, style, role, words)
	local fontString = frame:CreateFontString(nil, "OVERLAY")
	Media.Text(fontString, style)
	fontString:SetText(words)
	Theme.Bind(fontString, function(self)
		self:SetTextColor(Theme.Color(role))
	end)
	return fontString
end

local function icon(frame, name, size, filled, role)
	local fontString = frame:CreateFontString(nil, "OVERLAY")
	Media.Icon(fontString, name, size, filled)
	Theme.Bind(fontString, function(self)
		self:SetTextColor(Theme.Color(role))
	end)
	return fontString
end

-- A button whose ripple is cut to its rounded shape by a nine-slice mask.
local function button(parent, width, words, role, onRole, onClick)
	local frame = CreateFrame("Button", nil, parent)
	-- Twice the rounded radius, so the two corners always fit exactly.
	frame:SetSize(width, 2 * dp(20))
	fill(frame, role, dp(20))
	text(frame, "labelLarge", onRole, words):SetPoint("CENTER")

	local ripple = frame:CreateTexture(nil, "ARTWORK")
	ripple:SetTexture(Media.Circle)
	ripple:SetAlpha(0)
	local mask = frame:CreateMaskTexture()
	mask:SetAllPoints(frame)
	Media.Round(mask, dp(20))
	ripple:AddMaskTexture(mask)
	Theme.Bind(ripple, function(self)
		self:SetVertexColor(Theme.Color(onRole))
	end)

	local x, y, largest = 0, 0, 1
	local fade = Spring.New("effectsSlow", 0, function(value)
		ripple:SetAlpha(value)
	end)
	local grow = Spring.New("spatialSlow", 0, function(value)
		local size = max(1, largest * value)
		ripple:SetSize(size, size)
		ripple:SetPoint("CENTER", frame, "BOTTOMLEFT", x, y)
	end, 0.005)

	frame:SetScript("OnMouseDown", function(self)
		local scale = self:GetEffectiveScale()
		local cursorX, cursorY = GetCursorPosition()
		x, y = cursorX / scale - self:GetLeft(), cursorY / scale - self:GetBottom()
		largest = 2 * sqrt(self:GetWidth() ^ 2 + self:GetHeight() ^ 2)
		grow:Snap(0.1)
		grow:To(1)
		fade:Snap(0.3)
	end)
	frame:SetScript("OnMouseUp", function()
		fade:To(0)
	end)
	frame:SetScript("OnClick", onClick)
	return frame
end

local function switch(parent)
	local frame = CreateFrame("Button", nil, parent)
	frame:SetSize(dp(52), 2 * dp(16))
	fill(frame, "primary", dp(16))
	local handle = CreateFrame("Frame", nil, frame)
	handle:SetSize(dp(24), dp(24))
	local dot = handle:CreateTexture(nil, "ARTWORK")
	dot:SetAllPoints(handle)
	dot:SetTexture(Media.Circle)
	Theme.Bind(dot, function(self)
		self:SetVertexColor(Theme.Color("onPrimary"))
	end)
	local on = false
	local slide = Spring.New("spatialFast", 0, function(value)
		handle:SetPoint("LEFT", frame, "LEFT", dp(4) + dp(20) * value, 0)
	end)
	slide:Snap(0)
	frame:SetScript("OnClick", function()
		on = not on
		slide:To(on and 1 or 0)
	end)
	return frame
end

local function build()
	local frame = CreateFrame("Frame", "TonalUIDrawTest", T.Size.Root)
	frame:SetSize(dp(720), dp(600))
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	UISpecialFrames[#UISpecialFrames + 1] = "TonalUIDrawTest"
	fill(frame, "surfaceContainer", dp(28))

	local y = -dp(20)
	local function row(height)
		local at = y
		y = y - height
		return at
	end

	text(frame, "headlineSmall", "onSurface", "TonalUI drawing test"):SetPoint("TOPLEFT", dp(24), row(dp(34)))
	local facts = text(frame, "bodySmall", "onSurfaceVariant", "")
	facts:SetPoint("TOPLEFT", dp(24), row(dp(32)))
	frame:SetScript("OnShow", function()
		local height, factor = T.Size.Screen()
		facts:SetText(format("Screen height %d pixels   1 dp = %.2f pixels   game UI scale %.3f", height, factor, UIParent:GetEffectiveScale()))
	end)

	text(frame, "titleSmall", "primary", "1. Press these near their corners"):SetPoint("TOPLEFT", dp(24), row(dp(28)))
	local at = row(dp(60))
	button(frame, dp(80), "Short", "primary", "onPrimary"):SetPoint("TOPLEFT", dp(24), at)
	button(frame, dp(180), "Medium width", "secondaryContainer", "onSecondaryContainer"):SetPoint("TOPLEFT", dp(116), at)
	button(frame, dp(376), "A much wider button, to see the mask stretch", "tertiaryContainer", "onTertiaryContainer"):SetPoint("TOPLEFT", dp(308), at)

	text(frame, "titleSmall", "primary", "2. Corners and outlines: 4, 8, 12, 16, 20, 28, 32, 48"):SetPoint("TOPLEFT", dp(24), row(dp(28)))
	at = row(dp(120))
	local x = dp(24)
	for _, radius in ipairs({ 4, 8, 12, 16, 20, 28, 32, 48 }) do
		local box = CreateFrame("Frame", nil, frame)
		local size = max(dp(48), 2 * dp(radius))
		box:SetSize(size, size)
		box:SetPoint("TOPLEFT", x, at)
		x = x + size + dp(12)
		fill(box, "surfaceContainerHighest", dp(radius))
		local ring = box:CreateTexture(nil, "BORDER")
		ring:SetAllPoints(box)
		Media.Ring(ring, dp(radius), dp(1))
		Theme.Bind(ring, function(self)
			self:SetVertexColor(Theme.Color("outline"))
		end)
	end

	text(frame, "titleSmall", "primary", "3. Text and icons"):SetPoint("TOPLEFT", dp(24), row(dp(28)))
	at = row(dp(40))
	x = dp(24)
	for _, sample in ipairs({ { "headlineSmall", 150 }, { "titleMedium", 120 }, { "bodyLarge", 110 }, { "bodyMedium", 110 }, { "labelSmall", 90 } }) do
		text(frame, sample[1], "onSurface", sample[1]):SetPoint("TOPLEFT", x, at)
		x = x + dp(sample[2])
	end
	at = row(dp(52))
	x = dp(24)
	for _, name in ipairs({ "settings", "palette", "person", "search", "info", "check", "close", "notifications" }) do
		icon(frame, name, 24, false, "onSurfaceVariant"):SetPoint("TOPLEFT", x, at)
		icon(frame, name, 24, true, "primary"):SetPoint("TOPLEFT", x + dp(28), at)
		x = x + dp(76)
	end

	text(frame, "titleSmall", "primary", "4. Click the switch a few times, also quickly"):SetPoint("TOPLEFT", dp(24), row(dp(28)))
	switch(frame):SetPoint("TOPLEFT", dp(24), row(dp(56)))

	text(frame, "titleSmall", "primary", "5. Change the theme"):SetPoint("TOPLEFT", dp(24), row(dp(28)))
	at = row(dp(48))
	button(frame, dp(150), "Dark or light", "primary", "onPrimary", function()
		T.Settings.Set("theme.dark", not T.Settings.Get("theme.dark"))
	end):SetPoint("TOPLEFT", dp(24), at)
	x = dp(186)
	for _, choice in ipairs({ { "My class" }, { "Orange", "#FF7C0A" }, { "White", "#FFFFFF" }, { "Blue", "#0070DD" } }) do
		button(frame, dp(110), choice[1], "secondaryContainer", "onSecondaryContainer", function()
			if choice[2] then
				T.Settings.Set("theme.color", choice[2])
			end
			T.Settings.Set("theme.seed", choice[2] and "custom" or "class")
		end):SetPoint("TOPLEFT", x, at)
		x = x + dp(118)
	end
	frame:Hide()
	return frame
end

function T.ToggleDrawTest()
	page = page or build()
	page:SetShown(not page:IsShown())
end
