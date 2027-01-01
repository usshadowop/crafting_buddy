-- Stock.lua: stock targets, own auctions, restocking to the queue, the next step on one key or the wheel.
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local St, R, L, S, O = CB.Stock, CB.Recipes, CB.Ledger, CB.Sales, CB.Options
local ah = W.ah
local BOLT, CLOTH = 4339, 4338

_G.ItemSniper = nil
R.ClearQueue()
CB.Char().inMail = {}
W.profs = { { name = "Tailoring", rank = 200, max = 225, line = 197 } }
W.openTrade({ name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
	[3865] = W.recipe(3865, "Bolt of Mageweave", BOLT, 1, { { CLOTH, 5 } }) } })
W.closeTrade()
W.setBag(BOLT, 3); W.setBag(CLOTH, 0)
CB.prices.faction.now[BOLT] = { low = 8000, qty = 30, t = time() }
CB.prices.faction.now[CLOTH] = { low = 1000, qty = 300, t = time() }
CB.prices.faction.hist[CLOTH] = nil
CB.Char().onAH = {}

print("== a target; stock is bags + bank + mail + own auctions")
do
	ah.owned = { { auctionID = 9001, itemID = BOLT, quantity = 2, unitPrice = 8000, timeLeftSeconds = 80000 },
		{ auctionID = 9002, itemID = BOLT, quantity = 4, sold = true, incoming = 30000 } }
	W.slash("stock Bolt of Mageweave 5")
	check(CB.Char().stock[BOLT] == 5, "/cb stock Bolt of Mageweave 5")
	W.fire("AUCTION_HOUSE_SHOW")
	W.run(3)
	check(St.OnAH(BOLT) == 2, "own auctions read at the auction house: 2 up (the sold ones not counted)")
	S.Record("Bolt of Mageweave", 4, 30000, 1500, time() + 1)
	check(St.OnAH(BOLT) == 2, "the gold of the 4 shown as sold, taken later, is not taken off again")
	local all, held, up = St.Count(BOLT)
	check(all == 5 and held == 3 and up == 2, "3 in the bags + 2 up = 5")
	St.Restock()
	check(R.Queued(3865) == nil, "stocked: nothing queued")
	W.fire("AUCTION_HOUSE_CLOSED")
end

