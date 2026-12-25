--[[-----------------------------------------------------------------------------
	The last lines of each chat window, back after a reload or login. Off unless the player asks
	for it, because it saves what others said. TonalUIChatDB belongs to one character:
		{ version = 1, windows = { [id] = { name, lines = { { text, r, g, b, time }, ... } } } }
	Read once at logout, put back once behind what is new. BackFillMessage is not AddMessage, so
	nothing that listens for new lines sees them. The windows' own length is never touched.
-----------------------------------------------------------------------------]]

local _, T = ...

local Chat, Theme, L = T.Chat, T.Theme, T.L
local Get, SafeCall = T.Settings.Get, T.SafeCall
local ipairs, pairs, pcall, type, floor, min, max = ipairs, pairs, pcall, type, math.floor, math.min, math.max
local issecretvalue, hooksecurefunc = issecretvalue, hooksecurefunc

-- Lines of one window, of all together, letters of one line, and seconds until a line is thrown away.
local LINES, ALL, LONG, AGE = 100, 300, 2000, 3 * 24 * 60 * 60
-- Stands where the game stores the event of a line, and marks ours.
local KEPT = "TonalUI: kept"

-- Window -> what was put back into it, and how many lines came since.
local old, new = {}, {}
-- Window -> how many lines it had when it last changed, and when the player deleted.
local size, gone = {}, {}
local counted, restored = {}, false
-- Numbers of the windows that got their lines back, and whether our chat is on.
local filled, active = {}, false

-- ---------------------------------------------------------------------------
-- What may be saved
-- ---------------------------------------------------------------------------

-- A link with a number that counts for this session only would point at the wrong line later.
local function lasting(link, words)
	if Chat.HasTooltip(link) or link:find("^addon:TonalUI:url:") then
		return nil
	end
	local name = link:match("^player:([^:]+)")
	return name and "|Hplayer:" .. name .. "|h" .. words .. "|h" or words
end

-- The line to save, or nil. The names of Battle.net friends are codes for one session, and theirs alone.
local function clean(text, r, g, b, _, _, _, event)
	if issecretvalue(text) or issecretvalue(r) or issecretvalue(g) or issecretvalue(b) or issecretvalue(event) then
		return nil
	elseif type(text) ~= "string" or #text > LONG or event == KEPT or text:find("|K", 1, true) or text:find("|HBN", 1, true) then
		return nil
	elseif type(event) == "string" and event:find("^CHAT_MSG_BN") then
		return nil
	end
	return { (text:gsub("|H(.-)|h(.-)|h", lasting)), r or 1, g or 1, b or 1, time() }, event
end

-- Only what can be a line of ours, and not too old. The file can be changed by hand.
local function valid(line, now)
	if type(line) ~= "table" or type(line[1]) ~= "string" or #line[1] > LONG then
		return false
	end
	for i = 2, 5 do
		if type(line[i]) ~= "number" then
			return false
		end
	end
	return line[5] <= now and now - line[5] <= AGE
end

