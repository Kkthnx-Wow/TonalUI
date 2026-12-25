-- The questions that end a film, built like Blizzard_FrameXML/Shared/CinematicFrame and Blizzard_FrameXML/MovieFrame.
-- Neither is a child of UIParent, which the game hides meanwhile. client:film("cinematic"), client:film("movie", summary).
return function(_, client, env)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets
	local screen = { fixed = true, shown = true, children = {}, alpha = 1, strata = "MEDIUM", level = -1, rect = function() return 0, 0, client.width, client.height end }
	local function whole(kind, name)
		local f = env.CreateFrame("Frame", name); f:SetPoint("TOPLEFT", screen); f:SetPoint("BOTTOMRIGHT", screen); f:SetFrameLevel(0); f:Hide()
		return f
	end
	local function border(w)
		w.Border = child(w); w.Border:SetAllPoints(w); w.Border:SetFrameLevel(w:GetFrameLevel())
		for _ = 1, 9 do pic(w.Border, "DiamondMetal", "BORDER") end
	end
	local function button(parent, name, text)
		local b = client.windowButton(parent, name, 138, 28)
		b.Left, b.Right, b.Center = pic(b, "128-RedButton-Left", "BACKGROUND"), pic(b, "128-RedButton-Right", "BACKGROUND"), pic(b, "_128-RedButton-Center", "BACKGROUND")
		b:SetText(text)
		return b
	end
	local QUESTION = "Are you sure you want to skip this cinematic?"

	local scene = whole("Frame", "CinematicFrame")
	local ask = at(child(scene, "Frame", "CinematicFrameCloseDialog", 320, 84), "CENTER"); scene.closeDialog = ask; ask:Hide()
	at(words(ask, QUESTION, B.WHITE, 12, "CinematicFrameCloseDialogText"), "TOP", 0, -16); env.CinematicFrameCloseDialogText:SetWidth(290)
	border(ask)
	at(button(ask, "CinematicFrameCloseDialogConfirmButton", "Yes"), "BOTTOMRIGHT", ask, "BOTTOM", -6, 16)
	at(button(ask, "CinematicFrameCloseDialogResumeButton", "No"), "LEFT", env.CinematicFrameCloseDialogConfirmButton, "RIGHT", 13, 0)

	local movie = whole("MovieFrame", "MovieFrame")
	pic(movie, "Color", "BACKGROUND").painted = { 0, 0, 0 }
	local close = at(child(movie), "CENTER"); movie.CloseDialog = close; close:Hide()
	close.BackgroundTile = pic(close, "collections-background-tile", "BACKGROUND")
	close.Title, close.Summary = words(close, QUESTION, B.WHITE), words(close, "")
	close.Title:SetWidth(290); close.Summary:SetWidth(468)
	border(close)
	local row = child(close, nil, nil, 292, 28); close.Buttons = row
	row.ConfirmButton, row.ResumeButton = at(button(row, nil, "Yes"), "LEFT"), at(button(row, nil, "No"), "RIGHT")
	-- VerticalLayoutFrame: 20 around, 16 between, everything with a layoutIndex.
	close.Title.layoutIndex, close.Summary.layoutIndex, row.layoutIndex = 1, 2, 3
	function close:Layout()
		local parts, y, wide = {}, 20, 0
		for _, part in ipairs(self.children) do if part.layoutIndex and part.shown then parts[#parts + 1] = part end end
		table.sort(parts, function(a, b) return a.layoutIndex < b.layoutIndex end)
		for _, part in ipairs(parts) do
			part:ClearAllPoints(); part:SetPoint("TOP", self, "TOP", 0, -y)
			y, wide = y + part:GetHeight() + 16, math.max(wide, part:GetWidth())
		end
		self:SetSize(wide + 40, y + 4)
	end
	function client:film(kind, summary)
		env.UIParent:Hide()
		if kind == "cinematic" then scene:Show(); ask:Show(); return ask end
		movie:Show()
		close.Summary:SetText(summary or ""); close.Summary:SetShown(summary ~= nil)
		close:Layout(); close:Show()
		return close
	end
	client:remember(before)
end
