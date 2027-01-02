-- Order.lua and Ledger.lua: the shopping order, the cap, one purchase per press, the ledger.
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local O, L, R, P, G = CB.Order, CB.Ledger, CB.Recipes, CB.Prices, CB.Gate
local ah = W.ah

print("== the buy equation")
do
	local fn = O.Compile("Usual*1.25")
	check(fn ~= nil, "Usual*1.25 is an equation")
	check(O.Compile("min(DBMarket, 2g50s) + 5c") ~= nil, "min(), money words")
	check(O.Compile("Usual*1.25; os.exit()") == nil and O.Compile("foo*2") == nil, "anything else is refused")
	W.tsm.DBMarket = W.tsm.DBMarket or {}
	W.tsm.DBMarket[4338] = 1000
	check(O.Compile("min(DBMarket, 2g50s) + 5c")(4338) == 1005, "evaluated: min(10s, 2g50s) + 5c = 1005")
	check(O.Compile("DBMarket*2")(99999) == nil, "an item with no value has no cap")
end

print("== the order lists what the queue needs, with caps; a vendor reagent is capped under the vendor")
do
	R.ClearQueue()
	-- Black Mageweave Gloves: 2 Bolt of Mageweave, 2 Fine Thread; the bolt from 5 Mageweave Cloth
	W.profs = { { name = "Tailoring", rank = 200, max = 225, line = 197 } }
	W.openTrade({ name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
		[3865] = W.recipe(3865, "Bolt of Mageweave", 4339, 1, { { 4338, 5 } }),
		[12053] = W.recipe(12053, "Black Mageweave Gloves", 10024, 1, { { 4339, 2 }, { 2321, 2 } }),
	} })
	W.closeTrade()
	CB.prices.faction.now = {}
	CB.prices.faction.hist[4338] = nil
	W.tsm.DBMarket[4339] = 9000; W.tsm.DBMinBuyout = {}
	CB.db.vendorBuy[2321] = { unit = 100, t = time() }
	R.Pick(12053, true); R.SetCrafts(12053, "3")
	O.Build()
	local by = {}
	for _, l in ipairs(O.lines) do by[l.id] = l end
	check(by[4338] and by[4338].need == 30 and by[2321] and by[2321].need == 6 and not by[4339], "3 gloves: 30 Mageweave Cloth (6 bolts made first), 6 Fine Thread")
	check(by[4338].cap == 1250, "the cloth's cap: Usual (TSM's DBMarket, 10s, until there are readings) x 1.25")
	check(by[2321].cap == 99 and by[2321].vendorCapped and by[2321].status == "vendor", "Fine Thread: capped one copper under the vendor's 1s; buy from the vendor")
	check(P.PlanText(O.plan) == "6 Bolt of Mageweave", "make first: 6 bolts")
end

