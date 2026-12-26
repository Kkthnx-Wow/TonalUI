-- The guild bank, the calendar, the channels and the ranks of the guild in our look.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function glyph(frame) for _, part in ipairs(frame.children) do if part.kind == "FontString" and part.icon then return part end end end

local function same(role, T, part, what)
	local r, g, b = T.Theme.Color(role)
	near(part.painted[1], r, 0.01, what); near(part.painted[2], g, 0.01, what); near(part.painted[3], b, 0.01, what)
end

local EVENT = { "Raid night", { 0.25, 1, 0.25 } }
local JUNE = { first = 2, count = 30, today = 18, selected = 19, events = { [3] = { EVENT } }, art = { [18] = "Icon1" } }
local JULY = { first = 4, count = 31, today = nil, selected = nil, events = {}, art = {} }

test("the channels are dressed at login, before the game has made their rows", function()
	local client, _, env = start()
	equal(env.ChannelFrame.ChannelList.buttons, nil)
	equal(env.ChannelFrame.ChannelList:GetHeight(), 0)
	equal(env.ChannelFrame.NineSlice.alpha, 0)
	equal(glyph(env.ChannelFrame.CloseButton).icon, "close")
	noErrors(client)
end)

test("the chosen channel has a pill, and a refresh makes nothing new", function()
	local client, T = start()
	local list = client:channels(2).ChannelList
	local rows = list.buttons
	local function pill(row) for _, part in ipairs(row.children) do if part.kind == "Texture" and part.painted and part:IsShown() then local r = T.Theme.Color("nightContainer"); if math.abs(part.painted[1] - r) < 0.01 then return true end end end return false end
	equal(pill(rows[2]), true); equal(pill(rows[3]), false)
	equal(glyph(rows[1]).icon, "keyboard_arrow_up"); equal(glyph(rows[5]).icon, "keyboard_arrow_down")
	local parts = #rows[2].children
	list:SetSelectedChannel(rows[3])
	equal(pill(rows[2]), false); equal(pill(rows[3]), true)
	list:Update()
	equal(#rows[2].children, parts)
	noErrors(client)
end)

-- The heading of a community has its name, which is hidden in a dungeon.
test("a heading of channels with a hidden name stays as it is, and the ones below get our look", function()
	local client = start()
	local list = client:channels(2).ChannelList
	local rows = list.buttons
	local name = Fake.hide("|cffffd100Community|r")
	rows[1].Text.GetText = function() return name end
	local set = 0
	rows[1].Text.SetText = function() set = set + 1 end
	list:Update()
	equal(set, 1, "only the game writes the hidden name")
	equal(glyph(rows[1]).icon, "keyboard_arrow_up"); equal(glyph(rows[5]).icon, "keyboard_arrow_down")
	equal(rows[5].Text.text, "Custom")
	noErrors(client)
end)

test("the window for a new channel is a card with its buttons inside", function()
	local client = start()
	local popup = client:newChannel()
	equal(glyph(popup.CloseButton).icon, "close")
	equal(popup.OKButton:GetLeft() >= popup:GetLeft() + 8, true)
	equal(popup.CancelButton:GetRight() <= popup:GetRight() - 8, true)
	noErrors(client)
end)

test("the guild bank opens on every page", function()
	local client = start()
	for _, mode in ipairs({ "bank", "log", "tabinfo", "buy" }) do client:guildBank(mode); noErrors(client) end
	local w = client:guildBank("bank")
	equal(w.RedMarbleBG.alpha, 0); equal(w.Portrait.alpha, 1); equal(w.Columns[1].Background.alpha, 0)
	equal(w.Emblem.Left.alpha, 0)
	equal(w.Emblem.BackgroundUL:GetWidth(), 20)
	equal(w.TitleText:GetLeft() >= w.Emblem.BackgroundUR:GetRight(), true)
	local parts = #w.Columns[1].Buttons[1].children
	w:Update()
	equal(#w.Columns[1].Buttons[1].children, parts)
end)

test("the rail beside the guild bank is as long as the tabs of the guild", function()
	local client = start()
	local w = client:guildBank("bank", 2)
	local function rail() for _, f in ipairs(w.children) do if f.isFrame and f.points.TOP and f.points.TOP.rel == w.BankTabs[1] then return f end end end
	near(rail():GetBottom(), w.BankTabs[2]:GetBottom(), 0.1)
	client:guildBank("bank", 5)
	near(rail():GetBottom(), w.BankTabs[5]:GetBottom(), 0.1)
	client:guildBank("bank", 0)
	equal(rail():IsShown(), false)
	noErrors(client)
end)

test("the calendar marks today and the chosen day, also in another month", function()
	local client, T, env = start()
	client:calendar(JUNE)
	local chosen, other = env.CalendarDayButton20DateFrameDate, env.CalendarDayButton21DateFrameDate
	same("night", T, chosen, "chosen"); same("onNight", T, other, "other")
	same("onNight", T, env.CalendarWeekday6Name, "its weekday"); same("onNightVariant", T, env.CalendarWeekday5Name, "another weekday")
	local parts = #env.CalendarDayButton20.children
	env.CalendarFrame_SetSelectedDay(env.CalendarDayButton21)
	same("onNight", T, chosen, "before"); same("night", T, other, "after")
	client:calendar(JULY)
	same("onNight", T, other, "month without a chosen day"); same("onNightVariant", T, env.CalendarWeekday7Name, "no weekday")
	client:calendar(JUNE)
	same("night", T, chosen, "chosen again")
	equal(#env.CalendarDayButton20.children, parts)
	noErrors(client)
end)

test("the picture of a holiday stays in its day, the papers go", function()
	local client, _, env = start()
	client:calendar(JUNE)
	equal(env.CalendarDayButton19EventTexture.alpha or 1, 1)
	equal(env.CalendarDayButton19:GetNormalTexture().alpha, 0)
	equal(client:calendarWindow("CalendarViewHolidayFrame").Texture.points[1], nil)
	noErrors(client)
end)

test("the windows beside the calendar are cards, and their rows are used again", function()
	local client, _, env = start()
	client:calendar(JUNE)
	for _, name in ipairs({ "CalendarViewHolidayFrame", "CalendarViewRaidFrame", "CalendarViewEventFrame", "CalendarCreateEventFrame", "CalendarMassInviteFrame", "CalendarEventPickerFrame", "CalendarTexturePickerFrame" }) do
		local w, rows = client:calendarWindow(name)
		equal(w.Header.LeftBG.alpha, 0, name)
		if rows then
			local parts = #rows[1].children
			client:calendarWindow(name, 2)
			equal(#rows[1].children, parts, name)
		end
		w:Hide()
		noErrors(client)
	end
	local list, edit = env.CalendarCreateEventInviteList, env.CalendarCreateEventInviteEdit
	near(env.CalendarCreateEventInviteButton:GetRight(), list:GetRight(), 0.1)
	equal(edit:GetTop() < list:GetBottom(), true)
	equal(edit:GetBottom() - 4 > env.CalendarCreateEventCreateButton:GetTop(), true)
end)

test("the ranks open on every page, and new rows are dressed by an event too", function()
	local client, _, env = start()
	for _, page in ipairs({ "orderFrame", "rankPermFrame", "bankTabFrame", "discordFrame" }) do client:ranks(page); noErrors(client) end
	local w = env.GuildControlUI
	equal(glyph(env.GuildControlUIRankOrderFrameRank3.deleteButton).icon, "delete")
	local parts = #env.GuildControlUIRankOrderFrameRank3.deleteButton.children
	w.orderFrame.count = 5
	w.scripts.OnEvent(w, "GUILD_RANKS_UPDATE")
	equal(glyph(env.GuildControlUIRankOrderFrameRank5.deleteButton).icon, "delete")
	equal(#env.GuildControlUIRankOrderFrameRank3.deleteButton.children, parts)
	noErrors(client)
end)

test("the page for Discord gets no child of ours", function()
	local on, off = start(), start({ set = { ["vault.on"] = false } })
	equal(#on:ranks("discordFrame").discordFrame.children, #off:ranks("discordFrame").discordFrame.children)
end)

test("naming a tab of the guild bank uses the picker of the macros", function()
	local client, T, env = start()
	local p = client:guildBankNaming()
	local box, picks = p.BorderBox, p.IconSelector.ScrollBox.rows
	equal(p.BG.alpha, 0)
	near(box.CancelButton:GetLeft() - box.OkayButton:GetRight(), 8, 0.01)
	near(box.EditBoxHeaderText:GetLeft(), picks[1]:GetLeft(), 0.01)
	same("nightPrimary", T, picks[3].SelectedTexture)
	-- The game puts it beside the bank each time.
	near(p:GetLeft() - env.GuildBankFrame:GetRight(), 38, 0.01)
	local count = #client.widgets
	p:Hide(); p:Show(); client:settle()
	equal(#client.widgets, count, "nothing new when it opens again")
	noErrors(client)
	local off = start({ set = { ["vault.on"] = false } })
	equal(off:guildBankNaming().BG.alpha, 1)
	noErrors(off)
end)

test("with the option off the game keeps its look", function()
	local client, _, env = start({ set = { ["vault.on"] = false } })
	equal(client:guildBank().RedMarbleBG.alpha, 1); equal(client:channels().NineSlice.alpha, 1)
	client:calendar(JUNE); client:ranks("orderFrame")
	equal(env.CalendarDayButton1:GetNormalTexture().alpha, 1); equal(glyph(env.GuildControlUI.CloseButton), nil)
	noErrors(client)
end)

test("nothing is written into the frames of these windows", function()
	local kept = {}
	for i, client in ipairs({ start(), (start({ set = { ["vault.on"] = false } })) }) do
		local env, bank = client.env, client:guildBank()
		client:calendar(JUNE)
		local _, rows = client:calendarWindow("CalendarViewEventFrame")
		local channels, ranks = client:channels(), client:ranks("bankTabFrame")
		client:ranks("orderFrame")
		kept[i] = { bank, bank.Columns[1], bank.Columns[1].Buttons[1], bank.MoneyFrame, bank.WithdrawMoneyFrame, bank.DepositButton, bank.WithdrawButton, bank.BankTabs[1], bank.BankTabs[1].Button, env.GuildItemSearchBox,
			env.CalendarFrame, env.CalendarDayButton19, env.CalendarDayButton4EventButton1, env.CalendarViewEventFrame, env.CalendarCreateEventFrame, rows[1], channels, channels.ChannelList, channels.ChannelList.buttons[2],
			ranks, ranks.orderFrame, ranks.rankPermFrame, env.GuildControlUIRankOrderFrameRank1, env.GuildControlBankTab1 }
	end
	for i, frame in ipairs(kept[1]) do equal(table.concat(Fake.written(frame, kept[2][i]), " "), "", "frame " .. i) end
end)

test("the classes beside an event of the calendar have our icons", function()
	local client, _, env = start()
	client:calendar(JUNE)
	local first, last = env.CalendarClassButton1:GetNormalTexture().texture, env.CalendarClassButton9:GetNormalTexture().texture
	assert(first:find("Classes\\WARRIOR-", 1, true), first)
	assert(last:find("Classes\\DRUID-", 1, true), last)
	equal(client.errors[1], nil)
end)
