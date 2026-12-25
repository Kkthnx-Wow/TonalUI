--[[-----------------------------------------------------------------------------
	The typing field: the game's own, on a pill above the card. Its border has the color of the
	channel, and at the right it counts what still fits. With a controller it is below the card,
	because the game hangs its bar with hints on the lower edge of the field.
-----------------------------------------------------------------------------]]

local _, T = ...

local Chat, Bars, Controls, Media, HUD, dp, dpEven = T.Chat, T.Bars, T.Controls, T.Media, T.HUD, T.dp, T.dpEven
local hooksecurefunc, issecretvalue = hooksecurefunc, issecretvalue
local ceil, max = math.ceil, math.max

-- In dp. FEW is how many characters are left when the count turns red.
local HIGH, GAP, LINE, SIDE, FEW = 36, 8, 2, 48, 20
-- How high the game's bar with hints is, in its units: signs of 24 with 10 above and below them
-- (InputLegendPromptGroup.lua:304).
local BAR = 44

-- Typing field -> our parts under and on it.
local looks = {}

local function count(box)
	local look, words = looks[box], box:GetDisplayText()
	local most = box:GetVisibleTextByteLimit()
	-- Nothing to count, no room for the number, or the game keeps it to itself.
	if look.crowded or issecretvalue(words) or issecretvalue(most) or not words or words == "" then
		look.count:SetText("")
		return
	end
	local left = max(0, most - #words)
	look.count:SetText(left)
	Controls.Paint(look.count, left < FEW and "nightDanger" or "onNightVariant")
end

-- The game has just set the color of the channel, and how far the text stays from the edge.
local function recolor(box)
	local look = looks[box]
	look.ring:SetVertexColor(box.focusLeft:GetVertexColor())
	local left, _, top, bottom = box:GetTextInsets()
	-- A header with a hidden name is of a hidden width, and the words begin after it. An addon may not
	-- hand that back, so the words keep the game's edge and the count gives way.
	look.crowded = issecretvalue(left) or issecretvalue(top) or issecretvalue(bottom)
	if not look.crowded then
		box:SetTextInsets(left, dp(SIDE) / Bars.Scaled(box), top, bottom)
	end
	count(box)
end

-- False also when the game does not say.
local function isShown(region)
	local shown = region:IsShown()
	return not issecretvalue(shown) and shown
end

local function setFonts(box)
	local scale = Bars.Scaled(box)
	Media.Text(box, "bodyMedium", nil, scale)
	Media.Text(box.header, "labelLarge", nil, scale)
	if box.headerSuffix then
		Media.Text(box.headerSuffix, "labelLarge", nil, scale)
	end
end

-- How far the field reaches from the card, in pixels, with a controller also the hints below it.
-- above: only what is above the card.
function Chat.InputReach(above)
	local reach = dp(GAP) + dpEven(HIGH)
	if T.Pad.On() then
		return above and 0 or reach + ceil(BAR * Bars.Scaled(ChatFrame1))
	end
	return reach
end

local function isAbove(card)
	local scale = Bars.Scaled(card)
	if T.Pad.On() then
		local low = card:GetBottom()
		return low and low * scale < Chat.InputReach()
	end
	local top = card:GetTop()
	return not top or top * scale + Chat.InputReach() <= HUD.Root:GetHeight()
end

-- Above the card, or below it where the card reaches the top of the screen. With a controller the
-- other way around.
function Chat.PlaceInput(frame)
	local box, card = frame.editBox, Chat.Card(frame)
	if not looks[box] or not card then
		return
	end
	local scale, gap = Bars.Scaled(box), dp(GAP)
	local above = isAbove(card)
	-- The game's hints hang on the lower edge of the field, so above the card they need room too.
	if above and T.Pad.On() then
		gap = gap + ceil(BAR * scale)
	end
	local from, to, y = above and "BOTTOM" or "TOP", above and "TOP" or "BOTTOM", above and gap or -gap
	box:ClearAllPoints()
	box:SetPoint(from .. "LEFT", card, to .. "LEFT", 0, y / scale)
	box:SetPoint(from .. "RIGHT", card, to .. "RIGHT", 0, y / scale)
	box:SetHeight(dpEven(HIGH) / scale)
	setFonts(box)
end

function Chat.DressInput(frame)
	local box = frame.editBox
	HUD.Strip(box)
	local under = HUD.Layer(box)
	under:SetAllPoints(box)
	under:SetFrameLevel(max(0, box:GetFrameLevel() - 1))
	HUD.Backdrop(under, HIGH / 2, 2, "night")
	local ring = Controls.Outline(under, "nightPrimary", HIGH / 2, LINE)
	local over = HUD.Layer(box)
	over:SetAllPoints(box)
	over.count = Controls.Label(over, "labelMedium", "onNightVariant")
	over.fit = function(self)
		self.count:SetPoint("RIGHT", -dp(16), 0)
	end
	-- In the game's "IM style" the field stays, faded, after you are done. Then only the pointer
	-- on it brings back its ground, without the border.
	-- With words in it the game leaves it open when you click on the world. It fades out, and
	-- comes back with these words when you type again or point at it. Its header is only shown
	-- while the game takes it as open.
	-- HasFocus() can answer with a secret value (seen in the game 2026-12-24), so the two events tell.
	local focus = box:HasFocus()
	focus = not issecretvalue(focus) and focus
	local function show(over)
		local seen = focus or over == true
		ring:SetShown(focus)
		under:SetShown(seen)
		if focus or isShown(box) and isShown(box.header) then
			box:SetAlpha(seen and 1 or 0)
		end
	end
	show()
	box:HookScript("OnEditFocusGained", function()
		focus = true
		show()
	end)
	box:HookScript("OnEditFocusLost", function()
		focus = false
		show()
	end)
	box:HookScript("OnEnter", function()
		show(true)
	end)
	box:HookScript("OnLeave", show)
	looks[box] = { ring = ring, count = over.count }
	over:fit()
	hooksecurefunc(box, "UpdateHeader", recolor)
	box:HookScript("OnTextChanged", function()
		count(box)
		-- A link that was added after clicking away.
		local alpha = box:GetAlpha()
		if issecretvalue(alpha) or alpha == 0 then
			show(true)
		end
	end)
end
