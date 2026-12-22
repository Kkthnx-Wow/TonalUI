--[[-----------------------------------------------------------------------------
	A window with text to copy: what was said in a chat window, or one web address. Messages
	that the game hides from addons are left out. Addresses in messages become links.
-----------------------------------------------------------------------------]]

local _, T = ...

local Chat, Controls, Size, Media, L, dp, dpEven = T.Chat, T.Controls, T.Size, T.Media, T.L, T.dp, T.dpEven
local ceil, concat, hooksecurefunc, issecretvalue, type = math.ceil, table.concat, hooksecurefunc, issecretvalue, type
local min = math.min

-- In dp.
local WIDTH, HEIGHT, PAD = 600, 440, 24

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local window

local function fit(self)
	local pad = dp(PAD)
	local wide, high = Size.Root:GetSize()
	local width = min(dp(WIDTH), wide - 2 * pad)
	local inner = width - 2 * pad
	self.title:SetPoint("TOPLEFT", pad, -dp(20))
	self.close:SetPoint("TOPRIGHT", -dp(12), -dp(12))
	self.hint:SetPoint("BOTTOMLEFT", pad, dp(20))
	self.hint:SetWidth(inner)
	Media.Text(self.box, "bodyMedium")
	Media.Text(self.line, "bodyMedium")
	local top, foot = dp(60), dp(20) + ceil(self.hint:GetStringHeight()) + dp(16)
	self:SetSize(width, self.single and top + foot + dpEven(40) or min(dp(HEIGHT), high - 2 * pad))
	self.area:ClearAllPoints()
	self.area:SetPoint("TOPLEFT", pad, -top)
	self.area:SetPoint("BOTTOMRIGHT", -pad, foot)
	self.box:SetWidth(inner)
	self.line:SetSize(inner, dpEven(40))
	self.line:SetPoint("TOPLEFT", pad, -top)
	self.area:SetContent(inner, self.box:GetHeight())
end

local function closeWindow()
	window:Hide()
end

-- Only to copy from: typing changes nothing.
local function keepWords(self, typed)
	if typed then
		self:SetText(window.words)
		self:HighlightText()
	end
end

local function newBox(parent)
	local box = CreateFrame("EditBox", nil, parent)
	box:SetAutoFocus(false)
	T.Theme.Bind(box, function(self)
		self:SetTextColor(T.Theme.Color("onSurface"))
	end)
	box:SetScript("OnEscapePressed", closeWindow)
	box:SetScript("OnTextChanged", keepWords)
	return box
end

