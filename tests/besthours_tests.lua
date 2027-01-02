-- (0.90.0) BestHours.lua: the best hours to buy the reagents and to sell, by hour of day and weekday.
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local B, H, P, R, HL = CB.BestHours, CB.History, CB.Prices, CB.Recipes, CB.HistoryList

print("== (0.90.0) best hours: the sums")
do
	-- ten days, a price climbing 100 a day, 50 lower at 03:00-05:59 every day
	local s = {}
	for d = 100, 109 do for h = 0, 23 do s[d * 24 + h] = 1000 + (d - 100) * 100 + ((h >= 3 and h < 6) and -50 or 0) end end
	local r = B.ByHour(s, -1)
	check(r.days == 10 and r.best.h == 3 and r.best.wins == 10 and r.best.days == 10, "the cheap three hours are found under a climbing price: " .. r.best.h)
	check(r.hours[3].v == r.mid - 50 and r.hours[12].v == r.mid, "an hour's value is the usual one plus its difference from its own day")
	check(not B.Proven(r.best), "ten days prove nothing")
	check(B.Proven({ wins = 12, days = 14 }) and not B.Proven({ wins = 11, days = 14 }), "fourteen days, 80% of them, do")
	-- across midnight
	s = {}
	for d = 1, 4 do for h = 0, 23 do s[d * 24 + h] = (h >= 23 or h < 2) and 200 or 100 end end
	check(B.ByHour(s, 1).best.h == 23, "a best time across midnight")
	-- a day with few hours is left out
	for h = 0, 5 do s[9 * 24 + h] = 9000 end
	check(B.ByHour(s, 1).days == 4, "a day with six hours does not count")
	check(B.ByHour({ [24] = 5 }, 1).best == nil and B.ByHour({}, 1).mid == nil, "too little to say anything")
	check(B.Weekday(0) == 4 and B.Weekday(4) == 1, "day 0 was a Thursday, day 4 a Monday")
	check(B.Span(22) == "22:00-01:00", "a time is written as from-to")
end

