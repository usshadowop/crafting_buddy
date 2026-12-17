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
	local wheel = _G.CraftingBuddyWheelButton
	local bought = #(ah.bought or {})
	for _ = 1, 3 do
		W.press(function() wheel:GetScript("OnClick")(wheel) end)
		W.run(3)
		if #(ah.bought or {}) > bought then break end
	end
	check(#(ah.bought or {}) == bought + 1 and ah.bought[#ah.bought].qty == 5, "the wheel bought the 5 cloth")
	W.fire("AUCTION_HOUSE_CLOSED")
	W.run(1)
	check(next(W.overrides) == nil, "the wheel is given back when the auction house closes")
	W.setBag(CLOTH, 5); CB.Char().inMail = {}
	W.openTrade({ name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
		[3865] = W.recipe(3865, "Bolt of Mageweave", BOLT, 1, { { CLOTH, 5 } }) } })
	W.run(1)
	local n = #W.crafted
	W.press(function() CraftingBuddy_StepPressed("down") end)
	check(#W.crafted == n + 1 and W.crafted[#W.crafted].id == 3865, "the step key crafts at the profession")
	W.run(2)
	check(W.bagCount(BOLT) == 4 and R.Queued(3865) == nil, "4 in the bags + 1 up: stocked, off the queue")
	W.closeTrade()
	CB.Crafter.frame:Hide()
	W.slash("stock Bolt of Mageweave 0")
	check(CB.Char().stock[BOLT] == nil, "a target of 0 removes it")
end
