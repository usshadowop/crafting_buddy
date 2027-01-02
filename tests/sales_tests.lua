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
	-- (0.84.0) sold at a profit / at a loss, the share, and the average profit
	check(g.won == 1 and g.lostN == 0 and g.wonPct == 1 and g.avgProfit == 18000, "1 at a profit, none at a loss, 1g80s a unit after the lost deposit")
	table.insert(S.DB().sold, { t = time(), id = GLOVES, n = 2, gross = 10000, cut = 500, cost = 20000, ch = "x" })
	table.insert(S.DB().sold, { t = time() - 86400, id = GLOVES, n = 1, gross = 10000, cut = 500, cost = 0, unknown = 1, ch = "x" }) -- (before any craft of it)
	table.insert(S.DB().sold, { t = time() - 40 * 86400, id = GLOVES, n = 5, gross = 10000, cut = 500, cost = 0, ch = "x" })
	CB.Fire("CB_SALES", GLOVES)
	local r = St.Record(GLOVES)
	check(r and r.won == 1 and r.lostN == 2 and math.abs(r.wonPct - 1 / 3) < 0.001, "2 at a loss; a sale of unknown cost is in neither, one of 40 days ago not in the 30 days")
	check(r and math.abs(r.avgProfit - (18300 - 10500 - 300 * 3 / 4) / 3) < 0.01, "the average, with the known units' part of the deposits: " .. tostring(r and r.avgProfit))
	check(St.RecordText(r):find("1/2", 1, true) and St.RecordText(r):find("33%%"), "the main window's cell: " .. St.RecordText(r))
	local u = S.DB().sold[#S.DB().sold - 1]
	u.t = time()
	CB.Fire("CB_SALES", GLOVES)
	check(St.Record(GLOVES).lostN == 3, "a sale of unknown cost after a craft is taken at the average craft cost")
	u.t = time() - 86400
	CB.Fire("CB_SALES", GLOVES)
	check(St.Record(99999) == nil, "nothing sold: nothing")
	-- sell-through and net profit a craft: 4 sold, 2 crafted here (the others before); then 8 crafted
	check(r.sellThrough == 1, "sell-through is at most 100%")
	S.DB().made[#S.DB().made].n = 8
	CB.Fire("CB_SALES", GLOVES)
	r = St.Record(GLOVES)
	check(r.sellThrough == 0.5 and math.abs(r.perCraft - r.avgProfit * 4 / 8) < 0.01, "4 of 8 crafted sold, the profit over all 8: " .. tostring(r.perCraft))
	local was = r
	S.DB().soldWaiting.x = { id = GLOVES, n = 2, t = time(), price = 30000 }
	CB.Fire("CB_SALES", GLOVES)
	r = St.Record(GLOVES)
	local each = CB.House.Net(15000) - (L.GetCost(GLOVES) or S.CraftCost(GLOVES, time()))
	check(r.sellThrough == 0.75 and r.won == was.won + (each >= 0 and 2 or 0) and r.lostN == was.lostN + (each < 0 and 2 or 0), "(0.93.0) 2 more sold, not paid out yet: counted at a profit or a loss")
	check(math.abs(r.avgProfit - (18300 - 10500 + 2 * each - 300 * 5 / 6) / 5) < 0.01 and math.abs(r.perCraft - r.avgProfit * 6 / 8) < 0.01, "and in the average and the profit per craft: " .. r.avgProfit)
	check(r.sold == was.sold + 2 and math.abs(r.net - was.net - CB.House.Net(30000)) < 0.01 and St.RecordWords(r):find("2 of them not paid out yet", 1, true), "(0.94.0) Sold and Revenue count them")
	check(St.Export(30):find("\t30000\t1500\t[^\n]*\tnot yet") ~= nil, "the export has the unpaid sale, marked")
	local p1 = S.ProfitSince(time() - 60)
	S.DB().soldWaiting.y = { id = GLOVES, n = 1, t = time(), price = 15000 }
	check(math.abs(S.ProfitSince(time() - 60) - p1 - each) < 0.01, "the money lines' profit counts an unpaid sale")
	S.DB().soldWaiting.y = nil
	S.DB().soldWaiting.x.price = nil
	CB.Fire("CB_SALES", GLOVES)
	r = St.Record(GLOVES)
	check(r.sellThrough == 0.75 and r.won == was.won and r.lostN == was.lostN, "no price known: sold, neither at a profit nor at a loss")
	check(r.sold == was.sold + 2 and r.net == was.net and r.avg == was.avg, "and it does not pull the average price down")
	S.DB().soldWaiting.x = nil
	local keep = S.DB().sold
	S.DB().sold = {}
	CB.Fire("CB_SALES", GLOVES)
	r = St.Record(GLOVES)
	check(r.sellThrough == 0 and r.perCraft == -300 / 8 and r.wonPct == nil and St.RecordWords(r):find("0 sold of 8", 1, true), "none sold: only the lost deposits")
	S.DB().sold = keep
	S.DB().made[#S.DB().made].n = 2
	for _ = 1, 3 do table.remove(S.DB().sold) end
	CB.Fire("CB_SALES", GLOVES)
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
	check(g.sold == 2, "Sold counts it at once")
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
	check(g.sold == 3 and g.inMail == 1 and tot.inMail == 1, "its gold taken: still 3 sold, 1 of them in the mail")
	St.frame:Show()
	local mail, sold = St.ui.mail:GetText(), St.ui.total:GetText()
	check(mail:find("not paid out yet:|r 1 sold", 1, true) and mail:find("Revenue") and mail:find("Profit"), "the mail line says so, revenue and profit by name: " .. mail)
	check(sold:find("Revenue") and sold:find("Profit"), "and the totals: " .. sold)
	_G.CraftingBuddyCrafter:Show(); CB.Crafter.Draw()
	local short = CB.Crafter.ui.money:GetText()
	check(short:find("30 days", 1, true) and short:find("not paid out yet") and select(2, short:gsub("Revenue", "")) == 2 and select(2, short:gsub("Profit", "")) == 2, "the crafting window has both in short: " .. short)
	_G.CraftingBuddyCrafter:Hide()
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

print("== (0.54.0) every sale is caught, whoever takes the mail, each once")
do
	local GL = GLOVES
	CB.db.ledger.lots[GL] = nil
	L.Add(GL, 5, 10200, "craft")
	local before = #S.DB().sold
	local function inv(money) return { sender = "Auction House", subject = "Auction successful: Black Mageweave Gloves", money = money,
		invoice = { kind = "seller", itemName = "Black Mageweave Gloves", buyer = "Someone", bid = 30000, deposit = 300, consignment = 1500, count = 1 } } end
	W.fire("MAIL_SHOW"); W.inbox = { inv(28500), inv(28500), inv(28500) }
	W.fire("MAIL_INBOX_UPDATE"); W.run(1)
	-- another addon takes all three, one after another, without the hooked functions
	for _ = 1, 3 do table.remove(W.inbox, 1); W.fire("MAIL_INBOX_UPDATE") end
	check(#S.DB().sold == before + 3, "three sales taken by another addon: three counted (" .. (#S.DB().sold - before) .. ")")
	-- three taken quickly with the game's functions: three, not more
	W.inbox = { inv(28500), inv(28500), inv(28500) }
	W.fire("MAIL_INBOX_UPDATE")
	AutoLootMailItem(1); TakeInboxMoney(2); AutoLootMailItem(3)
	W.run(2)
	check(#S.DB().sold == before + 6, "three more taken quickly: three more (" .. (#S.DB().sold - before) .. ")")
	W.fire("MAIL_CLOSED")
end

print("== (0.54.0) a commodity invoice with the count where the price should be: the price from the gold")
do
	local RC = 14047
	W.items[RC] = W.items[RC] or { name = "Runecloth" }
	S.DB().names["Runecloth"] = RC
	L.Add(RC, 81, 400, "ah")
	local before = #S.DB().sold
	W.fire("MAIL_SHOW")
	W.inbox = { { sender = "Auction House", subject = "Auction successful: Runecloth (81)", money = 40784,
		invoice = { kind = "seller", itemName = "Runecloth", buyer = "Someone", bid = 81, deposit = 0, consignment = 2146, count = 81 } } }
	W.fire("MAIL_INBOX_UPDATE")
	TakeInboxMoney(1); W.run(1)
	local e = S.DB().sold[#S.DB().sold]
	check(#S.DB().sold == before + 1 and e.gross == 40784 + 2146, "81 Runecloth sold for 4g29s30c, not 81 copper (" .. tostring(e.gross) .. ")")
	-- a sale saved wrong before is corrected from its cut
	table.insert(S.DB().sold, { t = time(), id = RC, n = 81, gross = 81, cut = 2146, ch = CB.CharKey(), house = "faction" })
	S.FixGross()
	check(S.DB().sold[#S.DB().sold].gross == 42920, "an old one: 21s46c cut at 5% is 4g29s20c")
	W.fire("MAIL_CLOSED")
end

print("== (0.54.0) a cancelled auction's mail is counted once, however it is taken")
do
	local before = #S.DB().returned
	S.owned[7001] = { id = GLOVES, n = 1 }
	W.press(function() C_AuctionHouse.CancelAuction(7001) end)
	check(#S.DB().returned == before + 1 and S.DB().returned[before + 1].mail, "the cancel is counted when made")
	W.fire("MAIL_SHOW")
	W.inbox = { { sender = "Auction House", subject = "Auction canceled: Black Mageweave Gloves", items = { { name = "Black Mageweave Gloves", itemID = GLOVES, count = 1 } } } }
	W.fire("MAIL_INBOX_UPDATE")
	AutoLootMailItem(1); TakeInboxItem(1, 1)
	W.run(2)
	check(#S.DB().returned == before + 1 and not S.DB().returned[before + 1].mail, "its mail taken (two calls): still one return")
	W.inbox = { { sender = "Auction House", subject = "Auction expired: Black Mageweave Gloves", items = { { name = "Black Mageweave Gloves", itemID = GLOVES, count = 1 } } } }
	W.fire("MAIL_INBOX_UPDATE")
	TakeInboxItem(1, 1); AutoLootMailItem(1)
	W.run(2)
	check(#S.DB().returned == before + 2, "an expired one taken with two calls: one more")
	W.fire("MAIL_CLOSED")
end

print("== (0.54.0, 0.67.0) the ledger's crafted goods are set right against what you hold: on two reads a minute apart")
do
	CB.db.ledger.lots[GLOVES] = nil
	L.Add(GLOVES, 16, 10200, "craft")
	W.setBag(GLOVES, 2)
	CB.Char().bank = { items = {}, at = time() }
	CB.Char().onAH = {}; CB.Char().onAHAt = time() + 1
	S.DB().soldWaiting = {}
	S.short = {}
	check(S.Reconcile() == 0 and L.Crafted(GLOVES) == 16, "16 in the ledger, 2 held: one read takes nothing off (the game's list can be short right after the house opens or a post)")
	W.run(30)
	check(S.Reconcile() == 0 and L.Crafted(GLOVES) == 16, "30 s later: still nothing")
	W.run(31)
	local took = S.Reconcile()
	check(took >= 14 and L.Crafted(GLOVES) == 2, "a read a minute after the first, same shortfall: 14 taken off (with earlier tests' leftovers), 2 left (" .. L.Crafted(GLOVES) .. ")")
	check(S.Reconcile() == 0, "again: nothing more")
	-- a move of the item between the two reads starts the count again
	L.Add(GLOVES, 3, 10200, "craft")
	S.Reconcile()
	W.run(61)
	L.Add(GLOVES, 1, 10200, "craft") -- (a craft: CB_LEDGER)
	check(S.Reconcile() == 0 and L.Crafted(GLOVES) == 6, "a craft between the reads: nothing taken off yet")
	W.run(61)
	check(S.Reconcile() == 4 and L.Crafted(GLOVES) == 2, "then the next read a minute on takes the 4")
	-- a smaller shortfall on the second read: only that much goes
	L.Add(GLOVES, 4, 10200, "craft")
	S.Reconcile()
	W.run(61)
	W.setBag(GLOVES, 4)
	check(S.Reconcile() == 2 and L.Crafted(GLOVES) == 4, "6 in the ledger, 2 then 4 held: the 2 both reads agree on go")
	W.setBag(GLOVES, 2)
	S.short = {}
end

print("== (0.67.0) crafted goods you hold with no lot get it back from the craft record")
do
	local VEST = 10021
	W.items[VEST] = W.items[VEST] or { name = "Dreamweave Vest" }
	CB.db.ledger.lots[VEST] = nil
	S.DB().names["Dreamweave Vest"] = VEST
	local made = S.DB().made
	local t0 = time() - 3600
	table.insert(made, { t = t0, id = VEST, n = 1, cost = 16000, recipe = 1, ch = CB.CharKey() })
	table.insert(made, { t = t0 + 60, id = VEST, n = 1, cost = 17000, recipe = 1, ch = CB.CharKey() })
	table.insert(made, { t = t0 + 120, id = VEST, n = 1, cost = 18000, recipe = 1, ch = CB.CharKey() })
	table.insert(made, { t = t0 + 180, id = VEST, n = 1, cost = 19000, recipe = 1, ch = "Someone" })
	W.setBag(VEST, 2)
	CB.Recipes.outputs = CB.Recipes.outputs or {}; CB.Recipes.outputs[VEST] = true
	check(S.Restore() == 2, "2 vests in the bags, no lot: 2 put back")
	local lots = CB.db.ledger.lots[VEST]
	check(lots and #lots == 2 and lots[1].c == 18000 and lots[2].c == 17000 and lots[1].ch == CB.CharKey(), "the newest crafts of this character give the cost (18g, then 17g), not another character's")
	check(L.Crafted(VEST, nil, true) == 2 and S.Restore() == 0, "they count as crafted goods; again: nothing more")
	W.setBag(VEST, 3)
	check(S.Restore() == 1 and #CB.db.ledger.lots[VEST] == 3 and CB.db.ledger.lots[VEST][3].c == 18000, "a third one held: one more lot, at the newest craft's cost")
	W.setBag(VEST, 5)
	check(S.Restore() == 0 and #CB.db.ledger.lots[VEST] == 3, "more held than this character ever crafted: nothing invented for them")
	local FARMED = 4338
	W.setBag(FARMED, 20)
	CB.db.ledger.lots[FARMED] = nil
	check(S.Restore() == 0 and CB.db.ledger.lots[FARMED] == nil, "an item with no craft record gets no lot")
	W.setBag(VEST, 0); W.setBag(FARMED, 0)
	CB.db.ledger.lots[VEST] = nil
	for i = #made, 1, -1 do if made[i].id == VEST then table.remove(made, i) end end
end

print("== (0.67.0) a sale seen on the Auctions tab whose mail never came is booked after two days")
do
	CB.db.ledger.lots[GLOVES] = nil
	L.Add(GLOVES, 3, 10200, "craft")
	W.setBag(GLOVES, 0)
	S.DB().soldWaiting = {}
	S.short = {}
	local soldBefore = #S.DB().sold
	S.DB().soldWaiting[777] = { id = GLOVES, n = 1, t = time() - 3 * 86400, price = 30000, house = "faction" }
	S.DB().soldWaiting[778] = { id = GLOVES, n = 1, t = time() - 3600, price = 30000, house = "faction" }
	check(S.WaitingUnits(GLOVES) == 2, "2 sold and waiting")
	check(S.SettleWaiting() == 1 and #S.DB().sold == soldBefore + 1, "the 3-day-old one is booked as a sale; the hour-old one waits for its mail")
	local sale = S.DB().sold[#S.DB().sold]
	check(sale.gross == 30000 and sale.cut == 1500 and sale.cost == 10200 and sale.booked, "at the tab's price, the house cut, the ledger's cost")
	check(S.WaitingUnits(GLOVES) == 1 and L.Crafted(GLOVES) == 2, "it no longer waits or counts as held; its lot is gone")
	check(S.SettleWaiting() == 0, "again: nothing more")
	-- its mail does come after all: not counted twice
	W.fire("MAIL_SHOW")
	W.inbox = { { sender = "Auction House", subject = "Auction successful: Black Mageweave Gloves", money = 28500,
		invoice = { kind = "seller", itemName = "Black Mageweave Gloves", buyer = "Someone", bid = 30000, deposit = 300, consignment = 1500, count = 1 } } }
	TakeInboxMoney(1)
	W.run(1)
	check(#S.DB().sold == soldBefore + 1 and L.Crafted(GLOVES) == 2, "its mail taken later: no second sale, no second lot taken")
	check(S.DB().soldWaiting[777] == nil and S.DB().soldWaiting[778] ~= nil, "the booked entry is gone, the fresh one still waits")
	W.fire("MAIL_CLOSED")
	-- the correction then sees the gone units: 2 lots, 1 waiting, 0 held
	CB.Char().onAH = {}; CB.Char().onAHAt = time() + 1
	S.Reconcile(); W.run(61)
	check(S.Reconcile() == 1 and L.Crafted(GLOVES) == 1, "the correction: 2 lots, 1 sold and waiting, none held: 1 taken off on the second read")
	S.DB().soldWaiting = {}
	S.short = {}
end

print("== (0.79.2) the auction house not answering: its list of your auctions is not gone by; a lot taken off by mistake comes back")
do
	local St, G, ready, openWas, answeredWas = CB.Stock, CB.Gate, C_AuctionHouse.IsThrottledMessageSystemReady, CB.Gate.open, CB.Gate.answered
	local num, info, made = C_AuctionHouse.GetNumOwnedAuctions, C_AuctionHouse.GetOwnedAuctionInfo, S.DB().made
	local up = 1
	C_AuctionHouse.GetNumOwnedAuctions = function() return up end
	C_AuctionHouse.GetOwnedAuctionInfo = function() return { auctionID = 8801, itemKey = { itemID = GLOVES }, quantity = 1, buyoutAmount = 20000, status = 0, timeLeftSeconds = 7000 } end
	CB.db.ledger.lots[GLOVES] = nil; L.Add(GLOVES, 1, 10200, "craft")
	S.DB().made = { { id = GLOVES, n = 1, cost = 10200, ch = CB.CharKey(), t = time() } }
	S.DB().soldWaiting, S.short = {}, {}
	W.setBag(GLOVES, 0)
	CB.Char().inMail = {}
	G.open, G.answered = true, true
	St.OnOwned()
	check(St.OnAH(GLOVES) == 1, "1 up")
	C_AuctionHouse.IsThrottledMessageSystemReady = function() return false end
	G.answered, up = false, 0
	St.OnOwned(); W.run(61); St.OnOwned()
	check(St.OnAH(GLOVES) == 1 and L.Crafted(GLOVES) == 1 and St.ownedHeld, "no answer yet, an empty list, twice: still 1 up, the lot stays")
	up = 1
	W.fire("AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED")
	check(not St.ownedHeld and G.Answering() and St.OnAH(GLOVES) == 1, "the first answer: the list is read")
	CB.db.ledger.lots[GLOVES] = nil
	St.OnOwned()
	check(L.Crafted(GLOVES, nil, true) == 1 and CB.db.ledger.lots[GLOVES][1].c == 10200, "a lot taken off by mistake, the item still up: put back at its cost")
	St.OnOwned()
	check(L.Crafted(GLOVES, nil, true) == 1, "once")
	C_AuctionHouse.IsThrottledMessageSystemReady, C_AuctionHouse.GetNumOwnedAuctions, C_AuctionHouse.GetOwnedAuctionInfo = ready, num, info
	G.open, G.answered, S.DB().made = openWas, answeredWas, made
	CB.Char().onAH, CB.Char().ownedSeen, CB.db.ledger.lots[GLOVES], S.short = {}, {}, nil, {}
end

print("== (0.93.0) a sale guessed from chat, then named by the tab under another number, is one sale")
do
	local waiting, owned = S.DB().soldWaiting, S.owned
	S.DB().soldWaiting = {}
	S.owned = { [51] = { id = GLOVES, n = 1, price = 30000 } }
	S.SoldByChat("|cffffffff|Hitem:" .. GLOVES .. "::::|h[Black Mageweave Gloves]|h|r")
	check(S.WaitingUnits(GLOVES) == 1 and S.DB().soldWaiting[51], "an item link names the item")
	S.SeenSold(52, GLOVES, 1, 29000)
	check(S.WaitingUnits(GLOVES) == 1 and S.DB().soldWaiting[52] and not S.DB().soldWaiting[51], "the tab says it was the other one: still one")
	S.SeenSold(51, GLOVES, 1, 30000); S.SeenSold(52, GLOVES, 1, 29000)
	check(S.WaitingUnits(GLOVES) == 2, "both sold: two, however often the tab is read")
	S.DB().soldWaiting, S.owned = waiting, owned
end

print("== (0.73.0) a sale is counted once: its mail, what waited for it and what was booked, matched by price")
do
	local function count() return #S.DB().sold end
	local function wait(k, id, n, price, booked, days) S.DB().soldWaiting[k] = { id = id, n = n, t = time() - (days or 0) * 86400, price = price, house = "faction", booked = booked } end
	CB.db.ledger.lots[GLOVES] = nil; L.Add(GLOVES, 6, 10200, "craft")
	S.DB().soldWaiting = {}
	-- a sale booked long ago does not swallow the mail of another one
	wait(1, GLOVES, 1, 14997, true, 7); wait(2, GLOVES, 1, 23987)
	local before = count()
	check(S.Record("Black Mageweave Gloves", 1, 23987, 1199) ~= nil and count() == before + 1 and S.DB().soldWaiting[2] == nil and S.DB().soldWaiting[1] ~= nil,
		"a mail at another price than the booked sale is a sale, and its own entry waits no longer")
	check(S.Record("Black Mageweave Gloves", 1, 14997, 749) == nil and count() == before + 1 and S.DB().soldWaiting[1] == nil, "the booked one's mail is not counted again")
	-- the entry at the mail's price goes, not the oldest
	wait(3, GLOVES, 1, 20000, nil, 1); wait(4, GLOVES, 1, 21000)
	S.Record("Black Mageweave Gloves", 1, 21000, 1050)
	check(S.DB().soldWaiting[4] == nil and S.DB().soldWaiting[3] ~= nil, "of two that wait, the one at the mail's price goes")
	-- (0.94.0) the sale keeps the time it was seen sold
	wait(20, GLOVES, 1, 22222, nil, 1)
	local at = S.DB().soldWaiting[20].t
	local late = S.Record("Black Mageweave Gloves", 1, 22222, 1111)
	check(late and late.t == at, "the gold taken a day later: the sale stays in the day it sold")
	-- an entry the tab had no price for was never written down: its mail is a sale
	S.DB().soldWaiting = {}
	wait(5, GLOVES, 1, nil, true, 3)
	before = count()
	check(S.Record("Black Mageweave Gloves", 1, 22000, 1100) ~= nil and count() == before + 1, "booked without a price: its mail is counted")
	-- one mail for several auctions
	S.DB().soldWaiting = {}
	wait(6, GLOVES, 20, 3980, nil, 1); wait(7, GLOVES, 20, 3980, nil, 1); wait(8, GLOVES, 8, 1592, nil, 1); wait(9, GLOVES, 20, 4020, nil, 1); wait(10, GLOVES, 30, 5970)
	S.Record("Black Mageweave Gloves", 68, 13532, 676)
	check(S.WaitingUnits(GLOVES) == 30 and S.DB().soldWaiting[9] ~= nil and S.DB().soldWaiting[10].n == 10 and math.abs(S.DB().soldWaiting[10].price - 1990) < 1,
		"a mail of 68 units takes 68 off what waits, those at its price first (" .. S.WaitingUnits(GLOVES) .. " left)")
	-- part of a mail booked already: the rest is a sale
	S.DB().soldWaiting = {}
	wait(11, GLOVES, 20, 4000, true, 3)
	local sale = S.Record("Black Mageweave Gloves", 50, 10000, 500)
	check(sale and sale.n == 30 and sale.gross == 6000 and sale.cut == 300 and S.DB().soldWaiting[11] == nil, "20 of a mail's 50 were booked: the other 30 are the sale")
	S.DB().soldWaiting = {}

	-- the sales counted wrongly before are put right, once
	local keep, unknown = S.DB().sold, L.DB().unknown[GLOVES]
	S.DB().sold = { { t = 100, id = GLOVES, n = 1, gross = 500, cut = 25, cost = 100, ch = "me" }, { t = 200, id = GLOVES, n = 1, gross = 500, cut = 25, cost = 0, unknown = 1, booked = true, ch = "me" } }
	L.DB().unknown[GLOVES] = 3
	S.DB().soldWaiting = { a = { id = GLOVES, n = 1, t = 200, price = 500, booked = true }, b = { id = GLOVES, n = 1, t = 900, price = 500 } }
	local fix = { id = "t1", before = 300, drop = { { GLOVES, 200, 1, 501.5 } }, add = { { GLOVES, 150, 700, 35, 90 } } }
	check(S.Repair(fix) == nil and count() == 2, "a record that is not the one expected is left alone")
	fix.id, fix.drop[1][4] = "t2", 500
	check(S.Repair(fix) == 1 and count() == 2 and S.DB().sold[2].t == 150 and S.DB().sold[2].cost == 90 and S.DB().sold[2].ch == "me", "the second copy goes, the missing sale is put in, in order of time")
	check(L.DB().unknown[GLOVES] == 2 and S.DB().soldWaiting.a == nil and S.DB().soldWaiting.b ~= nil, "its unit of unknown cost goes, and what waited for a mail long taken")
	check(S.Repair(fix) == nil and count() == 2, "once")
	check(S.Repair(S.FIX) == nil and S.DB().repairs[S.FIX.id] == false, "the owner's repair does nothing in a record that is not his")
	S.DB().sold, L.DB().unknown[GLOVES], S.DB().soldWaiting = keep, unknown, {}
	CB.db.ledger.lots[GLOVES] = nil
end

print("== (0.56.0) at the mailbox the step key and the wheel take the next auction house mail")
do
	local St = CB.Stock
	local soldBefore = #S.DB().sold
	W.inbox = {
		{ sender = "Bob", subject = "hello", money = 500 },
		{ sender = "Auction House", subject = "Auction successful: Black Mageweave Gloves", money = 28500,
			invoice = { kind = "seller", itemName = "Black Mageweave Gloves", buyer = "Ann", bid = 30000, deposit = 0, consignment = 1500, count = 1 } },
		{ sender = "Auction House", subject = "Auction expired: Black Mageweave Gloves", items = { { name = "Black Mageweave Gloves", itemID = GLOVES, count = 1 } } },
		{ sender = "Carl", subject = "pay me", cod = 100, items = { { name = "Mageweave Cloth", itemID = 4338, count = 1 } } },
	}
	W.fire("MAIL_SHOW"); W.run(0.1)
	check(S.mailOpen, "the mailbox is open")
	check(St.WheelWanted() or not CB.Awake(), "the wheel is ours at the mailbox while a window is up")
	W.press(function() CraftingBuddy_StepPressed("down") end)
	W.press(function() CraftingBuddy_StepPressed("down") end) -- (pressed again before it came: nothing more)
	W.run(1)
	check(#W.inbox == 3 and W.inbox[1].sender == "Bob", "one press: the sale's mail taken, the player's left")
	check(#S.DB().sold == soldBefore + 1, "and the sale recorded")
	W.run(4)
	W.press(function() CraftingBuddy_StepPressed("down") end)
	W.run(1)
	check(#W.inbox == 2 and W.inbox[2].sender == "Carl", "the next press: the expired auction; the COD mail left")
	W.run(4)
	W.press(function() CraftingBuddy_StepPressed("down") end)
	W.run(1)
	check(#W.inbox == 2, "nothing left to collect: the rest stays")
	W.fire("MAIL_CLOSED")
	check(not S.mailOpen, "closed")
end

print("== (0.58.1) the auction house opened while the mailbox is still open: the wheel does the auction house's step")
do
	W.inbox = { { sender = "Auction House", subject = "Auction expired: Black Mageweave Gloves", items = { { name = "Black Mageweave Gloves", itemID = GLOVES, count = 1 } } } }
	W.fire("MAIL_SHOW"); W.run(0.1)
	W.fire("AUCTION_HOUSE_SHOW"); W.run(0.1)
	W.press(function() CraftingBuddy_StepPressed("down") end)
	W.run(1)
	check(#W.inbox == 1, "no mail taken at the auction house")
	W.fire("AUCTION_HOUSE_CLOSED"); W.run(0.1)
	W.press(function() CraftingBuddy_StepPressed("down") end)
	W.run(1)
	check(#W.inbox == 0, "the auction house closed, the mailbox still open: mail taken")
	W.fire("MAIL_CLOSED")
end