local function usable(lines)
	local list, now = {}, time()
	for _, line in ipairs(type(lines) == "table" and lines or list) do
		if valid(line, now) then
			list[#list + 1] = line
		end
	end
	return list
end

-- Not the combat log, which fills itself, and no windows for one conversation. A window made small
-- is hidden, but its bar is there. The game leaves "minimized" on one that is closed then.
local function isKept(frame)
	if not frame or frame == ChatFrame2 or frame.isTemporary then
		return false
	end
	return frame.isDocked or frame:IsShown() or frame.minimized and frame.minFrame and frame.minFrame:IsShown()
end

local function nameOf(frame)
	local name = FCF_GetChatWindowInfo(frame:GetID())
	return not issecretvalue(name) and name or nil
end

-- ---------------------------------------------------------------------------
-- Saving
-- ---------------------------------------------------------------------------

local function collect(frame)
	local lines, said = usable(old[frame]), {}
	for _, line in ipairs(lines) do
		said[line[1]] = true
	end
	local count = frame:GetNumMessages()
	for i = max(1, count - (new[frame] or 0) + 1), count do
		local line, event = clean(frame:GetMessageInfo(i))
		-- What the game and addons say at every login is kept once.
		if line and (event or not said[line[1]]) then
			lines[#lines + 1] = line
		end
	end
	return lines
end

local function save()
	-- Nothing was put back yet, so the file is still right.
	if not restored then
		return
	end
	local found, count = {}, 0
	for _, name in ipairs(CHAT_FRAMES) do
		local frame = _G[name]
		if isKept(frame) then
			local ok, lines = pcall(collect, frame)
			local title = nameOf(frame)
			if ok and title and #lines > 0 then
				count = count + 1
				found[frame:GetID()] = { name = title, lines = lines }
			end
		end
	end
	local most = min(LINES, floor(ALL / max(count, 1)))
	for _, window in pairs(found) do
		local lines, last = window.lines, {}
		for i = max(1, #lines - most + 1), #lines do
			last[#last + 1] = lines[i]
		end
		window.lines = last
	end
	TonalUIChatDB = count > 0 and { version = 1, windows = found } or nil
end

-- ---------------------------------------------------------------------------
-- Putting back
-- ---------------------------------------------------------------------------

local function fill(frame, lines)
	local r, g, b = Theme.Color("onNightVariant")
	frame:BackFillMessage("— " .. L["Earlier messages end here"] .. " —", r, g, b, nil, nil, nil, KEPT)
	for i = #lines, 1, -1 do
		local line = lines[i]
		frame:BackFillMessage(line[1], line[2], line[3], line[4], nil, nil, nil, KEPT)
	end
	size[frame] = frame:GetNumMessages()
end

-- Each window once, however often this runs.
local function restore()
	restored = true
	local windows = type(TonalUIChatDB) == "table" and TonalUIChatDB.windows
	if not Get("chat.keep") or type(windows) ~= "table" then
		return
	end
	for _, name in ipairs(CHAT_FRAMES) do
		local frame = _G[name]
		local id = frame:GetID()
		local window = not filled[id] and isKept(frame) and windows[id]
		if type(window) == "table" and window.name == nameOf(frame) then
			local lines = usable(window.lines)
			if #lines > 0 then
				filled[id], old[frame] = true, lines
				SafeCall(fill, frame, lines)
			end
		end
	end
end

-- ---------------------------------------------------------------------------

-- Counts what comes into a window, for every window while the option is on. Before the old lines
-- are back everything in it is of this session, also what came while the parts waited for a fight.
function Chat.KeepWindow(frame)
	if counted[frame] or not active or not Get("chat.keep") then
		return
	end
	counted[frame] = true
	size[frame] = frame:GetNumMessages()
	if not restored then
		new[frame] = max(0, size[frame] - (gone[frame] or 0))
	end
	hooksecurefunc(frame, "AddMessage", function()
		-- What comes while the option is off is not kept when it is on again.
		if Get("chat.keep") then
			new[frame] = (new[frame] or 0) + 1
		end
		size[frame] = frame:GetNumMessages()
	end)
	-- The game takes lines out, such as a whisper that gets its own window. Which ones is not known,
	-- so all count as new ones: better one line too few than one that was deleted.
	hooksecurefunc(frame, "RemoveMessagesByPredicate", function()
		local count = frame:GetNumMessages()
		new[frame] = max(0, (new[frame] or 0) - max(0, size[frame] - count))
		size[frame] = count
	end)
	hooksecurefunc(frame, "Clear", function()
		old[frame], new[frame], size[frame] = nil, nil, 0
	end)
end

-- Deletes what was saved, and keeps nothing of what the windows show now.
function Chat.Forget()
	TonalUIChatDB = nil
	old, new = {}, {}
	-- For windows that are not counted yet, because the parts wait for the end of a fight.
	for _, name in ipairs(CHAT_FRAMES) do
		gone[_G[name]] = _G[name]:GetNumMessages()
	end
end

local function follow()
	if not Get("chat.keep") then
		Chat.Forget()
	elseif active then
		for _, name in ipairs(CHAT_FRAMES) do
			Chat.KeepWindow(_G[name])
		end
	end
end

-- Not in the part: turning the option off deletes also while our chat is off.
T.Listen("ProfileChanged", follow)
T.Listen("SettingChanged", function(key)
	if key == "chat.keep" then
		follow()
	end
end)

-- Not in the part either: after a reload in a fight the parts start later than this event.
local watcher, entered = CreateFrame("Frame"), false
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGOUT" then
		if Get("chat.keep") then
			save()
		end
		return
	elseif event == "PLAYER_ENTERING_WORLD" then
		self:UnregisterEvent(event)
		entered = true
	end
	if active and entered then
		-- The game sets up its windows at the same events.
		C_Timer.After(0, restore)
	end
end)

T.HUD.Part(function()
	if not Get("chat.keep") then
		TonalUIChatDB = nil
	end
	if not Get("chat.on") then
		-- Nothing is shown then, but it still gets too old.
		local windows, left = type(TonalUIChatDB) == "table" and TonalUIChatDB.windows, false
		for _, window in pairs(type(windows) == "table" and windows or {}) do
			if type(window) == "table" then
				window.lines = usable(window.lines)
				left = left or #window.lines > 0
			end
		end
		if not left then
			TonalUIChatDB = nil
		end
		return
	end
	active = true
	-- Windows can be dressed before this part has its turn.
	follow()
	watcher:RegisterEvent("PLAYER_LOGOUT")
	-- A window can get its name and place later than the world (ChatFrameOverrides.lua:127).
	watcher:RegisterEvent("UPDATE_CHAT_WINDOWS")
	if entered then
		C_Timer.After(0, restore)
	end
end)
