-- The whole screen with a controller, chat and minimap: luajit tests/render.lua out.html chatpad or padall [size=1.4] [dark=false] [icons=folder] [style=Shapes]
-- At 1080p and 1440p, each with the chat at rest and with the focus while typing, half as large, and the corner with the chat in its real size.
-- Our parts have the size of the screen and the game's that of its interface, so it draws with the scale of every frame. The world, the map and the caret are only hinted at.
-- all: with buffs, debuffs, quests, experience and reputation, and once with quick settings open.
return function(Fake, out, set, all)
	local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3, HIGHLIGHT = 4 }
	local STRATA = { WORLD = 0, BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
	local AT = { TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 }, BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 } }
	local html, top, widest = {}, 16, 0
	local function put(...) html[#html + 1] = string.format(...) end
	local function text(x, y, size, words) put("<div style='left:%dpx;top:%dpx;font:500 %dpx R;color:#1b1c20'>%s</div>", x, y, size, words) end

	local function open(height, tabs)
		-- What one unit of the game's interface is in pixels: by itself it goes no lower than 0.64.
		local unit = math.max(0.64, 768 / height) * height / 768
		local client = Fake.new({ gamepad = true, height = height, pad = { icons = set.style or "Letters", legend = true, scale = unit },
			saved = { version = 1, profiles = { Default = { ["theme.dark"] = set.dark ~= "false", ["size.scale"] = tonumber(set.size) or 1 } } } })
		local T, env, pixel = client:loadAll(), client.env, {}
		pixel[T.HUD.Root] = true
		local function per(w)
			local by = 1
			while w do
				if pixel[w] then return by end
				if w == env.UIParent then return by * unit end
				by, w = by * (w.isFrame and w.scale or 1), w.parent
			end
			return by * unit
		end
		T.Bars.Scaled = per
		local layer = T.HUD.Layer
		T.HUD.Layer = function(parent)
			-- It is measured while it is made, so it has to be known before.
			local create = env.CreateFrame
			env.CreateFrame = function(...) local f = create(...); pixel[f] = true; env.CreateFrame = create; return f end
			return layer(parent)
		end
		local view = { client = client, T = T, per = per, unit = unit }
		-- The stand-in leaves the scale out of its sums, and the row of names asks for this width.
		local dock = env.GENERAL_CHAT_DOCK
		dock.GetWidth = function() local l, _, r, _, by = view.rect(dock); return (r - l) / by end
		function view.rect(w)
			if w.fixed or w == env.UIParent then return 0, 0, client.width, client.height, unit end
			local by, xs, ys = per(w), {}, {}
			if w.kind == "Texture" then by = by * (w.scale or 1) end
			-- The part of a bar that is full.
			if w.parent and w.parent.fill == w then
				local bar, l, b, r, t = w.parent, view.rect(w.parent)
				local share = bar.most > bar.least and (bar.value - bar.least) / (bar.most - bar.least) or 0
				return l, b, l + (r - l) * math.max(0, math.min(1, share)), t, by
			end
			if w.scrollOwner then
				local l, _, _, t = view.rect(w.scrollOwner)
				l = l - (w.scrollOwner.across or 0) * by
				return l, t - (w.height or 0) * by, l + (w.width or 0) * by, t, by
			end
			for point, p in pairs(w.points) do
				local l, b, r, t = view.rect(p.rel)
				local to, from = AT[p.relPoint], AT[point]
				xs[from[1]], ys[from[2]] = l + (r - l) * to[1] + p.x * by, b + (t - b) * to[2] + p.y * by
			end
			local width, high = (w.width or 0) * by, (w.height or 0) * by
			if w.kind == "FontString" then
				if width == 0 then width = w:GetStringWidth() * by end
				if high == 0 then high = w:lineHeight() * by end
			end
			local function span(at, size)
				if at[0] and at[1] then return at[0], at[1] end
				if at[0] and at[0.5] then return at[0], 2 * at[0.5] - at[0] end
				if at[0] then return at[0], at[0] + size end
				if at[1] then return at[1] - size, at[1] end
				return (at[0.5] or 0) - size / 2, (at[0.5] or 0) + size / 2
			end
			local l, r = span(xs, width)
			local b, t = span(ys, high)
			return l, b, r, t, by
		end
		client:event("PLAYER_LOGIN"); client:settle(); client:event("PLAYER_ENTERING_WORLD"); client:settle()
		for _, name in ipairs(tabs or {}) do env.FCF_OpenNewWindow(name) end
		local n = 0
		for b, name in ipairs({ "topBar", "leftBar", "rightBar", "bottomBar" }) do
			for _, button in ipairs(client:padBar(name).actionButtons) do
				if button:GetID() > 0 then
					n = n + 1
					if (n + b) % 5 > 0 then client:padAction(button, { icon = "Icon" .. n % 18 + 1, spell = n, range = true }) end
				end
			end
		end
		client:trigger(nil)
		client:padLegend("GAMEPLAY")
		client:settle()
		return view
	end

	-- Lines of talk, as the window would draw them, from the bottom up.
	local TALK = { { "[Trade] Seriane: WTS Copper Bar x20", 1, 0.75, 0.75 }, { "Torvald says: The mine is east of the farm, follow the road and stay left of the river.", 1, 1, 1 }, { "You receive loot: [Linen Cloth]x2.", 0, 0.67, 0 },
		{ "[Party] Kess: ready when you are", 0.67, 0.67, 1 }, { "Aelwyn whispers: are you coming along?", 1, 0.5, 1 } }
	local function window(view) return view.client.env.ChatFrame1 end
	-- The game draws them itself. The page breaks and stacks them.
	local function talk(view)
		local window = window(view)
		local l, b, r, t = view.rect(window)
		put("<div style='left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;display:flex;flex-direction:column;justify-content:flex-end;font:400 %.1fpx/1.2 R'>", l, view.client.height - t, r - l, t - b, window.fontSize * view.unit)
		for _, one in ipairs(TALK) do put("<span style='white-space:normal;color:rgb(%d,%d,%d)'>%s</span>", one[2] * 255, one[3] * 255, one[4] * 255, one[1]) end
		put("</div>")
	end

	-- The game's pointer beside the typing field, 32 wide and with its right side 10 inside the field (SmartNavigation.xml:59-63). Only its place is right.
	local function pointer(view)
		local box = view.client.focus
		if not box then return end
		local l, b, _, t = view.rect(box)
		local size = 32 * view.unit
		put("<div style='left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;background:#e8c860;clip-path:polygon(0 30%%,60%% 30%%,60%% 10%%,100%% 50%%,60%% 90%%,60%% 70%%,0 70%%)'></div>", l + 10 * view.unit - size, view.client.height - (b + t) / 2 - size / 2, size, size)
	end

	local function radius(file, width) return file:find("Circle") and width / 2 or file:find("IconShape") and width * 9 / 64 or 0 end
	local function draw(view)
		local client, items = view.client, {}
		for order, w in ipairs(client.widgets) do
			local at, alpha, own = w, 1, true
			while at and at.shown do
				if own then alpha = alpha * at.alpha end
				if at.ownAlpha then own = false end
				if at == client.env.UIParent or at == view.T.HUD.Root then break end
				at = at.parent
			end
			local inside = at and at.shown and (at == client.env.UIParent or at == view.T.HUD.Root)
			if inside and not w.isFrame and w.kind ~= "MaskTexture" and alpha > 0.002 and w.layer ~= "HIGHLIGHT" and w ~= w.parent.Pushed and w ~= w.parent.Highlight then
				items[#items + 1] = { w = w, alpha = alpha, order = order, z = (STRATA[w.parent.strata] or 3) * 1e9 + w.parent.level * 1e6 + (LAYER[w.layer] or 2) * 1e5 + (w.kind == "FontString" and 5e4 or 0) + ((w.sub or 0) + 8) * 1e3 }
			end
		end
		table.sort(items, function(a, b) if a.z ~= b.z then return a.z < b.z end return a.order < b.order end)
		local map = client.env.Minimap
		local ml, mb, mr, mt = view.rect(map)
		local seen
		local function world() put("<div style='left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;border-radius:%dpx;background:radial-gradient(circle at 40%% 60%%,#6f8f57,#3f5a3b 60%%,#2f5f78)'></div>", ml, client.height - mt, mr - ml, mt - mb, view.T.dp(12)) end
		local level = (STRATA[map.strata] or 3) * 1e9 + map.level * 1e6
		for _, item in ipairs(items) do
			local w = item.w
			if not seen and item.z >= level then seen = true; world() end
			local l, b, r, t, by = view.rect(w)
			local c = w.painted or { 1, 1, 1 }
			local rgb = ("rgb(%d,%d,%d)"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5)
			local style = ("left:%.3fpx;top:%.3fpx;width:%.3fpx;height:%.3fpx;opacity:%.3f;"):format(l, client.height - t, math.max(0, r - l), math.max(0, t - b), item.alpha)
			-- A row that scrolls cuts what is outside of it.
			local up = w.parent
			while up and not up.scrollOwner and not up.clips do up = up.parent end
			if up then
				local cl, cb, cr, ct = view.rect(up.scrollOwner or up)
				style = style .. ("clip-path:inset(%.1fpx %.1fpx %.1fpx %.1fpx);"):format(t - ct, r - cr, cb - b, cl - l)
			end
			local file = tostring(w.texture)
			if w.kind == "FontString" then
				if (w.text or "") ~= "" and w.font then
					local family = w.font:find("Icons%-Filled") and "F" or w.font:find("Icons") and "I" or "R"
					-- A name that is cut has dots at its end, as in the game.
					local cut = family == "R" and (w.width or 0) > 0 and w:GetUnboundedStringWidth() > w.width
					put("<div style='%scolor:%s;font:%d %.2fpx/%s %s,sans-serif;%s'><span class='%s' style='justify-content:%s'>%s</span></div>", style, rgb, w.font:find("Medium") and 500 or 400, w.fontSize * by, family == "R" and ("%.1fpx"):format(t - b) or "1", family,
						cut and "overflow:hidden;text-overflow:ellipsis;" or "", cut and "" or "c", (w.justify == "LEFT" or w.points.LEFT and not w.points.RIGHT) and "start" or "center", (w.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
				end
			elseif not w.texture or file == "Color" and c.clear then
			elseif file:match("^Icon%d+$") then
				put("<div style='%sborder-radius:%.1fpx;background:%s'></div>", style, w.mask and radius(tostring(w.mask.texture), r - l) or 0, set.icons and ("url(%s/%s.png) center/114%%"):format(set.icons, file) or ("hsl(%d,35%%,42%%)"):format(file:match("%d+") * 67 % 360))
			elseif file:find("^ui%-debuff%-border") then
				-- The game's own border, only hinted at.
				put("<div style='%sbox-shadow:inset 0 0 0 %.1fpx %s;border-radius:3px;clip-path:inset(%.1fpx)'></div>", style, 6 * by, file:find("curse") and "#9900ff" or "#cc0000", 4 * by)
			elseif file:find("Ring%d") then
				local drawn, line = file:match("Ring(%d+)%-(%d+)")
				local pixels = (w.slice + 1) * by
				put("<div style='%sbox-shadow:inset 0 0 0 %.3fpx %s;border-radius:%.2fpx'></div>", style, tonumber(line) * pixels / tonumber(drawn), rgb, pixels)
			elseif file:find("Shadow") then
				local reach = view.T.dp(24 * (w.parent.size or 1))
				put("<div style='%s'><div style='inset:%dpx;background:%s;border-radius:%dpx;box-shadow:0 0 %dpx %s'></div></div>", style, reach, rgb, reach, reach, rgb)
			elseif file:find("TonalUI.*Round") then
				put("<div style='%sbackground:%s;border-radius:%.2fpx'></div>", style, rgb, (w.slice + 1) * by)
			elseif file:find("TonalUI") then
				put("<div style='%sbackground:%s;border-radius:%.2fpx'></div>", style, rgb, radius(file, r - l))
			elseif file == "Interface\\Buttons\\WHITE8X8" then
				put("<div style='%sbackground:%s'></div>", style, rgb)
			else
				io.stderr:write("GAME ART " .. file .. "\n")
			end
		end
	end

	local function screen(view, x, y, by, left, low, width, height)
		local client = view.client
		width, height = width or client.width, height or client.height
		put("<div style='left:%dpx;top:%dpx;width:%dpx;height:%dpx;overflow:hidden;border-radius:8px'><div style='left:%.1fpx;top:%.1fpx;width:%dpx;height:%dpx;transform:scale(%.3f);transform-origin:0 0;background:linear-gradient(180deg,#7d93a5,#8fa27e 45%%,#5a6b45 60%%,#3c4a30)'>",
			x, y, width * by, height * by, -(left or 0) * by, -(client.height - height - (low or 0)) * by, client.width, client.height, by)
		draw(view)
		talk(view)
		pointer(view)
		put("</div></div>")
		widest = math.max(widest, x + width * by + 16)
		return height * by
	end

	-- A whole screen, with everything around the playing field.
	local function fill(view)
		local client = view.client
		client.carried = { helpful = {}, harmful = { { icon = "Icon3", kind = "Magic", left = 9 }, { icon = "Icon4", kind = "Poison", left = 130, count = 3 }, { icon = "Icon5", left = 45 }, { icon = "Icon6", kind = Fake.hide("Curse"), left = 20 } } }
		for i = 1, 13 do client.carried.helpful[i] = { icon = "Icon" .. i, left = i % 4 > 0 and i * 290 or nil, count = i % 5 == 0 and i or nil, enchant = i == 1 } end
		client:auras()
		client.shell.faction = { name = "Stormwind", factionID = 72, reaction = 6, currentReactionThreshold = 9000, nextReactionThreshold = 21000, currentStanding = 16000 }
		client:event("UPDATE_FACTION")
		client:quest({ "The Defias Brotherhood", { "Unsent Letter: 0/1", "Defias Messenger slain: 1/1" }, item = true, selected = true })
		client:quest({ "Red Leather Bandanas", { "Red Leather Bandana: 9/15" }, progress = 60 })
		client:quest({ "The People's Militia", { "Defias Pillager slain: 4/20", "Defias Looter slain: 11/20" }, hard = true })
		client:settle()
	end

	if all then
		for _, height in ipairs({ 1080, 1440 }) do
			text(16, top, 18, ("%dp, our size %s. At the right quick settings is open, at half the size."):format(height, set.size or "1"))
			top = top + 32
			local view, quick = open(height), open(height)
			fill(view); fill(quick)
			quick.client:click(quick.client.env.TonalUIQuickToggle)
			quick.client:settle()
			local high = screen(view, 16, top, 1)
			screen(quick, 32 + view.client.width, top, 0.5)
			for _, one in ipairs({ view, quick }) do for _, err in ipairs(one.client.errors) do io.stderr:write("ERROR " .. tostring(err) .. "\n") end end
			top = top + high + 32
		end
	end

	for _, height in ipairs(all and {} or { 1080, 1440 }) do
		local by, x = 0.5, 16
		text(16, top, 18, ("%dp, our size %s. Left at rest, right with the focus of the controller and typing. Below: the same corner in its real size, at the right with more names than fit."):format(height, set.size or "1"))
		top = top + 32
		local high
		local views = {}
		for i, focus in ipairs({ false, true, true }) do
			local view = open(height, i == 3 and { "Whispers", "Trade and services", "Loot and money" } or nil)
			if focus then
				view.client:focusChat()
				view.client:shoulder("left")
				local box = view.client.focus
				if box then
					view.client:typing(box:GetParent(), "on my way", { 0.67, 0.67, 1 })
					local words = box:CreateFontString()
					words:SetFont(box.font or window(view).font, 14); words:SetText("on my way |"); words:SetPoint("LEFT", 60, 0)
				end
				view.client:settle()
			end
			views[i] = view
			if i < 3 then high = screen(view, x, top, by); x = x + view.client.width * by + 16 end
		end
		top, x = top + high + 16, 16
		for _, view in ipairs(views) do
			local wide = math.floor(640 * height / 1080)
			high = screen(view, x, top, 1, 0, 0, wide, math.floor(420 * height / 1080 * (tonumber(set.size) or 1) ^ 0.5))
			x = x + wide + 16
			for _, err in ipairs(view.client.errors) do io.stderr:write("ERROR " .. tostring(err) .. "\n") end
		end
		top = top + high + 32
	end

	local here = io.popen("cd"):read("*l"):gsub("\\", "/"):gsub(" ", "%%20")
	local fonts = "file:///" .. here .. "/Media/Fonts/"
	local file = assert(io.open(out, "wb"))
	file:write((([[<!doctype html><meta charset=utf-8><style>
@font-face{font-family:R;font-weight:400;src:url(FONTSRoboto-Regular.ttf)}@font-face{font-family:R;font-weight:500;src:url(FONTSRoboto-Medium.ttf)}@font-face{font-family:I;src:url(FONTSIcons-Outlined.ttf)}@font-face{font-family:F;src:url(FONTSIcons-Filled.ttf)}
html{background:#fff}body{margin:0}div{position:absolute;box-sizing:border-box;white-space:pre}.c{display:flex;width:100%;height:100%;align-items:center}
</style>]]):gsub("FONTS", function() return fonts end)))
	file:write(table.concat(html, "\n"))
	file:close()
	print(math.ceil(widest) .. " " .. math.ceil(top))
end
