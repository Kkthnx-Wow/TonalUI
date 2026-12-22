-- window=auction (browsing), auctionitem, auctiongoods, auctionsell, auctionempty, auctionstack, auctionmine, auctionbids, auctionoffer, auctionask, posting in render.lua.
return function(open, client)
	local function rows(make, count) local out = {}; for i = 1, count or 14 do out[i] = make(i) end return out end
	local NAMES = { "Silk Cloth", "Greater Healing Potion of the Very Long Name That Has No End Whatsoever at All", "Copper Bar", "Linen Bag", "Wool Cloth", "Mageweave Robe of the Eagle" }
	local browse = function(i) return { { i == 3 and 120 or 1234 * i * i * 7, own = i == 2, gray = i == 5 }, { NAMES[i % 6 + 1], "Icon" .. i % 7 + 1 }, { tostring(i * 37), gray = i == 5 }, i % 4 == 1 } end
	local offers = function(i) return { i % 3 ~= 0 and { 9000 * i, gray = i % 2 == 0, green = i == 4 }, { 12345 * i, own = i == 3 }, { i == 4 and "High Bidder" or "", gray = true }, i == 2, { i % 2 == 0 and "Very Long" or "Short", gray = true } } end
	local goods = function(i) return { { 4200 + i * 11, own = i == 2 }, { tostring(i * 20) } } end
	local sell = function(i) return { i % 3 ~= 0 and { 9000 * i, gray = true }, { 12345 * i, own = i == 3 }, { tostring(i) } } end
	local mine = function(i) return { { NAMES[i % 6 + 1], "Icon" .. i % 7 + 1 }, i % 2 == 0 and { 9000 * i, gray = true }, { 12345 * i }, { "23h", gray = true } } end
	local ROBE, SILK = { "Mageweave Robe of the Eagle", "Icon3", 3, true }, { "Silk Cloth", "Icon1", 1 }
	local ITEMS = { { "All Auctions" }, { "Silk Cloth", "Icon1" }, { "Mageweave Robe of the Eagle", "Icon3" }, { "Copper Bar", "Icon5" } }
	function open.auction() client:auction("browse", { rows = rows(browse, 20), chosen = 2 }) end
	function open.auctionitem() client:auction("item", { rows = rows(offers, 9), chosen = 2, item = ROBE }) end
	function open.auctiongoods() client:auction("goods", { rows = rows(goods), chosen = 1, item = SILK }) end
	function open.auctionsell() client:auction("sell", { rows = rows(sell), item = ROBE }) end
	function open.auctionempty() client:auction("sell") end
	function open.auctionstack() client:auction("sellgoods", { rows = rows(sell), item = SILK }) end
	function open.auctionmine() client:auction("mine", { rows = rows(mine), chosen = 3, items = ITEMS }) end
	function open.auctionbids() client:auction("bids", { rows = rows(mine, 4), chosen = 1, items = ITEMS }) end
	function open.auctionoffer() client:auction("offer", { rows = rows(offers, 6), chosen = 1, items = ITEMS, open = 3, item = ROBE }) end
	function open.auctionask() client:auction("ask", { rows = rows(browse) }) end
	function open.posting() client:posting(7) end
end
