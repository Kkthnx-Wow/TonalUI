--[[-----------------------------------------------------------------------------
	The typing field: the game's own, on a pill above the card. Its border has the color of the
	channel, and at the right it counts what still fits.
-----------------------------------------------------------------------------]]

local _, T = ...

local Chat, Bars, Controls, Media, HUD, dp, dpEven = T.Chat, T.Bars, T.Controls, T.Media, T.HUD, T.dp, T.dpEven
local hooksecurefunc, issecretvalue = hooksecurefunc, issecretvalue
local max = math.max

-- In dp. FEW is how many characters are left when the count turns red.
local HIGH, GAP, LINE, SIDE, FEW = 36, 8, 2, 48, 20

-- Typing field -> our parts under and on it.
local looks = {}

local function count(box)
	local look, words = looks[box], box:GetDisplayText()
	if issecretvalue(words) then
		look.count:SetText("")
		return
	end
	-- Nothing to count yet.
	if words == "" then
		look.count:SetText("")
		return
	end
	local left = max(0, box:GetVisibleTextByteLimit() - #words)
	look.count:SetText(left)
	Controls.Paint(look.count, left < FEW and "nightDanger" or "onNightVariant")
end

-- The game has just set the color of the channel, and how far the text stays from the edge.
local function recolor(box)
	local look = looks[box]
	look.ring:SetVertexColor(box.focusLeft:GetVertexColor())
	local left, _, top, bottom = box:GetTextInsets()
	box:SetTextInsets(left, dp(SIDE) / Bars.Scaled(box), top, bottom)
	count(box)
end

local function setFonts(box)
	local scale = Bars.Scaled(box)
	Media.Text(box, "bodyMedium", nil, scale)
	Media.Text(box.header, "labelLarge", nil, scale)
	if box.headerSuffix then
		Media.Text(box.headerSuffix, "labelLarge", nil, scale)
	end
end

-- How far the field reaches from the card, in pixels.
function Chat.InputReach()
	return dp(GAP) + dpEven(HIGH)
end

-- Above the card, or below it where the card reaches the top of the screen.
function Chat.PlaceInput(frame)
	local box, card = frame.editBox, Chat.Card(frame)
	if not looks[box] or not card then
		return
	end
	local scale, gap = Bars.Scaled(box), dp(GAP)
	local top = card:GetTop()
	local above = not top or top * Bars.Scaled(card) + gap + dpEven(HIGH) <= HUD.Root:GetHeight()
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
	local function show(over)
		local focus = box:HasFocus()
		local seen = focus or over == true
		ring:SetShown(focus)
		under:SetShown(seen)
		if focus or (box:IsShown() and box.header:IsShown()) then
			box:SetAlpha(seen and 1 or 0)
		end
	end
	show()
	box:HookScript("OnEditFocusGained", show)
	box:HookScript("OnEditFocusLost", show)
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
		if box:GetAlpha() == 0 then
			show(true)
		end
	end)
end
