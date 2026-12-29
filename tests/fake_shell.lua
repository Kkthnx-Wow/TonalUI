-- The part of the stand-in client around the playing field: minimap, the game's menu, time, money, bags, experience.
-- Change client.shell and send the event. client.pressed lists the game's buttons that were pressed, client.macros the macros.
return function(Fake, client, env, options)
	local function nothing() end
	local s = { hour = 14, minute = 32, zone = "Stormwind City", sub = "", x = 0.624, y = 0.718, mail = false, senders = {}, friends = {}, battle = {}, guild = nil, money = 3124500,
		bags = { [0] = { 16, 20 }, [1] = { 7, 14 } }, worn = { [1] = { 88, 100 }, [5] = { 60, 60 } },
		xp = { 4200, 10000, 3000 }, level = 40, canLevel = true, buttons = {} }
	for key, value in pairs(options.shell or {}) do s[key] = value end
	client.shell, client.pressed, client.macros = s, {}, {}

	-- Time
	env.date = function(format) return format == "*t" and { wday = 5, month = 6, day = 18, year = 2026 } or tostring(s.hour) end
	local function clock(hour) return ("%02d:%02d"):format(hour, s.minute), hour, s.minute end
	env.GameTime_GetLocalTime = function() return clock(s.hour) end
	env.GameTime_GetGameTime = function() return clock(s.hour + 1) end
	env.GameTime_GetTime = function() return client.cvars.timeMgrUseLocalTime and env.GameTime_GetLocalTime() or env.GameTime_GetGameTime() end
	-- s.night, then DIEL_CYCLE_CHANGED with whether it is day.
	env.C_DateAndTime = { GetCurrentCalendarTime = function() return { weekday = 5, month = 6, monthDay = 18, year = 2026 } end, IsDayTime = function() return not s.night end }
	-- s.invites waits for an answer in the calendar. s.noCalendar: the game has none.
	env.C_Calendar = env.C_Calendar or {}
	env.C_Calendar.GetNumPendingInvites = function() assert(not s.noCalendar, "asked for a calendar the game does not have"); return s.invites or 0 end
	if not rawget(env.Enum, "GameRule") then env.Enum.GameRule = {} end
	env.Enum.GameRule.IngameCalendarDisabled = 75
	env.C_GameRules = env.C_GameRules or {}
	local rule = env.C_GameRules.IsGameRuleActive
	env.C_GameRules.IsGameRuleActive = function(id) if id == env.Enum.GameRule.IngameCalendarDisabled then return s.noCalendar or false end return rule and rule(id) or false end
	-- As TimeUtil.lua:364, with the game's words of the language (GlobalStrings).
	local UNITS = ({ deDE = { "Tage", "Std.", "Min." }, ruRU = { "д.", "ч.", "мин." } })[options.locale] or { "Days", "Hr", "Min" }
	env.SecondsToTime = function(seconds, noSeconds, whole, most)
		assert(noSeconds and not whole, "other words than the stand-in knows")
		local list = {}
		for i, size in ipairs({ 86400, 3600, 60 }) do
			if #list < (most or 2) and seconds >= size then
				list[#list + 1] = math.floor(seconds / size) .. " " .. UNITS[i]
				seconds = seconds % size
			end
		end
		return table.concat(list, " ")
	end
	-- s.saved: { name, seconds, done, all, difficulty, open = true for one that ran out }, s.bosses: { name, seconds }. The game knows them
	-- once somebody asked: client.savedAsked, then UPDATE_INSTANCE_INFO.
	client.savedAsked = 0
	env.RequestRaidInfo = function() client.savedAsked = client.savedAsked + 1 end
	env.GetNumSavedInstances = function() return client.savedAsked > 0 and #(s.saved or {}) or 0 end
	env.GetSavedInstanceInfo = function(i)
		local one = assert(s.saved[i], "no such instance")
		return one[1], 1000 + i, one[2], 9, not one.open, one.extended or false, 0, true, 40, one[5] or "40 Player", one[4] or 0, one[3] or 0, false, 409
	end
	env.GetNumSavedWorldBosses = function() return client.savedAsked > 0 and #(s.bosses or {}) or 0 end
	env.GetSavedWorldBossInfo = function(i) return s.bosses[i][1], 5, s.bosses[i][2] end
	env.CALENDAR_WEEKDAY_NAMES = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
	env.CALENDAR_FULLDATE_MONTH_NAMES = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }

	-- Place
	env.GetMinimapZoneText, env.GetZoneText, env.GetSubZoneText = function() return s.zone end, function() return s.zone end, function() return s.sub end
	env.C_PvP = { GetZonePVPInfo = function() return s.territory, false, s.owner end, IsActiveBattlefield = function() return s.battlefield or false end }
	env.SANCTUARY_TERRITORY, env.FREE_FOR_ALL_TERRITORY, env.FACTION_CONTROLLED_TERRITORY, env.CONTESTED_TERRITORY, env.COMBAT_ZONE = "Sanctuary", "Free for all", "%s Territory", "Contested", "Combat"
	env.C_Map = { GetBestMapForUnit = function() return s.x and 84 or nil end, GetPlayerMapPosition = function() return s.x and { GetXY = function() return s.x, s.y end } end }

	env.UnitFactionGroup = env.UnitFactionGroup or function() return s.faction or "Horde", s.faction or "Horde" end
	-- Mail and people. battle: { accountName, characterName }, friends: { name, area }.
	env.HasNewMail, env.GetLatestThreeSenders = function() return s.mail end, function() return unpack(s.senders) end
	env.BNGetNumFriends = function() local on = 0; for _, f in ipairs(s.battle) do if not f.offline then on = on + 1 end end; return #s.battle, on end
	-- A friend in this game has a class: { "Account#1", "Name", class = "MAGE", level = 60, zone = "Westfall" }. Others have app = true or game = "Diablo".
	env.BNET_CLIENT_WOW, env.BNET_CLIENT_APP, env.WOW_PROJECT_ID = "WoW", "App", 1
	env.C_BattleNet = { GetFriendAccountInfo = function(i)
		local f = s.battle[i]
		if not f then return nil end
		local here = not f.app and not f.game
		return { accountName = f[1], battleTag = f.tag, isFavorite = f.favorite or false, note = f.note or "", isAFK = f.afk or false, isDND = f.dnd or false, gameAccountInfo = { characterName = f[2], isOnline = not f.offline, gameAccountID = 100 + i, playerGuid = f.guid,
			clientProgram = f.app and "App" or f.game and "D4" or "WoW", wowProjectID = here and 1 or nil, richPresence = f.game,
			classFilename = here and f.class or nil, characterLevel = f.level, factionName = f.faction, areaName = f.zone, isGameAFK = false, isGameBusy = false } }
	end }
	-- members: { name, class id, level, zone, presence (1 online, 2 app, 3 offline, 4 away), rank }
	env.Enum.ClubMemberPresence = { Unknown = 0, Online = 1, OnlineMobile = 2, Offline = 3, Away = 4, Busy = 5 }
	-- Without names until someone asks for them: client.clubAsked, then CLUB_MEMBERS_UPDATED.
	env.C_Club = { GetGuildClubId = function() return s.guild and 7 or nil end,
		AreMembersReady = function(club) return client.clubAsked == club end,
		FocusMembers = function(club) client.clubAsked = club; client.clubAsks = (client.clubAsks or 0) + 1 end,
		GetClubMembers = function() local ids = {}; for i = 1, #(s.members or {}) do ids[i] = i end; return ids end,
		GetMemberInfo = function(_, i) local m = s.members[i]; if client.clubAsked ~= 7 then return m and {} end; return m and { isSelf = m.self or false, name = m[1], classID = m[2], level = m[3], zone = m[4], presence = m[5], guildRankOrder = m[6], guildRank = m.rank, memberNote = m.note } end }
	env.C_CreatureInfo = { GetClassInfo = function(id) return ({ { classFile = "WARRIOR" }, [8] = { classFile = "MAGE" } })[id] end }
	client.invited = {}
	env.GetDisplayedInviteType = function(guid) return guid == "Player-GROUPED" and "REQUEST_INVITE" or "INVITE" end
	env.BNRequestInviteFriend = function(id) client.invited[#client.invited + 1] = "join " .. id end
	env.C_BattleNet.InviteFriend = function(id) client.invited[#client.invited + 1] = id end
	env.C_PartyInfo = env.C_PartyInfo or {}
	env.C_PartyInfo.InviteUnit = function(name) client.invited[#client.invited + 1] = name end
	env.C_PartyInfo.RequestInviteFromUnit = function(name) client.invited[#client.invited + 1] = "join " .. name end
	env.C_FriendList = { IsLegacyFriendSystemEnabled = function() return true end, GetNumFriends = function() return #s.friends end, GetNumOnlineFriends = function() return #s.friends end,
		GetFriendInfoByIndex = function(i) return s.friends[i] and { name = s.friends[i][1], area = s.friends[i][2], guid = s.friends[i].guid, connected = not s.friends[i].offline } end }
	env.IsInGuild, env.GetNumGuildMembers = function() return s.guild ~= nil end, function() return 50, s.guild or 0 end
	env.C_GuildInfo = { GuildRoster = nothing, GetMOTD = function() return s.motd or "" end }
	env.UnitIsDND = function(token) local u = token ~= "player" and client.units[token]; if u then return u.hideState and Fake.hide(false) or u.busy or false end return s.quiet or false end

	-- Money, bags, worn items, connection
	env.GOLD_AMOUNT_SYMBOL, env.SILVER_AMOUNT_SYMBOL, env.COPPER_AMOUNT_SYMBOL = "g", "s", "c"
	env.GetMoney = function() return s.money end
	env.GetMoneyString = function(copper) assert(copper >= 0); return copper .. "c" end
	env.BreakUpLargeNumbers = function(n) return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end
	env.NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
	env.C_Container = { GetContainerItemInfo = function() end,
		GetContainerNumFreeSlots = function(bag) local b = s.bags[bag]; return b and b[1] or 0, b and b[3] or 0 end,
		GetContainerNumSlots = function(bag) return s.bags[bag] and s.bags[bag][2] or 0 end }
	env.GetInventoryItemDurability = function(slot) if s.worn[slot] then return unpack(s.worn[slot]) end end
	env.GetInventoryItemLink = function(_, slot) return "[Item " .. slot .. "]" end
	env.GetFramerate = function() return s.fps or 143.6 end

	-- Experience. faction is what C_Reputation.GetWatchedFactionData gives. major, paragon, friend and honor fill the special kinds.
	-- s.ammo: how many of the ammunition in use, s.itemLevel: { with the bags, worn }.
	env.INVSLOT_AMMO = 0
	local itemOf, countOf = env.GetInventoryItemID, env.GetInventoryItemCount
	env.GetInventoryItemID = function(u, slot) if slot == 0 then return s.ammo and 2515 end return itemOf and itemOf(u, slot) end
	env.GetInventoryItemCount = function(u, slot) if slot == 0 then return s.ammo or 0 end return countOf and countOf(u, slot) or 0 end
	env.GetAverageItemLevel = function() local l = s.itemLevel or { 61.4, 60.25 }; return l[1], l[2], l[2] end
	env.GameRulesUtil = { CanShowExperienceBar = function() return s.canLevel end }
	env.UnitXP, env.UnitXPMax, env.GetXPExhaustion = function() return s.xp[1] end, function() return s.xp[2] end, function() return s.xp[3] end
	-- s.log: { title, reward, done = true } or { header = "Westfall" }.
	env.C_QuestLog = env.C_QuestLog or {}
	client.logRead = 0
	env.C_QuestLog.GetNumQuestLogEntries = env.C_QuestLog.GetNumQuestLogEntries or function() client.logRead = client.logRead + 1; return #(s.log or {}), #(s.log or {}) end
	env.C_QuestLog.GetInfo = env.C_QuestLog.GetInfo or function(i)
		local q = s.log and s.log[i]
		return q and { title = q.header or q[1], isHeader = q.header ~= nil, questID = q.header and 0 or 500 + i, isHidden = q.hidden or false, isTask = q.task or false, isBounty = false }
	end
	env.C_QuestLog.IsComplete = env.C_QuestLog.IsComplete or function(id) assert(id > 500, "a heading is no quest"); return s.log[id - 500].done or false end
	env.C_QuestLog.ReadyForTurnIn = env.C_QuestLog.ReadyForTurnIn or function(id) return s.log[id - 500].ready end
	env.GetQuestLogRewardXP = function(id) local q = s.log[id - 500]; return q[2], q[2] end
	env.C_Reputation = { GetWatchedFactionData = function() return s.faction end, IsFactionParagonForCurrentPlayer = function() return s.paragon ~= nil end,
		GetFactionParagonInfo = function() return unpack(s.paragon) end, IsMajorFaction = function() return s.major ~= nil end }
	env.C_MajorFactions = { GetMajorFactionData = function() return s.major end }
	env.C_GossipInfo = { GetFriendshipReputation = function() return s.friend or { friendshipFactionID = 0 } end }
	env.GetText = function(name) return "<" .. name .. ">" end
	env.UnitSex = function() return 2 end
	env.IsWatchingHonorAsXP, env.IsInActiveWorldPVP = function() return s.honorShown or false end, function() return false end
	env.UnitHonor, env.UnitHonorMax, env.UnitHonorLevel = function() return 30 end, function() return 100 end, function() return Fake.hide(7) end
	env.ToggleCharacter = function(tab) assert(not client.combat, "ToggleCharacter in combat"); client.opened = tab end
	local manager = env.CreateFrame("Frame", "StatusTrackingBarManager", env.UIParent)
	function manager:CheckForLayoutChange() end
	for _, name in ipairs({ "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }) do
		if env[name] then
			env[name]:SetParent(manager)
			-- What Edit Mode calls for each of them.
			env[name].UpdateShownState = function(self) self:GetParent():CheckForLayoutChange() end
		end
	end

	-- Minimap
	local function button(name, parent, size)
		local b = env.CreateFrame("Button", name, parent)
		b:SetSize(size or 23, size or 23)
		b:SetScript("OnClick", function(_, mouse) client.pressed[#client.pressed + 1] = (name or "?") .. (mouse == "RightButton" and ":right" or "") end)
		return b
	end
	local function system(frame)
		frame.default = not (options.moved and options.moved[frame:GetName()])
		function frame:IsInDefaultPosition() return self.default end
		frame.SetPointBase, frame.ClearAllPointsBase = frame.SetPoint, frame.ClearAllPoints
		frame.SetPoint = function(self, ...) self:SetPointBase(...) end
		return frame
	end
	local cluster = system(env.CreateFrame("Frame", "MinimapCluster", env.UIParent))
	cluster:SetSize(256, 256)
	cluster:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", 0, 0)
	cluster.ZoneTextButton = button("ZoneTextButton", cluster)
	cluster.Tracking = env.CreateFrame("Frame", nil, cluster)
	cluster.Tracking:SetSize(17, 17)
	cluster.Tracking.Background = cluster.Tracking:CreateTexture()
	cluster.Tracking.Button = button("TrackingButton", cluster.Tracking)
	cluster.Tracking.Button:SetPoint("CENTER")
	cluster.Tracking.Button.StateTexture, cluster.Tracking.Button.AddTexture = cluster.Tracking.Button:CreateTexture(), cluster.Tracking.Button:CreateTexture()
	local map = env.CreateFrame("Frame", "Minimap", cluster)
	map:SetSize(198, 198)
	map:SetPoint("CENTER")
	map.zoom, map.rings = 0, {}
	map.pings = {}
	function map:PingLocation(x, y) self.pings[#self.pings + 1] = { x, y } end
	map:SetScript("OnMouseUp", function(self)
		local l, b, r, t = self:rect()
		local x, y = client.cursorX - (l + r) / 2, client.cursorY - (b + t) / 2
		if math.sqrt(x * x + y * y) < (r - l) / 2 then self:PingLocation(x, y) end
	end)
	function map:SetMaskTexture(path) self.masked = path end
	function map:GetZoom() return self.zoom end
	function map:SetZoom(level) assert(level >= 0 and level <= 5); self.zoom = level end
	for _, kind in ipairs({ "Quest", "Task", "Arch" }) do map["Set" .. kind .. "BlobRingScalar"] = function(self, value) self.rings[kind] = value end end
	map.ZoomIn, map.ZoomOut, map.ZoomHitArea = button(nil, map, 17), button(nil, map, 17), env.CreateFrame("Frame", nil, map)
	env.CreateFrame("Frame", "MinimapBackdrop", map):SetAllPoints(map)
	button("ExpansionLandingPageMinimapButton", env.MinimapBackdrop, 40):Hide()
	function cluster:UpdateMinimapConfig() map:SetMaskTexture("game") end
	local compartment = button("AddonCompartmentFrame", cluster)
	compartment.registeredAddons = { {} }
	button("GameTimeFrame", cluster)
	env.FrameUtil = { GetScreenQuadrant = function() return 4 end }
	local eye = system(button("QueueStatusButton", env.UIParent, 45))
	eye:Hide()
	env.CreateFrame("Frame", "QueueStatusFrame", env.UIParent).UpdatePosition = function(self, position) self.position = position end

	-- What the game keeps at the upper edge
	for name, at in pairs({ BuffFrame = { "TOPRIGHT", -255, -10, 300, 100 }, DebuffFrame = { "TOPRIGHT", -270, -155, 300, 60 }, ExternalDefensivesFrame = { "TOP", 0, -25, 100, 40 } }) do
		local f = system(env.CreateFrame("Frame", name, env.UIParent))
		f:SetSize(at[4], at[5])
		f:SetPoint(at[1], env.UIParent, at[1], at[2], at[3])
	end
	local top = env.CreateFrame("Frame", "UIWidgetTopCenterContainerFrame", env.UIParent)
	top:SetSize(200, 40)
	top:SetPoint("TOP", 0, -15)

	-- The menu
	env.CreateFrame("Frame", "MicroMenu", env.MicroMenuContainer):SetSize(352, 41)
	local order = options.menu or { "Character", "Profession", "Spellbook", "Talent", "Legacy", "QuestLog", "Guild", "LFD", "Help", "Store", "MainMenu" }
	for i, short in ipairs(order) do
		local b = button(short .. "MicroButton", env.MicroMenu, 32)
		b.layoutIndex, b.tooltipText = i, short .. " (K)"
		b.NotificationOverlay = env.CreateFrame("Frame", nil, b)
		b.NotificationOverlay:Hide()
	end
	env.UpdateMicroButtons = nothing
	-- The game's menu button only answers while the pointer is on it.
	local press = env.MainMenuMicroButton.scripts.OnClick
	env.MainMenuMicroButton:SetScript("OnClick", function(self, mouse) if self:IsMouseOver() then press(self, mouse) end end)
	env.MicroMenu.UpdateHelpTicketButtonAnchor = nothing
	button("HelpOpenWebTicketButton", env.CharacterMicroButton, 34)
	env.CreateFrame("Frame", "FramerateFrame", env.UIParent):SetSize(60, 14)
	env.FramerateFrame.UpdatePosition = function(self) self:ClearAllPoints(); self:SetPoint("BOTTOMRIGHT", env.MicroMenuContainer, "BOTTOMLEFT", -5, 0) end
	-- One of the game's bubbles for a part of the interface, see fake_notices.
	function client:note(system) return client:explain("", "Down", { system = system }) end
	button("MainMenuBarBackpackButton", env.BagsBar)
	button("QuickJoinToastButton", env.UIParent)

	-- Protected buttons and handlers. The snippets run as they are, with handles instead of frames.
	local frames = setmetatable({}, { __mode = "k" })
	local function handle(frame)
		local h = { IsShown = function() return frame:IsShown() end }
		function h:Show() frame:Show() end
		function h:Hide() frame:Hide() end
		function h:GetFrameRef(name) return assert(frame.refs[name], "no frame ref " .. name) end
		function h:SetBindingClick(priority, key, name) assert(priority == true and env[name]); client.overrides[key] = { owner = frame, name = name } end
		function h:ClearBindings() for key, o in pairs(client.overrides) do if o.owner == frame then client.overrides[key] = nil end end end
		function h:RegisterAutoHide(seconds) assert(type(seconds) == "number"); frame.autoHide, frame.autoHideWith = seconds, {} end
		function h:AddToAutoHide(other) frame.autoHideWith[#frame.autoHideWith + 1] = frames[other] end
		function h:GetParent() return handle(frame.parent) end
		for _, name in ipairs({ "GetAttribute", "SetAttribute", "GetID", "GetName", "GetWidth", "SetWidth", "SetHeight", "ClearAllPoints" }) do
			h[name] = function(_, ...) return frame[name](frame, ...) end
		end
		function h:SetPoint(point, other, ...) frame:SetPoint(point, frames[other], ...) end
		frames[h] = frame
		return h
	end
	local function snippet(frame, code, owner)
		local chunk = assert(loadstring("local self, owner, down = ... " .. code))
		setfenv(chunk, { tonumber = tonumber, GetActionInfo = env.GetActionInfo or env.C_ActionBar.GetActionInfo })
		client:asGame(function() chunk(handle(frame), owner and handle(owner), false) end)
	end
	-- Opens the list of spells of an action button of ours, or closes it, as a click does.
	local openers = {}
	function client:openFlyout(button) snippet(button, openers[button].code, openers[button].owner) end
	env.SecureHandlerSetFrameRef = function(frame, name, to)
		assert(not client.combat, "blocked in combat: SecureHandlerSetFrameRef")
		frame.refs = frame.refs or {}
		frame.refs[name] = handle(to)
	end
	local wrap = env.SecureHandlerWrapScript
	env.SecureHandlerWrapScript = function(frame, script, header, pre, post)
		wrap(frame, script, header, pre, post)
		if script == "OnClick" and pre:find("kit-flyoutdir", 1, true) then openers[frame] = { code = pre, owner = header } end
		if post == "owner:Hide()" then
			assert(select(2, header:IsProtected()) and script == "OnClick" and pre == "return nil, true")
			frame:HookScript("OnClick", function() snippet(frame, post, header) end)
		end
	end
	local create = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, template)
		local f = create(kind, name, parent, template)
		if template == "SecureHandlerClickTemplate" then
			f:SetScript("OnClick", function(self) snippet(self, self:GetAttribute("_onclick")) end)
		elseif template == "SecureHandlerShowHideTemplate" then
			f:SetScript("OnShow", function(self) if self:GetAttribute("_onshow") then snippet(self, self:GetAttribute("_onshow")) end end)
			f:SetScript("OnHide", function(self) if self:GetAttribute("_onhide") then snippet(self, self:GetAttribute("_onhide")) end end)
		elseif template == "SecureActionButtonTemplate" and kind == "Button" then
			f:SetScript("OnClick", function(self, mouse)
				local n = mouse == "RightButton" and 2 or 1
				local what = self:GetAttribute("type" .. n)
				if what == "click" then
					self:GetAttribute("clickbutton" .. n):Click(mouse)
				elseif what == "macro" then
					client.macros[#client.macros + 1] = self:GetAttribute("macrotext" .. n)
				end
			end)
		end
		return f
	end
end