print("== (0.90.0) best hours: a recipe and the window")
do
	local id, rec
	R.Each(function(i, r) if not id and r.out and #(r.reagents or {}) == 1 and not r.reagents[1].opt and not P.VendorPrice(r.reagents[1].id) then id, rec = i, r end end)
	check(id ~= nil, "a recipe with one reagent: " .. tostring(rec and rec.name))
	local mat, n, make = rec.reagents[1].id, rec.reagents[1].n, rec.make or 1
	local ht, s = H.HouseTable(), CB.S()
	local keepOut, keepMat, keepWeb, keepSub, keepCost = ht.hist[rec.out], ht.hist[mat], AHWebHistory, s.makeSub, CB.Sales.ListingCost
	local keepSold = CB.db.sales.sold
	CB.Sales.ListingCost = function() return 7 end
	CB.db.sales.sold = {}
	s.makeSub, AHWebHistory = false, nil
	local function fill(item, price)
		local today = H.DayHour()
		ht.hist[item] = {}
		for d = today - 15, today - 1 do
			local t = {}
			for h = 0, 23 do local p = price(h); t[h] = { min = p - 1, sum = p * 2, n = 2, qty = 5 } end
			ht.hist[item][d] = H.Pack(t)
		end
	end
	fill(rec.out, function(h) return h >= 18 and h < 21 and 20000 or 10000 end)
	fill(mat, function(h) return h < 3 and 50 or 100 end)
	local r = B.Recipe(rec, nil, true)
	local net = function(p) return CB.House.Net(p * make) end
	local near = function(a, b) return a and math.abs(a - b) < 0.01 end
	check(r.sale.best.h == 18 and r.cost.best.h == 0, "sell at 18:00, buy at 00:00")
	check(near(r.timed, net(20000) - 50 * n - 7 * make), "the profit at the best times, after the cut, reagents and deposits")
	check(near(r.usual, net(10000) - 100 * n - 7 * make), "and at any hour")
	check(near(r.profit.hours[18].v, net(20000) - 100 * n - 7 * make), "the profit of an hour bought and sold in it")
	check(#r.reagents == 1 and r.reagents[1].by.hours[1].v == 50, "the reagent's own row")
	local days = 0
	for d = 1, 7 do days = days + r.week[d].days end
	check(days == 15 and near(r.week[1].hours[18].v, net(20000) - 100 * n - 7 * make), "the weekdays")

	local sent = #W.calls
	H.frame:Hide()
	H.Show(mat)
	check(H.ui.grid:IsShown() and not B.frame:IsShown(), "the window opens on the three weeks")
	W.click(_G.CraftingBuddyBestHoursButton)
	check(B.on and B.frame:IsShown() and not H.ui.grid:IsShown(), "the button switches to the best hours")
	check(B.kind == "all" and #HL.ui.list > 1, "with nothing sold, every recipe is listed")
	for _ = 1, 400 do if not B.Step() then break end end
	B.Select(id)
	HL.Draw()
	check(HL.ui.list[1].v ~= nil and B.results[id].timed ~= nil, "the list has the profits, the best first")
	check(B.ui.lines[1]:GetText():find("Buy the reagents 00:00-03:00", 1, true) and B.ui.lines[1]:GetText():find("sell 18:00-21:00", 1, true), "it says when to buy and sell: " .. B.ui.lines[1]:GetText())
	check(B.ui.lines[3]:GetText():find("Steady", 1, true) ~= nil, "fifteen days out of fifteen: steady")
	check(B.ui.rows[4].label:IsShown() and not B.ui.rows[5].label:IsShown(), "one reagent row")
	for _, h in ipairs({ 0, 18 }) do local c = B.ui.rows[1].cells[h]; c:GetScript("OnEnter")(c); c:GetScript("OnLeave")(c) end
	local wc = B.ui.rows[13].cells[18]; wc:GetScript("OnEnter")(wc)
	local row = HL.ui.rows[1]; row:GetScript("OnEnter")(row)
	CB.db.sales.sold = { { id = rec.out, t = time(), n = 1 } }
	W.click(HL.ui.kindButton)
	check(B.kind == "sold" and #HL.ui.list >= 1 and HL.ui.list[1].id == rec.out, "Sold lists what you sold")
	W.click(HL.ui.kindButton)
	check(B.kind == "queued", "then Queued")
	W.click(HL.ui.kindButton)
	check(B.kind == "all", "then All")
	check(#W.calls == sent, "nothing was sent to the auction house")
	-- closed and opened again: the same view; the reagent's label goes to its three weeks
	H.frame:Hide()
	HL.Toggle()
	check(B.frame:IsShown() and B.recipeID == id, "it opens again on the view it was closed on")
	W.click(B.ui.rows[4].label)
	check(not B.on and H.ui.grid:IsShown() and H.ui.id == mat and B.ctx == nil, "a click on a reagent shows its three weeks, and the prices are let go")
	W.slash("hours " .. rec.name)
	check(B.on and B.recipeID == id, "/cb hours <recipe>")
	W.click(_G.CraftingBuddyBestHoursButton)
	check(not B.on and H.ui.id == rec.out, "and back, on the item it makes")
	W.slash("hours")
	check(B.on and H.frame:IsShown(), "/cb hours opens it")
	W.slash("hours")
	check(not H.frame:IsShown(), "and closes it")
	-- no prices at all
	ht.hist[rec.out] = nil
	B.Leave()
	B.Open(id)
	check(B.ui.lines[1]:GetText():find("Not enough prices", 1, true) ~= nil, "without prices it says so")
	B.Leave()
	H.frame:Hide()
	B.kind = "sold"
	ht.hist[rec.out], ht.hist[mat], AHWebHistory, s.makeSub, CB.Sales.ListingCost = keepOut, keepMat, keepWeb, keepSub, keepCost
	CB.db.sales.sold = keepSold
end
