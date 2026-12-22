local Fake = require("fake")

local function read(path)
	local file = assert(io.open(path, "rb"), "missing file: " .. path)
	local bytes = file:read("*a")
	file:close()
	return bytes
end

local function start(options)
	local client = Fake.new(options)
	client:loadAll()
	client:event("PLAYER_LOGIN")
	return client.ns, client
end

local function onDisk(path)
	return (path:gsub("^Interface\\AddOns\\TonalUI\\", ""):gsub("\\", "/"))
end

test("every shape exists and is a TGA the game can read", function()
	local T, client = start()
	local function check(path)
		local b = read(onDisk(path))
		equal(b:byte(3), 2, path .. " uncompressed")
		equal(b:byte(17), 32, path .. " bits")
		local width, height = b:byte(13) + b:byte(14) * 256, b:byte(15) + b:byte(16) * 256
		equal(width, height, path)
		equal(math.log(width) / math.log(2) % 1, 0, path .. " power of two")
		return width
	end
	check(T.Media.Circle)
	for _, role in ipairs({ "TANK", "HEALER", "DAMAGER", "NEWCOMER" }) do
		for _, size in ipairs({ 16, 33, 65, 200 }) do T.Media.Role(client.env.CreateFrame("Frame"):CreateTexture(), role, size) end
		for _, size in ipairs({ 32, 64, 128 }) do equal(check("Media/Roles/" .. role .. "-" .. size .. ".tga"), size) end
	end
	local disc = client.env.CreateFrame("Frame"):CreateTexture()
	for _, size in ipairs({ 10, 32, 33, 100, 128, 129, 300 }) do
		T.Media.Disc(disc, size)
		local file = check(disc.texture)
		equal(file >= math.min(size, 256), true, "never drawn larger than the file")
		equal(size < 17 or file > 128 or file < 2 * size, true, "nor at less than half of it")
	end
	for _, coin in ipairs({ "Gold", "Silver", "Copper" }) do check("Media/Shapes/Coin-" .. coin .. ".tga") end
	local texture = client.env.CreateFrame("Frame"):CreateTexture()
	for radius = 1, 100 do
		T.Media.Round(texture, radius)
		-- The game shrinks the corners of a picture that is larger than its place, and a pill is 2 corners high.
		near(check(texture.texture) * texture.scale, 2 * radius, 1e-9, "the file is two corners wide")
		equal(check(texture.texture) - 2 * texture.slice, 2, "what is stretched")
		for width = 1, 4 do
			T.Media.Ring(texture, radius, width)
			near(check(texture.texture) * texture.scale, 2 * radius, 1e-9, "the file is two corners wide")
		end
	end
end)

test("every text style and icon has its font", function()
	local T, client = start()
	local words = client.env.CreateFrame("Frame"):CreateFontString()
	local count = 0
	for style in pairs(T.Media.Styles) do
		T.Media.Text(words, style)
		read(onDisk(words.font))
		count = count + 1
	end
	equal(count, 15)
	for name in pairs(T.IconData) do
		T.Media.Icon(words, name, 24, true)
		read(onDisk(words.font))
		T.Media.Icon(words, name, 24)
		read(onDisk(words.font))
	end
	equal(pcall(T.Media.Icon, words, "nonsense", 24), false)
end)

test("Korean and Chinese use the game's font", function()
	local T, client = start({ locale = "koKR" })
	local words = client.env.CreateFrame("Frame"):CreateFontString()
	T.Media.Text(words, "bodyLarge")
	equal(words.font, client.env.STANDARD_TEXT_FONT)
end)

test("sizes follow the screen and the size setting", function()
	for height, expected in pairs({ [1080] = 32, [1440] = 43, [2160] = 64 }) do
		local T = start({ height = height })
		equal(T.dp(32), expected)
		near(T.Size.Root.scale, 768 / height, 1e-9)
	end
	local T = start()
	T.Settings.Set("size.scale", 0.8)
	equal(T.dp(1), 1)
	equal(T.dp(0), 0)
	equal(T.dp(-10), -8)
	T.Settings.Set("size.scale", 1.4)
	equal(T.dp(10), 14)
end)

test("a resized screen is noticed, a minimized one is ignored", function()
	local T, client = start()
	client.env.GetPhysicalScreenSize = function() return 0, 0 end
	client:event("DISPLAY_SIZE_CHANGED")
	equal(T.dp(10), 10)
end)

test("small sizes stay small: the game's SetFont lifts them to 14", function()
	local client = Fake.new()
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	local text = client.env.UIParent:CreateFontString()
	local field = client.env.CreateFrame("EditBox", nil, client.env.UIParent)
	field:SetTextColor(0.1, 0.2, 0.3)
	for _, size in ipairs({ 10, 13, 14, 20 }) do
		for _, part in ipairs({ text, field }) do
			T.Media.Font(part, T.Media.Regular, size)
			equal(select(2, part:GetFont()), size)
		end
	end
	equal(field:GetTextColor(), 0.1)
end)
