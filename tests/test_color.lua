local Fake = require("fake")

local function start()
	local client = Fake.new()
	for _, file in ipairs({ "Core/Init.lua", "Core/Settings.lua", "Settings/Registry.lua", "Settings/Appearance.lua", "Theme/Color.lua", "Theme/Palette.lua" }) do
		client:load(file)
	end
	client:event("PLAYER_LOGIN")
	return client.ns, client
end

test("every role matches Google's library", function()
	local T = start()
	local worst = 0
	for _, want in ipairs(require("reference_colors")) do
		local r, g, b = T.Color.FromHex(want.seed)
		-- Our other theme is grey and has no reference.
		local hue, chroma, tone = T.Color.ToHCT(r, g, b)
		near(tone, want.tone, 0.01, want.seed .. " tone")
		near(chroma, want.chroma, 0.01, want.seed .. " chroma")
		if want.chroma > 0.5 then near(hue, want.hue, 0.05, want.seed .. " hue") end
		local colors = T.Theme.Build(r, g, b, want.dark)
		for role, color in pairs(want.dark and colors or {}) do
			if want[role] then
				local x, y, z = T.Color.FromHex(want[role])
				local off = math.max(math.abs(color[1] - x), math.abs(color[2] - y), math.abs(color[3] - z)) * 255
				worst = math.max(worst, off)
				if off > 2 then
					error(("%s %s %s: %s, expected %s"):format(want.seed, want.dark and "dark" or "light", role, T.Color.ToHex(unpack(color)), want[role]))
				end
			elseif role ~= "checkOnHandle" and role ~= "errorUnderPointer" and role ~= "errorOnPill" and role ~= "linkOnContainer" and role ~= "dangerLine" and role ~= "track" and role ~= "scrim" and role ~= "shadow" and role ~= "danger" and role ~= "onScrim" and not role:find("^picture") and not role:find("[nN]ight") and not role:find("^bag") then
				error("no reference for " .. role)
			end
		end
	end
	print(("      largest difference from Google's colors: %.2f of 255"):format(worst))
end)

test("text can be read on its surface", function()
	local T = start()
	local pairsToCheck = { { "onPrimary", "primary" }, { "onPrimaryContainer", "primaryContainer" }, { "onSecondary", "secondary" },
		{ "onSecondaryContainer", "secondaryContainer" }, { "onTertiary", "tertiary" }, { "onTertiaryContainer", "tertiaryContainer" },
		{ "onError", "error" }, { "onErrorContainer", "errorContainer" }, { "onSurface", "surface" }, { "onSurface", "surfaceContainerHighest" },
		{ "onSurfaceVariant", "surface" }, { "onSurfaceVariant", "surfaceContainerHighest" }, { "primary", "surface" },
		{ "primary", "surfaceContainerHigh" }, { "inverseOnSurface", "inverseSurface" },
		{ "onNight", "night" }, { "onNightVariant", "night" }, { "nightPrimary", "night" }, { "nightDanger", "night" }, { "onNightError", "nightError" }, { "onNight", "nightContainer" },
		{ "onSurface", "surfaceContainerHigh" }, { "onSurfaceVariant", "surfaceContainerHigh" }, { "onNight", "nightRaised" }, { "onNightVariant", "nightRaised" } }
	for _, want in ipairs(require("reference_colors")) do
		local r, g, b = T.Color.FromHex(want.seed)
		local colors = T.Theme.Build(r, g, b, want.dark)
		for _, pair in ipairs(pairsToCheck) do
			local a, c = colors[pair[1]], colors[pair[2]]
			local contrast = T.Color.Contrast(a[1], a[2], a[3], c[1], c[2], c[3])
			if contrast < 4.5 then error(want.seed .. " " .. pair[1] .. " on " .. pair[2] .. ": " .. contrast) end
		end
	end
end)

