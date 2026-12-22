--[[-----------------------------------------------------------------------------
	A card below an item of the status bar with the people that are online. It stays while the
	pointer is on the item or on the card. A click whispers, a right click invites.
	After Material's rich tooltip (RichTooltipTokens.kt: 320 wide, radius 12, level 2). The rows are
	32 high instead of a list's 56, so that a guild fits on the screen.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Shell, Controls, People, dp = T.L, T.HUD, T.Shell, T.Controls, T.People, T.dp
local ipairs, floor, min, max, ceil = ipairs, math.floor, math.min, math.max, math.ceil
local C_Timer = C_Timer

-- In dp. MOST: rows before the list scrolls. ALL: people it shows at most.
local WIDTH, PAD, INSET, ROW, HEAD, GAP, RADIUS, MOST, ALL = 320, 8, 8, 32, 28, 4, 12, 12, 100
-- Seconds: how often the card looks where the pointer is, and how many looks until it reads again.
local LOOK, AGAIN = 0.2, 15

local PeopleCard = {}
Shell.PeopleCard = PeopleCard

local card, owner, fill, ticker, looks
local rows, heads = {}, {}

-- The game's colors of the classes: they are data of the game, not of our theme.
local function painted(name, class)
	local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if not color or issecretvalue(color.r) then
		return name
	end
	return ("|cff%02x%02x%02x%s|r"):format(floor(color.r * 255 + 0.5), floor(color.g * 255 + 0.5), floor(color.b * 255 + 0.5), name)
end

local GRAY = "|cff999999"

-- Name, level in gray, and a note when someone is away or busy.
local function words(person)
	local text = painted(person.name, person.class)
	if person.level and person.level > 0 then
		text = text .. " " .. GRAY .. person.level .. "|r"
	end
	local state = person.busy and L["Busy"] or person.away and L["Away"]
	return state and text .. " " .. GRAY .. state .. "|r" or text
end

local function close()
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	owner, fill = nil, nil
	if card then
		card:Hide()
	end
end

local function onClick(row, mouse)
	local person = row.person
	if mouse == "RightButton" then
		if People.CanInvite(person) then
			close()
			People.Invite(person)
		end
	else
		close()
		People.Whisper(person)
	end
end

local function newRow()
	local row = CreateFrame("Button", nil, card.list.content)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.name = Controls.Label(row, "bodyMedium", "onNight")
	row.name:SetWordWrap(false)
	row.place = Controls.Label(row, "bodySmall", "onNightVariant")
	row.place:SetWordWrap(false)
	row.place:SetJustifyH("RIGHT")
	Controls.Interactive(row, 8, "onNight")
	row:SetScript("OnClick", onClick)
	return row
end

local function placeRow(row, person, y, width)
	row.person = person
	row:SetSize(width, T.dpEven(ROW))
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", 0, -y)
	row.name:SetText(words(person))
	row.place:SetText(person.zone or person.account or "")
	-- The place gets what the name leaves, and at least a third.
	local room = width - 2 * dp(INSET) - dp(8)
	-- Without a width of its own the text says how wide it is, also a Battle.net name, which the
	-- game does not measure (FriendsListTemplates.lua).
	row.name:SetWidth(0)
	local name = min(ceil(row.name:GetWidth()) + 1, floor(room * 2 / 3))
	row.name:SetWidth(name)
	row.name:SetPoint("LEFT", dp(INSET), 0)
	row.place:SetWidth(room - name)
	row.place:SetPoint("RIGHT", -dp(INSET), 0)
	row:Show()
end

local function build()
	card = CreateFrame("Frame", "TonalUIPeople", HUD.Root)
	card:SetFrameStrata("DIALOG")
	card:SetClampedToScreen(true)
	card:EnableMouse(true)
	Controls.Shape(card, "night", RADIUS)
	Controls.Elevate(card, 2, RADIUS)
	card.title = Controls.Label(card, "titleSmall", "onNight")
	card.title:SetWordWrap(false)
	card.count = Controls.Label(card, "titleSmall", "onNight")
	card.note = Controls.Label(card, "bodySmall", "onNightVariant")
	card.hint = Controls.Label(card, "bodySmall", "onNightVariant")
	card.list = Controls.Scroll(card)
	card:SetScript("OnHide", close)
	card:Hide()
end

local function arrange()
	local data = fill()
	local pad, inset, width = dp(PAD), dp(INSET), dp(WIDTH)
	local left, wide = pad + inset, width - 2 * (pad + inset)
	card.title:SetText(data.title)
	card.count:SetText(data.count)
	card.count:ClearAllPoints()
	card.count:SetPoint("TOPRIGHT", -left, -dp(12))
	card.title:ClearAllPoints()
	card.title:SetPoint("TOPLEFT", left, -dp(12))
	card.title:SetWidth(wide - ceil(card.count:GetStringWidth()) - dp(8))
	local y = dp(12) + ceil(card.title:GetStringHeight())
	card.note:SetShown(data.note ~= nil)
	if data.note then
		card.note:SetWidth(wide)
		card.note:SetText(data.note)
		card.note:ClearAllPoints()
		card.note:SetPoint("TOPLEFT", left, -y - dp(4))
		y = y + dp(4) + ceil(card.note:GetStringHeight())
	end
	y = y + dp(8)

	local most, used, count, n = MOST * T.dpEven(ROW), 0, 0, 0
	for _, group in ipairs(data.groups) do
		count = count + #group
		used = used + (group.title and #group > 0 and dp(HEAD) or 0) + #group * T.dpEven(ROW)
	end
	-- A long list leaves room for its bar at the right edge.
	local bar = used > most and dp(4) or 0
	local inner = width - 2 * pad - bar
	-- The number stands above the places.
	card.count:SetPoint("TOPRIGHT", -left - bar, -dp(12))
	used = 0
	for i = 1, #heads do
		heads[i]:Hide()
	end
	for i, group in ipairs(data.groups) do
		if group.title and #group > 0 then
			local head = heads[i] or Controls.Label(card.list.content, "labelMedium", "onNightVariant")
			heads[i] = head
			head:SetText(group.title)
			head:ClearAllPoints()
			head:SetPoint("LEFT", card.list.content, "TOPLEFT", inset, -used - dp(HEAD) / 2)
			head:Show()
			used = used + dp(HEAD)
		end
		for _, person in ipairs(group) do
			if n == ALL then
				break
			end
			n = n + 1
			rows[n] = rows[n] or newRow()
			placeRow(rows[n], person, used, inner)
			used = used + T.dpEven(ROW)
		end
	end
	for i = n + 1, #rows do
		rows[i]:Hide()
	end
	local high = min(used, most)
	card.list:ClearAllPoints()
	card.list:SetPoint("TOPLEFT", pad, -y)
	card.list:SetSize(inner, max(1, high))
	card.list:SetContent(inner, max(1, used))
	y = y + high + dp(4)

	local hint = n > 0 and L["Click to whisper, right-click to invite"] or L["No one is online"]
	card.hint:SetText(count > n and L["and %s more"]:format(count - n) .. "\n" .. hint or hint)
	card.hint:SetWidth(wide)
	card.hint:ClearAllPoints()
	card.hint:SetPoint("TOPLEFT", left, -y)
	card:SetSize(width, y + ceil(card.hint:GetStringHeight()) + dp(12))
end

local function look()
	if not owner:IsVisible() then
		return close()
	end
	-- The gap between the two belongs to both.
	local gap = dp(GAP)
	if card:IsMouseOver(gap, -gap, 0, 0) then
		-- Nothing moves under the pointer, or a click would reach someone else.
		return
	elseif not owner:IsMouseOver(gap, -gap, 0, 0) then
		return close()
	end
	looks = looks + 1
	if looks % AGAIN == 0 then
		arrange()
	end
end

-- read() returns title, count, note and groups: lists of people, each with a title or none.
function PeopleCard.Open(button, read)
	if not card then
		build()
	end
	if owner == button and card:IsShown() then
		return
	end
	owner, fill, looks = button, read, 0
	arrange()
	card.list:ScrollTo(0, true)
	card:ClearAllPoints()
	local low = button:GetBottom() < HUD.Root:GetHeight() / 2
	local side = button:GetLeft() > HUD.Root:GetWidth() / 2 and "RIGHT" or "LEFT"
	card:SetPoint((low and "BOTTOM" or "TOP") .. side, button, (low and "TOP" or "BOTTOM") .. side, 0, low and dp(GAP) or -dp(GAP))
	card:Show()
	if not ticker then
		ticker = C_Timer.NewTicker(LOOK, look)
	end
end
