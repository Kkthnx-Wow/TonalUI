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
		local hue, chroma, tone = T.Color.ToHCT(r, g, b)
		near(tone, want.tone, 0.01, want.seed .. " tone")
		near(chroma, want.chroma, 0.01, want.seed .. " chroma")
		if want.chroma > 0.5 then near(hue, want.hue, 0.05, want.seed .. " hue") end
		local colors = T.Theme.Build(r, g, b, want.dark)
		for role, color in pairs(colors) do
			if want[role] then
				local x, y, z = T.Color.FromHex(want[role])
				local off = math.max(math.abs(color[1] - x), math.abs(color[2] - y), math.abs(color[3] - z)) * 255
				worst = math.max(worst, off)
				if off > 2 then
					error(("%s %s %s: %s, expected %s"):format(want.seed, want.dark and "dark" or "light", role, T.Color.ToHex(unpack(color)), want[role]))
				end
			elseif role ~= "scrim" and role ~= "shadow" and role ~= "danger" and role ~= "onScrim" and not role:find("^picture") and not role:find("[nN]ight") then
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
		{ "onNight", "night" }, { "onNightVariant", "night" }, { "nightPrimary", "night" }, { "nightDanger", "night" }, { "onNight", "nightContainer" },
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