test("the grey theme is grey, with light words and a deeper slot", function()
	local T = start()
	for _, want in ipairs(require("reference_colors")) do
		local r, g, b = T.Color.FromHex(want.seed)
		local colors = T.Theme.Build(r, g, b, false)
		local function tone(role) return select(3, T.Color.ToHCT(unpack(colors[role]))) end
		for _, role in ipairs({ "surface", "surfaceContainerLow", "surfaceContainer", "surfaceContainerHigh", "surfaceContainerHighest" }) do
			local red, green, blue = unpack(colors[role])
			assert(math.max(red, green, blue) - math.min(red, green, blue) < 0.05, role .. " has a color with " .. want.seed)
			assert(tone(role) < 40, role .. " is too light")
		end
		assert(tone("onSurface") > 80)
		assert(tone("pictureSlot") < tone("surfaceContainerLow"))
	end
end)

-- The buttons of a controller.
local SIGNS = { "nightGreen", "nightRed", "nightBlue", "nightYellow", "nightTeal", "nightPink" }

-- One seed for every 5 degrees of the color circle, and all others the tests know.
local function seeds(T)
	local list = {}
	for hue = 0, 355, 5 do list[#list + 1] = { T.Color.FromHCT(hue, 60, 60) } end
	for _, want in ipairs(require("reference_colors")) do list[#list + 1] = { T.Color.FromHex(want.seed) } end
	return list
end

local function lab(color)
	local function linear(c) return c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
	local function f(t) return t > 216 / 24389 and t ^ (1 / 3) or (t * 24389 / 27 + 16) / 116 end
	local r, g, b = linear(color[1]), linear(color[2]), linear(color[3])
	local x, y, z = f((0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.9505), f(0.2126 * r + 0.7152 * g + 0.0722 * b), f((0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.089)
	return 116 * y - 16, 500 * (x - y), 200 * (y - z)
end
local function apart(one, two)
	local l1, a1, b1 = lab(one)
	local l2, a2, b2 = lab(two)
	return math.sqrt((l1 - l2) ^ 2 + (a1 - a2) ^ 2 + (b1 - b2) ^ 2)
end

test("the colors of controller buttons are the same with every seed and in both themes", function()
	local T = start()
	local first = T.Theme.Build(0, 0, 1, true)
	for _, seed in ipairs(seeds(T)) do
		for _, dark in ipairs({ true, false }) do
			local colors = T.Theme.Build(seed[1], seed[2], seed[3], dark)
			for _, role in ipairs(SIGNS) do
				for i = 1, 3 do equal(colors[role][i], first[role][i], role .. " with " .. T.Color.ToHex(unpack(seed))) end
			end
		end
	end
end)

test("the signs of controller buttons are readable on an empty slot, also under the pointer", function()
	local T = start()
	-- HOVER in Bars/Button.lua: that much white lies over sign and ground.
	for _, white in ipairs({ 0, 0.1 }) do
		local function seen(color)
			return color[1] + (1 - color[1]) * white, color[2] + (1 - color[2]) * white, color[3] + (1 - color[3]) * white
		end
		for _, seed in ipairs(seeds(T)) do
			local colors = T.Theme.Build(seed[1], seed[2], seed[3], true)
			for _, role in ipairs(SIGNS) do
				local r, g, b = seen(colors[role])
				local contrast = T.Color.Contrast(r, g, b, seen(colors.nightRaised))
				equal(contrast >= 4.5, true, ("%s with %s under %.1f white: %.2f"):format(role, T.Color.ToHex(unpack(seed)), white, contrast))
			end
		end
	end
end)

-- From about 10 on two colors are told apart side by side. These are small and seen in passing.
test("the four signs of a controller stay apart with every seed", function()
	local T = start()
	for _, seed in ipairs(seeds(T)) do
		local colors = T.Theme.Build(seed[1], seed[2], seed[3], true)
		for _, set in ipairs({ { "nightGreen", "nightRed", "nightBlue", "nightYellow" }, { "nightTeal", "nightRed", "nightBlue", "nightPink" } }) do
			for i = 1, 3 do
				for j = i + 1, 4 do
					local far = apart(colors[set[i]], colors[set[j]])
					equal(far >= 40, true, set[i] .. " and " .. set[j] .. " with " .. T.Color.ToHex(unpack(seed)) .. " " .. far)
				end
			end
		end
	end
end)

test("red, blue and yellow of the controller look like that", function()
	local T = start()
	local colors = T.Theme.Build(1, 0.5, 0, true)
	local function hct(role) return T.Color.ToHCT(unpack(colors[role])) end
	-- Judged by the pictures: at tone 80 red is pink and blue is pale. Yellow turns orange below a hue of
	-- about 80 and green above about 100.
	equal(select(3, hct("nightRed")) <= 70.1, true)
	equal(select(3, hct("nightBlue")) <= 70.1, true)
	near(hct("nightRed"), 25, 1)
	near(hct("nightYellow"), 90, 5)
end)

local BAGS = { "Ammo", "Herb", "Reagent", "Enchant", "Soul", "Leather", "Ore", "Other" }

test("the colors of bags are the same with every seed and stay apart", function()
	local T = start()
	for _, dark in ipairs({ true, false }) do
		local first = T.Theme.Build(0, 0, 1, dark)
		for _, seed in ipairs(seeds(T)) do
			local colors = T.Theme.Build(seed[1], seed[2], seed[3], dark)
			for _, kind in ipairs(BAGS) do
				for i = 1, 3 do equal(colors["bag" .. kind][i], first["bag" .. kind][i], kind) end
			end
		end
		for i = 1, #BAGS - 1 do
			for j = i + 1, #BAGS do
				local far = apart(first["bag" .. BAGS[i]], first["bag" .. BAGS[j]])
				assert(far >= 18, BAGS[i] .. " and " .. BAGS[j] .. (dark and " dark " or " grey ") .. far)
				far = apart(first["bag" .. BAGS[i] .. "Edge"], first["bag" .. BAGS[j] .. "Edge"])
				assert(far >= 20, BAGS[i] .. " and " .. BAGS[j] .. " strip" .. (dark and " dark " or " grey ") .. far)
			end
		end
	end
end)

test("the strip of a special bag is clear on the card, and red text on every card", function()
	local T = start()
	for _, seed in ipairs(seeds(T)) do
		for _, dark in ipairs({ true, false }) do
			local colors = T.Theme.Build(seed[1], seed[2], seed[3], dark)
			for _, kind in ipairs(BAGS) do
				local edge = colors["bag" .. kind .. "Edge"]
				assert(T.Color.Contrast(edge[1], edge[2], edge[3], unpack(colors.surfaceContainerLow)) >= 3, kind)
			end
			local red = colors.danger
			assert(T.Color.Contrast(red[1], red[2], red[3], unpack(colors.surfaceContainer)) >= 4.5, "danger")
		end
	end
end)

-- Combo points: HUD/Resources.lua.
local STEPS = { "nightRed", "nightOrange", "nightYellow", "nightLime", "nightGreen" }

test("the steps of the combo points are the same with every seed, apart and clear on their ground", function()
	local T = start()
	local first = T.Theme.Build(0, 0, 1, true)
	for _, seed in ipairs(seeds(T)) do
		for _, dark in ipairs({ true, false }) do
			local colors = T.Theme.Build(seed[1], seed[2], seed[3], dark)
			for i, role in ipairs(STEPS) do
				local r, g, b = unpack(colors[role])
				for j = 1, 3 do equal(colors[role][j], first[role][j], role) end
				assert(T.Color.Contrast(r, g, b, unpack(colors.night)) >= 7, role .. " on night")
				if i > 1 then
					local far = apart(colors[role], colors[STEPS[i - 1]])
					assert(far >= 20, role .. " and the one before: " .. far)
				end
			end
		end
	end
end)

test("the theme follows its settings", function()
	local T = start()
	local painted = 0
	local object = {}
	T.Theme.Bind(object, function(self) equal(self, object); painted = painted + 1 end)
	T.Settings.Set("theme.dark", false)
	T.Settings.Set("theme.seed", "custom")
	T.Settings.Set("theme.color", "#FF0000")
	T.Settings.Set("motion.reduce", true)
	equal(painted, 4)
	equal(pcall(T.Theme.Color, "surfaceContainerHgih"), false)
end)

test("binding before login waits for the palette", function()
	local client = Fake.new()
	client:loadAll()
	local role
	client.ns.Theme.Bind({}, function() role = client.ns.Theme.Color("primary") end)
	equal(role, nil)
	client:event("PLAYER_LOGIN")
	assert(role)
	equal(#client.errors, 0)
end)

test("a repaint may bind more objects", function()
	local T, client = start()
	local painted, keep = 0, {}
	for i = 1, 20 do
		keep[i] = {}
		T.Theme.Bind(keep[i], function(self)
			for j = 1, 10 do
				self[j] = {}
				T.Theme.Bind(self[j], function() painted = painted + 1 end)
			end
		end)
	end
	painted = 0
	T.Settings.Set("theme.dark", false)
	equal(#client.errors, 0)
	assert(painted >= 200)
end)

test("bound objects can be freed", function()
	local T = start()
	local watch = setmetatable({}, { __mode = "k" })
	do
		local object = {}
		watch[object] = true
		T.Theme.Bind(object, function(self) self.seen = true end)
	end
	collectgarbage(); collectgarbage()
	equal(next(watch), nil)
end)

local LEVELS = { "medium", "high" }

test("more contrast: tones by Material's formulas", function()
	local T = start()
	-- Worked out by hand from contrast.ts: Y of tone 29 is 5.84, so 7:1 needs a Y of 70.9.
	near(T.Color.ToneOn(29, 7), 87.8, 0.3)
	near(T.Color.ToneOn(90, 7), 30.5, 0.3)
	equal(T.Color.ToneOn(34, 21), 100)
	near(T.Color.ToneRatio(0, 100), 21, 0.001)
	local _, _, blue = T.Color.FromHex("#0070DD")
	for level, raised in pairs({ medium = { 16, 21, 29 }, high = { 20, 25, 34 } }) do
		local colors = T.Theme.Build(0, 0.44, blue, true, level)
		for i, role in ipairs({ "surfaceContainer", "surfaceContainerHigh", "surfaceBright" }) do
			near(select(3, T.Color.ToHCT(unpack(colors[role]))), raised[i], 0.6, level .. " " .. role)
		end
	end
end)

test("more contrast: every text reaches it with every seed, or is white or black", function()
	local T = start()
	local grounds = { onSurface = "surfaceContainerHighest", onSurfaceVariant = "surfaceContainerHighest", primary = "surfaceContainerHighest", danger = "surfaceContainerHighest", error = "surfaceContainerHighest", dangerLine = "surfaceContainerHighest", linkOnContainer = "primaryContainer", onPrimary = "primary", onSecondary = "secondary",
		onPrimaryContainer = "primaryContainer", onSecondaryContainer = "secondaryContainer", onErrorContainer = "errorContainer", onError = "error", checkOnHandle = "onPrimary", errorUnderPointer = "surfaceContainerHigh", errorOnPill = "secondaryContainer", inverseOnSurface = "inverseSurface",
		onNight = "nightRaised", onNightVariant = "nightRaised", nightPrimary = "nightRaised", nightDanger = "nightRaised", onNightError = "nightError" }
	local wanted = { onSurface = { 11, 21 }, onPrimary = { 11, 21 }, onSecondary = { 11, 21 }, onError = { 11, 21 }, inverseOnSurface = { 11, 21 }, onNight = { 11, 21 }, onNightError = { 11, 21 },
		primary = { 7, 7 }, nightPrimary = { 7, 7 }, danger = { 4.5, 4.5 }, error = { 4.5, 4.5 }, dangerLine = { 3, 3 }, linkOnContainer = { 4.5, 7 }, checkOnHandle = { 4.5, 7 }, errorOnPill = { 4.5, 7 }, errorUnderPointer = { 7, 7 }, nightDanger = { 4.5, 4.5 } }
	for _, seed in ipairs(seeds(T)) do
		for _, dark in ipairs({ true, false }) do
			for i, level in ipairs(LEVELS) do
				local colors = T.Theme.Build(seed[1], seed[2], seed[3], dark, level)
				for role, ground in pairs(grounds) do
					local r, g, b = unpack(colors[role])
					local seen = T.Color.Contrast(r, g, b, unpack(colors[ground]))
					local tone = select(3, T.Color.ToHCT(r, g, b))
					local want = (wanted[role] or { 7, 11 })[i]
					assert(seen >= want - 0.1 or tone > 99.5 or tone < 0.5, ("%s %s on %s: %.2f"):format(level, role, ground, seen))
				end
			end
		end
	end
end)

test("more contrast: a color stays apart from its container, and containers keep clear of the middle", function()
	local T = start()
	for _, seed in ipairs(seeds(T)) do
		for _, dark in ipairs({ true, false }) do
			for _, level in ipairs(LEVELS) do
				local colors = T.Theme.Build(seed[1], seed[2], seed[3], dark, level)
				for _, role in ipairs({ "primary", "secondary", "tertiary", "error" }) do
					local main = select(3, T.Color.ToHCT(unpack(colors[role])))
					local container = select(3, T.Color.ToHCT(unpack(colors[role .. "Container"])))
					assert(main - container >= 9.5, role .. " " .. level)
					assert(container < 50 or container > 59.5, role .. " container " .. container)
				end
			end
		end
	end
end)

test("more contrast: an error stays red, and the empty part of a bar stays apart from the full one", function()
	local T = start()
	for _, seed in ipairs(seeds(T)) do
		for _, dark in ipairs({ true, false }) do
			for _, level in ipairs(LEVELS) do
				local colors = T.Theme.Build(seed[1], seed[2], seed[3], dark, level)
				local tone = select(3, T.Color.ToHCT(unpack(colors.error))); assert(tone < 86, "a pale error " .. tone)
				assert(select(3, T.Color.ToHCT(unpack(colors.dangerLine))) < 76, "a pale line")
				local r, g, b = unpack(colors.primary)
				assert(T.Color.Contrast(r, g, b, unpack(colors.track)) >= 3, "bar")
			end
		end
	end
end)

-- Buttons, slots and cards on a panel are painted with it, and words lie on them (Look.Button and others).
test("words on a ground of the dark windows can be read at every contrast", function()
	local T = start()
	for _, seed in ipairs(seeds(T)) do
		for _, dark in ipairs({ true, false }) do
			for _, level in ipairs({ "standard", "medium", "high" }) do
				local colors = T.Theme.Build(seed[1], seed[2], seed[3], dark, level)
				local function seen(role)
					local r, g, b = unpack(colors[role])
					return T.Color.Contrast(r, g, b, unpack(colors.nightBand))
				end
				for _, role in ipairs({ "onNight", "onNightVariant", "nightPrimary" }) do
					assert(seen(role) >= 4.5, ("%s %s: %.2f"):format(level, role, seen(role)))
				end
			end
		end
	end
end)

test("more contrast is a setting, and standard changes nothing", function()
	local T = start()
	local before = T.Color.ToHex(T.Theme.Color("onSurfaceVariant"))
	T.Settings.Set("theme.contrast", "high")
	assert(before ~= T.Color.ToHex(T.Theme.Color("onSurfaceVariant")))
	T.Settings.Set("theme.contrast", "no such")
	equal(T.Settings.Get("theme.contrast"), "high")
	T.Settings.Set("theme.contrast", "standard")
	equal(T.Color.ToHex(T.Theme.Color("onSurfaceVariant")), before)
end)
