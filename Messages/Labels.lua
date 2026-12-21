local _, T = ...
local M = T.Messages
local L = T.L
local Lb = {}
M.Labels = Lb

local function noon(t)
	local d = date("*t", t)
	return time({ year = d.year, month = d.month, day = d.day, hour = 12 })
end

-- Counted from noon to noon, so a day of 23 or 25 hours is still one day.
local function daysAgo(t, now)
	return math.floor((noon(now) - noon(t)) / 86400 + 0.5)
end

local function shortDate(t)
	return FormatShortDate(tonumber(date("%d", t)), tonumber(date("%m", t)), tonumber(date("%y", t)))
end

function Lb.Clock(t)
	return GameTime_GetFormattedTime(tonumber(date("%H", t)), tonumber(date("%M", t)), true)
end

-- For the lines between days in a chat.
function Lb.Day(t, now)
	local days = daysAgo(t, now)
	return days == 0 and L["Today"] or days == 1 and L["Yesterday"] or shortDate(t)
end

-- For the list. A week ago has today's weekday again, so it gets its date.
function Lb.Short(t, now)
	local days = daysAgo(t, now)
	if days == 0 then
		return Lb.Clock(t)
	elseif days == 1 then
		return L["Yesterday"]
	elseif days > 1 and days < 7 then
		return CALENDAR_WEEKDAY_NAMES[tonumber(date("%w", t)) + 1]
	end
	return shortDate(t)
end

function Lb.UntilMidnight(now)
	local d = date("*t", now)
	return time({ year = d.year, month = d.month, day = d.day + 1, hour = 0 }) - now
end

-- One line about a person from Contacts:Person, or nil when the game says nothing.
function Lb.About(person)
	if not person.known then
		return nil
	end
	local level, class = person.level, person.className
	local who = level and class and L["Level %d %s"]:format(level, class) or level and L["Level %d"]:format(level) or class
	local where
	if person.online == false then
		where = L["Offline"]
	elseif person.online then
		where = person.status == "away" and L["Away"] or person.status == "busy" and L["Busy"] or person.area or L["Online"]
	end
	return who and where and L["%s, %s"]:format(who, where) or who or where
end

local LETTER = "^[%z\1-\127\194-\244][\128-\191]*"

-- The first letters of the first two words, or nil.
function Lb.Initials(name)
	if type(name) ~= "string" or issecretvalue(name) or name:find("|", 1, true) then
		return nil
	end
	local first, second = name:match("^%s*(%S+)%s*(%S*)")
	if not first then
		return nil
	end
	return ((first:match(LETTER) or "") .. (second:match(LETTER) or "")):upper()
end
