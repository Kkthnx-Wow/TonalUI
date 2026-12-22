-- Questie's quest tracker for tests and pictures: its own files, read from the folder beside ours, on
-- the stand-in client. Everything of Questie outside its tracker is an answer made up here.
-- Without Questie there, Questie.there is false.
-- local Q = require("fake_questie"); Q.add(client) after client:loadAll() and before the login, then Q.start(client, zones) and
-- Q.draw(client, zones), where zones = { { "Durotar", { "Title", { "0/8 Boars" }, done, focused, item, folded }, folded = true } }.

local FOLDER = "../Questie/Modules/Tracker/"
local FILES = { "TrackerLayout", "TrackerFadeTicker", "TrackerBaseFrame", "TrackerHeaderFrame", "TrackerQuestFrame", "LinePool/AchievementCriteriaCheckmark",
	"LinePool/VoiceOverPlayButton", "LinePool/ExpandQuestButton", "LinePool/ExpandZoneButton", "LinePool/QuestFocusButton", "LinePool/TrackerItemButton", "LinePool/TrackerLine",
	"LinePool/TrackerLinePool", "LinePool/LineBuilder", "QuestieTracker" }

local Q = {}
local try = io.open(FOLDER .. "QuestieTracker.lua")
Q.there = try ~= nil
if try then try:close() end

local function nothing() end

