-- Sales.lua and Stats.lua: sales from the mail, posts, returns, crafts; the stats window and My rate.
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local S, St, L, R = CB.Sales, CB.Stats, CB.Ledger, CB.Recipes

local GLOVES = 10024
CB.db.sales = nil
CB.db.ledger.lots[GLOVES] = nil; CB.db.ledger.unknown[GLOVES] = nil
L.Add(GLOVES, 2, 10200, "craft")
W.setBag(GLOVES, 2)

print("== a post by anyone is counted when the house takes it")
do
	W.press(function() C_AuctionHouse.PostItem({ itemID = GLOVES, bag = 1, slot = 1 }, 2, 1, nil, 30000) end)
	W.run(1)
	W.press(function() C_AuctionHouse.PostItem({ itemID = GLOVES, bag = 1, slot = 1 }, 2, 1, nil, 30000) end)
	W.run(1)
	check(S.PostedUnits(GLOVES) == 2 and S.DB().posted[1].deposit == 300, "2 gloves posted, with their deposit")
	W.press(function() C_AuctionHouse.PostItem({ itemID = 2589, bag = 1, slot = 2 }, 2, 1, nil, 100) end)
	W.run(1)
	check(#S.DB().posted == 2, "an item Crafting Buddy does not know is left out")
end

print("== a sale counts when its gold arrives, once")
do
	W.fire("MAIL_SHOW")
	W.inbox = { { sender = "Auction House", subject = "Auction successful: Black Mageweave Gloves", money = 28500,
		invoice = { kind = "seller", itemName = "Black Mageweave Gloves", buyer = "Someone", bid = 30000, deposit = 300, consignment = 1500, count = 1 } } }
	W.chat = {}
	TakeInboxMoney(1); TakeInboxMoney(1) -- (a double click)
	check(#S.DB().sold == 0, "nothing counted before the gold arrives")
	W.run(1)
	local sold = S.DB().sold
	check(#sold == 1 and sold[1].id == GLOVES and sold[1].gross == 30000 and sold[1].cut == 1500, "one sale: 3g, the cut 15s")
	check(sold[1].cost == 10200 and S.Profit(sold[1]) == 30000 - 1500 - 10200, "its cost from the ledger: profit 1g83s")
	check(lastChat("sold 1 Black Mageweave Gloves") ~= nil, "chat says so")
	check(L.Units(GLOVES) == 1, "one glove left in the ledger")
end

print("== a refused take counts nothing; a buyer's invoice is not a sale")
do
	W.inbox = { { sender = "Auction House", subject = "Auction won: Mageweave Cloth", money = 0,
		invoice = { kind = "buyer", itemName = "Mageweave Cloth", count = 20 }, items = { { name = "Mageweave Cloth", itemID = 4338, count = 20 } } } }
	AutoLootMailItem(1)
	W.run(1)
	check(#S.DB().sold == 1, "still one sale")
end

print("== a returned auction: counted when taken, with the deposit lost")
do
	W.inbox = { { sender = "Auction House", subject = "Auction expired: Black Mageweave Gloves", items = { { name = "Black Mageweave Gloves", itemID = GLOVES, count = 1 } } } }
	TakeInboxItem(1, 1)
	W.run(1)
	local back = S.DB().returned
	check(#back == 1 and back[1].id == GLOVES and back[1].n == 1 and back[1].lost == 300, "1 glove back, 3s deposit lost")
end

print("== the stats: made, posted, sold, back, profit; My rate")
do
	table.insert(S.DB().made, { t = time(), id = GLOVES, n = 2, cost = 20400 })
	local list, tot = St.Rows(30)
	local g
	for _, r in ipairs(list) do if r.id == GLOVES then g = r end end
	check(g and g.made == 2 and g.posted == 2 and g.sold == 1 and g.returned == 1, "gloves: 2 made, 2 posted, 1 sold, 1 back")
	check(g.profit == 30000 - 1500 - 10200 - 300, "profit after the cut, the cost and the deposit lost")
	check(tot.profit == g.profit, "the total")
	check(St.MyRate(GLOVES) == 0.5, "my sale rate: 1 of 2")
	check(CB.Window.MyRate(GLOVES) == 0.5, "the main window's My rate column reads it")
	St.frame:Show()
	check(St.ui.rows[1] and St.ui.rows[1]:IsShown(), "the window draws its lines")
	St.ShowExport()
	local text = _G.CraftingBuddyExportBox:GetText()
	check(text:find("Black Mageweave Gloves\t1\t30000\t1500\t10200\t18300", 1, true) ~= nil, "export: one line per sale")
	_G.CraftingBuddyExport:Hide(); St.frame:Hide()
end

print("== a sale with no cost; /cb cost prices it")
do
	CB.db.ledger.lots[GLOVES] = nil
	S.Record("Black Mageweave Gloves", 2, 50000, 2500)
	local sale = S.DB().sold[#S.DB().sold]
	check(sale.unknown == 2 and S.Profit(sale) == nil, "2 units with no lot: profit unknown")
	W.slash("cost " .. GLOVES .. " 1g")
	check(sale.unknown == nil and sale.cost == 20000 and S.Profit(sale) == 27500, "/cb cost: priced, profit 2g75s")
end

print("== a craft goes into made")
do
	local before = #S.DB().made
	CB.Crafter.Crafted(12053, { name = "Black Mageweave Gloves", out = GLOVES, make = 1, reagents = {} })
	check(#S.DB().made == before + 1 and S.DB().made[#S.DB().made].id == GLOVES, "a craft is recorded as made")
end
