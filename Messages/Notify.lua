--[[-----------------------------------------------------------------------------
	When a whisper rings, from Missive's Core/Notify.lua, and the flash of the game's icon on
	the task bar. With "messages.tone" on "chime" our own sound (Media/Sounds, made by
	Tools/make-sound.py) rings for every whisper; the game may still ring its own for the
	first one, as long as whispers also reach its chat. With "game" the game's whisper
	sound rings only when the game does not play it itself.
-----------------------------------------------------------------------------]]

local _, T = ...
local M = T.Messages
local N = {}
M.Notify = N

local Get = T.Settings.Get

-- Seconds after a ring, the game's or ours, until ours may be heard.
local THROTTLE = 3
-- After this many quiet seconds the game rings for a whisper itself (ChatFrameOverrides.lua).
local GAME_QUIET = ChatFrameConstants and ChatFrameConstants.WhisperSoundAlertCooldown or 300

local CHIME = "Interface\\AddOns\\TonalUI\\Media\\Sounds\\Message.ogg"

local lastWhisper, lastRing

-- The game's own ring is an effect: with effects off it is not heard.
local function effectsOn()
	return GetCVarBool("Sound_EnableSFX") and GetCVarBool("Sound_EnableAllSound")
end

-- The game rings for the first whisper and after a long quiet.
local function gameRings(now)
	return (not lastWhisper or now > lastWhisper + GAME_QUIET) and effectsOn()
end

-- Whether a whisper that comes at this time rings here. Not together with the game's own ring.
function N:ShouldPlay(now)
	if not Get("messages.sound") then
		return false
	elseif lastRing and now - lastRing < THROTTLE then
		return false
	end
	return Get("messages.tone") == "chime" or not gameRings(now)
end

-- Our chime, or the game's sound when it is chosen or the file does not play.
local function ring()
	local channel = effectsOn() and "SFX" or "Master"
	if Get("messages.tone") == "chime" and PlaySoundFile and PlaySoundFile(CHIME, channel) then
		return
	end
	PlaySound(SOUNDKIT.TELL_MESSAGE, channel)
end

-- A whisper for the player came in, also one that cannot be read. Not for one that is read back
-- after a lock, as it rang when it came.
function N:Arrived()
	local now = GetTime()
	if self:ShouldPlay(now) then
		lastRing = now
		ring()
	elseif gameRings(now) then
		lastRing = now
	end
	lastWhisper = now
	if Get("messages.flash") then
		FlashClientIcon()
	end
end
