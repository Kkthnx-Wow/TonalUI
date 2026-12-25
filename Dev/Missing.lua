-- Notes what an addon file looked for in the game and did not find, with the build, as TonalUIDB.gameLacks. Our copy of the
-- game's code can be older than the game (2026-12-25), and an error on the player's screen should not be how we learn it.
local _, T = ...

-- A newer build may have it again.
local function tidy()
	local version, build = GetBuildInfo()
	local notes, now = TonalUIDB and TonalUIDB.gameLacks, (", %s.%s"):format(version, build)
	for name, note in pairs(notes or {}) do
		if note:sub(-#now) ~= now then
			notes[name] = nil
		end
	end
end

T.Listen("Ready", tidy)
T.Listen("GameLacks", function(name)
	local version, build = GetBuildInfo()
	T.Settings.Place("gameLacks")[name] = ("%s, %s.%s"):format(date("%Y-%m-%d %H:%M:%S"), version, build)
end)
