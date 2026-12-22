--[[-----------------------------------------------------------------------------
	The texts of a quest. The game has them once and moves them between its quest window and its
	quest log. So whoever shows them borrows them, and gives font, color and shadow back after.
	Only one window has them at a time: taking them ends the loan of the other.
-----------------------------------------------------------------------------]]

local _, T = ...

local Look, Theme = T.Look, T.Theme
local ipairs, pairs, abs = ipairs, pairs, math.abs

local Texts = {
	-- The rewards with an icon that stand alone in the game's frame for them, and its pools.
	SINGLES = { "HonorFrame", "ArtifactXPFrame", "WarModeBonusFrame", "SkillPointFrame", "TitleFrame" },
	POOLS = { "spellRewardPool", "reputationRewardPool" },
	REWARDS = { "ItemChooseText", "ItemReceiveText", "PlayerTitleText", "QuestSessionBonusReward" },
}
T.QuestTexts = Texts

local TITLES = { "QuestInfoTitleHeader", "QuestInfoDescriptionHeader", "QuestInfoObjectivesHeader" }
local BODY = { "QuestInfoDescriptionText", "QuestInfoObjectivesText", "QuestInfoGroupSize", "QuestInfoRewardText", "QuestInfoQuestType",
	"QuestInfoSpellObjectiveLearnLabel", "QuestInfoRequiredMoneyText", "QuestInfoTimerText" }

-- text -> what it was: font, shadow, the color of the game (gr) and the one we gave it (r).
local lent, holder = {}, nil

local function same(text, r, g, b)
	local r2, g2, b2 = text:GetTextColor()
	return abs(r - r2) < 0.01 and abs(g - g2) < 0.01 and abs(b - b2) < 0.01
end

-- The game colors most of these only when the paper changes, so the last color is kept.
function Texts.Borrow(text, role)
	local was = lent[text]
	if not was then
		was = {}
		lent[text] = was
	end
	if not was.on then
		was.on, was.font = true, text:GetFontObject() or was.font
		was.x, was.y = text:GetShadowOffset()
		Look.Face(text)
	end
	if not (was.r and same(text, was.r, was.g, was.b)) then
		was.gr, was.gg, was.gb = text:GetTextColor()
	end
	was.r, was.g, was.b = Theme.Color(role)
	text:SetTextColor(was.r, was.g, was.b)
end

-- The color the game gave an objective says whether it is finished: one of two, for light and
-- for dark paper. It keeps the one for dark paper.
local function borrowObjective(text, role)
	local done, bright = _G.QUEST_OBJECTIVE_COMPLETED_FONT_COLOR, _G.QUEST_OBJECTIVE_COMPLETED_FONT_COLOR_DARK_BACKGROUND
	local was, finished = lent[text], nil
	if was and was.r and same(text, was.r, was.g, was.b) then
		finished = was.finished
	else
		finished = done and same(text, done:GetRGB()) or bright and same(text, bright:GetRGB()) or false
	end
	Texts.Borrow(text, role)
	was = lent[text]
	was.finished = finished
	if finished and bright then
		was.r, was.g, was.b = bright:GetRGB()
		text:SetTextColor(was.r, was.g, was.b)
	end
end

local function giveAll()
	for text, was in pairs(lent) do
		if was.on then
			-- A color that the game gave it since then is newer than the kept one.
			local r, g, b = text:GetTextColor()
			if same(text, was.r, was.g, was.b) then
				r, g, b = was.gr, was.gg, was.gb
			end
			if was.font then
				text:SetFontObject(was.font)
			end
			text:SetShadowOffset(was.x, was.y)
			text:SetTextColor(r, g, b)
			was.on, was.r = false, nil
		end
	end
	holder = nil
end

function Texts.Holds(owner)
	return holder == owner
end

-- The words above the rewards, which come and go with them.
function Texts.TakeRewards()
	local rewards = _G.QuestInfoRewardsFrame
	Texts.Borrow(rewards.Header, "onNight")
	for _, key in ipairs(Texts.REWARDS) do
		Texts.Borrow(rewards[key], "onNightVariant")
	end
	Texts.Borrow(rewards.XPFrame.ReceiveText, "onNightVariant")
	for header in rewards.spellHeaderPool:EnumerateActive() do
		Texts.Borrow(header, "onNightVariant")
	end
end

-- objectives: the role for what is not finished.
function Texts.Take(owner, objectives)
	if holder ~= owner then
		giveAll()
		holder = owner
	end
	for _, name in ipairs(TITLES) do
		Texts.Borrow(_G[name], "onNight")
	end
	for _, name in ipairs(BODY) do
		if _G[name] then
			Texts.Borrow(_G[name], "onNightVariant")
		end
	end
	-- The signature below some letters.
	Texts.Borrow(_G.QuestInfoSealFrame.Text, "onNight")
	for _, text in ipairs(_G.QuestInfoObjectivesFrame.Objectives) do
		borrowObjective(text, objectives)
	end
	Texts.TakeRewards()
end

-- Does nothing when another window has them by now.
function Texts.Give(owner)
	if holder == owner then
		giveAll()
	end
end
