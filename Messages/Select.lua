--[[-----------------------------------------------------------------------------
	What stands above the list of Messages, and what is done with several conversations at once:
	the search, the bar while conversations are chosen, or the name of a folder (archive, trash).

	The bar is Material's contextual top app bar in the shape of the search bar it takes the place
	of: 56 high, surfaceContainerHigh, icon buttons of 40, 8 from both ends.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local M = T.Messages
local L, Controls, Size, dp = T.L, T.Controls, T.Size, T.dp
local ipairs, pairs, next = ipairs, pairs, next

local S = { folder = "inbox" }
M.Select = S

local HIGH = 56
local TITLES = { archived = L["Archive"], trash = L["Trash"] }

-- Key -> the folder it lay in (a search shows the archive too), or nil while nothing is being chosen. From the menu it starts empty.
local picked
local bar, head, hooks

-- What can be done, by name: icon, words, and the folder a conversation goes to.
local ACTIONS = {
	pin = { "push_pin", L["Pin to the top"] },
	unpin = { "keep_off", L["Unpin"] },
	archive = { "archive", L["Move to archive"], "archived" },
	unarchive = { "unarchive", L["Move out of the archive"], "inbox" },
	trash = { "delete", L["Move to trash"], "trash" },
	restore = { "restore_from_trash", L["Restore"], "inbox" },
	delete = { "delete_forever", L["Delete forever"] },
}
-- Beside "more", from the left.
local SHOWN = { inbox = { "pin", "archive", "trash" }, archived = { "unarchive", "trash" }, trash = { "restore", "delete" } }
local SAID = { archive = L["Moved to the archive"], unarchive = L["Moved out of the archive"], trash = L["Moved to trash"], restore = L["Restored"] }

function S.IsOn()
	return picked ~= nil
end

function S.Has(key)
	return picked ~= nil and picked[key] ~= nil
end

local function howMany()
	local n = 0
	for _ in pairs(picked) do
		n = n + 1
	end
	return n
end

local function keysOf()
	local keys = {}
	for key in pairs(picked) do
		keys[#keys + 1] = key
	end
	return keys
end

-- Only what lies in the list can be pinned. Returns whether one could be, and whether all are.
local function pinned()
	local some, all = false, true
	for key, folder in pairs(picked) do
		if folder == "inbox" then
			some, all = true, all and M.History:Get(key).pinned == true
		end
	end
	return some, some and all
end

-- Escape and B go back one step first: from choosing, then from a folder. For Escape a frame of its own
-- stands in the game's list in place of the window, as our menus do it.
local step

local function setEscape(name)
	local window = hooks.window
	local old = window.escape or window:GetName()
	if old == name then
		return
	end
	for i = #UISpecialFrames, 1, -1 do
		if UISpecialFrames[i] == old then
			UISpecialFrames[i] = name
		end
	end
	window.escape = name
end

local function placeStep()
	local wanted = picked ~= nil or S.folder ~= "inbox"
	setEscape(wanted and step:GetName() or hooks.window:GetName())
	step.quiet = true
	step:SetShown(wanted)
	step.quiet = false
end

-- Returns whether there was a step to go back.
function S.StepBack()
	if picked then
		S.Stop()
	elseif S.folder ~= "inbox" then
		S.Open("inbox")
	else
		return false
	end
	return true
end

-- Shows what belongs above the list now.
function S.Refresh()
	local folder = S.folder
	-- One can be gone, or came back into the list with a new whisper.
	if picked then
		for key, was in pairs(picked) do
			if not M.History:Get(key) or M.History:Folder(key) ~= was then
				picked[key] = nil
			end
		end
	end
	hooks.search:SetShown(not picked and folder == "inbox")
	head:SetShown(not picked and folder ~= "inbox")
	bar:SetShown(picked ~= nil)
	placeStep()
	if TITLES[folder] then
		head.title:SetText(TITLES[folder])
		head.more:SetUsable(#hooks.keys() > 0)
	end
	if not picked then
		return
	end
	local n = howMany()
	bar.title:SetText(n)
	for _, button in pairs(bar.actions) do
		button:Hide()
	end
	local before = bar.more
	local canPin, allPinned = pinned()
	local shown = SHOWN[folder]
	for i = #shown, 1, -1 do
		local name = shown[i]
		if name == "pin" and allPinned then
			name = "unpin"
		end
		local button = bar.actions[name]
		button:ClearAllPoints()
		button:SetPoint("RIGHT", before, "LEFT")
		button:SetUsable(n > 0 and (shown[i] ~= "pin" or canPin))
		button:Show()
		before = button
	end
end

local function redraw()
	S.Refresh()
	hooks.redraw()
end

function S.Begin(key)
	picked = {}
	if key then
		picked[key] = M.History:Folder(key)
	end
	redraw()
end

function S.Stop()
	if picked then
		picked = nil
		redraw()
	end
end

-- Letting go of the last one ends choosing.
function S.Toggle(key)
	if not picked then
		S.Begin(key)
		return
	end
	picked[key] = not picked[key] and M.History:Folder(key) or nil
	if not next(picked) then
		picked = nil
	end
	redraw()
end

function S.Open(folder)
	picked, S.folder = nil, folder
	hooks.moved()
	redraw()
end

-- The window closed: next time it begins with the list. Draws nothing.
function S.Reset()
	picked, S.folder = nil, "inbox"
	S.Refresh()
end

-- ---------------------------------------------------------------------------
-- What is done with conversations
-- ---------------------------------------------------------------------------

-- What a question was asked about: someone can write while it is open, and that must not be lost.
local function remember(keys)
	local seen = {}
	for _, key in ipairs(keys) do
		seen[key] = { folder = M.History:Folder(key), last = M.History:Last(key) }
	end
	return function()
		local still = {}
		for _, key in ipairs(keys) do
			if M.History:Get(key) and M.History:Folder(key) == seen[key].folder and M.History:Last(key) == seen[key].last then
				still[#still + 1] = key
			end
		end
		return still
	end
end

local function move(name, keys)
	local before = {}
	hooks.together(function()
		for _, key in ipairs(keys) do
			before[key] = M.History:Move(key, ACTIONS[name][3])
		end
	end)
	if not next(before) then
		return
	end
	Controls.Snack(SAID[name], { window = hooks.window, at = hooks.list, action = L["Undo"], onAction = function()
		hooks.together(function()
			for key, was in pairs(before) do
				M.History:PutBack(key, was)
			end
		end)
	end })
end

local function ask(title, text, yes, fn)
	Controls.OpenDialog({ title = title, text = text, yes = yes, danger = yes ~= ACTIONS.trash[2], window = hooks.window, radius = hooks.radius, onConfirm = fn })
end

local function each(keys, method, ...)
	local more = ...
	hooks.together(function()
		for _, key in ipairs(keys) do
			M.History[method](M.History, key, more)
		end
	end)
end

-- Without those in the archive or trash. A search finds the archive too, but nothing there can be
-- pinned or unread, or the count on the status bar would point at something the list does not show.
local function inbox(keys)
	local listed = {}
	for _, key in ipairs(keys) do
		if M.History:Folder(key) == "inbox" then
			listed[#listed + 1] = key
		end
	end
	return listed
end

-- name: from ACTIONS, or "read" and "unread".
function S.Act(name, keys)
	local n = #keys
	if n == 0 then
		return
	end
	-- Choosing ends when something is really done, so Cancel in a question keeps it.
	local still = remember(keys)
	local function finish(fn, ...)
		picked = nil
		fn(...)
	end
	if name == "trash" then
		ask(n == 1 and L["Move this conversation to trash?"] or L["Move %d conversations to trash?"]:format(n),
			n == 1 and L["It is deleted after 30 days. A new whisper brings the conversation back."] or L["They are deleted after 30 days. A new whisper brings a conversation back."], ACTIONS.trash[2], function()
				finish(move, name, still())
			end)
	elseif name == "delete" then
		ask(n == 1 and L["Delete this conversation?"] or L["Delete %d conversations?"]:format(n), L["All its messages are removed. This cannot be undone."], L["Delete"], function()
			finish(each, still(), "Delete")
		end)
	elseif name == "pin" or name == "unpin" then
		finish(each, inbox(keys), "SetPinned", name == "pin")
	elseif name == "read" then
		finish(each, keys, "MarkRead")
	elseif name == "unread" then
		finish(each, inbox(keys), "MarkUnread")
	else
		finish(move, name, keys)
	end
end

-- The entries for one conversation: its row's menu, and the one of the open conversation.
function S.AddEntries(items, key)
	local folder, chat = M.History:Folder(key), M.History:Get(key)
	if folder == "inbox" then
		items[#items + 1] = chat.pinned and { "unpin", ACTIONS.unpin[2] } or { "pin", ACTIONS.pin[2] }
		items[#items + 1] = chat.unread > 0 and { "read", L["Mark as read"] } or { "unread", L["Mark as unread"] }
	end
	for _, name in ipairs(SHOWN[folder]) do
		if name ~= "pin" then
			items[#items + 1] = { name, ACTIONS[name][2] }
		end
	end
end

local function hasUnread(keys)
	for _, key in ipairs(keys) do
		if M.History:Get(key).unread > 0 then
			return true
		end
	end
	return false
end

-- Behind "more" while conversations are chosen.
local function openMore(anchor)
	local keys, items = keysOf(), { { "all", L["Select all"] } }
	if #inbox(keys) > 0 then
		items[2] = hasUnread(keys) and { "read", L["Mark as read"] } or { "unread", L["Mark as unread"] }
	end
	Controls.OpenMenu(anchor, items, nil, function(what)
		if what == "all" then
			picked = {}
			for _, key in ipairs(hooks.keys()) do
				picked[key] = M.History:Folder(key)
			end
			redraw()
		else
			S.Act(what, keys)
		end
	end, hooks.window)
end

-- Behind the search, or beside the name of a folder.
function S.OpenFolders(anchor)
	local keys, items = hooks.keys(), {}
	if #keys > 0 then
		items[1] = { "select", L["Select conversations"] }
	end
	if S.folder == "inbox" then
		if hasUnread(keys) then
			items[#items + 1] = { "read", L["Mark all as read"] }
		end
		items[#items + 1] = { "archived", TITLES.archived }
		items[#items + 1] = { "trash", TITLES.trash }
	elseif S.folder == "trash" and #keys > 0 then
		items[#items + 1] = { "empty", L["Empty trash"] }
	end
	if #items == 0 then
		return
	end
	Controls.OpenMenu(anchor, items, nil, function(what)
		if what == "select" then
			S.Begin()
		elseif what == "read" then
			S.Act("read", keys)
		elseif what == "empty" then
			S.Act("delete", keys)
		else
			S.Open(what)
		end
	end, hooks.window)
end

-- ---------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------

local function newBar(icon, tip, onClick)
	local frame = CreateFrame("Frame", nil, hooks.window)
	frame:SetFrameLevel(hooks.search:GetFrameLevel())
	frame:Hide()
	frame.back = Controls.IconButton(frame, icon, onClick, tip)
	frame.title = Controls.Label(frame, "titleLarge", "onSurface")
	frame.title:SetWordWrap(false)
	frame.more = Controls.IconButton(frame, "more_vert", nil, L["More options"])
	Size.Bind(frame, function(self)
		self:ClearAllPoints()
		self:SetAllPoints(hooks.search)
		self.back:SetPoint("LEFT", dp(8), 0)
		self.title:SetPoint("LEFT", self.back, "RIGHT", dp(8), 0)
		self.more:SetPoint("RIGHT", -dp(8), 0)
	end)
	return frame
end

-- with: window and radius, search and list (what it stands above), keys() of all in the list,
-- redraw() the list, moved() to another folder, together(fn) for many changes drawn once.
function S.Build(with)
	hooks = with
	head = newBar("arrow_back", L["Back"], function() S.Open("inbox") end)
	head.more:SetScript("OnClick", S.OpenFolders)
	bar = newBar("close", L["Stop selecting"], S.Stop)
	Controls.Shape(bar, "surfaceContainerHigh", HIGH / 2)
	-- Clicks between the buttons do not reach what drags the window.
	bar:EnableMouse(true)
	T.Steer.Through(bar)
	bar.more:SetScript("OnClick", openMore)
	bar.actions = {}
	for name, action in pairs(ACTIONS) do
		bar.actions[name] = Controls.IconButton(bar, action[1], function()
			S.Act(name, keysOf())
		end, action[2])
	end
	S.bar, S.head = bar, head
	step = CreateFrame("Frame", "TonalUIMessagesBack", hooks.window)
	step:Hide()
	step:SetScript("OnHide", function(self)
		-- Not when only the window went, nor when we hide it.
		if not self.quiet and not self:IsShown() then
			S.StepBack()
		end
	end)
	hooks.window.stepBack = S.StepBack
end
