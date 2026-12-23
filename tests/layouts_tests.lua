-- (0.25.0) Window layouts (Layouts.lua; research/WINDOW-LAYOUTS.md in wow_addon_notes, S14): saved by name,
-- loaded, deleted, and a default per place that loads by itself when the auction house or a profession window opens.
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local L = CB.Layouts
local main, order, lw = _G.CraftingBuddyFrame, _G.CraftingBuddyOrder, L.window


print("== save, load and delete a layout by name")
do
	CB.db.layouts, CB.db.layout, CB.db.defaultLayouts = nil, nil, nil
	W.fire("AUCTION_HOUSE_CLOSED"); W.fire("TRADE_SKILL_CLOSE")
	main:Show(); order:Show()
	W.placeAt(main, 100, 700); W.placeAt(order, 600, 650)
	local UI = CB.UI
	UI.Minimize(order, true)
	check(L.Save("Shop") and CB.db.layouts.Shop and CB.db.layout == "Shop", "saved under a name; it is the layout in use")
	local lay = CB.db.layouts.Shop
	check(lay.CraftingBuddyFrame.open == true and lay.CraftingBuddyFrame.x == 100 and lay.CraftingBuddyFrame.y == 700, "the main window: open, at (100, 700)")
	check(lay.CraftingBuddyOrder.open == true and lay.CraftingBuddyOrder.min == true and lay.CraftingBuddyOrder.x == 600, "Shopping: open, folded, at 600")
	check(lay.CraftingBuddyCrafter and not lay.CraftingBuddyCrafter.open, "the Crafting window: in the layout, closed")
	check(lay.CraftingBuddySettings == nil and lay.CraftingBuddyLayouts == nil, "the settings and the Layouts windows are not part of a layout")
	-- moved, closed and unfolded since; the layout brings them back
	UI.Minimize(order, false)
	order:Hide(); main:Hide()
	W.placeAt(main, 10, 300)
	_G.CraftingBuddyCrafter:Show()
	check(L.Load("Shop") == true, "loaded")
	local pt, rel, relPt, x, y = main:GetPoint(1)
	check(main:IsShown() and pt == "TOPLEFT" and rel == UIParent and relPt == "BOTTOMLEFT" and x == 100 and y == 700, "the main window is anchored back at (100, 700), open")
	check(order:IsShown() and order.minimized == true, "Shopping open and folded again")
	check(not _G.CraftingBuddyCrafter:IsShown(), "the Crafting window, open before the load, closed as the layout had it")
	-- (0.35.0) expanded in the layout, folded now: it comes back expanded
	UI.Minimize(main, true)
	L.Load("Shop")
	check(main.minimized == false and order.minimized == true, "each window minimized or expanded as the layout has it")
	local states, open, folded = L.States("Shop")
	check(open == 2 and folded == 1 and #states >= 2, "the layout's states: 2 open, 1 minimized")
	check(L.Load("Nope") == false, "a name not saved: false")
	W.slash("layout save Evening")
	check(CB.db.layouts.Evening ~= nil and lastChat("\"Evening\" saved") ~= nil, "/cb layout save <name>")
	W.slash("layout list")
	check(lastChat("window layouts %(2%): Evening, Shop") ~= nil, "/cb layout list: the names in order")
	W.slash("layout delete Evening")
	check(CB.db.layouts.Evening == nil and lastChat("\"Evening\" deleted") ~= nil, "/cb layout delete <name>")
	UI.Minimize(order, false); order:Hide()
end

print("== a default per place loads by itself when the place opens, once, not while paused")
do
	order:Hide(); main:Hide()
	W.slash("layout default Shop")
	check(CB.db.defaultLayouts.ah == "Shop" and lastChat("loads by itself whenever the auction house opens") ~= nil, "/cb layout default <name>: the default at the auction house")
	W.fire("AUCTION_HOUSE_SHOW")
	check(main:IsShown() and order:IsShown() and lastChat("\"Shop\" loaded for the auction house") ~= nil, "the auction house opens: the layout loads and chat says so")
	main:Hide()
	W.fire("AUCTION_HOUSE_SHOW")
	check(not main:IsShown(), "a second show while it stays open does not load it again")
	W.fire("AUCTION_HOUSE_CLOSED"); W.fire("AUCTION_HOUSE_SHOW")
	check(main:IsShown(), "closed and opened again: it loads again")
	W.fire("AUCTION_HOUSE_CLOSED")
	main:Hide(); order:Hide()
	CB.SetPaused(true, true)
	W.fire("AUCTION_HOUSE_SHOW")
	check(not main:IsShown(), "paused: nothing loads")
	W.fire("AUCTION_HOUSE_CLOSED")
	CB.SetPaused(false, true)
	W.slash("layout default Shop prof")
	check(CB.db.defaultLayouts.prof == "Shop", "the same layout can be the default at a profession window")
	W.fire("TRADE_SKILL_SHOW")
	check(main:IsShown() and lastChat("loaded for a profession window") ~= nil, "a profession window opening loads it")
	W.fire("TRADE_SKILL_CLOSE")
	W.slash("layout default off prof")
	check(CB.db.defaultLayouts.prof == nil, "/cb layout default off prof clears it")
	W.slash("layout default ah")
	check(lastChat("\"Shop\" loads by itself whenever the auction house opens") ~= nil, "/cb layout default ah says what the place has")
	-- the Layouts window: name box and Save, a row per layout with AH / Prof buttons and an x
	L.Toggle()
	check(lw:IsShown() and _G.CraftingBuddyLayoutRow1 and _G.CraftingBuddyLayoutRow1.layout == "Shop", "the Layouts window lists Shop")
	local r = _G.CraftingBuddyLayoutRow1
	check(r.place.ah.isDefault == true and r.place.prof.isDefault == false, "the AH button is marked as the default")
	W.press(function() r.place.prof:GetScript("OnClick")(r.place.prof) end)
	check(CB.db.defaultLayouts.prof == "Shop" and r.place.prof.isDefault == true, "a click on Prof makes it the default there")
	W.press(function() r.place.prof:GetScript("OnClick")(r.place.prof) end)
	check(CB.db.defaultLayouts.prof == nil, "a second click clears it")
	_G.CraftingBuddyLayoutName:SetText("Night")
	W.press(function() _G.CraftingBuddyLayoutSave:GetScript("OnClick")(_G.CraftingBuddyLayoutSave) end)
	check(CB.db.layouts.Night ~= nil and _G.CraftingBuddyLayoutRow1.layout == "Night" and _G.CraftingBuddyLayoutRow2.layout == "Shop", "Save with a name in the box: a new row, in order")
	W.press(function() _G.CraftingBuddyLayoutRow1.del:GetScript("OnClick")(_G.CraftingBuddyLayoutRow1.del) end)
	check(CB.db.layouts.Night == nil and _G.CraftingBuddyLayoutRow1.layout == "Shop", "the x deletes it")
	-- (0.66.1) a click on Save takes the focus from the box first; the typed name must survive that and a refresh
	local box = _G.CraftingBuddyLayoutName
	box:SetText("None")
	local lost = box:GetScript("OnEditFocusLost"); if lost then lost(box) end
	L.Refresh()
	check(box:GetText() == "None", "a new name typed in the box survives losing focus and a refresh")
	W.press(function() _G.CraftingBuddyLayoutSave:GetScript("OnClick")(_G.CraftingBuddyLayoutSave) end)
	check(CB.db.layouts.None ~= nil and CB.db.layouts.Shop ~= nil and CB.db.layout == "None", "Save without Enter saves the typed name, not the one in use")
	W.press(function() _G.CraftingBuddyLayoutRow1.del:GetScript("OnClick")(_G.CraftingBuddyLayoutRow1.del) end)
	check(CB.db.layouts.None == nil, "and it can be deleted again")
	W.press(function() r.del:GetScript("OnClick")(r.del) end)
	check(CB.db.layouts.Shop == nil and CB.db.defaultLayouts.ah == nil and not r:IsShown(), "deleting the default layout clears it as a default too")
	lw:Hide()
	check(_G.CraftingBuddyLayoutsButton ~= nil, "the main window has a Layouts button")
	main:Hide(); order:Hide()
	CB.db.layouts, CB.db.layout, CB.db.defaultLayouts = nil, nil, nil
end
