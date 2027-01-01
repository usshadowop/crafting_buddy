-- (0.65.0) Floor.lua: a bait or a new floor, by the units listed; Post, Prices.Steady and Cancel go by it; goods
-- under cost for days are flagged.
local T = ...
local W, check = T.W, T.check
local CB = CraftingBuddy
local Fl, P, H, Po, Cn, L, O = CB.Floor, CB.Prices, CB.History, CB.Post, CB.Cancel, CB.Ledger, CB.Options
local ah = W.ah
local BOLT = 4339
local usualWas, nWas, baitWas = H.Usual, P.STEADY_N, P.BAIT_PCT
P.STEADY_N, P.BAIT_PCT = 1, 20
local usual = 10000
H.Usual = function(id) if id == BOLT then return usual end end

local function gear(...) local t = {}; for _, x in ipairs({ ... }) do for _ = 1, x[2] do t[#t + 1] = { buyoutAmount = x[1], quantity = 1, containsOwnerItem = x.own } end end return t end
local function stack(...) local t = {}; for _, x in ipairs({ ... }) do t[#t + 1] = { unitPrice = x[1], quantity = x[2], numOwnerItems = x.own and x[2] or 0 } end return t end

print("== gear: one or two cheap pieces are a bait, three are the floor")
do
	local v = Fl.Judge(BOLT, gear({ 3000, 2 }, { 9000, 5 }), false)
	check(v.low == 9000 and v.bait == 3000 and v.units == 2, "2 at 30s, then 90s: a bait, the market is 90s")
	v = Fl.Judge(BOLT, gear({ 3000, 3 }, { 9000, 5 }), false)
	check(v.low == 3000 and not v.bait, "3 at 30s: the new floor")
	v = Fl.Judge(BOLT, gear({ 3000, 1 }, { 3100, 1 }, { 3200, 4 }), false)
	check(v.low == 3000 and not v.bait, "30s, 31s, 32s: the floor is the cheapest, not the third")
	v = Fl.Judge(BOLT, gear({ 1000, 1 }, { 3100, 1 }, { 3200, 4 }), false)
	check(v.low == 3100 and v.bait == 1000, "one at 10s under a floor of 31s: only that one is left out")
	v = Fl.Judge(BOLT, gear({ 3000, 1 }, { 9500, 1 }, { 20000, 5 }), false)
	check(v.low == 9500, "a listing near the usual price is never a bait, however dear the rest")
	v = Fl.Judge(BOLT, gear({ 3000, 2 }), false)
	check(v.thin and not v.low, "2 pieces listed in all: too few to tell")
	v = Fl.Judge(BOLT, gear({ 3000, 3, own = true }, { 4000, 2 }, { 9000, 3 }), false)
	check(v.raw == 4000 and v.low == 9000, "your own do not make a floor")
	check(Fl.Judge(BOLT, gear({ 3000, 3, own = true }), false).none, "only yours listed: nothing to judge")
	v = Fl.Judge(BOLT, gear({ 8500, 1 }, { 9000, 4 }), false)
	check(v.low == 8500 and not v.line, "15% under the usual: a normal price, not looked at")
end

print("== what stacks: up to 100 units, or a fifth of a small market")
do
	local v = Fl.Judge(BOLT, stack({ 3000, 100 }, { 9000, 2000 }), true)
	check(v.low == 9000 and v.units == 100, "100 of 2100: a bait")
	v = Fl.Judge(BOLT, stack({ 3000, 101 }, { 9000, 2000 }), true)
	check(v.low == 3000, "101: the floor")
	v = Fl.Judge(BOLT, stack({ 3000, 60 }, { 3001, 60 }, { 9000, 2000 }), true)
	check(v.low == 3000, "120 spread over two prices a copper apart: the floor")
	v = Fl.Judge(BOLT, stack({ 3000, 20 }, { 9000, 20 }), true)
	check(v.low == 3000, "20 of 40 listed: the floor, though under 100")
	v = Fl.Judge(BOLT, stack({ 3000, 5 }, { 9000, 35 }), true)
	check(v.low == 9000, "5 of 40: a bait")
	v = Fl.Judge(BOLT, stack({ 3000, 30 }, { 3500, 40 }), true, 5000)
	check(v.low == 3000 and not v.thin, "only the first page of 5000 seen, all of it cheap: the floor")
end

print("== costs and profit follow the new floor")
do
	local now = CB.prices.faction.now
	CB.prices.faction.floor = {}
	Fl.want, Fl.tried, Fl.fails = {}, {}, {}
	now[BOLT] = { low = 3000, qty = 400, t = time() }
	check(P.UnitPrice(BOLT) == 10000 and Fl.want[BOLT], "not judged yet: the usual price, and its listings are asked for")
	W.setBag(BOLT, 0)
	Fl.Note(BOLT, stack({ 3000, 300 }, { 9000, 100 }), true)
	check(P.UnitPrice(BOLT) == 3000, "a floor: the price is the low one")
	Fl.Note(BOLT, stack({ 3000, 10 }, { 9000, 390 }), true)
	check(P.UnitPrice(BOLT) == 9000, "a bait: the price is the next real listing")
	CB.prices.faction.floor[BOLT].t = time() - 3600
	check(P.UnitPrice(BOLT) == 10000, "a verdict an hour older than the reading no longer counts")
	now[BOLT].t = time() - 3600
	CB.prices.faction.floor[BOLT].t = time() - 3600
	P.recent = {}
	check(Fl.Price(BOLT, 3000, now[BOLT].t) == 9000, "both an hour old (away from the auction house): it still does")
end

print("== the Selling window reads the listings and posts under the new floor")
do
	O.Set("sellOn", true)
	CB.Recipes.ClearQueue()
	CB.prices.faction.floor = {}
	Fl.want, Fl.tried, Fl.fails, Po.own, Cn.own, Cn.due, Po.readAt = {}, {}, {}, {}, {}, {}, {}
	W.setBag(BOLT, 5)
	CB.db.ledger.lots[BOLT] = nil
	L.Add(BOLT, 5, 1000, "craft")
	ah.listings[BOLT] = { { unitPrice = 3000, quantity = 300 }, { unitPrice = 9000, quantity = 100 } }
	CB.prices.faction.now[BOLT] = nil
	if not CB.Gate.open then W.fire("AUCTION_HOUSE_SHOW") end
	CB.Gate.lastOther = -100
	Po.frame:Show()
	local shows = Cn.WindowShowsListings
	Cn.WindowShowsListings = function() return true end
	ah.results[BOLT] = { { unitPrice = 2000, quantity = 500 } }
	ah.hasResults = setmetatable({}, { __index = function() return true end })
	W.run(25)
	check(Fl.Get(BOLT, 60) == nil and Po.waiting == "window", "old rows behind the game's open list are not gone by (" .. tostring(Po.waiting) .. ")")
	Cn.WindowShowsListings = function() return false end
	W.run(25)
	local function line() for _, l in ipairs(Po.Build()) do if l.id == BOLT then return l end end end
	local l = line()
	check(l and l.fresh and l.price == 2999 and l.newFloor and l.status == "post", "300 at 30s: due at 29s99c (" .. tostring(l and l.price) .. ", " .. tostring(l and l.status) .. ")")
	ah.listings[BOLT] = { { unitPrice = 3000, quantity = 10 }, { unitPrice = 9000, quantity = 390 } }
	W.run(150)
	l = line()
	check(l and l.price == 8999 and l.bait == 3000 and l.baitUnits == 10, "10 at 30s, 390 at 90s: due at 89s99c (" .. tostring(l and l.price) .. ")")

	print("== an item whose listings never come does not stop the window")
	local read = Cn.Read
	Cn.Read = function(id) Cn.reading = { id = id, at = GetTime() } return true end
	CB.prices.faction.floor = {}
	Fl.tried, Fl.fails, Cn.reading = {}, {}, nil
	W.run(60)
	l = line()
	check(Fl.Failed(BOLT) and l.status ~= "read" and l.price == 9999, "after two tries: the usual price stands in, as before")
	Cn.Read, Cn.reading = read, nil
	Cn.WindowShowsListings = shows

	print("== (0.79.1) the auction house takes no request: Selling says so, and the log")
	local G, ready, sent = CB.Gate, C_AuctionHouse.IsThrottledMessageSystemReady, 0
	local search, logged = C_AuctionHouse.SearchForItemKeys, nil
	C_AuctionHouse.IsThrottledMessageSystemReady = function() return false end
	C_AuctionHouse.SearchForItemKeys = function() sent = sent + 1; G.lastMine = GetTime() end
	local log = CB.Log
	CB.Log = setmetatable({}, { __index = log, __call = function(_, k, fmt, ...) if k == "ah" and fmt:find("has not answered", 1, true) then logged = fmt:format(...) end return log(k, fmt, ...) end })
	G.shutAt, G.lastOther, G.lastMine = nil, GetTime(), GetTime()
	Po.readAt, CB.prices.faction.now[BOLT], CB.prices.faction.floor, Po.pending, CB.Reader.pending = {}, nil, {}, nil, nil
	W.run(10)
	check(sent == 0 and Po.waiting == "gate" and G.Busy() == "gate", "shut for 10 s: nothing is sent")
	check(Po.ui.next:GetText():find("not read yet", 1, true) and Po.ui.next:GetText():find("throttle", 1, true), "the window says why (" .. tostring(Po.ui.next:GetText()) .. ")")
	check(not logged, "not in the log yet")
	W.run(60)
	check(sent == 0 and logged and logged:find("Last calls", 1, true), "after 20 s: the log has the last calls; nothing is sent into the block")
	check(Po.ui.next:GetText():find("not answering (", 1, true) and not G.Why("gate"):find("%d"), "the window counts the seconds, the chat line does not")
	C_AuctionHouse.IsThrottledMessageSystemReady, C_AuctionHouse.SearchForItemKeys, CB.Log = ready, search, log
	W.run(1)
	check(G.ShutFor() < 1, "open again: the count starts over")
	G.open, Po.readAt, CB.prices.faction.now[BOLT] = false, {}, { low = 3000, qty = 10, t = time() - 600 }
	Po.Draw()
	local said
	for _, r in ipairs(Po.ui.rows) do if r.line and r.line.id == BOLT then said = r.cells[10]:GetText() end end
	check(said and said:find("AH closed", 1, true) and not said:find("checking", 1, true), "(0.80.1) the house closed: the row says so (" .. tostring(said) .. ")")
	G.open, CB.prices.faction.now[BOLT] = true, nil
	Po.readAt, Po.pending, CB.Reader.pending, G.lastOther = {}, nil, nil, -100
end

print("== a bait is not ahead of your auction: no cancelling for it")
do
	local function own() Cn.own = { { auctionID = 77, id = BOLT, unit = 8999, qty = 5, secs = 7000 } }; Cn.due = {} end
	own()
	Cn.Judge(BOLT, stack({ 3000, 10 }, { 8999, 5, own = true }, { 9000, 390 }), true)
	check(Cn.own[1].ahead == 0 and not Cn.due[77], "10 baits under it: nothing ahead")
	own()
	Cn.Judge(BOLT, stack({ 3000, 300 }, { 8999, 5, own = true }, { 9000, 100 }), true)
	check(Cn.own[1].ahead == 300 and Cn.due[77], "300 at the new floor: ahead, due")
	Cn.own, Cn.due = {}, {}
end

print("== goods under cost for days are flagged, never sold by themselves")
do
	local function line() for _, l in ipairs(Po.Build()) do if l.id == BOLT then return l end end end
	local function price(v) usual = v; CB.prices.faction.now[BOLT] = { low = v, qty = 400, t = time() } end
	CB.Char().underSince = nil
	CB.db.ledger.lots[BOLT] = nil
	L.Add(BOLT, 5, 5000, "craft")
	price(4000)
	check(not line().flag and Po.UnderSince()[BOLT], "just now under cost: not flagged, the days start")
	Po.UnderSince()[BOLT] = time() - 2.5 * 86400
	local l = line()
	check(l.flag == 2 and not l.liq, "two days on: flagged, not liquidated")
	Po.Draw()
	local shown
	for _, r in ipairs(Po.ui.rows) do if r.line and r.line.id == BOLT then shown = r end end
	check(shown and shown.flag:IsShown() and shown.cells[10]:GetText():find("under cost 2d", 1, true), "its row is red and says so")
	O.Set("postFlagDays", 0)
	check(not line().flag, "0 days: never flagged")
	O.Set("postFlagDays", 2)
	Po.LiqDB()[BOLT] = true
	check(not line().flag, "ticked for Liquidate: no longer flagged")
	Po.LiqDB()[BOLT] = nil
	price(6000)
	check(not line().flag and not Po.UnderSince()[BOLT], "over cost again: the days are forgotten")
	O.Set("sellOn", false)
	CB.db.ledger.lots[BOLT] = nil
	CB.prices.faction.floor, CB.prices.faction.now[BOLT] = nil, nil
	W.setBag(BOLT, 0)
end
H.Usual, P.STEADY_N, P.BAIT_PCT = usualWas, nWas, baitWas
