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

print("== sold, in the mail (0.37.0): the buyer-found line counts a sale before its gold comes, once")
do
	local ah = W.ah
	S.DB().soldWaiting = {}
	L.Add(GLOVES, 3, 10000, "craft")
	-- the Auctions tab read: two gloves up at 3g each
	ah.owned = { { auctionID = 9301, itemID = GLOVES, quantity = 1, unitPrice = 30000, timeLeftSeconds = 80000 },
		{ auctionID = 9302, itemID = GLOVES, quantity = 1, unitPrice = 30000, timeLeftSeconds = 80000 } }
	W.fire("AUCTION_HOUSE_SHOW")
	C_AuctionHouse.QueryOwnedAuctions({}); W.run(1)
	check(S.owned[9301] and S.owned[9301].price == 30000, "the auctions up are known with their price")
	W.fire("AUCTION_HOUSE_CLOSED")
	W.buyerFound("Black Mageweave Gloves")
	check(S.WaitingUnits(GLOVES) == 1, "the chat line: 1 glove sold, waiting for its mail")
	local list, tot = St.Rows(30)
	local g
	for _, r in ipairs(list) do if r.id == GLOVES then g = r end end
	check(g and g.inMail == 1 and tot.inMail == 1, "the stats: 1 in the mail")
	local each = math.floor(30000 - 1500 - L.GetCost(GLOVES) + 0.5) -- (the ledger's average cost of a glove)
	check(g.pending == each and tot.pending == g.pending, "its expected profit: 3g less the 5% cut less the average cost: " .. tostring(g.pending))
	check(g.sold == 1, "Sold unchanged until the gold is taken")
	-- the tab read again: the auction shows Sold, with its number: the same sale, not a second
	ah.owned = { { auctionID = 9301, itemID = GLOVES, quantity = 1, sold = true, incoming = 30000 },
		{ auctionID = 9302, itemID = GLOVES, quantity = 1, unitPrice = 30000, timeLeftSeconds = 80000 } }
	W.fire("AUCTION_HOUSE_SHOW")
	C_AuctionHouse.QueryOwnedAuctions({}); W.run(1)
	W.fire("AUCTION_HOUSE_CLOSED")
	check(S.WaitingUnits(GLOVES) == 1, "the tab shows it Sold: still one")
	-- a second buyer-found line with no auction left to match (the tab not read since): one unit, the price from the reading
	S.owned = {}
	W.buyerFound("Black Mageweave Gloves")
	check(S.WaitingUnits(GLOVES) == 2, "a second line, no auction read: counted as one unit")
	list = St.Rows(30)
	for _, r in ipairs(list) do if r.id == GLOVES then g = r end end
	check(g.inMail == 2 and g.pending == nil, "2 in the mail; the second has no price yet, so the profit is not guessed")
	-- the tab read once more: the second shows Sold too, under its own number: it replaces the chat entry
	ah.owned = { { auctionID = 9301, itemID = GLOVES, quantity = 1, sold = true, incoming = 30000 },
		{ auctionID = 9302, itemID = GLOVES, quantity = 1, sold = true, incoming = 30000 } }
	W.fire("AUCTION_HOUSE_SHOW")
	C_AuctionHouse.QueryOwnedAuctions({}); W.run(1)
	W.fire("AUCTION_HOUSE_CLOSED")
	list = St.Rows(30)
	for _, r in ipairs(list) do if r.id == GLOVES then g = r end end
	check(S.WaitingUnits(GLOVES) == 2 and g.pending == 2 * each, "both named by the tab: still 2, both priced: " .. tostring(g.pending))
	-- the gold taken from the mail: a sale, and one fewer in the mail
	W.fire("MAIL_SHOW")
	W.inbox = { { sender = "Auction House", subject = "Auction successful: Black Mageweave Gloves", money = 28500,
		invoice = { kind = "seller", itemName = "Black Mageweave Gloves", buyer = "Someone", bid = 30000, deposit = 300, consignment = 1500, count = 1 } } }
	TakeInboxMoney(1); W.run(1)
	list, tot = St.Rows(30)
	for _, r in ipairs(list) do if r.id == GLOVES then g = r end end
	check(g.sold == 2 and g.inMail == 1 and tot.inMail == 1, "its gold taken: 2 sold, 1 still in the mail")
	St.frame:Show()
	check(St.ui.total:GetText():find("1 sold, in the mail", 1, true) ~= nil, "the total line says so: " .. St.ui.total:GetText())
	St.frame:Hide()
	W.buyerFound(W.items[2589].name)
	check(S.WaitingUnits(2589) == 0, "a buyer found for an item Crafting Buddy does not know: nothing")
	S.DB().soldWaiting = {}
	CB.db.ledger.lots[GLOVES] = nil
	L.Add(GLOVES, 1, 10200, "craft")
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

print("== a session is the time between logouts: a /reload keeps it")
do
	local S = CB.Sales
	W.fire("PLAYER_ENTERING_WORLD", true, false)
	local start = CB.Char().sessionAt
	check(start and S.loginAt == start, "a login starts the session")
	W.now = W.now + 600
	W.fire("PLAYER_ENTERING_WORLD", false, true)
	check(CB.Char().sessionAt == start and S.Spans().session == start, "a /reload 10 minutes later keeps it")
	W.fire("PLAYER_ENTERING_WORLD", true, false)
	check(CB.Char().sessionAt == time(), "the next login starts a new one")
end
