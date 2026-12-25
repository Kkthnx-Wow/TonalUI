--[[-----------------------------------------------------------------------------
	The game's questions, such as "Do you want to destroy this?". There are four, and the game
	fills them again for each question.
	The game measures what lies on a question, so the card hangs on its background instead.
	A question and its buttons stay as large as the game makes them, also with its larger text.
	Dialog.kt and DialogTokens.kt in Compose Material3 1.3.2: corners of 28, level 3.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme = T.HUD, T.Look, T.Media, T.Theme
local ipairs = ipairs

-- RADIUS: for Look.Card, the corners of a dialog. WORDS in the units of the window.
local RADIUS, WORDS = 28, 13

local function paintLine(line)
	local r, g, b = Theme.Color("nightLine")
	line:SetColorTexture(r, g, b)
end

local function dressButton(button)
	local flash = button.Flash
	-- Not filled: accepting must not look like the better answer when something gets lost.
	Look.Button(button, "nightRaised", "nightPrimary", WORDS)
	-- What the game lets pulse becomes a ring, so the words stay readable.
	local radius = button:GetHeight() / 2
	Look.Reuse(flash, "nightPrimary", radius, button, 0)
	Media.Ring(flash, radius, 2)
end

local function dressMoney(money)
	for _, which in ipairs({ "gold", "silver", "copper" }) do
		local box = money[which]
		Look.Field(box, 4, 0)
		box.texture:SetAlpha(1)
		T.Coins.Set(box.texture, which)
	end
end

-- The game gives the words their font again for each question.
local function refresh(popup)
	Look.Words(popup.Text, "onNight")
	Look.Words(popup.ConfirmText, "onNight")
	Look.Words(popup.SubText, "onNightVariant")
	local item = popup.ItemFrame
	if item:IsShown() then
		Look.Face(item.Text)
		Look.RefreshItem(item.Item)
	end
end

local function dress(popup)
	local ground, box, item = popup.BG, popup.EditBox, popup.ItemFrame
	Look.Hide(ground)
	Look.Card(popup, RADIUS, ground)
	for _, button in ipairs({ popup.ButtonContainer:GetChildren() }) do
		dressButton(button)
	end
	dressButton(popup.ExtraButton)
	Look.IconButton(popup.CloseButton, "close", 16)
	Theme.Bind(popup.Separator, paintLine)
	Look.HideInside(box)
	Look.Field(box, 0, 0)
	Look.Words(box.Instructions, "onNightVariant")
	Look.Dropdown(popup.Dropdown)
	dressMoney(popup.MoneyInputFrame)
	item.NameFrame:SetAlpha(0)
	Look.Item(item.Item)
	popup:HookScript("OnShow", refresh)
	if popup:IsShown() then
		refresh(popup)
	end
end

HUD.Part(function()
	if not T.Settings.Get("popups.on") then
		return
	end
	for i = 1, 4 do
		local popup = _G["StaticPopup" .. i]
		if popup and popup.BG then
			T.SafeCall(dress, popup)
		end
	end
end)
