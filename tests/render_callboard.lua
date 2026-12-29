return function(open, client)
	local b = client.board
	local function start(set, wide, high)
		for key, value in pairs(set or {}) do b.state[key] = value end
		if wide then local place = b.ns.Account("window"); place.width, place.height = wide, high or 535 end
		local w = b.open(set and set.chosen)
		w:ClearAllPoints(); w:SetPoint("CENTER", 0, 60)
		b.refresh()
		return w
	end
	-- Something of everything: a new row, a chosen one, a faded one and one that was asked.
	function open.callboard() start({ chosen = "g2", stale = true, filters = 2, actions = { ["Kess Vale"] = "Asked 12s" } }, 458, 640) end
	function open.callboardwide() start({ actions = { ["Aelwyn"] = "Invited you" } }, 800, 640) end
	function open.callboardnarrow() start({ filters = 12 }, 420, 360) end
	local none = { groups = {}, players = {}, recent = {}, sellers = {}, hidden = 6, otherLevels = 0, listingState = "ready", category = 2 }
	function open.callboardempty() start({ result = none, filters = 2 }) end
	function open.callboardsearching() start({ result = none, search = "searching", canSearch = false }) end
	function open.callboardprompt() b.prompt() end
	function open.callboardtab() client:finder(2); client:event("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle") end
	function open.callboardtoast() b.ns.SetAccount("alerts", true); b.ns.Fire("SETTING_CHANGED", "alerts"); b.toasts:AddAlert({ title = "Scarlet Monastery", text = b.ns.Rows.WithClass("Torvald Marr", "WARRIOR") .. "\nneeds healer" }) end
end