print("== at the auction house the next line's listings are read, and a press buys")
do
	ah.listings[4338] = { { unitPrice = 900, quantity = 12 }, { unitPrice = 1100, quantity = 40 }, { unitPrice = 2000, quantity = 100 } }
	ah.listings[2321] = { { unitPrice = 150, quantity = 20 } }
	ah.real = nil
	W.chat = {}
	W.fire("AUCTION_HOUSE_SHOW")
	check(O.frame:IsShown(), "the order window opens by itself at the auction house when the queue needs something")
	W.run(6)
	check(O.prep and O.prep.id == 4338 and O.prep.qty == 30, "the cloth's listings read: 30 to buy at or under 12s50c")
	check(O.prep.expect == 12 * 900 + 18 * 1100, "expected cost from the cheapest rows")
	local before = #(ah.bought or {})
	W.press(function() CraftingBuddy_BuyPressed("down") end)
	W.run(3)
	check(#(ah.bought or {}) == before + 1 and ah.bought[#ah.bought].qty == 30, "one press: one purchase of 30")
	check(lastChat("bought 30 Mageweave Cloth") ~= nil, "chat says what it paid")
	local cost, units = L.GetCost(4338)
	check(units == 30 and math.abs(cost - (12 * 900 + 18 * 1100) / 30) < 0.01, "the ledger has a lot of 30 at the price paid")
	check(CB.Char().inMail[4338] and CB.Char().inMail[4338].n == 30, "30 in the mail")
	O.Build()
	local left = 0
	for _, l in ipairs(O.lines) do if l.id == 4338 then left = l.left end end
	check(left == 0, "the cloth line has all it needs (in the mail counts)")
	W.run(6)
	check(O.prep == nil or O.prep.id ~= 2321, "Fine Thread is not bought at the auction house: 1s50c is over the vendor's 1s")
	check(#W.violations == 0, "the purchase ran only inside the press")
end

print("== a quote over the cap is cancelled; a press with nothing read reads first")
do
	R.SetCrafts(12053, "5")
	CB.Char().inMail[4338] = { n = 30, t = time() }
	ah.listings[4338] = { { unitPrice = 1000, quantity = 30 } }
	O.prep = nil
	W.run(6)
	check(O.prep and O.prep.qty == 20, "20 more cloth to buy")
	-- someone buys the cheap ones; dearer units stand behind
	ah.listings[4338] = { { unitPrice = 1240, quantity = 5 }, { unitPrice = 5000, quantity = 100 } }
	W.chat = {}
	ah.quoteAverage = true
	W.press(function() CraftingBuddy_BuyPressed("down") end)
	W.run(3)
	check(lastChat("not bought") ~= nil, "the quote was over 20 x 12s50c: cancelled, and chat says so")
	check(CB.Char().inMail[4338].n == 30, "nothing recorded")
	ah.quoteAverage = nil
	O.prep = nil
	W.chat = {}
	ah.listings[4338] = { { unitPrice = 1000, quantity = 30 } }
	G.lastOther = -100
	W.press(function() CraftingBuddy_BuyPressed("down") end)
	check(lastChat("reading the listings") ~= nil or lastChat("waiting") ~= nil, "a press with nothing read reads (and says press again)")
	W.run(3)
	W.press(function() CraftingBuddy_BuyPressed("down") end)
	W.run(3)
	check(CB.Char().inMail[4338].n == 50, "then the next press buys the 20")
end

print("== the press stands back when the gate is busy, and never queues")
do
	R.SetCrafts(12053, "6")
	W.run(6)
	-- Item Sniper scanning: the press stands back, and says so
	local was = _G.ItemSniper
	_G.ItemSniper = { IsScanning = function() return true end }
	W.chat = {}
	local n = #(ah.bought or {})
	W.press(function() CraftingBuddy_BuyPressed("down") end)
	W.run(3)
	check(#ah.bought == n and lastChat("not now: Item Sniper is scanning") ~= nil, "Item Sniper scanning: not now, and why")
	_G.ItemSniper = was
	-- another addon's background request (not a scan): the press does not wait for it
	G.lastOther = GetTime(); G.lastOtherWho, G.lastOtherCall = "ItemSniper", "SearchForItemKeys"
	check(G.Why("others") == "ItemSniper is using the auction house (SearchForItemKeys)", "the wait names the addon: " .. G.Why("others"))
	check(G.Busy() == "others", "background reads still stand back")
	check(G.Busy({ press = true }) == nil and G.Busy({ buy = true }) == nil, "a press and the order's reads do not")
	W.press(function() CraftingBuddy_BuyPressed("down") end)
	W.run(3)
	check(#ah.bought == n + 1, "so the press buys")
	G.lastOther = -100
end

print("== a read with no answer does not leave the order stuck on \"reading\"")
do
	O.prep = nil; O.skip = nil; O.reading = nil; O.unanswered = nil
	G.lastOther = -100
	-- something else was searched since: the client no longer holds the cloth's results
	for k in pairs(ah.hasResults) do ah.hasResults[k] = nil end
	ah.sendLog = {}
	W.run(6)
	local sent
	for _, x in ipairs(ah.sendLog) do if x.itemID == 4338 or x.id == 4338 then sent = x.name end end
	check(O.prep and O.prep.id == 4338, "the cloth is read again")
	check(sent == nil or sent == "SendSearchQuery", "as a fresh search, not a refresh of results the client no longer holds: " .. tostring(sent))
	-- now the auction house never answers
	local C = C_AuctionHouse
	local send, refresh = C.SendSearchQuery, C.RefreshCommoditySearchResults
	local asked = 0
	C.SendSearchQuery = function() asked = asked + 1 end
	C.RefreshCommoditySearchResults = function() asked = asked + 1 end
	O.prep = nil
	W.chat = {}
	W.press(function() CraftingBuddy_BuyPressed("down") end)
	W.press(function() CraftingBuddy_BuyPressed("down") end)
	check(lastChat("still reading") ~= nil and asked == 1, "a second press while the read is out sends nothing more: " .. asked)
	W.run(14)
	check(lastChat("no answer from the auction house") ~= nil, "after two reads with no answer chat says so")
	check(O.skip and O.skip[4338] and O.reading == nil, "and the order moves on from that item for a minute")
	C.SendSearchQuery, C.RefreshCommoditySearchResults = send, refresh
	O.skip = nil; O.unanswered = nil
	W.run(6)
	check(O.prep and O.prep.id == 4338, "with answers again, the cloth is read")
end

print("== a piece of gear is bought with PlaceBid")
do
	R.ClearQueue()
	W.items[2840] = W.items[2840] or { name = "Copper Bar", commodity = true, ilvl = 5 }
	-- a recipe that takes a non-stackable reagent (made up for the test)
	CB.Char().profs.Tailoring.recipes[90001] = { name = "Shirt Box", out = 2589, make = 1, reagents = { { id = 4344, n = 1 } } }
	R.Pick(90001, true)
	W.tsm.DBMarket[4344] = 3000
	ah.listings[4344] = { { auctionID = 501, buyout = 2800, quantity = 1 }, { auctionID = 502, buyout = 4000, quantity = 1 } }
	O.prep = nil
	W.run(6)
	check(O.prep and not O.prep.commodity and O.prep.auctionID == 501, "the cheapest piece under the cap is picked")
	W.press(function() CraftingBuddy_BuyPressed("down") end)
	W.run(2)
	check(ah.bids and ah.bids[#ah.bids].auctionID == 501, "bought with PlaceBid")
	check(L.GetCost(4344) == 2800, "into the ledger at 28s")
	CB.Char().profs.Tailoring.recipes[90001] = nil
	R.ClearQueue()
	W.fire("AUCTION_HOUSE_CLOSED")
	O.frame:Hide()
end

print("== in the mail: the Auction won mails, counted when the mailbox opens")
do
	CB.Char().inMail[4338] = { n = 50, t = time() }
	W.inbox = { { sender = "Auction House", subject = "Auction won: Mageweave Cloth", invoice = { kind = "buyer", itemName = "Mageweave Cloth", count = 20 },
		items = { { name = "Mageweave Cloth", itemID = 4338, count = 20 } } } }
	W.fire("MAIL_INBOX_UPDATE")
	check(CB.Char().inMail[4338].n == 20, "the inbox shows 20 still in the mail (30 were taken)")
	W.inbox = {}
	W.fire("MAIL_INBOX_UPDATE")
	check(CB.Char().inMail[4338] == nil, "all taken")
end

print("== the ledger: first in, first out")
do
	CB.db.ledger.lots[2592] = nil
	L.Add(2592, 10, 100, "ah")
	L.Add(2592, 10, 200, "ah")
	check(L.GetCost(2592) == 150, "20 in hand at 150 on average")
	local cost, known, unknown = L.Take(2592, 15)
	check(cost == 10 * 100 + 5 * 200 and known == 15 and unknown == 0, "15 taken: the 10 oldest at 1s, then 5 at 2s")
	check(L.GetCost(2592) == 200, "the 5 left cost 2s")
	cost, known, unknown = L.Take(2592, 8)
	check(known == 5 and unknown == 3, "8 more: 5 known, 3 with no lot")
	check(CB.db.ledger.unknown[2592] == 3, "the 3 are counted as unknown")
	W.slash("cost 2592 1s50c")
	check(CB.db.ledger.unknown[2592] == nil, "/cb cost prices them")
	W.merchant = { { itemID = 2321, price = 100, stack = 1 } }
	BuyMerchantItem(1, 5)
	local c, n = L.GetCost(2321)
	check(c == 100 and n >= 5, "a vendor purchase of a reagent goes into the ledger")
	check(CraftingBuddy.GetCost(2321) == 100, "CraftingBuddy.GetCost, the interface for Item Sniper")
end

print("== (0.38.0) a vendor you stand at sells what the finder lists, even when the auction house is a copper cheaper")
do
	R.ClearQueue()
	W.profs = { { name = "Tailoring", rank = 200, max = 225, line = 197 } }
	W.openTrade({ name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
		[12053] = W.recipe(12053, "Black Mageweave Gloves", 10024, 1, { { 4339, 2 }, { 2321, 2 } }),
	} })
	W.closeTrade()
	W.bags = {}
	local keepLots, keepVendor = CB.db.ledger.lots[2321], CB.db.vendorBuy[2321]
	CB.db.vendorBuy[2321] = { unit = 90, t = time() }
	CB.prices.faction.now[2321] = { low = 88, qty = 5000, t = time() } -- (a live reading under the vendor's price)
	R.Pick(12053, true); R.SetCrafts(12053, "2")
	O.Build()
	local by = {}
	for _, l in ipairs(O.lines) do by[l.id] = l end
	check(by[2321] and by[2321].status == "buy" and by[2321].vendorCapped, "Fine Thread: 88c listed under the 89c cap, so the order says buy at the auction house")
	check(O.FromVendor(by[2321]), "but the Vendor finder still lists it (a vendor sells it)")
	W.merchant = { { itemID = 2321, price = 90, stack = 1 } }
	W.merchantBuys = {}
	W.chat = {}
	check(O.BuyVendorLines(true) == 1 and #W.merchantBuys == 1 and W.merchantBuys[1].qty == 4, "at the vendor it is bought: 4 Fine Thread (the finder and the purchase use the one test)")
	-- sold out (limited stock, 0 left): say so instead of buying nothing in silence
	W.merchant = { { itemID = 2321, price = 90, stack = 1, avail = 0 } }
	W.merchantBuys = {}
	O.BuyVendorLines(true)
	check(#W.merchantBuys == 0 and lastChat("sold out") ~= nil, "a vendor sold out of it says so")
	W.merchant = {}
	CB.db.ledger.lots[2321], CB.db.vendorBuy[2321], CB.prices.faction.now[2321] = keepLots, keepVendor, nil
	R.ClearQueue()
end

print("== the Buy button on a row buys that item over its cap (or the vendor's price)")
do
	R.ClearQueue()
	W.profs = { { name = "Tailoring", rank = 200, max = 225, line = 197 } }
	W.openTrade({ name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
		[12053] = W.recipe(12053, "Black Mageweave Gloves", 10024, 1, { { 4339, 2 }, { 2321, 2 } }),
	} })
	W.closeTrade()
	W.bags = {}
	local keepLots, keepVendor, keepMail = CB.db.ledger.lots[2321], CB.db.vendorBuy[2321], CB.Char().inMail[2321]
	CB.Char().inMail[2321] = nil
	CB.Char().inMail[4339] = { n = 10, t = time() }
	CB.db.vendorBuy[2321] = { unit = 100, t = time() }
	ah.listings[2321] = { { unitPrice = 150, quantity = 3 }, { unitPrice = 180, quantity = 20 } }
	CB.prices.faction.now[2321] = { low = 150, qty = 23, t = time() }
	R.Pick(12053, true); R.SetCrafts(12053, "2")
	W.fire("AUCTION_HOUSE_SHOW")
	O.frame:Show()
	O.Build()
	local by = {}
	for _, l in ipairs(O.lines) do by[l.id] = l end
	check(by[2321] and by[2321].status == "vendor", "Fine Thread at 1s50c is over the vendor's 1s: buy it there")
	W.run(6)
	check(not (O.prep and O.prep.id == 2321), "the Buy button and key leave it alone")
	W.chat = {}
	local before = #(ah.bought or {})
	W.press(function() O.ForceBuy(2321) end)
	check(lastChat("over the cap") ~= nil, "its row's Buy reads its listings first")
	W.run(2)
	check(O.prep and O.prep.id == 2321 and O.prep.qty == 4 and O.prep.expect == 3 * 150 + 180, "4 to buy, from the cheapest listings")
	W.press(function() O.ForceBuy(2321) end)
	W.run(3)
	check(#(ah.bought or {}) == before + 1 and ah.bought[#ah.bought].qty == 4, "the second click buys the 4 over the cap")
	check(CB.Char().inMail[2321] and CB.Char().inMail[2321].n == 4, "and they count as in the mail")
	O.Build()
	for _, l in ipairs(O.lines) do if l.id == 2321 then check(not l.forced and (l.status == "done" or l.status == "fetch"), "bought: the line is back to normal") end end
	check(#W.violations == 0, "the purchase ran only inside the click")
	W.fire("AUCTION_HOUSE_CLOSED")
	CB.db.ledger.lots[2321], CB.db.vendorBuy[2321], CB.Char().inMail[2321] = keepLots, keepVendor, keepMail
	CB.Char().inMail[4339] = nil
	CB.prices.faction.now[2321] = nil
	ah.listings[2321] = nil
	R.ClearQueue()
end

print("== a craft's cost both ways (buy the bolts, or craft them from cloth), and the Reagents button's three modes")
do
	R.ClearQueue()
	W.profs = { { name = "Tailoring", rank = 200, max = 225, line = 197 } }
	W.openTrade({ name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
		[3865] = W.recipe(3865, "Bolt of Mageweave", 4339, 1, { { 4338, 5 } }),
		[12053] = W.recipe(12053, "Black Mageweave Gloves", 10024, 1, { { 4339, 2 }, { 2321, 2 } }),
	} })
	W.closeTrade()
	local now = CB.prices.faction.now
	now[4338] = { low = 1000, qty = 500, t = time() }
	now[4339] = { low = 9000, qty = 50, t = time() }
	CB.db.vendorBuy[2321] = { unit = 100, t = time() }
	local rec = R.Get(12053)
	local listing = CB.Sales.ListingCost(10024)
	local b, m = P.CostWays(rec)
	check(b == 2 * 9000 + 2 * 100 + listing and m == 2 * 5000 + 2 * 100 + listing, "buy the bolts: 1g82s; craft them from cloth: 1g2s (" .. tostring(b) .. ", " .. tostring(m) .. ")")
	local W2 = CB.Window
	CB.Options.Set("makeSub", true); CB.Options.Set("makeAlways", false)
	check(W2.PartsMode() == "cheaper" and select(2, P.UnitCost(4339, 2)) == "make", "craft if cheaper: the bolts are made")
	W2.CycleParts()
	check(W2.PartsMode() == "buy" and select(2, P.UnitCost(4339, 2)) == "buy", "one click: buy them (the bolts)")
	now[4338] = { low = 3000, qty = 500, t = time() } -- (cloth dearer: a bolt from cloth 1g50s, bought 90s)
	W2.CycleParts()
	check(W2.PartsMode() == "make" and select(2, P.UnitCost(4339, 2)) == "make", "another: craft them, even when dearer")
	W2.CycleParts()
	check(W2.PartsMode() == "cheaper" and select(2, P.UnitCost(4339, 2)) == "buy", "and back: craft if cheaper (buying is, now)")
	now[4338], now[4339] = nil, nil
	R.ClearQueue()
end

print("== (0.91.0) buy the reagents you can make when that is close in price, and the minutes it saves")
do
	R.ClearQueue()
	CB.Char().inMail = {}
	W.setBag(4338, 0); W.setBag(4339, 0)
	local s, now, rec, O2 = CB.S(), CB.prices.faction.now, R.Get(12053), CB.Options
	local function price(cloth, bolt)
		now[4338], now[4339] = { low = cloth, qty = 500, t = time() }, { low = bolt, qty = 50, t = time() }
		P.recent = {}
	end
	CB.db.vendorBuy[2321] = { unit = 100, t = time() }
	check(s.buyNear == false and s.buyNearPct == 10, "off to start with, at 10%")
	price(1000, 5400) -- (crafted 2 x 5000, bought 2 x 5400, and 200 of thread: 7.8% more)
	R.Pick(12053, true); R.SetCrafts(12053, "3")
	local need, _, plan = P.Need()
	check(need[4338] == 30 and not need[4339], "off: the cloth is bought")
	local was = P.Profit(rec).cost
	O2.Set("buyNear", true)
	need, _, plan = P.Need()
	check(need[4339] == 6 and not need[4338] and not plan.crafts[3865], "7.8% more: the 6 bolts are bought, nothing is made first")
	local p = P.Profit(rec)
	check(p.near and p.cost == was + 800 and p.cost == (P.CostWays(rec)), "the cost is the Buy mats one")
	O2.Set("buyNearPct", 5)
	check(P.Need()[4338] == 30 and not P.Profit(rec).near, "at 5% the cloth again")
	O2.Set("buyNearPct", 10)
	price(1000, 5700)
	check(P.Need()[4338] == 30, "13.7% more: the cloth")
	price(1000, 5400)
	s.makeAlways = true
	check(P.Need()[4338] == 30, "always craft them: the box does nothing")
	s.makeAlways = false
	W.setBag(4338, 10)
	need, _, plan = P.Need()
	check(need[4339] == 4 and plan.crafts[3865] == 2 and not need[4338], "the 10 cloth held still make 2 bolts; 4 are bought")
	R.Pick(3865, true); R.SetCrafts(3865, "1")
	check(P.Need()[4338] == 15, "a ticked bolt needs 5 cloth of its own: the 10 promised to the gloves are not counted for it too")
	R.Pick(3865, false)
	W.setBag(4338, 0)
	-- the minutes
	local times = CB.db.craftTime
	CB.db.craftTime = { [3865] = 9 }
	check(P.SavedSecs(rec) == 18, "two bolts at 9 s: 18 s a craft")
	check(select(2, P.SavedSecs(R.Get(3865))) == false, "a bolt itself has nothing to save")
	CB.db.craftTime = {}
	check(P.SavedSecs(rec) == nil and select(2, P.SavedSecs(rec)) == true, "never timed and no cast length: not known")
	local gsi = C_Spell.GetSpellInfo
	C_Spell.GetSpellInfo = function(id) return id == 3865 and { castTime = 6000 } or nil end
	check(P.SavedSecs(rec) == 12, "never timed: the cast's length, 6 s each")
	-- the window
	local win = CB.Window
	win.frame:Show(); win.Draw()
	local row
	for _, r in ipairs(win.ui.rows) do if r.data and r.data.recipeID == 12053 then row = r end end
	check(row and row.cells.saved:GetText():find("0.2", 1, true) and row.cells.costBuy:GetText():find("ffffffff", 1, true) and row.cells.costMake:GetText():find("888888", 1, true), "the row: 0.2 minutes, Buy mats white, Craft mats grey")
	win.RowTooltip(row)
	win.SetSort("saved"); win.SetSort("name")
	check(win.ui.buyNear:GetChecked() and win.ui.buyNearPct:GetText() == "10", "the tick box and the box show the settings")
	win.ui.buyNearPct:SetText("12%"); win.ui.buyNearPct:GetScript("OnEnterPressed")(win.ui.buyNearPct)
	check(s.buyNearPct == 12, "Enter sets the percentage")
	win.ui.buyNearPct:SetText("x"); win.ui.buyNearPct:GetScript("OnEnterPressed")(win.ui.buyNearPct)
	check(s.buyNearPct == 12, "not a number: kept as it was")
	win.ui.buyNear:SetChecked(false); win.ui.buyNear:GetScript("OnClick")(win.ui.buyNear)
	check(s.buyNear == false, "a click unticks it")
	C_Spell.GetSpellInfo, CB.db.craftTime = gsi, times
	s.buyNearPct = 10
	now[4338], now[4339] = nil, nil
	P.recent = {}
	R.ClearQueue()
end

print("== a lowest listing over 30% off TSM's region sale average: a yellow ! and a buy waits for Accept")
do
	R.ClearQueue()
	CB.Char().inMail = {}
	W.setBag(4339, 0); W.setBag(4339, 0)
	local was = CB.S().buyEq
	CB.Options.Set("buyEq", "50s")
	W.tsm.DBRegionSaleAvg = { [4339] = 1000 }
	ah.listings[4339] = { { unitPrice = 2000, quantity = 50 } }
	CB.prices.faction.now[4339] = { low = 2000, qty = 50, t = time() }
	R.Pick(12053, true); R.SetCrafts(12053, "1")
	O.accepted = {}
	O.prep = nil
	G.lastOther = -100
	O.Build()
	local line
	for _, l in ipairs(O.lines) do if l.id == 4339 then line = l end end
	local pct = O.Odd(4339, line and line.low)
	check(pct and math.floor(pct + 0.5) == 100, "20s against a 10s average: 100% over")
	O.frame:Show(); O.Draw()
	check(_G.CraftingBuddyOrderRow1 and _G.CraftingBuddyOrderRow1.cells[1]:GetText():find("!", 1, true) ~= nil, "a yellow ! on its row")
	local opened = not G.open
	if opened then W.fire("AUCTION_HOUSE_SHOW") end
	W.run(6)
	if not O.prep then W.press(function() CraftingBuddy_BuyPressed("down") end); W.run(3) end
	check(O.prep and O.prep.id == 4339, "listings read")
	local n = #(ah.bought or {})
	W.press(function() CraftingBuddy_BuyPressed("down") end)
	W.run(3)
	check(#(ah.bought or {}) == n and O.check:IsShown(), "the press does not buy: the pop-up asks")
	W.press(function() _G.CraftingBuddyPriceCheckAccept:GetScript("OnClick")(_G.CraftingBuddyPriceCheckAccept) end)
	W.run(3)
	check(#(ah.bought or {}) == n + 1, "Accept buys it")
	check(#W.violations == 0, "the buy ran inside the Accept click")
	W.tsm.DBRegionSaleAvg = { [4339] = 1800 }
	check(O.Odd(4339, 2000) == nil, "11% over: no warning")
	W.tsm.DBRegionSaleAvg = { [4339] = 5000 }
	check(O.Odd(4339, 1750) == nil, "63% under the average: no warning, it is bought like any other (0.53.0)")
	W.tsm.DBRegionSaleAvg = {}
	CB.Options.Set("buyEq", was)
	CB.prices.faction.now[4339] = nil
	ah.listings[4339] = nil
	CB.Char().inMail = {}
	R.ClearQueue()
	O.frame:Hide()
	if opened then W.fire("AUCTION_HOUSE_CLOSED"); W.run(1) end
end

print("== (0.60.1) a press with the mouse on the game's auction house window sends nothing")
do
	local G = CB.Gate
	local wasOpen, wasShown = G.open, AuctionHouseFrame:IsShown()
	W.fire("AUCTION_HOUSE_SHOW"); W.run(0.1)
	AuctionHouseFrame:Show()
	local child = CreateFrame("Frame", nil, AuctionHouseFrame)
	W.mouseFocus = child
	check(G.Busy({ press = true }) == "mouse", "the mouse on its list: a press waits")
	W.mouseFocus = nil
	check(G.Busy({ press = true }) ~= "mouse", "moved off: free again")
	if not wasShown then AuctionHouseFrame:Hide() end
	if not wasOpen then W.fire("AUCTION_HOUSE_CLOSED"); W.run(0.1) end
end