function Q.add(client, profile)
	local env, modules = client.env, {}
	client.addons.Questie = true
	client.zones = {}
	local loader = {}
	function loader:ImportModule(name)
		modules[name] = modules[name] or { private = {} }
		return modules[name]
	end
	loader.CreateModule = loader.ImportModule
	env.QuestieLoader = loader
	Q.modules = modules
	local settings = { trackerEnabled = true, trackerHeaderEnabled = true, trackerLocked = true, trackerShowQuestFocusButtons = true, trackerFontSizeHeader = 12, trackerFontSizeZone = 12,
		trackerFontSizeQuest = 10, trackerFontSizeObjective = 10, trackerFontOutline = "", trackerQuestPadding = 4, trackerHeightRatio = 0.5, trackerWidthRatio = 0.2, TrackerWidth = 0, TrackerHeight = 0,
		trackerBackdropColor = { r = 0, g = 0, b = 0, a = 1 }, trackerSetpoint = "TOPLEFT", TrackerLocation = { "TOPLEFT", "UIParent", "TOPLEFT", 60, -120 }, sizerHidden = true }
	for key, value in pairs(profile or {}) do settings[key] = value end
	env.Questie = { icons = { complete = "complete" }, IsForever = true, Debug = nothing, Print = nothing,
		db = { profile = settings, char = { isTrackerExpanded = true, collapsedZones = {}, collapsedQuests = {}, minAllQuestsInZone = {}, TrackedQuests = {} } } }
	function env.Questie:Colorize(text, color) return "|cFF" .. (color == "red" and "FF0000" or color) .. text .. "|r" end
	local stub = env.LibStub
	env.LibStub = setmetatable({}, { __index = stub, __call = function(_, name, ...)
		if name == "LibSharedMedia-3.0" then return { Fetch = function() return "Fonts\\FRIZQT__.TTF" end } end
		return stub(name, ...)
	end })
	modules.l10n = setmetatable({}, { __call = function(_, text) return text end })
	-- Whatever else it asks for says nothing.
	local quiet = { __index = function() return nothing end }
	for _, name in ipairs({ "TrackerData", "TrackerUtils", "TrackerQuestTimers", "TrackerQuestTooltip", "TrackerQuestLogButton", "TrackerMenu", "TrackerShortcuts", "QuestMapHover", "QuestieLib", "QuestieJourney",
		"QuestieOptionsEngine", "MapIconVisibility", "TrackerMapEligibility", "SpokenPlayButton", "QuestieDB", "AchievementSection", "RecipeSection", "ScenarioSection", "ChallengeModeTimer", "QuestieMenuBuilder",
		"TaintWatch", "QuestEventHandler", "AutoCompleteFrame", "TrackerSuperTrack", "ZoneDB", "QuestieQuest", "ThreadLib", "CommsVisibility", "ActiveQuests", "QuestieTooltips", "AchievementTracking", "TrackerRecipes" }) do
		modules[name] = setmetatable({ private = {} }, quiet)
	end
	modules.Expansions = { Current = 1, Wotlk = 3, Cata = 4, MoP = 5 }
	modules.QuestieCombatQueue = { Queue = function(_, fn) if not client.combat then fn() end return true end }
	modules.QuestLogCache = { GetQuestCount = function() return 4 end }
	modules.TrackerUtils.HasQuest = function() return #client.zones > 0 end
	modules.TrackerMapEligibility.GetCapabilities = function() return { canFocusQuest = true } end
	modules.TrackerData.GetQuests = function() return {} end
	modules.QuestieCompat = setmetatable({ IsSuperTrackingSupported = function() return true end, GetItemCount = function() return 1 end, GetItemIcon = function() return "Icon3" end,
		GetItemCooldown = function() return 0, 0, 1 end, GetWatchFramePoint = function() return "TOPLEFT", env.UIParent, "TOPLEFT", 60, -120 end, IsAddOnLoaded = function() return false end }, quiet)
	env.C_QuestLog = env.C_QuestLog or {}
	env.C_QuestLog.GetMaxNumQuestsCanAccept = env.C_QuestLog.GetMaxNumQuestsCanAccept or function() return 40 end
	for name, fn in pairs({ GetScreenWidth = function() return env.UIParent:GetWidth() end, GetScreenHeight = function() return env.UIParent:GetHeight() end, IsShiftKeyDown = nothing, IsAltKeyDown = nothing,
		IsControlKeyDown = nothing, IsInInstance = nothing, UnitIsFriend = nothing, tContains = function(list, what) for _, v in ipairs(list) do if v == what then return true end end return false end, UnitExists = nothing, InCombatLockdown = function() return client.combat end, unpack = unpack, coroutine = coroutine, SetCursor = nothing, IsItemInRange = nothing, C_Item = {} }) do
		if env[name] == nil then env[name] = fn end
	end
	-- What the stand-in client has no other use for.
	env.BackdropTemplateMixin = env.BackdropTemplateMixin or {}
	-- Only for Questie, so ours keep the plain ones.
	local theirs, real = setmetatable({}, { __index = env, __newindex = env }), env.CreateFrame
	local function create(kind, name, parent, template, ...)
		local w = real(kind, name, parent, template and not template:find("Backdrop") and not template:find("Secure") and not template:find("ScrollFrame") and not template:find("Cooldown") and template or nil, ...)
		for _, method in ipairs({ "SetClampedToScreen", "SetMovable", "SetResizable", "SetResizeBounds", "RegisterForDrag", "SetAttribute", "SetCooldown", "SetHitRectInsets", "SetPropagateMouseMotion" }) do
			if not w[method] then w[method] = nothing end
		end
		if kind == "Button" then
			for _, state in ipairs({ "Normal", "Pushed", "Highlight" }) do
				local made
				w["Set" .. state .. "Texture"] = function(self, path)
					if not made then
						made = self:CreateTexture(nil, "ARTWORK")
						made:SetAllPoints(self)
						if state ~= "Normal" then made:Hide() end
					end
					made:SetTexture(path)
				end
				w["Get" .. state .. "Texture"] = function() return made end
			end
		end
		w.ScrollBar = kind == "ScrollFrame" and { Hide = nothing } or nil
		if template and template:find("Backdrop") then
			function w:SetBackdrop(info) self.backdropInfo = info end
			function w:ClearBackdrop() self.backdropInfo = nil end
			w.SetBackdropColor, w.SetBackdropBorderColor = nothing, nothing
		end
		local label = w.CreateFontString
		function w:CreateFontString(...)
			local text = label(self, ...)
			text:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
			function text:GetNumLines() return math.max(1, math.floor(self:GetStringHeight() / self:lineHeight() + 0.5)) end
			text.GetWrappedWidth = text.GetStringWidth
			-- The height the words need, whatever height the text was given.
			local high = text.GetStringHeight
			function text:GetStringHeight() local keep = self.height; self.height = nil; local needs = high(self); self.height = keep; return needs end
			-- Color codes take no room, and one at the start colors the picture.
			local say = text.SetText
			function text:SetText(words)
				words = tostring(words or "")
				local red, green, blue = words:match("^|c%x%x(%x%x)(%x%x)(%x%x)")
				say(self, (words:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
				if red then self.painted = { tonumber(red, 16) / 255, tonumber(green, 16) / 255, tonumber(blue, 16) / 255 } end
				self.words = words
			end
			function text:GetText() return self.words end
			-- The game makes a small size 14 for every file.
			local set = text.SetFont
			function text:SetFont(path, size, flags) return set(self, path, math.max(size, 14), flags) end
			return text
		end
		return w
	end
	rawset(theirs, "CreateFrame", create)
	modules.QuestSection = { HasVisibleQuestItems = function() return true end, Draw = function()
		local build, id = modules.LineBuilder, 0
		for _, zone in ipairs(client.zones) do
			env.Questie.db.char.collapsedZones[zone[1]] = zone.folded
			local last = build.AddHeader({ key = zone[1], text = zone[1] })
			for i = 2, zone.folded and 0 or #zone do
				local quest = zone[i]
				id = id + 1
				env.Questie.db.char.collapsedQuests[id] = quest.folded
				if quest.focused then env.Questie.db.char.TrackerFocus = id end
				last = build.AddTitle({ text = quest.color and "|cFF" .. quest.color .. quest[1] .. "|r" or "|cFF40C040[12] " .. quest[1] .. "|r", colored = true, clickMode = "quest", target = { Id = id }, collapseId = id, zoneKey = zone[1] })
				last.questFocus:SetQuest({ Id = id }, quest.done)
				if quest.item then
					local button = modules.TrackerLinePool.GetNextItemButton()
					button:SetItem(5, id, modules.TrackerLayout.GetMargins().itemButtonSize, true)
					last.expandQuest:Hide()
					button:SetPoint("TOPLEFT", last, "TOPLEFT", modules.TrackerLayout.GetMargins().itemButtonLeft, 1)
					button:SetParent(last)
				end
				for _, words in ipairs(quest.folded and {} or quest.done and { "|cFF28FF28Quest Complete!|r" } or quest[2] or {}) do
					last = build.AddObjective({ text = words:find("|c", 1, true) and words or "|cFFEEEEEE" .. words, clickMode = "quest", target = { Id = id } })
				end
				build.FinishEntry(last)
			end
		end
	end }
	for _, name in ipairs(FILES) do
		local chunk = assert(loadfile(FOLDER .. name .. ".lua"))
		setfenv(chunk, theirs)
		chunk("Questie", {})
	end
	-- How it follows the game's own list is not ours to test.
	modules.QuestieTracker.HookBaseTracker, modules.QuestieTracker.MigrateNativeQuestWatches = nothing, nothing
end

function Q.draw(client, zones)
	client.zones = zones or client.zones
	client:update(0.2)
	Q.modules.QuestieTracker:Update()
	client:update(0.2)
end

function Q.start(client, zones)
	client.env.Questie_BaseFrame = nil
	client.env.DurabilityFrame = client.env.DurabilityFrame or client.env.CreateFrame("Frame", nil, client.env.UIParent)
	client.zones = zones
	local run = coroutine.create(Q.modules.QuestieTracker.Initialize)
	while coroutine.status(run) ~= "dead" do assert(coroutine.resume(run)) end
	client:update(0.2)
	Q.draw(client)
	client:update(1.1)
	Q.draw(client)
end

return Q
