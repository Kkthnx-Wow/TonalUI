--[[-----------------------------------------------------------------------------
	A card below an item of the status bar with the people that are online. It stays while the
	pointer is on the item or on the card. A click whispers, a right click invites.
	Who plays this game has a second line: whose character it is, the rank in the guild and the note.
	After Material's rich tooltip (RichTooltipTokens.kt: radius 12, level 2), but 360 wide instead of 320 for the
	icons. The rows are 32 and 44 high instead of a list's 56 and 72, so that a guild fits on the screen.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Shell, Controls, Media, People, dp = T.L, T.HUD, T.Shell, T.Controls, T.Media, T.People, T.dp
local ipairs, floor, min, max, ceil = ipairs, math.floor, math.min, math.max, math.ceil
local C_Timer = C_Timer

-- In dp. ROW, TALL: with one line and with two. MOST: how high the list gets before it scrolls. ALL: people it
-- shows at most.
local WIDTH, PAD, INSET, ROW, TALL, HEAD, GAP, RADIUS, MOST, ALL = 360, 8, 8, 32, 44, 28, 4, 12, 396, 100
-- In dp. FACE: the icon of the class or of the game. SIGN: the star. EMBLEM: the faction, larger because it has more in it.
local FACE, SIGN, EMBLEM, BESIDE = 24, 18, 20, 8
-- Seconds: how often the card looks where the pointer is, and how many looks until it reads again. Reading a
-- large guild takes a while, so not more often than every 10 seconds. SOON: the first time, because what the game
-- was asked for when the card opened comes a little later.
local LOOK, SOON, AGAIN = 0.2, 15, 50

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

-- The game also knows "Neutral", which has no emblem.
local function drawFaction(picture, faction, size)
	local known = faction == "Alliance" or faction == "Horde"
	picture:SetShown(known)
	if known then
		picture:SetSize(size, size)
		Media.Faction(picture, faction, size)
	end
	return known
end

-- Whose character it is, the rank, and the note. nil for someone with one line.
local function details(person)
	if not person.here then
		return nil
	end
	local parts = {}
	parts[1] = person.account
	parts[#parts + 1] = person.rankName
	parts[#parts + 1] = person.note
	if person.grouped then
		table.insert(parts, 1, L["In your group"])
	end
	return (#parts > 0 or person.faction) and table.concat(parts, " \194\183 ") or nil
end

local function highOf(person)
	return T.dpEven(person.more and TALL or ROW)
end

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
	row.more = Controls.Label(row, "bodySmall", "onNightVariant")
	row.more:SetWordWrap(false)
	row.more:SetJustifyH("LEFT")
	row.class, row.faction = row:CreateTexture(nil, "ARTWORK"), row:CreateTexture(nil, "ARTWORK")
	row.face = Controls.Glyph(row, "person", 20, "onNightVariant")
	row.star = Controls.Glyph(row, "star", SIGN, "nightPrimary", true)
	Controls.Interactive(row, 8, "onNight")
	Controls.Tip(row)
	row:SetScript("OnClick", onClick)
	return row
end

-- The icon of the class. Without one: a friend in another game, in the Battle.net app, or someone whose class the
-- game does not say.
local function drawFace(row, person)
	local size = T.dpEven(FACE)
	row.class:SetShown(person.class ~= nil)
	row.face:SetShown(not person.class)
	if person.class then
		row.class:SetSize(size, size)
		row.class:SetPoint("LEFT", dp(INSET), 0)
		Media.Class(row.class, person.class, size)
	else
		Controls.SetIcon(row.face, person.here and "person" or person.playing and "sports_esports" or "chat")
		row.face:SetPoint("CENTER", row, "LEFT", dp(INSET) + size / 2, 0)
	end
end

local function placeRow(row, person, y, width)
	local high = highOf(person)
	-- The first line stands above the middle when there is a second.
	local first = person.more and dp(9) or 0
	local start, sign, emblem = dp(INSET) + T.dpEven(FACE) + dp(BESIDE), T.dpEven(SIGN), T.dpEven(EMBLEM)
	row.person = person
	drawFace(row, person)
	row:SetSize(width, high)
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", 0, -y)
	row.name:SetText(words(person))
	row.place:SetText(person.zone or "")
	-- Whoever is near stands out.
	local near = GetRealZoneText()
	Controls.Paint(row.place, person.here and not issecretvalue(near) and near ~= "" and person.zone == near and "nightPrimary" or "onNightVariant")
	-- The place gets what the name leaves. A long one gets a third, a short one what it needs.
	local star = person.favorite and sign + dp(4) or 0
	local room = width - start - dp(INSET) - dp(BESIDE) - star
	-- Without a width of its own the text says how wide it is, also a Battle.net name, which the
	-- game does not measure (FriendsListTemplates.lua).
	row.name:SetWidth(0)
	row.place:SetWidth(0)
	local name = min(ceil(row.name:GetWidth()) + 1, room - min(ceil(row.place:GetStringWidth()) + 1, floor(room / 3)))
	row.name:SetWidth(name)
	row.name:SetPoint("LEFT", start, first)
	row.star:SetShown(star > 0)
	row.star:SetPoint("LEFT", row, "LEFT", start + name + dp(4), first)
	row.place:SetWidth(room - name)
	row.place:SetPoint("RIGHT", -dp(INSET), first)
	local shown = drawFaction(row.faction, person.more and person.faction, emblem)
	row.faction:SetPoint("RIGHT", -dp(INSET), -dp(9))
	row.more:SetShown(person.more ~= nil)
	row.more:SetText(person.more or "")
	local space = width - start - dp(INSET) - (shown and emblem + dp(BESIDE) or 0)
	row.more:SetWidth(space)
	-- A note that is cut off shows whole under the pointer.
	row.tip = person.more and row.more:GetUnboundedStringWidth() > space and person.more or nil
	row.more:SetPoint("LEFT", start, -dp(9))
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
	card.faction = card:CreateTexture(nil, "ARTWORK")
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
	local sign = drawFaction(card.faction, data.faction, T.dpEven(20)) and T.dpEven(20) or 0
	card.faction:SetPoint("LEFT", card, "TOPLEFT", left, -dp(12) - ceil(card.count:GetStringHeight()) / 2)
	sign = sign > 0 and sign + dp(BESIDE) or 0
	card.title:ClearAllPoints()
	card.title:SetPoint("TOPLEFT", left + sign, -dp(12))
	card.title:SetWidth(wide - sign - ceil(card.count:GetStringWidth()) - dp(8))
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

	local most, used, count, n = dp(MOST), 0, 0, 0
	for _, group in ipairs(data.groups) do
		count = count + #group
		used = used + (group.title and #group > 0 and dp(HEAD) or 0)
		for _, person in ipairs(group) do
			person.more = details(person)
			used = used + highOf(person)
		end
	end
	-- A long list leaves room for its bar at the right edge.
	local bar = used > most and dp(4) or 0
	local inner = width - 2 * pad - bar
	-- The number stands above the places.
	card.count:SetPoint("TOPRIGHT", -left - bar, -dp(12))
	used = 0
	-- The list ends below a whole row.
	local whole = 0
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
			used = used + highOf(person)
			whole = used <= most and used or whole
		end
	end
	for i = n + 1, #rows do
		rows[i]:Hide()
	end
	local high = used > most and whole or used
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
		-- Nothing moves under the pointer, or a click would reach someone else. An empty card can fill:
		-- the first time the game sends the members of a guild a little later.
		if rows[1] and rows[1]:IsShown() then
			return
		end
	elseif not owner:IsMouseOver(gap, -gap, 0, 0) then
		return close()
	end
	looks = looks + 1
	if looks == SOON or looks % AGAIN == 0 then
		arrange()
	end
end

-- read() returns title, count, note, faction and groups: lists of people, each with a title or none.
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
