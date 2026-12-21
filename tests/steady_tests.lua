-- (0.58.0) the steady price: a median of the recent readings, likely baits left out; and the Min profit band.
local T = ...
local W, check = T.W, T.check
local CB = CraftingBuddy
local P, H, Win = CB.Prices, CB.History, CB.Window
local ID = 4338

print("== the price for costs and profit is the middle of the recent readings")
do
	P.STEADY_N, P.BAIT_PCT = 5, 20
	P.recent = {}
	local usualWas = H.Usual
	H.Usual = function() return nil end
	CB.prices.faction.now[ID] = { low = 400, qty = 50, t = time() }
	check(P.UnitPrice(ID) == 400, "one reading: its price")
	W.run(8)
	CB.prices.faction.now[ID] = { low = 75, qty = 1, t = time() }
	check(P.UnitPrice(ID) == (400 + 75) / 2, "a bait next: the middle of two")
	W.run(8)
	CB.prices.faction.now[ID] = { low = 460, qty = 50, t = time() }
	check(P.UnitPrice(ID) == 400, "a third reading: the middle one, the bait no longer pulls it down")
	check(CB.Order.Lowest(ID) == 460, "the shopping order still sees the lowest listing as it is now")

	print("== a price far under the usual lowest is taken for a bait")
	P.recent = {}
	H.Usual = function() return 450 end
	W.run(8)
	CB.prices.faction.now[ID] = { low = 75, qty = 1, t = time() }
	local v, source = P.UnitPrice(ID)
	check(v == 450 and source == "usual", "75c against a usual 4s50c: the usual price stands in (" .. tostring(v) .. ")")
	P.recent = {}
	W.run(8)
	CB.prices.faction.now[ID] = { low = 380, qty = 50, t = time() }
	check(P.UnitPrice(ID) == 380, "16% under the usual: a real price")
	H.Usual = usualWas
	CB.prices.faction.now[ID] = nil
	P.recent = {}
	P.STEADY_N, P.BAIT_PCT = 1, 100
end

print("== a recipe on the list stays on it until its profit is clearly under Min profit")
do
	local s = CB.S()
	s.minProfit = 3000
	Win.inList = {}
	local d = { recipeID = 1, rec = { out = 99001 }, p = { profit = 3100, cost = 1000 } }
	check(Win.Filters(d), "31s against 30s: on the list")
	d.p.profit = 2900
	check(Win.Filters(d), "29s: still on it (inside the band)")
	d.p.profit = 2400
	check(not Win.Filters(d), "24s: off")
	d.p.profit = 2900
	check(not Win.Filters(d), "29s again: stays off until it reaches 30s")
	d.p.profit = 3000
	check(Win.Filters(d), "30s: back on")
	s.minProfit = nil
	Win.inList = {}
end
