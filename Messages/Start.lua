--[[-----------------------------------------------------------------------------
	Options of Messages, and the start at login: the history is loaded, the chat lock and the
	whisper events begin. A first start while Missive is still loaded copies Missive's history of
	this character once, and Messages waits until Missive is turned off.
-----------------------------------------------------------------------------]]

local _, T = ...
local M = T.Messages
local L = T.L

local Options = T.Options
Options.Register({ key = "messages.on", type = "toggle", default = false, page = "chat", reload = true,
	name = L["Conversations window"], desc = L["Whispers as conversations in a window of their own. Missive must be off"] })
Options.Register({ key = "messages.sound", type = "toggle", default = true, page = "chat",
	name = L["Sound for messages"], desc = L["When a whisper comes in"] })
Options.Register({ key = "messages.tone", type = "choice", values = { "chime", "game" }, labels = { L["Our chime"], L["The game's whisper sound"] },
	default = "chime", page = "chat", name = L["Sound of a new message"], desc = L["Our chime plays for every whisper. The game's sound only when the game does not play it itself"] })
Options.Register({ key = "messages.flash", type = "toggle", default = true, page = "chat",
	name = L["Flash the game's icon"], desc = L["On the task bar, when a message comes while the game is in the background. The game flashes it too, as long as whispers reach its chat"] })

-- A copy that shares no table with the original, so Missive's file stays as it was.
local function copy(value)
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in pairs(value) do
		out[k] = copy(v)
	end
	return out
end

-- At each login while both are loaded, Missive's saved history becomes ours, so what Missive
-- keeps meanwhile is not lost. Never once Messages has run on its own (ran), and never over
-- history that is ours alone.
local function import()
	local ours = TonalUIMessagesDB
	-- Missive's saved table of this character, there only while Missive is loaded.
	local theirs = _G.MissiveCharDB
	if type(theirs) ~= "table" or type(theirs.chats) ~= "table" or next(theirs.chats) == nil then
		return false
	end
	if type(ours) == "table" and (ours.ran or (not ours.imported and type(ours.chats) == "table" and next(ours.chats) ~= nil)) then
		return false
	end
	local db = copy(theirs)
	-- Missive's windows that were pulled out mean nothing here.
	db.pullouts = nil
	db.imported = true
	TonalUIMessagesDB = db
	return true
end

function M.Import()
	return import()
end

-- What the settings page says about Missive, or nil.
function M.MissiveNote()
	if T.Settings.Get("messages.on") and M.MissiveLoaded() then
		return L["Turn Missive off to use Messages. Its history is copied at each login until then."]
	end
end

T.Listen("Ready", function()
	if T.Settings.Get("messages.on") and M.MissiveLoaded() then
		import()
		return
	end
	if not M.Begin() then
		return
	end
	local imported = TonalUIMessagesDB and TonalUIMessagesDB.imported
	M.History:Load(TonalUIMessagesDB)
	M.char.imported = imported
	-- From now on Missive's history is never copied over ours again.
	M.char.ran = true
	M.Lock:Start()
	M.Incoming:Start()
	M.Contacts:Start()
	M.AddToMenus()
end)
