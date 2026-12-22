--[[-----------------------------------------------------------------------------
	The class of a player as an icon: a badge at the portrait, or in its place, on dark
	ground in both themes because the pictures are made for that. Creatures have none, and
	neither has a player whose class the game hides.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Values, Controls, Media, Size, dp = T.HUD, T.Values, T.Controls, T.Media, T.Size, T.dp
local Get = T.Settings.Get

-- In dp, and how much of its disc the picture fills: the longest tips reach to 1.4 of half its size.
local BADGE, FILL, FACE_FILL = 26, 0.66, 0.64

local function mode(self)
	return Get(self.grouped and "group.class" or "frame.class")
end

local function setPicture(glyph, class, size)
	glyph:SetSize(size, size)
	Media.Class(glyph, class, size, Get("class.style"))
end

local function arrangeBadge(badge)
	local size = T.dpEven(BADGE)
	badge:SetSize(size, size)
	badge:SetPoint("CENTER", badge.ring, "BOTTOMLEFT", dp(5), dp(5))
	badge.ground:Across(size - 2 * dp(1))
	Media.Disc(badge.edge, size)
end

-- The edge of the badge has the color of the portrait's ring.
function HUD.PaintClass(self, r, g, b)
	self.classBadge.edge:SetVertexColor(r, g, b)
end

-- Also after the card was laid out anew, which shows the portrait again.
function HUD.UpdateClass(self)
	local how = Get(self.grouped and "group.portrait" or "frame.portrait") and mode(self) or "none"
	local class = how ~= "none" and self.unit and UnitExists(self.unit) and Values.Class(self.unit)
	local face = class and how == "face" or false
	local badge = class and how == "badge" or false
	self.classDisc:SetShown(face)
	self.classFace:SetShown(face)
	self.classBadge:SetShown(badge)
	if face then
		setPicture(self.classFace, class, 2 * math.floor(self.ring:GetWidth() * FACE_FILL / 2))
	elseif badge then
		setPicture(self.classBadge.glyph, class, T.dpEven(BADGE * FILL))
	end
end

-- The card needs its ring and portrait first.
function HUD.ClassIcon(self)
	self.classDisc = Controls.Circle(self, "night", "ARTWORK", 3)
	self.classDisc:SetAllPoints(self.Portrait)
	self.classDisc:Hide()
	self.classFace = self:CreateTexture(nil, "ARTWORK", nil, 4)
	self.classFace:SetPoint("CENTER", self.ring, "CENTER", 0, 0)
	self.classFace:Hide()

	local badge = CreateFrame("Frame", nil, self)
	badge.ring = self.ring
	badge.edge = badge:CreateTexture(nil, "ARTWORK", nil, 1)
	badge.edge:SetTexture(Media.Circle)
	badge.edge:SetAllPoints(badge)
	-- Lighter than the card, because some of the pictures are dark themselves.
	badge.ground = Controls.Circle(badge, "nightLine", "ARTWORK", 2)
	badge.ground:SetPoint("CENTER")
	badge.glyph = badge:CreateTexture(nil, "OVERLAY")
	badge.glyph:SetPoint("CENTER")
	badge:Hide()
	self.classBadge = badge
	Size.Bind(badge, arrangeBadge)
end
