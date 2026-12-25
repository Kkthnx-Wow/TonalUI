-- The picture sheet of the controller hints in windows (Windows/Hints.lua): luajit tests/render.lua out.html hints [scale=0.71]
-- scale is the game's UI scale at 1080p. The sheet shows the bar below the chat and below a window, buttons to hold, a larger size of our interface, every sign, the stick on a scroll bar and the skip button of films.
-- Our parts have the size of the screen and the game's that of its interface, so it draws with the scale of every frame. Windows around the bars are only hinted at.
return function(Fake, out, set)
	local unit = (tonumber(set.scale) or 0.71) / (768 / 1080)
	local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3, HIGHLIGHT = 4 }
	local AT = { TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 }, BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 } }
	local html, top, widest = {}, 16, 1240
	local function put(...) html[#html + 1] = string.format(...) end
	local function text(x, y, size, words, color, more) put("<div style='left:%.1fpx;top:%.1fpx;font:500 %.1fpx R;color:%s;%s'>%s</div>", x, y, size, color or "#1b1c20", more or "", words) end
	local function block(x, y, w, h, ground, radius, more) put("<div style='left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;background:%s;border-radius:%.1fpx;%s'></div>", x, y, w, h, ground, radius or 0, more or "") end
	local DARK, SNOW = "linear-gradient(160deg,#3a4436,#1b1f24)", "linear-gradient(160deg,#f4f7fb,#d3dde8)"

	local function open(icons, dark, colors, size)
		local client = Fake.new({ gamepad = true, pad = { icons = icons }, saved = { version = 1, profiles = { Default = { ["pad.on"] = true, ["theme.dark"] = dark, ["pad.colors"] = colors or false, ["size.scale"] = size or 1 } } } })
		client.env.UIParent:SetScale(unit); client.env.MovieFrame:SetScale(unit)
		local T, pixel = client:loadAll(), {}
		local layer = T.HUD.Layer
		T.HUD.Layer = function(parent) local made = layer(parent); pixel[made] = true; return made end
		client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
		local view = { client = client, T = T }
		function view.per(w)
			local by = 1
			while w do
				if pixel[w] then return by end
				by, w = by * (w.kind ~= "FontString" and w.scale or 1), w.parent
			end
			return by
		end
		function view:check() for _, err in ipairs(client.errors) do io.stderr:write("ERROR " .. tostring(err) .. "\n") end end
		function view:color(name) local r, g, b = T.Theme.Color(name); return ("rgb(%d,%d,%d)"):format(r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5) end
		return view
	end

	-- As rect() of the stand-in, but with the scale of every frame.
	local function rect(view, w)
		if w.fixed then return 0, 0, view.client.width, view.client.height end
		local by, xs, ys = view.per(w), {}, {}
		for point, p in pairs(w.points) do
			local l, b, r, t = rect(view, p.rel)
			local to, from = AT[p.relPoint], AT[point]
			xs[from[1]], ys[from[2]] = l + (r - l) * to[1] + p.x * by, b + (t - b) * to[2] + p.y * by
		end
		local width, height = (w.width or 0) * by, (w.height or 0) * by
		if w.kind == "FontString" then
			if width == 0 then width = w:GetStringWidth() * by end
			height = w:lineHeight() * by
		end
		local function span(at, size)
			if at[0] and at[1] then return at[0], at[1] end
			if at[0] then return at[0], at[0] + size end
			if at[1] then return at[1] - size, at[1] end
			return (at[0.5] or 0) - size / 2, (at[0.5] or 0) + size / 2
		end
		local l, r = span(xs, width)
		local b, t = span(ys, height)
		return l, b, r, t, by
	end

	-- Draws what lies on a frame, with its upper left corner at x, y, by times as large.
	local function draw(view, frame, x, y, large)
		large = large or 1
		local items = {}
		local fl, _, _, ft = rect(view, frame)
		for order, w in ipairs(view.client.widgets) do
			local at, alpha, inside = w, 1, false
			while at and at.shown do
				alpha = alpha * at.alpha
				if at == frame then inside = true break end
				at = at.parent
			end
			local swept = w.kind == "Cooldown" and view.client:swept(w)
			if inside and (not w.isFrame or swept) and w.kind ~= "MaskTexture" and alpha > 0.002 then
				items[#items + 1] = { w = w, alpha = alpha, order = order, swept = swept, z = (swept and w or w.parent).level * 1e6 + (LAYER[w.layer] or 2) * 1e5 + (w.kind == "FontString" and 5e4 or 0) }
			end
		end
		table.sort(items, function(a, b) if a.z ~= b.z then return a.z < b.z end return a.order < b.order end)
		put("<div style='left:%.2fpx;top:%.2fpx;transform:scale(%.3f);transform-origin:0 0'>", x, y, large)
		for _, item in ipairs(items) do
			local w = item.w
			local l, b, r, t, by = rect(view, w)
			local c = w.painted or { 1, 1, 1 }
			local rgb = ("rgb(%d,%d,%d)"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5)
			local style = ("left:%.3fpx;top:%.3fpx;width:%.3fpx;height:%.3fpx;opacity:%.3f;"):format(l - fl, ft - t, r - l, t - b, item.alpha)
			local file = tostring(w.texture)
			if item.swept then
				-- The game turns the file of the ring into a dial, from the top and to the right.
				local drawn, line = w.swipe:match("Ring(%d+)%-(%d+)")
				local pixels, sweep = tonumber(line) * (t - b) / 2 / tonumber(drawn), w.swipeColor
				put("<div style='%sborder-radius:50%%;background:conic-gradient(rgb(%d,%d,%d) %.1f%%,transparent 0);mask:radial-gradient(farthest-side,transparent calc(100%% - %.2fpx),#000 calc(100%% - %.2fpx + .5px))'></div>", style,
					sweep[1] * 255 + 0.5, sweep[2] * 255 + 0.5, sweep[3] * 255 + 0.5, item.swept * 100, pixels, pixels)
			elseif w.kind == "FontString" then
				if (w.text or "") ~= "" then
					local icon = w.font:find("Icons")
					put("<div style='%scolor:%s;font:%d %.2fpx/%.2fpx %s,sans-serif'><span class=c style='justify-content:%s'>%s</span></div>", style, rgb, w.font:find("Medium") and 500 or 400, w.fontSize * by, t - b,
						icon and "I" or "R", w.justify == "LEFT" and "start" or "center", w.text)
				end
			elseif w.texture and file:find("Ring%d") then
				local drawn, line = file:match("Ring(%d+)%-(%d+)")
				local pixels = (w.slice + 1) * by
				put("<div style='%sbox-shadow:inset 0 0 0 %.3fpx %s;border-radius:%.2fpx'></div>", style, tonumber(line) * pixels / tonumber(drawn), rgb, pixels)
			elseif w.texture and file:find("Shadow") then
				local reach = view.T.dp(24 * (w.parent.size or 1))
				put("<div style='%s'><div style='inset:%dpx;background:%s;border-radius:%dpx;box-shadow:0 0 %dpx %s'></div></div>", style, reach, rgb, reach, reach, rgb)
			elseif w.texture and file:find("TonalUI.*Round") then
				put("<div style='%sbackground:%s;border-radius:%.2fpx'></div>", style, rgb, (w.slice + 1) * by)
			elseif w.texture then
				-- Nothing of the game's art may be left. If it is, nobody can miss it.
				put("<div style='%sbackground:#f0f'></div>", style)
				io.stderr:write("GAME ART " .. file .. "\n")
			end
		end
		put("</div>")
	end

	local function holder(view, width, height)
		local w = view.client.env.CreateFrame("Frame", nil, view.client.env.UIParent)
		w:SetSize(width, height); w:SetPoint("CENTER"); w:SetFrameLevel(10)
		return w
	end
	local function heading(words, more) text(16, top, 18, words); text(16, top + 26, 13, more, "#5a5d66"); top = top + 54 end

	-- ---------------------------------------------------------------- the chat
	local CHAT = { { "PAD1", "Send" }, { "PAD3", "Chat Channels" }, { "PAD4", "Tab Settings" }, { "PAD2", "Back" } }
	local function chat(view, x, y, large, off)
		local list = {}
		for i, one in ipairs(CHAT) do list[i] = { one[1], one[2], off = off == i } end
		local bar = view.client:hintBar(holder(view, 430, 32), list); bar:Show()
		local w = 430 * unit * large
		block(x, y, w, 32 * unit * large, view:color("night"), 16 * large, "opacity:.94")
		text(x + 14 * large, y + 8 * unit * large, 13 * large, "Say:&nbsp; Anyone for the mine?", view:color("onNight"))
		draw(view, bar.legend, x, y + 32 * unit * large, large)
		view:check()
	end
	heading("Below the chat", "Left in real size, right larger. Top: Xbox. Bottom: PlayStation, where Tab Settings is not available right now.")
	for i, kind in ipairs({ "Letters", "Shapes" }) do
		block(16, top, 1208, 146, DARK, 12)
		local view = open(kind, true)
		chat(view, 40, top + 34, 1, i == 2 and 3 or nil)
		chat(view, 500, top + 10, 1.6, i == 2 and 3 or nil)
		top = top + 158
	end

	-- ---------------------------------------------------------------- windows
	top = top + 12
	heading("Below a window", "The same bar on a light window and on a dark one. Left Xbox, right PlayStation with colored signs switched on.")
	for i, kind in ipairs({ "Letters", "Shapes" }) do
		local x = 16 + (i - 1) * 610
		block(x, top, 598, 214, i == 1 and SNOW or DARK, 12)
		local view = open(kind, i == 2, i == 2)
		block(x + 40, top + 20, 500, 130, view:color("surfaceContainer"), 28, "box-shadow:0 4px 14px rgba(0,0,0,.35)")
		text(x + 64, top + 40, 22, "Character", view:color("onSurface"))
		text(x + 64, top + 76, 14, "Head, neck, shoulders ...", view:color("onSurfaceVariant"))
		local bar = view.client:hintBar(holder(view, 500 / unit, 130 / unit), { { "PAD1", "Select" }, { "PADBACK", "Search", off = true }, { { "PADLSHOULDER", "PADRSHOULDER" }, "Page" }, { "<right-stick-horizontal>", "Rotate" }, { "PAD2", "Close" } }); bar:Show()
		draw(view, bar.legend, x + 40, top + 150)
		view:check()
	end
	top = top + 230

	-- ---------------------------------------------------------------- held buttons
	top = top + 8
	heading("A button that has to be held", "Real size and twice as large: at rest, half of the time over, just before its end, and not available right now. Top: Xbox. Bottom: PlayStation.")
	for _, kind in ipairs({ "Letters", "Shapes" }) do
		block(16, top, 1208, 156, DARK, 12)
		for i, share in ipairs({ 0, 0.5, 0.98, 0 }) do
			local view = open(kind, true)
			local bar = view.client:hintBar(holder(view, 100, 30), { { "PAD3", i == 4 and "Apply" or "Open", hold = 0.5, off = i == 4 }, { "PAD2", "Back" } }); bar:Show()
			if share > 0 then bar:Hold(1, true); view.client:update(0.5 * share) end
			draw(view, bar.legend, 36 + (i - 1) * 298, top + 6)
			draw(view, bar.legend, 28 + (i - 1) * 298, top + 56, 1.95)
			view:check()
		end
		top = top + 168
	end

	top = top + 12
	heading("A larger size of our interface", "UI scale of the game 0.64, our size 1.4. The corners stay inside of the bar. Left in real size, right twice as large.")
	block(16, top, 1208, 116, DARK, 12)
	do
		local keep = unit
		unit = 0.64 / (768 / 1080)
		local view = open("Letters", true, false, 1.4)
		local bar = view.client:hintBar(holder(view, 430, 32), { { "PAD1", "Send" }, { "PAD3", "Open", hold = 0.5 }, { "PADLSHOULDER", "Page" }, { "PAD2", "Back" } }); bar:Show()
		draw(view, bar.legend, 40, top + 40)
		draw(view, bar.legend, 500, top + 18, 2)
		view:check()
		unit = keep
	end
	top = top + 132

	-- ---------------------------------------------------------------- all signs
	top = top + 8
	heading("Every sign", "One and a half times as large: Xbox, PlayStation, Switch.")
	block(16, top, 1208, 400, DARK, 12)
	for i, kind in ipairs({ "Letters", "Shapes", "Reverse" }) do
		local view = open(kind, true)
		for n, list in ipairs({
			{ { "PAD1", "Down" }, { "PAD2", "Right" }, { "PAD3", "Left" }, { "PAD4", "Up" }, { "PADDUP", "D-pad" }, { "DIRPAD", "All ways" }, { "DIRPADVERTICAL", "Up, down" }, { "DIRPADHORIZONTAL", "Sides" } },
			{ { "PADLSHOULDER", "Shoulder" }, { "PADRTRIGGER", "Trigger" }, { "PADLSTICKAXIS", "Stick" }, { "PADRSTICK", "Press" }, { "<right-stick-vertical>", "Zoom" }, { "<right-stick-horizontal>", "Rotate" }, { "PADBACK", "View" }, { "PADFORWARD", "Menu" }, { "CENTERBUTTON", "Home" } } }) do
			local bar = view.client:hintBar(holder(view, 400, 30), list); bar:Show()
			draw(view, bar.legend, 32, top + 4 + (i - 1) * 130 + (n - 1) * 62, 1.5 / unit)
		end
		view:check()
	end
	top = top + 416

	-- ---------------------------------------------------------------- scroll bars
	top = top + 8
	heading("On a scroll bar, and the button that skips a film", "Scroll bar: real size and three times as large, on a dark and a light window. Film: real size, and twice as large while the button is held. Its words keep the font of the game, which this drawing does not have.")
	for i, dark in ipairs({ true, false }) do
		local view = open("Letters", dark)
		local x = 16 + (i - 1) * 270
		block(x, top, 258, 190, view:color("surfaceContainer"), 12)
		for n, large in ipairs({ 1, 3 }) do
			local thumb = holder(view, 8, 60)
			local hint = view.client:hintScroll(thumb)
			local cx, cy = x + (n == 1 and 60 or 170), top + 95
			block(cx - 4 * unit * large, top + 12, 8 * unit * large, 166, view:color("surfaceContainerHighest"), 4 * large)
			block(cx - 4 * unit * large, cy - 26 * large, 8 * unit * large, 52 * large, view:color("primary"), 4 * large)
			draw(view, hint, cx - 16 * unit * large, cy - 16 * unit * large, large)
		end
		view:check()
	end
	for i, kind in ipairs({ "Letters", "Reverse" }) do
		local view = open(kind, true)
		local x, button = 560 + (i - 1) * 338, view.client.env.GamepadMovieSkipButton
		block(x, top, 326, 190, "linear-gradient(120deg,#0a0c12,#4b3a2c 60%,#171310)", 12)
		view.client:film("movie"); view.client:update(0.02)
		draw(view, button, x + 24, top + 26)
		button.scripts.OnClick(button, "LeftButton", true); view.client:update(0.2)
		draw(view, button, x + 40, top + 90, 2)
		view:check()
	end
	top = top + 206

	local here = io.popen("cd"):read("*l"):gsub("\\", "/"):gsub(" ", "%%20")
	local fonts = "file:///" .. here .. "/Media/Fonts/"
	local file = assert(io.open(out, "wb"))
	file:write((([[<!doctype html><meta charset=utf-8><style>
@font-face{font-family:R;font-weight:400;src:url(FONTSRoboto-Regular.ttf)}@font-face{font-family:R;font-weight:500;src:url(FONTSRoboto-Medium.ttf)}@font-face{font-family:I;src:url(FONTSIcons-Outlined.ttf)}
html{background:#fff}body{margin:0}div{position:absolute;box-sizing:border-box;white-space:pre}.c{display:flex;width:100%;height:100%}
</style><div style="left:0;top:0;width:WIDTHpx;height:TOPpx">]]):gsub("FONTS", function() return fonts end):gsub("WIDTH", tostring(widest)):gsub("TOP", tostring(top))))
	file:write(table.concat(html, "\n"), "</div>")
	file:close()
	print(widest .. " " .. top)
end
