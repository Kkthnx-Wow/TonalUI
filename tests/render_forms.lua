return function(open, client)
	function open.report() client:report("Torvald", { "Text Chat", "Spam and Advertisement", "Harassment", "Hate Speech" }) end
	for _, kind in ipairs({ "Create", "Edit", "Import" }) do
		open["loadout" .. kind:lower()] = function() client:loadout(kind).NameControl.EditBox:SetText("Deep Shadow") end
	end
end