print("== a bag in a bag slot (or anything worn) is not stock")
do
	local was = GetInventoryItemID
	local BAG = 4245 -- (any id: the game's count includes the one in the bag slot)
	W.setBag(BAG, 3)
	GetInventoryItemID = function(unit, slot) if slot == 20 or slot == 21 then return BAG end end
	check(CB.InBags(BAG) == 1, "3 counted by the game, 2 of them are bags in use: 1 in stock (" .. CB.InBags(BAG) .. ")")
	local total = St.Count(BAG)
	check(total == 1 + St.OnAH(BAG), "the stock count leaves them out")
	GetInventoryItemID = was
	W.setBag(BAG, 0)
end

print("== a sale: the shortfall is queued, when it still pays")
do
	CB.Gate.lastOther = -100
	S.Record("Bolt of Mageweave", 1, 8000, 400)
	ah.owned[1].quantity = 1 -- (the house's own list: one of the two sold)
	check(St.OnAH(BOLT) == 1, "one sold: 1 up")
	St.Restock()
	local q = R.Queued(3865)
	check(q and q.restock and R.Left(3865) == 1, "1 bolt to make: on the queue")
	local l = St.lines[1]
	check(l.status == "queued" and l.short == 1, "the Stock line says restocking")
	CB.prices.faction.now[BOLT] = { low = 6000, qty = 30, t = time() }
	St.Restock()
	check(R.Queued(3865) == nil and St.lines[1].status == "nopay", "at 60s a bolt (5x10s cloth): under the 20% minimum, not restocked")
	CB.prices.faction.now[BOLT] = { low = 8000, qty = 30, t = time() }
	St.Restock()
	check(R.Left(3865) == 1, "dearer again: queued again")
end

print("== one key or the wheel: buy at the auction house, craft at the profession")
do
	ah.listings[CLOTH] = { { unitPrice = 900, quantity = 50 } }
	W.fire("AUCTION_HOUSE_SHOW")
	W.run(2)
	check(W.overrides.MOUSEWHEELUP == "CraftingBuddyWheelButton", "the wheel is ours at the auction house")
	check(W.overrides["CTRL-MOUSEWHEELUP"] == "CraftingBuddyWheelButton", "Ctrl+scroll is ours too (Item Sniper may take the plain wheel)")
	local wheel = _G.CraftingBuddyWheelButton
	local bought = #(ah.bought or {})
	for _ = 1, 3 do
		W.press(function() wheel:GetScript("OnClick")(wheel) end)
		W.run(3)
		if #(ah.bought or {}) > bought then break end
	end
	check(#(ah.bought or {}) == bought + 1 and ah.bought[#ah.bought].qty == 5, "the wheel bought the 5 cloth")
	-- nothing left to buy, the profession window open beside the auction house: the wheel crafts
	W.setBag(CLOTH, 5); CB.Char().inMail = {}
	W.openTrade({ name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
		[3865] = W.recipe(3865, "Bolt of Mageweave", BOLT, 1, { { CLOTH, 5 } }) } })
	W.run(1)
	local n = #W.crafted
	W.press(function() wheel:GetScript("OnClick")(wheel) end)
	check(#W.crafted == n + 1 and W.crafted[#W.crafted].id == 3865, "at the auction house with nothing to buy, the wheel crafts")
	W.fire("AUCTION_HOUSE_CLOSED")
	W.run(1)
	check(W.overrides.MOUSEWHEELUP == "CraftingBuddyWheelButton", "the profession window keeps the wheel")
	W.run(2)
	check(W.bagCount(BOLT) == 4 and R.Queued(3865) == nil, "4 in the bags + 1 up: stocked, off the queue")
	W.closeTrade()
	CB.Crafter.frame:Hide()
	W.run(1)
	check(next(W.overrides) == nil, "the wheel is given back when both close")
	W.slash("stock Bolt of Mageweave 0")
	check(CB.Char().stock[BOLT] == nil, "a target of 0 removes it")
end

print("== Auto mode: every recipe the filters show gets the Auto count, once it pays; a hand target wins")
do
	R.ClearQueue()
	W.setBag(BOLT, 0); CB.Char().onAH = { [BOLT] = { n = 0, t = time() + 5 } } -- (none up, as last read)
	W.run(6)
	CB.Char().stock = {}
	CB.prices.faction.now[BOLT] = { low = 6000, qty = 30, t = time() }
	CB.prices.faction.now[CLOTH] = { low = 1000, qty = 300, t = time() + 6 }
	O.Set("autoOn", true)
	O.Set("autoStock", 3)
	St.Restock()
	local l
	for _, x in ipairs(St.lines) do if x.id == BOLT then l = x end end
	check(l and l.auto and l.target == 3 and l.status == "nopay" and R.Queued(3865) == nil, "bolts at 60s do not pay: waiting, nothing queued")
	CB.prices.faction.now[BOLT] = { low = 9000, qty = 30, t = time() }
	St.autoSince = {}
	St.Restock()
	for _, x in ipairs(St.lines) do if x.id == BOLT then l = x end end
	check(l.status == "new" and R.Queued(3865) == nil, "(0.57.0) bolts at 90s pay, but new on the list: nothing bought for 30s")
	W.run(15)
	CB.prices.faction.now[BOLT] = { low = 9000, qty = 30, t = time() }
	CB.prices.faction.now[CLOTH] = { low = 1000, qty = 300, t = time() }
	St.Restock()
	check(R.Queued(3865) == nil, "15s on: still waiting")
	W.run(16)
	CB.prices.faction.now[BOLT] = { low = 9000, qty = 30, t = time() }
	CB.prices.faction.now[CLOTH] = { low = 1000, qty = 300, t = time() }
	St.Restock()
	check(R.Queued(3865) and R.Left(3865) == 3, "bolts at 90s pay for 30s: 3 crafts on the queue by themselves")
	W.slash("stock Bolt of Mageweave 1")
	check(R.Left(3865) == 1, "a target set by hand wins: 1")
	W.slash("stock Bolt of Mageweave 0")
	CB.S().station = "Anvil"
	St.Restock()
	check(R.Queued(3865) == nil, "a filter that leaves bolts out: their restock goes")
	CB.S().station = nil
	O.Set("autoOn", false)
	St.Restock()
	R.ClearQueue()
end

print("== vendor mats at the auction house over the vendor price, when ticked")
do
	CB.db.vendorBuy[2321] = { unit = 100, t = time() }
	local cap, v = CB.Order.Cap(2321)
	check(cap == 99 and v, "unticked: one copper under the vendor")
	O.Set("vendorOver", true)
	O.Set("vendorOverPct", 25)
	cap, v = CB.Order.Cap(2321)
	check(cap == 125 and v, "ticked: up to 25% over the vendor's 1s")
	O.Set("vendorOver", false)
end

print("== a vendor opens: the vendor mats the queue needs are bought there, only what is short")
do
	R.ClearQueue()
	W.setBag(2321, 0); W.setBag(4339, 4)
	CB.Char().inMail = {}
	CB.db.vendorBuy[2321] = { unit = 100, t = time() }
	CB.prices.faction.now[2321] = { low = 300, qty = 50, t = time() }
	R.Pick(12053, true); R.SetCrafts(12053, "2")
	W.merchant = { { itemID = 2321, price = 100, stack = 1 } }
	W.merchantBuys = {}
	W.chat = {}
	W.fire("MERCHANT_SHOW")
	W.run(1)
	local n = 0
	for _, b in ipairs(W.merchantBuys or {}) do n = n + (b.qty or b.n or 0) end
	check(#W.merchantBuys >= 1 and n == 4, "4 Fine Thread bought (2 gloves x 2): " .. n)
	check(lastChat("bought 4 Fine Thread from the vendor") ~= nil, "chat says what it bought")
	O.Set("vendorAuto", false)
	W.merchantBuys = {}
	W.fire("MERCHANT_SHOW")
	W.run(1)
	check(#W.merchantBuys == 0, "the option off: nothing bought")
	O.Set("vendorAuto", true)
	R.ClearQueue()
	W.merchant = {}
end

print("== a craft going on does not hold up posting (buying and posting do not stop a craft)")
do
	local C, Po = CB.Crafter, CB.Post
	local on, nxt, press = Po.On, Po.Next, Po.Press
	local posted = 0
	Po.On = function() return true end
	Po.Next = function() return { id = BOLT } end
	Po.Press = function() posted = posted + 1 return true end
	W.fire("AUCTION_HOUSE_SHOW"); W.run(1)
	C.last = { id = 3865, n = 5, at = GetTime(), done = 1, lastCast = GetTime() }
	local crafted = #W.crafted
	W.press(function() CraftingBuddy_StepPressed("down") end)
	check(posted == 1 and #W.crafted == crafted, "a batch going on: the step posts, and starts no craft")
	Po.On, Po.Next, Po.Press = on, nxt, press
	C.last = nil
	W.fire("AUCTION_HOUSE_CLOSED"); W.run(1)
end

print("== the step's order: post what is ready, then craft, then buy")
do
	local C, Po, O = CB.Crafter, CB.Post, CB.Order
	local on, nxt, press, cnext, cpress, onext = Po.On, Po.Next, Po.Press, C.Next, C.Press, O.NextToRead
	local did
	Po.On = function() return true end
	Po.Next = function() return { id = BOLT } end
	Po.Press = function() did = "post" return true end
	C.Next = function() return { id = 3865 }, 1 end
	C.Press = function() did = "craft" return true end
	O.NextToRead = function() return { id = CLOTH } end
	local opress = O.Press
	O.Press = function() did = "buy" return true end
	W.fire("AUCTION_HOUSE_SHOW"); W.run(1)
	C.last = nil; O.inflight, O.prep = nil, nil
	CraftingBuddy_StepPressed("down")
	check(did == "post", "something ready for sale: it is posted first")
	Po.Next = function() return nil end
	CraftingBuddy_StepPressed("down")
	check(did == "craft", "then a craft")
	C.Next = function() return nil, "nothing" end
	CraftingBuddy_StepPressed("down")
	check(did == "buy", "then buying")
	Po.On, Po.Next, Po.Press, C.Next, C.Press, O.NextToRead, O.Press = on, nxt, press, cnext, cpress, onext, opress
	W.fire("AUCTION_HOUSE_CLOSED"); W.run(1)
end

print("== money in the Shopping window: spent, profit, unsold crafted goods")
do
	local S = CB.Sales
	local sp = S.Spans()
	local before = S.SpentSince(sp.week)
	S.Spent(BOLT, 2, 5000, "ah")
	check(S.SpentSince(sp.session) >= 5000 and S.SpentSince(sp.week) == before + 5000, "a buy counts as spent")
	table.insert(CB.db.sales.spent, { t = time() - 10 * 86400, g = 777, id = BOLT, n = 1 })
	check(S.SpentSince(sp.week) == before + 5000, "older than 7 days: not in the week")
	local PANTS = 99997
	CB.db.ledger.lots[PANTS] = { { q = 2, c = 1000, s = "made", t = time(), ch = CB.CharKey() } }
	local units, worth, cost = S.Unsold()
	check(units >= 2 and cost >= 2000, "unsold goods counted with their cost")
	local all = S.Unsold(true)
	S.DB().soldWaiting[990001] = { id = PANTS, n = 1, t = time(), price = 3000 }
	local u2, _, c2, _, sold = S.Unsold()
	check(u2 == units - 1 and c2 == cost - 1000 and sold >= 1, "sold with its gold in the mail: not unsold, counted apart")
	check((S.Unsold(true)) == all, "the stock value limit still counts it")
	S.DB().soldWaiting[990001].booked = true
	check((S.Unsold()) == units, "a booked sale's lots are gone already: not taken off twice")
	S.DB().soldWaiting[990001] = nil
	CB.db.ledger.lots[PANTS] = nil
	local p0 = S.ProfitSince(sp.today)
	table.insert(CB.db.sales.sold, { t = time(), id = PANTS, n = 1, gross = 3000, cut = 150, cost = 1000 })
	check(S.ProfitSince(sp.today) == p0 + 1850, "profit after the cut and the cost")
	table.remove(CB.db.sales.sold)
	CB.Order.DrawMoney()
	check(true, "the money lines draw")
end

print("== cancel: an auction with more than 2 of others' units cheaper is due; one press cancels it")
do
	local Cn = CB.Cancel
	W.fire("AUCTION_HOUSE_SHOW")
	W.run(3)
	ah.owned = { { auctionID = 9101, itemID = BOLT, quantity = 1, unitPrice = 1000, timeLeftSeconds = 80000 } }
	Cn.own = { { auctionID = 9101, id = BOLT, unit = 1000, qty = 1, secs = 80000 } }
	Cn.due, Cn.sent = {}, {}
	Cn.Judge(BOLT, { { unitPrice = 900, quantity = 2, numOwnerItems = 0 }, { unitPrice = 1100, quantity = 5, numOwnerItems = 0 } }, true)
	check(Cn.Count() == 0, "2 ahead (dearer ones not counted): not due")
	Cn.Judge(BOLT, { { unitPrice = 1000, quantity = 13, numOwnerItems = 1 } }, true)
	check(Cn.Count() == 1 and Cn.Next().ahead == 12, "12 of others' at the same price as yours: ahead, due (0.45.2)")
	Cn.Judge(BOLT, { { unitPrice = 900, quantity = 2, numOwnerItems = 0 }, { unitPrice = 950, quantity = 1, numOwnerItems = 0 } }, true)
	check(Cn.Count() == 1 and Cn.Next().ahead == 3, "3 ahead: due")
	Cn.own[1].secs = 1200
	Cn.Judge(BOLT, { { unitPrice = 900, quantity = 9, numOwnerItems = 0 } }, true)
	check(Cn.Count() == 0, "under an hour left: left to run out")
	Cn.own[1].secs = 80000
	Cn.Judge(BOLT, { { buyoutAmount = 800, quantity = 1, containsOwnerItem = false }, { buyoutAmount = 800, quantity = 1, containsOwnerItem = false },
		{ buyoutAmount = 800, quantity = 1, containsOwnerItem = true }, { buyoutAmount = 800, quantity = 1, containsOwnerItem = false } }, false)
	check(Cn.Count() == 1, "gear: 3 of others' cheaper (yours left out): due")
	-- (0.61.0, Jon) yours cheaper count too, yours at the same price do not
	Cn.own = { { auctionID = 9101, id = BOLT, unit = 1000, qty = 1, secs = 80000 },
		{ auctionID = 9102, id = BOLT, unit = 990, qty = 1, secs = 80000 }, { auctionID = 9103, id = BOLT, unit = 990, qty = 1, secs = 80000 } }
	Cn.due = {}
	Cn.Judge(BOLT, { { unitPrice = 980, quantity = 2, numOwnerItems = 0 }, { unitPrice = 990, quantity = 2, numOwnerItems = 2 }, { unitPrice = 1000, quantity = 1, numOwnerItems = 1 } }, true)
	check(Cn.due[9101] and Cn.due[9101].ahead == 4, "others' 2 cheaper and 2 of yours cheaper: 4 ahead, due")
	check(not Cn.due[9102] and not Cn.due[9103], "your two at 9s90c: only the 2 of others' cheaper (each other's tie not counted): kept")
	Cn.own = { Cn.own[1] }
	Cn.Judge(BOLT, { { buyoutAmount = 800, quantity = 1, containsOwnerItem = false }, { buyoutAmount = 800, quantity = 1, containsOwnerItem = false },
		{ buyoutAmount = 800, quantity = 1, containsOwnerItem = true }, { buyoutAmount = 800, quantity = 1, containsOwnerItem = false } }, false)
	W.press(function() Cn.Press() end)
	check(#(ah.cancels or {}) >= 1 and ah.cancels[#ah.cancels] == 9101, "the press cancels it")
	check(Cn.Count() == 0, "nothing more due")
	W.fire("AUCTION_HOUSE_CLOSED")
	Cn.own, Cn.due, Cn.sent = {}, {}, {}
	CB.Char().inMail = {}
end

print("== (0.81.0) Aggressive mode: due when yours are not the lowest and the lowest is in the profit window")
do
	local Cn, Po = CB.Cancel, CB.Post
	local keepLots, keepS = CB.db.ledger.lots[BOLT], {}
	for _, k in ipairs({ "postMinPct", "postMinGold", "postAboveCost", "postLiquidate" }) do keepS[k] = CB.S()[k] end
	local keepList, keepUsual = CB.Sales.ListingCost, CB.History.Usual
	CB.Sales.ListingCost = function() return 50 end
	CB.History.Usual = function() return nil end
	CB.db.ledger.lots[BOLT] = nil
	L.Add(BOLT, 5, 450, "craft") -- (450 + 50 for posting = 500 each: 527 listed is the least that brings more after the 5% cut)
	local cost = L.GetCost(BOLT) + 50
	local edge = math.floor(cost / 0.95) + 1
	O.Set("postMinPct", 20); O.Set("postMinGold", nil); O.Set("postAboveCost", false); O.Set("postLiquidate", false)
	local function judge(own, ...)
		Cn.own, Cn.due, Cn.sent = own, {}, {}
		local rows = {}
		for _, r in ipairs({ ... }) do rows[#rows + 1] = { unitPrice = r[1], quantity = r[2], numOwnerItems = r[3] or 0 } end
		Cn.Judge(BOLT, rows, true)
		return own[1]
	end
	local function mine(unit, id, secs) return { auctionID = id or 9501, id = BOLT, unit = unit, qty = 1, secs = secs or 80000 } end
	judge({ mine(1000) }, { 900, 1 }, { 1000, 1, 1 })
	check(Cn.Count() == 0, "off: 1 ahead is within the limit of 2")
	local b = Po.ui.aggressive
	b:SetChecked(true); b:GetScript("OnClick")(b)
	check(CB.S().cancelAggressive == true and Cn.Limit() == 0, "the tick box turns it on")
	Po.frame:Show(); Po.Draw()
	check(b:GetChecked(), "and stays ticked")
	-- (0.81.1) the bottom row: no two buttons hang on the same one (Aggressive sat on "Sell in Item Sniper")
	local on, twice = {}, nil
	for _, n in ipairs({ "CraftingBuddyAggressive", "CraftingBuddySellingToItemSniper", "CraftingBuddyAddItemOpen", "CraftingBuddyPostRemoved", "CraftingBuddyCancelButton", "CraftingBuddyLiquidateAll" }) do
		local p, rel, _, x = _G[n]:GetPoint(1)
		local k = tostring(p) .. tostring(rel) .. tostring(x)
		if on[k] then twice = n end
		on[k] = true
	end
	check(not twice, "no two controls in the same place: " .. tostring(twice))
	check(Cn.own[1].judged == nil and next(Cn.readAt) == nil, "the old verdicts are dropped: read anew")
	judge({ mine(1000) }, { 900, 1 }, { 1000, 1, 1 })
	check(Cn.Count() == 1, "1 ahead, in the window: due")
	judge({ mine(1000) }, { 1000, 2, 1 })
	check(Cn.Count() == 1, "somebody at the same price: due")
	judge({ mine(1000, nil, 600) }, { 900, 1 })
	check(Cn.Count() == 1, "ten minutes left: due all the same")
	judge({ mine(1000) }, { 1000, 1, 1 }, { 1100, 9 })
	check(Cn.Count() == 0 and not Cn.own[1].keep, "yours the lowest: not due")
	judge({ mine(1000) }, { edge + 1, 1 })
	check(Cn.Count() == 1, "the repost makes a copper or less of profit, far under the 20% minimum: due")
	local a = judge({ mine(1000) }, { edge, 50 })
	check(Cn.Count() == 0 and a.keep and a.keep:find("no more than the", 1, true), "a copper less: no profit, 50 ahead: left up, and why: " .. tostring(a.keep))
	O.Set("postMinGold", 1000)
	judge({ mine(1000) }, { 900, 1 })
	check(Cn.Count() == 1, "the minimum in gold does not matter either")
	O.Set("postMinGold", nil)
	Po.LiqDB()[BOLT] = true
	judge({ mine(1000) }, { 200, 1 })
	check(Cn.Count() == 1, "liquidating: no minimum")
	Po.LiqDB()[BOLT] = nil
	judge({ mine(1000), mine(850, 9502) }, { 900, 5 })
	check(Cn.Count() == 0 and Cn.own[1].keep, "another of yours is the lowest: not due")
	-- a likely bait under it does not count; too few listed to tell: the repost is at the usual price, no better than yours
	CB.History.Usual = function() return 1001 end
	judge({ mine(1000) }, { 300, 1 }, { 1000, 1, 1 })
	check(Cn.Count() == 0, "a bait under it: not due")
	judge({ mine(1000) }, { 300, 1 }, { 950, 1 }, { 1000, 1, 1 })
	check(Cn.Count() == 0, "it would go up again at the price it has: not due, no going round")
	CB.History.Usual = function() return nil end
	local keepNet = CB.Ledger.GetCost
	CB.Ledger.GetCost = function() return nil end
	local pays = CB.Prices.Profit
	CB.Prices.Profit = function() return { value = 100, cost = 100 } end
	judge({ mine(1000) }, { 900, 1 })
	check(Cn.Count() == 0, "cost not known and the craft makes nothing: left up")
	CB.Prices.Profit = function() return { value = 101, cost = 100 } end
	judge({ mine(1000) }, { 900, 1 })
	check(Cn.Count() == 1, "cost not known, the craft makes a little: due")
	CB.Ledger.GetCost, CB.Prices.Profit = keepNet, pays
	b:SetChecked(false); b:GetScript("OnClick")(b)
	check(not CB.S().cancelAggressive and Cn.Limit() == 2, "unticked: the limit is back")
	judge({ mine(900), mine(1000, 9502) }, { 950, 7 })
	check(Po.DueOf(BOLT) == 1 and Cn.due[9502] and not Cn.due[9501], "yours the lowest, a dearer one of yours with 7 and yours ahead: 1 to cancel, for its row")
	CB.Sales.ListingCost, CB.History.Usual = keepList, keepUsual
	CB.db.ledger.lots[BOLT] = keepLots
	for _, k in ipairs({ "postMinPct", "postMinGold", "postAboveCost", "postLiquidate" }) do CB.S()[k] = keepS[k] end
	Cn.own, Cn.due, Cn.sent = {}, {}, {}
	Po.frame:Hide()
end

print("== max stock value: no new stock while the crafted goods held are worth the limit")
do
	local GOODS = 99996
	R.ClearQueue()
	CB.Char().stock = { [BOLT] = 9 }
	O.Set("stockMaxValue", nil)
	St.Restock()
	check(R.Queued(3865) ~= nil, "no limit: a restock is queued")
	CB.db.ledger.lots[GOODS] = { { q = 5, c = 20000, s = "craft", t = time(), ch = CB.CharKey() } }
	O.Set("stockMaxValue", 50000)
	St.Restock()
	check(St.full ~= nil and R.Queued(3865) == nil, "goods worth 1g (5 x 20s at cost, no price) over a 5s limit: the restock comes off")
	local line
	for _, l in ipairs(St.lines) do if l.id == BOLT then line = l end end
	check(line and line.status == "full", "the Stock window says: stock value full")
	O.Set("stockMaxValue", 500000)
	St.Restock()
	check(St.full == nil and R.Queued(3865) ~= nil, "under a 50g limit: restocking again")
	O.Set("stockMaxValue", nil)
	CB.db.ledger.lots[GOODS] = nil
	CB.Char().stock = {}
	R.ClearQueue()
end

print("== Pause buying (sell down): what is queued is still bought; nothing new is queued")
do
	local Or = CB.Order
	check(CraftingBuddyPauseBuying ~= nil, "a Pause buying tick box in the Shopping window")
	R.ClearQueue()
	CB.Char().stock = { [BOLT] = 9 }
	W.setBag(BOLT, 0)
	O.Set("stockOn", true)
	O.Set("buyPaused", true)
	St.Restock()
	check(not R.Queued(3865), "short of 9 bolts, but paused: no restock queued")
	O.Set("buyPaused", false)
	St.Restock()
	local q = R.Queued(3865)
	local want = q and q.crafts
	check(want and want >= 8, "unticked: the shortfall's crafts are queued: " .. tostring(want))
	O.Set("buyPaused", true)
	q.made = 4
	St.Restock()
	check(R.Queued(3865) and R.Queued(3865).crafts == want, "ticked with a restock under way: it goes on to the end, not raised")
	O.Set("buyPaused", false)
	CB.Char().stock = {}
	R.ClearQueue()
end

print("== Pause buying with Auto mode: a recipe ticked by hand queues up to Auto keeps (0.66.0, Jon)")
do
	R.ClearQueue()
	CB.Char().stock = {}
	W.setBag(BOLT, 0)
	O.Set("stockOn", true)
	O.Set("autoOn", true)
	O.Set("autoStock", 3)
	O.Set("makeEach", 1)
	O.Set("buyPaused", true)
	St.Restock()
	check(not R.Queued(3865), "Auto mode, paused: nothing queued by itself")
	R.UserPick(3865)
	check(R.Crafts(3865) == 1, "ticked by hand: Crafts of each (1) before the restock runs")
	local have = St.Count(BOLT)
	St.Restock()
	local q = R.Queued(3865)
	check(q and not q.restock and R.Left(3865) == 3 - have, ("after it: %d (Auto keeps 3, %d held), still the hand tick: %s"):format(3 - have, have, tostring(q and q.crafts)))
	W.setBag(BOLT, 2)
	q.crafts = nil
	St.Restock()
	check(R.Left(3865) == math.max(1, 3 - have - 2), "2 more held: " .. tostring(R.Left(3865)) .. " to make")
	O.Set("buyPaused", false)
	O.Set("autoOn", false)
	W.setBag(BOLT, 0)
	CB.Char().stock = {}
	R.ClearQueue()
end

print("== Automation boxes: the next step does only what is ticked")
do
	O.Set("autoBuy", false); O.Set("autoCraft", false)
	W.fire("AUCTION_HOUSE_SHOW")
	local n = #(ah.bought or {})
	local craftCalls = 0
	local was = CB.Crafter.Press
	CB.Crafter.Press = function() craftCalls = craftCalls + 1 return true end
	local readWas = CB.Order.Press
	local buyCalls = 0
	CB.Order.Press = function() buyCalls = buyCalls + 1 return false end
	W.press(function() St.Step() end)
	check(buyCalls == 0 and craftCalls == 0, "Buy and Craft unticked: the step neither buys nor crafts")
	CB.Crafter.Press, CB.Order.Press = was, readWas
	O.Set("autoBuy", true); O.Set("autoCraft", true)
	W.fire("AUCTION_HOUSE_CLOSED")
end

print("== (0.75.0) a hand tick raised to a stock target goes back to the ticked number when it stops paying")
do
	local BOLT_ID = 4339
	local now, was = CB.prices.faction.now, St.Pays
	local s = CB.S()
	local target, auto, pause = CB.Char().stock[BOLT_ID], s.autoOn, s.pauseBuying
	R.ClearQueue(); s.autoOn = false
	R.Pick(3865, true); R.SetCrafts(3865, "2")
	CB.Char().stock[BOLT_ID] = 500
	St.Pays = function() return true end
	St.Restock()
	check(R.Left(3865) > 2, "it pays: raised to the target: " .. R.Left(3865))
	St.Pays = function() return false, "under your minimum" end
	St.Restock()
	check(R.Queued(3865) and R.Left(3865) == 2 and not R.Held(3865), "it does not: the 2 ticked stay, and are not held")
	St.Pays = was
	CB.Char().stock[BOLT_ID], s.autoOn = target, auto
	R.ClearQueue()
end

print("== the activity log: purchases, posts, cancels, restocks with their time; a window and an export")
do
	local n0 = #(CB.db.log or {})
	CB.Order.Bought(CLOTH, 5, 5000)
	CB.Order.inflight = nil
	CB.Log("restock", "queued %d crafts of %s", 2, "Bolt")
	local log = CB.db.log
	check(#log >= n0 + 2, "entries added")
	local found
	for i = n0 + 1, #log do if log[i].k == "buy" and log[i].m:find("bought 5") and log[i].t then found = true end end
	check(found, "a purchase is logged with its time")
	St.Step()
	CB.Log("info", "after a step")
	check(log[#log].step == true, "what follows a press of the step key is marked [step]")
	CB.ActivityLog.Toggle()
	check(CraftingBuddyLog:IsShown(), "/cb log opens the window")
	check(CB.ActivityLog.Export():find("restock"), "the export has the entries")
	CB.ActivityLog.Toggle()
	CB.stepAt = nil
	CB.Char().inMail = {}
end

print("== vendor finder: learns who sells what; after the auction house a box with the nearest seller, a pin and a ping")
do
	local Vd = CB.Vendors
	R.ClearQueue()
	W.setBag(2321, 0); W.setBag(4339, 4)
	CB.Char().inMail = {}
	CB.db.vendorBuy[2321] = { unit = 100, t = time() }
	R.Pick(12053, true); R.SetCrafts(12053, "2")
	O.Set("vendorAuto", false)
	-- two thread sellers: one far, one near
	W.npc = { name = "Far Trader", id = 701 }; W.where = { map = 1453, x = 0.9, y = 0.9 }
	W.merchant = { { itemID = 2321, price = 100, stack = 1 } }
	W.fire("MERCHANT_SHOW")
	W.npc = { name = "Near Trader", id = 702 }; W.where = { map = 1453, x = 0.2, y = 0.2 }
	W.fire("MERCHANT_SHOW")
	W.npc, W.merchant = nil, {}
	check(CB.db.vendors[701] and CB.db.vendors[701].items[2321] and CB.db.vendors[702], "both vendors learned with what they sell")
	W.where = { map = 1453, x = 0.25, y = 0.25 }
	W.fire("AUCTION_HOUSE_SHOW"); W.fire("AUCTION_HOUSE_CLOSED")
	W.run(1)
	check(CraftingBuddyVendors:IsShown(), "leaving the auction house with thread short: the box opens")
	check(W.waypoint and W.waypoint.x == 0.2 and W.tracked, "the map pin goes on the nearest seller")
	check(CraftingBuddyVendorPing:GetAttribute("macrotext"):find("/targetexact Near Trader", 1, true), "Ping targets and pings the nearest seller")
	Vd.Next()
	check(CraftingBuddyVendorPing:GetAttribute("macrotext"):find("Far Trader", 1, true) and W.waypoint.x == 0.9, "Next goes to the other seller")
	CraftingBuddyVendors:Hide()
	O.Set("vendorFind", false)
	W.fire("AUCTION_HOUSE_SHOW"); W.fire("AUCTION_HOUSE_CLOSED"); W.run(1)
	check(not CraftingBuddyVendors:IsShown(), "the option off: no box")
	O.Set("vendorFind", true); O.Set("vendorAuto", true)
	R.ClearQueue()
end

print("== My rate: a Sold row counts at once (once, not again with its mail); a cancel counts when made; each change is logged")
do
	local St2 = CB.Stats
	local CANCELLED = 0
	S.DB().sold, S.DB().returned, S.DB().soldWaiting, S.DB().rates = {}, {}, {}, {}
	ah.owned = { { auctionID = 9201, itemID = BOLT, quantity = 1, sold = true, incoming = 8000 },
		{ auctionID = 9202, itemID = BOLT, quantity = 1, unitPrice = 8000, timeLeftSeconds = 80000 } }
	C_AuctionHouse.QueryOwnedAuctions({}); W.run(1)
	check(St2.MyRate(BOLT) == 1, "the Sold row: 1 of 1 ended sold, before any mail: " .. tostring(St2.MyRate(BOLT)))
	C_AuctionHouse.QueryOwnedAuctions({}); W.run(1)
	check(S.WaitingUnits(BOLT) == 1, "read again: still counted once")
	S.Record("Bolt of Mageweave", 1, 8000, 400)
	check(S.WaitingUnits(BOLT) == 0 and St2.MyRate(BOLT) == 1, "its mail taken: a sale, not two")
	W.press(function() C_AuctionHouse.CancelAuction(9202) end)
	check(math.abs(St2.MyRate(BOLT) - 0.5) < 0.001, "a cancel: 1 of 2")
	local back = S.DB().returned[#S.DB().returned]
	check(back.cancel and back.lost == math.floor((S.DepositEach(BOLT) or 0) + 0.5), "the cancel loses the deposit: " .. tostring(back.lost))
	local found
	for _, e in ipairs(CB.db.log or {}) do if e.m:find("A cancellation changed") and e.m:find("0.50") then found = true end end
	check(found, "the log: a cancellation changed the sale rate to 0.50")
	W.inbox = { { sender = "Auction House", subject = "Auction canceled: Bolt of Mageweave", items = { { name = "Bolt of Mageweave", itemID = BOLT, count = 1 } } } }
	TakeInboxItem(1, 1); W.run(1)
	check(#S.DB().returned == 1, "the cancel's mail is not counted again")
	-- (0.79.0) the tick box: cancellations counted or not, in the settings and on the main window
	local before, logged = S.ListingCost(BOLT), #CB.db.log
	CB.Options.Set("rateCancels", false)
	check(St2.MyRate(BOLT) == 1 and St2.MyRate(BOLT, true) == 0.5, "cancellations not counted: 1 of 1; both can be asked for")
	check(S.DB().rates[BOLT] == 1, "what the log compares with follows")
	check(S.ListingCost(BOLT) == before, "the posting cost still counts them")
	check(St2.BothRates(BOLT) == "0.50 counting cancellations, 1.00 without", "both in words: " .. St2.BothRates(BOLT))
	S.Returned(BOLT, 1, false)
	check(St2.MyRate(BOLT) == 0.5, "an expired one counts either way")
	back.mail = nil
	S.Returned(BOLT, 1, true)
	check(St2.MyRate(BOLT) == 0.5 and S.DB().returned[3].cancel, "a cancel known only from its mail is a cancellation")
	CB.Options.Set("rateCancels", true)
	check(St2.MyRate(BOLT) == 0.25, "ticked again: 1 of 4")
	-- old returns put right, once, and only in the record they are from
	local fix = { id = "r1", drop = { { BOLT, 5, 1 } }, add = { { BOLT, 50, 2, 7, true } } }
	check(S.RepairReturns(fix) == nil and #S.DB().returned == 3, "a record that is not the one expected is left alone")
	table.insert(S.DB().returned, 1, { t = 5, id = BOLT, n = 1, lost = 1, ch = "me" })
	fix.id = "r2"
	check(S.RepairReturns(fix) == 1 and #S.DB().returned == 3 + 1 and S.DB().returned[1].t == 50 and S.DB().returned[1].n == 2
		and S.DB().returned[1].cancel and S.DB().returned[1].ch == "me", "the wrong row goes, the right one is put in")
	check(S.RepairReturns(fix) == nil and #S.DB().returned == 4, "once")
	W.fire("AUCTION_HOUSE_CLOSED"); ah.owned = {}
end

print("== the capital sellers shipped: found by city, nearest first; a visit's own record wins")
do
	local Vd = CB.Vendors
	local list = Vd.Sellers(2321)
	local mahu
	for _, s in ipairs(list) do if s.id == 3005 then mahu = s end end
	check(mahu and mahu.city == "Thunder Bluff" and mahu.map == Vd.CityMap("Thunder Bluff") and math.abs(mahu.x - 0.434) < 0.001, "Mahu sells Fine Thread, in Thunder Bluff")
	local cities = {}
	for _, s in ipairs(Vd.Sellers(2324)) do if s.city then cities[s.city] = true end end
	check(cities["Orgrimmar"] and cities["Undercity"] and cities["Thunder Bluff"] and not cities["Stormwind City"], "Bleach: a seller in each Horde capital, none in the Alliance's")
	W.faction = "Alliance"
	cities = {}
	for _, s in ipairs(Vd.Sellers(2324)) do if s.city then cities[s.city] = true end end
	check(cities["Stormwind City"] and cities["Ironforge"] and cities["Darnassus"] and not cities["Orgrimmar"], "an Alliance character: the other way round")
	W.faction = nil
end

print("== (0.76.0) in Orgrimmar the finder lists Orgrimmar's vendors, not one visited in the Undercity that sells more")
do
	local Vd = CB.Vendors
	local wasWhere, wasVendors, wasInfo, wasClear = W.where, CB.db.vendors, C_Map.GetMapInfo, C_Map.ClearUserWaypoint
	local names = { [1454] = { name = "Orgrimmar", parentMapID = 1411 }, [1458] = { name = "Undercity", parentMapID = 1420 },
		[9001] = { name = "Cleft of Shadow", parentMapID = 1454 }, [1411] = { name = "Durotar", parentMapID = 1414 } }
	C_Map.GetMapInfo = function(id) return names[id] end
	C_Map.ClearUserWaypoint = function() W.waypoint = nil end
	-- the owner's saved record of Daniel Bartlett
	CB.db.vendors = { [4561] = { name = "Daniel Bartlett", map = 1458, x = 0.641, y = 0.375, items = { [3372] = true, [2320] = true, [2321] = true, [4291] = true } } }
	local function needs(...)
		local out = {}
		for _, id in ipairs({ ... }) do out[#out + 1] = { id = id, left = 1, sellers = Vd.Local(Vd.Sellers(id)) } end
		return out
	end
	local function all(list, map) for _, n in ipairs(list) do for _, s in ipairs(n.sellers) do if s.map ~= map then return false, s.name end end end return true end
	W.where = { map = 1454, x = 0.55, y = 0.6 }
	local n = needs(3372, 2321, 4291)
	check(all(n, 1454) and #n[1].sellers > 0, "every seller listed is in Orgrimmar")
	local stops = Vd.Stops(n)
	check(stops[1].v.map == 1454 and #stops[1].items == 3, "the first stop has all three, in Orgrimmar: " .. stops[1].v.name)
	n = needs(17035)
	check(all(n, 1454) and #n[1].sellers == 3 and n[1].sellers[1].here and not n[1].sellers[1].x, "Stranglethorn Seed: Orgrimmar's reagent vendors, their spot not known")
	W.waypoint = {}; Vd.pinned = true
	Vd.Pin(n[1].sellers[1])
	check(W.waypoint == nil, "no spot known: our earlier pin goes")
	W.where = { map = 9001, x = 0.5, y = 0.5 }
	check(all(needs(3372), 1454), "in the Cleft of Shadow: still Orgrimmar")
	W.where = { map = 1458, x = 0.6, y = 0.4 }
	n = needs(3372, 2321)
	check(all(n, 1458) and Vd.Stops(n)[1].v.name == "Daniel Bartlett", "in the Undercity: its own vendors")
	W.where = { map = 1411, x = 0.5, y = 0.1 }
	n = needs(3372)
	check(#n[1].sellers > 5 and not n[1].sellers[1].here and n[1].sellers[1].place, "nobody known here: the others, with their city's name")
	-- one elsewhere that sells more does not go before one here
	stops = Vd.Stops({ { id = 1, left = 1, sellers = { { id = 1, name = "HereOne", here = true } } },
		{ id = 2, left = 1, sellers = { { id = 2, name = "Away" } } }, { id = 3, left = 1, sellers = { { id = 2, name = "Away" } } } })
	check(stops[1].v.name == "HereOne" and stops[2].v.name == "Away", "vendors here first")
	-- the open box follows you to another city
	R.ClearQueue(); W.setBag(2321, 0); W.setBag(4339, 4)
	CB.db.vendorBuy[2321] = { unit = 100, t = time() }
	R.Pick(12053, true)
	W.where = { map = 1458, x = 0.6, y = 0.4 }
	Vd.pick = 1; CraftingBuddyVendors:Show(); Vd.Draw()
	check(CraftingBuddyVendorPing:GetAttribute("macrotext"):find("Daniel Bartlett", 1, true), "open in the Undercity: Daniel Bartlett")
	W.where = { map = 1454, x = 0.55, y = 0.6 }
	W.fire("ZONE_CHANGED_NEW_AREA"); W.run(2)
	check(not CraftingBuddyVendorPing:GetAttribute("macrotext"):find("Daniel Bartlett", 1, true) and W.waypoint and W.waypoint.uiMapID == 1454, "then in Orgrimmar: a vendor there, with the pin")
	CraftingBuddyVendors:Hide(); R.ClearQueue()
	W.where, CB.db.vendors, C_Map.GetMapInfo, C_Map.ClearUserWaypoint = wasWhere, wasVendors, wasInfo, wasClear
	CB.db.cityMaps = nil
end

print("== an auction that expires counts as in the mail; one that sold or was cancelled does not")
do
	local ch = CB.Char()
	ch.inMail, ch.ownedSeen = {}, {}
	ah.owned = { { auctionID = 9301, itemID = BOLT, quantity = 2, unitPrice = 1000, timeLeftSeconds = 30 },
		{ auctionID = 9302, itemID = BOLT, quantity = 1, unitPrice = 1000, timeLeftSeconds = 7000 },
		{ auctionID = 9303, itemID = BOLT, quantity = 4, unitPrice = 1000, timeLeftSeconds = 7000 } }
	ah.ownedView = ah.owned
	W.fire("OWNED_AUCTIONS_UPDATED")
	check(not ch.inMail[BOLT], "all still up: nothing in the mail")
	W.now = W.now + 60
	-- 9301 ran out; 9302 vanished early (sold); 9303 cancelled in the game's own tab
	W.press(function() C_AuctionHouse.CancelAuction(9303) end)
	ah.owned = {}; ah.ownedView = {}
	W.fire("OWNED_AUCTIONS_UPDATED")
	check(ch.inMail[BOLT] and ch.inMail[BOLT].n == 6, "expired 2 + cancelled 4 in the mail, the sold one not: " .. tostring(ch.inMail[BOLT] and ch.inMail[BOLT].n))
	ch.inMail, ch.ownedSeen = {}, {}
	ah.cancels = {}
end

print("== the vendor Ping macro puts no raid marker on the vendor (SetRaidTarget is blocked there)")
do
	local m = CB.Vendors and CB.Vendors.Macro and CB.Vendors.Macro("Daniel Bartlett") or ""
	check(m:find("/targetexact Daniel Bartlett", 1, true) and m:find("/ping", 1, true), "targets and pings")
	check(not m:find("/tm", 1, true) and not m:find("/worldmarker", 1, true), "no marker")
end

print("== vendor finder: one vendor with every mat goes before a nearer one with part of them")
do
	local Vd = CB.Vendors
	local near = { id = 1, name = "Near", dist = 0.02 }
	local all = { id = 2, name = "AllOfIt", dist = 0.10 }
	local far = { id = 3, name = "Far", dist = 0.30 }
	local needs = {
		{ id = 2321, left = 3, sellers = { near, all } },
		{ id = 2604, left = 2, sellers = { all, far } },
		{ id = 4340, left = 1, sellers = { all } },
	}
	local stops = Vd.Stops(needs)
	check(stops[1].v.name == "AllOfIt" and #stops[1].items == 3, "the vendor with all three is the one stop: " .. stops[1].v.name)
	check(stops[2] and stops[2].v.name == "Near", "the others follow for Next vendor, nearest first")
	needs[3].sellers = { far }
	stops = Vd.Stops(needs)
	check(stops[1].v.name == "AllOfIt" and #stops[1].items == 2 and stops[2].v.name == "Far" and #stops[2].items == 1,
		"no one has all: the most first, then the one for what is left")
end

print("== cancel, end to end for gear: others at your price are read and counted; the verdict survives a list refresh")
do
	local Cn = CB.Cancel
	local BELT = 14131
	R.ClearQueue()
	W.openTrade({ name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
		[3865] = W.recipe(3865, "Bolt of Mageweave", BOLT, 1, { { 4338, 5 } }),
		[99131] = W.recipe(99131, "Ritual Belt", BELT, 1, { { BOLT, 2 } }) } })
	W.closeTrade()
	O.Set("sellOn", true)
	W.fire("AUCTION_HOUSE_SHOW")
	ah.owned = { { auctionID = 9301, itemID = BELT, quantity = 1, unitPrice = 30097, timeLeftSeconds = 80000 } }
	ah.ownedView = ah.owned
	ah.listings[BELT] = {}
	for i = 1, 13 do ah.listings[BELT][i] = { auctionID = 9400 + i, buyout = 30097, quantity = 1 } end
	ah.listings[BELT][14] = { auctionID = 9301, buyout = 30097, quantity = 1, own = true }
	ah.itemRowsLate = 1 -- (gear: the first answer has no rows; they follow a second later)
	Cn.own, Cn.due, Cn.sent, Cn.readAt = {}, {}, {}, {}
	W.fire("OWNED_AUCTIONS_UPDATED")
	W.run(15)
	check(Cn.Count() == 1 and Cn.Next().ahead == 13, "13 others at the same price: due (" .. tostring(Cn.own[1] and Cn.own[1].ahead) .. ")")
	W.fire("OWNED_AUCTIONS_UPDATED")
	check(Cn.own[1].ahead == 13 and Cn.own[1].judged, "a refresh of the list keeps the verdict")
	-- (0.45.5) the game's Auctions tab shows these listings: read as they are, no search that would empty its list
	local hf = AuctionHouseFrame
	check(Cn.WindowShowsListings(), "the game's window shows listings (its Auctions tab)")
	Cn.due = {}
	local sends = ah.sends or 0
	W.run(1)
	Cn.readAt = {}
	Cn.Read(BELT)
	check((ah.sends or 0) == sends and Cn.reading == nil and Cn.Count() == 1, "held rows read with no search sent: still due")
	hf.AuctionsFrame:Hide(); hf.ItemBuyFrame:Hide()
	Cn.readAt = {}
	W.run(2)
	check(Cn.reading ~= nil or (ah.sends or 0) > sends, "the game's window shows no listings: a search is sent")
	hf.AuctionsFrame:Show(); hf.ItemBuyFrame:Show()
	W.fire("AUCTION_HOUSE_CLOSED")
	O.Set("sellOn", false)
	Cn.own, Cn.due, Cn.sent = {}, {}, {}
	ah.owned, ah.ownedView, ah.listings[BELT], ah.itemRowsLate = {}, nil, nil, nil
	R.ClearQueue()
end

print("== Auto mode: a recipe unticked by hand stays unticked, until it is ticked by hand again")
do
	R.ClearQueue()
	CB.Char().stock = {}
	CB.Char().autoOff = {}
	W.openTrade({ name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
		[3865] = W.recipe(3865, "Bolt of Mageweave", BOLT, 1, { { 4338, 5 } }) } })
	W.closeTrade()
	CB.prices.faction.now[BOLT] = { low = 6000, qty = 30, t = time() }
	CB.prices.faction.now[4338] = { low = 100, qty = 300, t = time() }
	W.setBag(BOLT, 0)
	local wait = St.NEW_WAIT; St.NEW_WAIT = 0
	O.Set("autoOn", true)
	St.Restock()
	check(R.Queued(3865) ~= nil, "Auto mode ticks the bolt")
	W.chat = {}
	R.UserPick(3865)
	St.Restock()
	check(R.Queued(3865) == nil and lastChat("Auto mode leaves it out") ~= nil, "unticked by hand: Auto mode does not tick it again")
	R.UserPick(3865)
	check(R.Queued(3865) ~= nil and not R.AutoOff(3865), "ticked by hand: back in Auto mode")
	R.UserClearQueue()
	St.Restock()
	check(R.Queued(3865) == nil, "Untick all: they stay unticked too")
	St.NEW_WAIT = wait
	O.Set("autoOn", false)
	CB.Char().autoOff = {}
	CB.prices.faction.now[BOLT], CB.prices.faction.now[4338] = nil, nil
	R.ClearQueue()
end

print("== Auto mode: a recipe's own Crafts number is its stock count, in place of Auto keeps")
do
	R.ClearQueue()
	CB.Char().stock = {}
	CB.Char().autoOff = {}
	CB.Char().autoCount = {}
	W.openTrade({ name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
		[3865] = W.recipe(3865, "Bolt of Mageweave", BOLT, 1, { { 4338, 5 } }) } })
	W.closeTrade()
	CB.prices.faction.now[BOLT] = { low = 6000, qty = 30, t = time() }
	CB.prices.faction.now[4338] = { low = 100, qty = 300, t = time() }
	W.setBag(BOLT, 0)
	O.Set("autoStock", 3)
	O.Set("autoOn", true)
	local mk = R.Makers()
	check(St.AutoTargets(mk)[BOLT] == 3, "no number of its own: Auto keeps (3)")
	R.SetCrafts(3865, "7")
	check(R.Queued(3865) == nil, "typing a number in Auto mode does not tick it")
	check(St.AutoTargets(mk)[BOLT] == 7, "its own number: 7")
	local n, own = R.Crafts(3865)
	check(n == 7 and own, "the Crafts box shows 7")
	R.SetCrafts(3865, "")
	check(St.AutoTargets(mk)[BOLT] == 3, "emptied: back to Auto keeps")
	_G.CraftingBuddyAutoKeeps:SetText("5"); _G.CraftingBuddyAutoKeeps:GetScript("OnEnterPressed")(_G.CraftingBuddyAutoKeeps)
	check(CB.S().autoStock == 5 and St.AutoTargets(mk)[BOLT] == 5, "the Auto keeps box on the main window sets the default")
	O.Set("autoOn", false); O.Set("autoStock", 3)
	CB.Char().autoCount = {}
	CB.prices.faction.now[BOLT], CB.prices.faction.now[4338] = nil, nil
	R.ClearQueue()
end
