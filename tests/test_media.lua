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
		for _, size in ipairs({ 16, 32, 64, 128 }) do equal(check("Media/Roles/" .. role .. "-" .. size .. ".tga"), size) end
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

test("only the ring along a window takes the lines made for it", function()
	local T, client = start()
	local texture = client.env.CreateFrame("Frame"):CreateTexture()
	local own = {}
	for _, line in ipairs(T.ShapeData.near) do own[line] = true end
	local function line() return tonumber(texture.texture:match("Ring%d+%-(%d+)")) end
	local taken = 0
	for radius = 1, 100 do
		for width = 1, 8 do
			T.Media.Ring(texture, radius, width)
			equal(own[line()], nil, "Ring " .. radius .. ", " .. width)
			T.Media.RoundRing(texture, radius, width)
			equal(own[line()], nil, "RoundRing " .. radius .. ", " .. width)
			T.Media.NearRing(texture, radius, width)
			read(onDisk(texture.texture))
			if own[line()] then taken = taken + 1 end
		end
	end
	assert(taken > 0, "nothing takes them")
end)

test("the arrow for a wheel has a file for every size, twice as wide as high", function()
	local T, client = start()
	local texture = client.env.CreateFrame("Frame"):CreateTexture()
	for _, across in ipairs({ 13, 18, 32, 33, 64, 65, 128 }) do
		T.Media.Arrow(texture, across)
		local b = read(onDisk(texture.texture))
		equal(b:byte(3), 2, "uncompressed")
		equal(b:byte(17), 32, "bits")
		local width, height = b:byte(13) + b:byte(14) * 256, b:byte(15) + b:byte(16) * 256
		equal(width, 2 * height)
		equal(width >= across and (width == 32 or width < 2 * across), true, across .. " in " .. width)
	end
end)

test("the dot for a new item has a file for every size, white with a dark edge that closes", function()
	local T, client = start()
	local texture = client.env.CreateFrame("Frame"):CreateTexture()
	for _, across in ipairs({ 8, 10, 16, 17, 32 }) do
		T.Media.Dot(texture, across)
		local b = read(onDisk(texture.texture))
		equal(b:byte(3), 2, "uncompressed")
		equal(b:byte(17), 32, "bits")
		local size = b:byte(13) + b:byte(14) * 256
		equal(size, b:byte(15) + b:byte(16) * 256)
		equal(size >= across and size <= 2 * across, true, across .. " in " .. size)
		local function at(x, y) local i = 18 + (y * size + x) * 4; return b:byte(i + 1), b:byte(i + 4) end
		local light, alpha = at(size / 2, size / 2)
		equal(light, 255); equal(alpha, 255)
		-- From the middle to all four sides: light, then dark, then nothing.
		for _, way in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
			local dark = false
			for i = 0, size / 2 - 1 do
				light, alpha = at(size / 2 + (way[1] < 0 and -1 - i or way[1] * i), size / 2 + (way[2] < 0 and -1 - i or way[2] * i))
				if light < 90 and alpha > 200 then dark = true end
			end
			equal(dark, true, "no edge")
		end
		local _, corner = at(0, 0)
		equal(corner, 0)
	end
end)

test("the pointer has a file for every size, white where the game's own lies and dark at its edge", function()
	local T, client = start()
	local texture = client.env.CreateFrame("Frame"):CreateTexture()
	for _, high in ipairs({ 40, 64, 65, 128, 129, 256 }) do
		T.Media.Chevron(texture, high)
		local b = read(onDisk(texture.texture))
		equal(b:byte(3), 2, "uncompressed")
		equal(b:byte(17), 32, "bits")
		local width, height = b:byte(13) + b:byte(14) * 256, b:byte(15) + b:byte(16) * 256
		equal(height, 2 * width)
		equal(height >= high and (height == 64 or height < 2 * high), true, high .. " in " .. height)
		local topDown = math.floor(b:byte(18) / 32) % 2 == 1
		-- Bounds of what the test accepts, in the units of the game's own picture, 42 by 70.
		local across, down = 42 / width, 70 / height
		local function bounds(name, seen, out)
			local l, r, top, bottom = width, 0, height, 0
			for y = 0, height - 1 do
				for x = 0, width - 1 do
					local at = 18 + b:byte(1) + (y * width + x) * 4
					if seen(b:byte(at + 1), b:byte(at + 4)) then
						local row = topDown and y or height - 1 - y
						l, r, top, bottom = math.min(l, x), math.max(r, x + 1), math.min(top, row), math.max(bottom, row + 1)
					end
				end
			end
			near(l * across, 10 - out, across, name .. " left")
			near(r * across, 33 + out, across, name .. " tip")
			near(top * down, 10 - out, down, name .. " top")
			near(bottom * down, 63 + out, down, name .. " bottom")
		end
		-- The edge is 1.5 wider. 31 is its light, 143 the middle between it and white.
		bounds("all", function(_, alpha) return alpha >= 128 end, 1.5)
		bounds("white", function(light, alpha) return light >= 143 and alpha == 255 end, 0)
		for at = 18 + b:byte(1), 18 + b:byte(1) + (width * height - 1) * 4, 4 do
			local light, alpha = b:byte(at + 1), b:byte(at + 4)
			equal(light >= 31, true, "a color would vanish on it")
			-- A light border outside would shine on a light window.
			if alpha < 128 then equal(light < 143, true, "a light pixel outside the edge") end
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

test("a disc clips a picture, in the file for the size on the screen", function()
	for _, height in ipairs({ 1080, 2160 }) do
		local T, client = start({ height = height })
		local frame = client.env.CreateFrame("Frame", nil, T.Size.Root)
		for _, size in ipairs({ 30, 38, 76, 200 }) do
			frame:SetSize(size, size)
			local picture, disc = frame:CreateTexture(), frame:CreateTexture()
			local mask = T.Media.ClipDisc(picture, frame)
			T.Media.Disc(disc, size)
			equal(picture.mask, mask)
			equal(mask.texture, disc.texture)
			equal(T.Media.DiscFile(size), disc.texture)
		end
		T.Media.CanClip = false
		equal(T.Media.ClipDisc(frame:CreateTexture(), frame), nil)
	end
end)

test("a round ring is a whole circle as wide as its button, in a file large enough", function()
	-- Pixels for one unit of the game's buttons: 1080p at two UI scales, 1440p and 2160p.
	for _, pixels in ipairs({ 0.9, 1, 4 / 3, 2 }) do
		local T, client = start()
		local frame = client.env.CreateFrame("Frame", nil, T.HUD.Root)
		frame.GetEffectiveScale = function() return pixels end
		local ring = frame:CreateTexture()
		for size = 24, 38 do
			for width = 1, 2 do
				T.Bars.RoundRing(ring, size, width)
				local corner, line = ring.texture:match("Ring(%d+)%-(%d+)")
				near(2 * corner * ring.scale, size, 1e-9)
				equal(tonumber(corner) + 1e-9 >= size / 2 * pixels, true, "never drawn larger than the file")
				equal(tonumber(corner) < size * pixels, true, "nor at less than half of it")
				-- The files have five widths of line, so this is as close as it gets.
				near(line * ring.scale * pixels, width * pixels, 0.95, size .. " " .. width .. " " .. pixels)
				read(onDisk(ring.texture))
			end
		end
	end
end)
