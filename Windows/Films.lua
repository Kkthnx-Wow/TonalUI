--[[-----------------------------------------------------------------------------
	The question whether a film should end, for scenes in the world and for movies.
	The game hides its whole interface during a film, and neither question is a part of it.
	Nothing here hangs on our own frames, which are hidden as well. Colors and sizes come from
	T.Theme and T.Size, which work without anything being seen.
	Dialog.kt and DialogTokens.kt in Compose Material3 1.3.2: corners of 28, level 3.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look = T.HUD, T.Look
local ipairs = ipairs

-- RADIUS: for Look.Card, the corners of a dialog. WORDS in the units of the window.
local RADIUS, WORDS = 28, 14

-- texts: text -> the role of its color. Returns what gives them our font again.
local function dress(dialog, texts, buttons)
	Look.Hide(dialog)
	Look.Hide(dialog.Border)
	-- Behind a movie is a black picture. Our card and its shadow need two levels above that.
	dialog:SetFrameLevel(dialog:GetFrameLevel() + 2)
	-- One of them measures what lies on it, so the card hangs on its border.
	Look.Card(dialog, RADIUS, dialog.Border)
	for _, button in ipairs(buttons) do
		-- Not filled: ending the film must not look like the better answer.
		Look.Button(button, "nightRaised", "nightPrimary", WORDS)
	end
	return function()
		for text, role in pairs(texts) do
			Look.Words(text, role)
		end
	end
end

-- The first film of a new character can run while the interface has not been seen yet, and the
-- parts of the HUD wait for that. So each question is dressed when its film begins. That is also
-- before the game measures the question, and after the player last chose the size of texts.
local function follow(film, dialog, make)
	local tried, refresh
	local function prepare()
		if not HUD.IsOn() or not T.Settings.Get("films.on") then
			return
		end
		if not tried then
			tried = true
			T.SafeCall(function()
				refresh = make(dialog)
			end)
		end
		if refresh then
			refresh()
		end
	end
	film:HookScript("OnShow", prepare)
	-- For a film that began before our settings were read.
	dialog:HookScript("OnShow", prepare)
end

follow(_G.CinematicFrame, _G.CinematicFrame.closeDialog, function(dialog)
	return dress(dialog, { [_G.CinematicFrameCloseDialogText] = "onNight" },
		{ _G.CinematicFrameCloseDialogConfirmButton, _G.CinematicFrameCloseDialogResumeButton })
end)

follow(_G.MovieFrame, _G.MovieFrame.CloseDialog, function(dialog)
	return dress(dialog, { [dialog.Title] = "onNight", [dialog.Summary] = "onNightVariant" },
		{ dialog.Buttons.ConfirmButton, dialog.Buttons.ResumeButton })
end)