local function build()
	window = CreateFrame("Frame", "TonalUIChatCopy", Size.Root)
	window:Hide()
	-- Above the settings, where a profile is copied.
	window:SetFrameStrata("FULLSCREEN")
	window:EnableMouse(true)
	window:SetPoint("CENTER")
	Controls.Shape(window, "surfaceContainerHigh", 28)
	Controls.Elevate(window, 3, 28)
	window.title = Controls.Label(window, "titleLarge", "onSurface")
	window.hint = Controls.Label(window, "bodySmall", "onSurfaceVariant", L["Ctrl+A marks everything, Ctrl+C copies it"])
	window.close = Controls.IconButton(window, "close", function()
		window:Hide()
	end, L["Close"])
	window.area = Controls.Scroll(window)
	window.box = newBox(window.area.content)
	-- For one line. In the box of many lines the game leaves a single line undrawn (2026-12-21).
	window.line = newBox(window)
	local box = window.box
	box:SetMultiLine(true)
	box:SetPoint("TOPLEFT")
	box:SetScript("OnSizeChanged", function(self)
		window.area:SetContent(window.area:GetWidth(), self:GetHeight())
		if window.atEnd then
			window.area:ScrollTo(self:GetHeight(), true)
		end
	end)
	UISpecialFrames[#UISpecialFrames + 1] = "TonalUIChatCopy"
	Size.Bind(window, fit)
end

local function open(title, words, single)
	if not window then
		build()
	end
	window.words, window.single, window.atEnd = words, single, not single
	window.title:SetText(title)
	window.area:SetShown(not single)
	window.line:SetShown(single)
	local box = single and window.line or window.box
	box:SetText(words)
	window:Show()
	fit(window)
	box:SetFocus()
	if single then
		window.area.bar:Hide()
		box:HighlightText()
	else
		window.area:ScrollTo(box:GetHeight(), true)
	end
end

-- One long line to copy, such as a profile.
function Chat.CopyLine(title, words)
	open(title, words, true)
end

-- A web address to copy, from Messages too.
function Chat.CopyAddress(address)
	open(L["Web address"], address, true)
end

-- ---------------------------------------------------------------------------
-- What was said
-- ---------------------------------------------------------------------------

-- Without colors, links and pictures, as it reads.
local function plain(text)
	text = text:gsub("||", "\1")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|r", "")
	text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|n", "\n")
	return (text:gsub("\1", "|"))
end

function Chat.CopyFrom(frame)
	local lines = {}
	for i = 1, frame:GetNumMessages() do
		local text = frame:GetMessageInfo(i)
		if not issecretvalue(text) and type(text) == "string" then
			lines[#lines + 1] = plain(text)
		end
	end
	open(L["Copy chat"], concat(lines, "\n"), #lines == 1)
end

-- ---------------------------------------------------------------------------
-- Web addresses
-- ---------------------------------------------------------------------------

local LINK = "addon:TonalUI:url:"

-- Without http or www these have to end it, or words such as "brb.lol" would be links.
local ENDINGS = { com = true, net = true, org = true, gg = true, io = true, tv = true, de = true, fr = true, eu = true, uk = true, ru = true, be = true, bot = true }

local function isAddress(word)
	if word:find("^https?://[%w%-]") or word:find("^www%.[%w%-]+%.%a") then
		return true
	end
	local host, rest = word:match("^([%w%-%.]+%.%a%a+)(.*)$")
	return host ~= nil and ENDINGS[host:match("%a+$"):lower()] and (rest == "" or rest:find("^[/:%?]") ~= nil) or false
end

local function linkWord(bar, word)
	-- Behind a bar stands one of the game's codes.
	if bar ~= "" then
		return nil
	end
	local before, address = word:match("^([%(%[<\"']*)(.-)$")
	local after = address:match("[%.,;:!%?%)%]>\"']*$")
	address = address:sub(1, #address - #after)
	if isAddress(address) then
		return before .. "|cff" .. T.Color.ToHex(T.Theme.Color("nightPrimary")):sub(2) .. "|H" .. LINK .. address .. "|h" .. address .. "|h|r" .. after
	end
end

-- The text with links in place of web addresses. What already is a link stays.
local function linkAddresses(text)
	local out, at = {}, 1
	while true do
		local first, last = text:find("|H.-|h.-|h", at)
		out[#out + 1] = text:sub(at, (first or 0) - 1):gsub("(|?)([^%s|]+)", linkWord)
		if not first then
			return concat(out)
		end
		out[#out + 1] = text:sub(first, last)
		at = last + 1
	end
end
Chat.LinkAddresses = linkAddresses

-- Runs after the game has stored the message, and has the window change what it stored. That
-- way none of our code runs while the game still works on the message.
local function onMessage(frame, text)
	if issecretvalue(text) or type(text) ~= "string" or not text:find("%w%.%a") then
		return
	end
	local linked = linkAddresses(text)
	if linked ~= text then
		frame:TransformMessages(function(stored)
			return not issecretvalue(stored) and stored == text
		end, function(_, ...)
			return linked, ...
		end)
	end
end

-- Not the combat log: it gets a line for every hit, and holds no web addresses. The game's
-- own IsCombatLog tells it by this frame too.
function Chat.WatchLinks(frame)
	if frame ~= _G.ChatFrame2 then
		hooksecurefunc(frame, "AddMessage", onMessage)
	end
end

T.Listen("Ready", function()
	EventRegistry:RegisterCallback("SetItemRef", function(_, link)
		if type(link) == "string" and not issecretvalue(link) and link:sub(1, #LINK) == LINK then
			open(L["Web address"], link:sub(#LINK + 1), true)
		end
	end, Chat)
end)
