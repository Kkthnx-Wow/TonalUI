-- Opens the windows of Windows/Vault.lua with something in them, for window=name in render.lua.
return function(open, client)
	local HOLIDAY, GUILD = { 1, 0.82, 0 }, { 0.25, 1, 0.25 }
	local EVENT = { "Raid night", GUILD }
	local MONTH = { first = 2, count = 30, today = 18, selected = 19, art = { [18] = "Icon1", [21] = "Icon4", [22] = "Icon4", [23] = "Icon4" },
		events = { [3] = { EVENT }, [18] = { { "Midsummer begins", HOLIDAY } }, [19] = { EVENT, { "Onyxia's Lair resets", HOLIDAY } }, [21] = { EVENT }, [25] = { EVENT, EVENT, EVENT, EVENT, EVENT } } }
	for name, mode in pairs({ guildbank = "bank", guildbanklog = "log", guildbankinfo = "tabinfo", guildbankbuy = "buy" }) do
		open[name] = function() client:guildBank(mode) end
	end
	function open.calendar() client:calendar(MONTH) end
	for name, window in pairs({ calendarholiday = "CalendarViewHolidayFrame", calendarraid = "CalendarViewRaidFrame", calendarevent = "CalendarViewEventFrame", calendarcreate = "CalendarCreateEventFrame",
		calendarmass = "CalendarMassInviteFrame", calendarpicker = "CalendarEventPickerFrame", calendardungeon = "CalendarTexturePickerFrame" }) do
		open[name] = function() client:calendar(MONTH); client:calendarWindow(window) end
	end
	function open.channels() client:channels(); client:newChannel() end
	for name, page in pairs({ ranks = "orderFrame", rankrights = "rankPermFrame", rankbank = "bankTabFrame", rankdiscord = "discordFrame" }) do
		open[name] = function() client:ranks(page) end
	end
end
