-- LayerWeaver's own UI files from the folder beside ours, on the stand-in client. W.there is false without them.
-- Call W.add(client) after client:loadAll() and before the login. Change its state, then call its refresh().
local FOLDER = "../LayerWeaver/"
local FILES = { "Locales/Locale", "UI/Theme", "UI/Widgets", "UI/Options", "UI/Panel", "UI/MiniBar", "UI/Minimap" }
local SIZES = { GameFontNormalHuge3 = 25, GameFontNormalHuge = 20, GameFontNormalLarge = 16, GameFontNormalSmall = 10, GameFontHighlightSmall = 10, GameFontDisableSmall = 10 }

local W = {}
local try = io.open(FOLDER .. "UI/Theme.lua")
W.there = try ~= nil
if try then try:close() end

local function nothing() end

function W.add(client, set)
	local env, parts = client.env, client.parts
	local w = { calls = {}, state = { layer = "A", left = 6, role = "swap", host = "on", layers = {}, notice = nil } }
	for key, value in pairs(set or {}) do w.state[key] = value end
	client.addons.LayerWeaver = true
	local s = w.state

	local function font(name) return { font = "Fonts\\FRIZQT__.TTF", fontSize = SIZES[name] or 12, painted = name:find("Highlight") and { 1, 1, 1 } or { 1, 0.82, 0 } } end
	-- LayerWeaver names the game's fonts, the stand-ins of the game take them as tables.
	local function text(f, name)
		f.font, f.fontSize = "Fonts\\FRIZQT__.TTF", SIZES[name] or 12
		function f:SetFontObject(new) self:SetFont("Fonts\\FRIZQT__.TTF", SIZES[new] or 12, ""); self:SetTextColor(unpack(font(new).painted)) end
		return f
	end
	local theirs = setmetatable({ _G = env }, { __index = env, __newindex = env })
	local make = {}
	function make.PortraitFrameTemplate(_, name)
		local f = parts.window(name, 338, 400)
		f:ClearAllPoints()
		function f:SetTitle(words) self.TitleContainer.TitleText:SetText(words) end
		function f:SetPortraitToAsset(path) self.PortraitContainer.portrait:SetTexture(path) end
		return f
	end
	function make.UIPanelButtonTemplate(parent)
		local b = parts.button(parent, "", 100)
		b:ClearAllPoints()
		b.Text = text(b.words, "GameFontNormal")
		b.Text:SetJustifyH("CENTER")
		for _, state in ipairs({ "Normal", "Highlight", "Disabled" }) do
			local real = b["Set" .. state .. "FontObject"]
			b["Set" .. state .. "FontObject"] = function(self, new) real(self, type(new) == "string" and font(new) or new) end
		end
		return b
	end
	function make.UICheckButtonTemplate(parent)
		local b = parts.check(parent)
		b:ClearAllPoints()
		text(b.Text, "GameFontNormal")
		return b
	end
	function make.MinimalScrollBar(parent)
		local b = parts.scrollBar(parent)
		b:ClearAllPoints()
		b.Background:Hide()
		b.Track:ClearAllPoints(); b.Track:SetPoint("TOP", 0, -19); b.Track:SetPoint("BOTTOM", 0, 19)
		function b:SetHideIfUnscrollable() self:Hide() end
		return b
	end
	function make.ColoredProgressBarTemplate(parent)
		local b = client.statBar(parent, 160)
		text(b.Text, "GameFontHighlight")
		function b:SetFillTextureByColorType(kind) self.Fill:SetAtlas("common-stat-bar-" .. kind) end
		return b
	end
	function make.TooltipBackdropTemplate(parent, name)
		local b = env.CreateFrame("Button", name, parent)
		b.NineSlice = env.CreateFrame("Frame", nil, b)
		b.NineSlice:SetAllPoints(b)
		parts.atlas(b.NineSlice, "tooltip")
		return b
	end
	local function dress(f)
		local create, picture = f.CreateFontString, f.CreateTexture
		function f:CreateFontString(a, layer, name) return text(create(self, a, layer, name), name) end
		function f:CreateTexture(...)
			local t = picture(self, ...)
			function t:CreateAnimationGroup()
				local g = { SetLooping = nothing, CreateAnimation = function() return setmetatable({}, { __index = function() return nothing end }) end }
				function g:Play() self.plays = true end
				function g:Stop() self.plays = false end
				function g:IsPlaying() return self.plays or false end
				w.pulse = g
				return g
			end
			return t
		end
		return f
	end
	rawset(theirs, "CreateFrame", function(kind, name, parent, template)
		local f = template and make[template] and make[template](parent, name) or env.CreateFrame(kind, name, parent)
		if name then env[name] = f end
		return dress(f)
	end)
	rawset(theirs, "ColoredProgressBarMixin", { ColorType = { Green = "green", White = "white" } })
	rawset(theirs, "ScrollUtil", { InitScrollFrameWithScrollBar = function(scroll) scroll.SetPanExtent = nothing end })
	rawset(theirs, "GameFontNormalHuge3", true)
	rawset(theirs, "C_Texture", { GetAtlasInfo = function() return {} end })
	rawset(theirs, "UnitFactionGroup", function() return "Horde" end)
	rawset(theirs, "GetTime", function() return client.time end)
	rawset(theirs, "time", os.time)
	rawset(theirs, "PlaySound", nothing)
	rawset(theirs, "LayerWeaverDB", {})
	-- What comes with every client and the minimap button of LibDBIcon.
	rawset(theirs, "LibStub", function(name)
		if name == "LibDataBroker-1.1" then return { NewDataObject = function(_, _, data) return data end } end
		return { Register = function(_, _, data)
			local b = client.windowButton(env.Minimap or env.UIParent, "LibDBIcon10_LayerWeaver", 31, 31)
			b:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
			b.icon = parts.atlas(b, data.icon, "ARTWORK", 18, 18)
			w.button = b
		end, GetMinimapButton = function() return w.button end, Show = nothing, Hide = nothing }
	end)

	local NS = { FOREVER = true, VERSION = "1.1.0", CAP_TOTAL = 10, MEDIA = "Interface\\AddOns\\LayerWeaver\\Media\\" }
	w.lw = NS
	local function call(name) return function(...) w.calls[#w.calls + 1] = { name, ... } end end
	for _, name in ipairs({ "requestAction", "requestSwap", "requestSwapGuild", "requestSetNotice", "hostSetHosting", "hostKick", "showTip", "hideTip", "showQuickMenu", "say", "noticeSyncSounds", "anarchySync", "requestGuildRoster" }) do NS[name] = call(name) end
	function NS.safeStr(fn, ...) return fn(...) end
	function NS.savedAnchor() return nil end
	function NS.formatClock(n) return ("%d:%02d"):format(n / 60, n % 60) end
	function NS.layerStatusText(empty) if s.dungeon then return s.dungeon, "instance", false end if s.layer then return "Layer " .. s.layer, "layer", false, s.layer end return empty, "none", false end
	function NS.layerCurrent() return s.layer and "id" .. s.layer end
	function NS.layerSame(a, b) return a == b end
	function NS.layerList() local list = {}; for i, l in ipairs(s.layers) do list[i] = { id = "id" .. l[1], letter = l[1], zone = l[2], n = i, last = os.time() - (l[3] or 0) * 60 } end return list end
	function NS.layerRevision() return s.revision or 0 end
	function NS.layerIsPrivate() return true end
	function NS.playerZoneName() return s.zone or "The Barrens" end
	function NS.hostState() return s.host, s.why end
	function NS.hostPauseReason() end
	function NS.hostIsHosting() return s.host ~= "off" end
	function NS.hostStats() return { requests = 3, askers = 2, invites = 2, joined = 1 } end
	function NS.capStatus() return s.left, s.resetIn end
	function NS.requestRole() return s.role end
	function NS.requestRoleText(role) return role end
	function NS.requestBlockedText() end
	function NS.requestNotice() return s.notice end
	function NS.requestShortNotice() return s.short end
	function NS.requestLeaveCountdown() end
	function NS.requestHeardSummary() end
	function NS.noticeCanMute() return true end
	function NS.anarchyOn() return true end
	function NS.autoLeaveDelay() return 2 end
	NS.autoLeaveDelayNext = nothing
	for _, file in ipairs(FILES) do
		local chunk = assert(loadfile(FOLDER .. file .. ".lua"))
		setfenv(chunk, theirs)
		chunk("LayerWeaver", NS)
	end
	env.LayerWeaver = NS
	function w.refresh() s.revision = (s.revision or 0) + 1; NS.onTickRefresh() end
	function w.panel()
		if not (env.LayerWeaverPanel and env.LayerWeaverPanel:IsShown()) then NS.panelToggle() end
		return env.LayerWeaverPanel
	end
	return w
end

return W
