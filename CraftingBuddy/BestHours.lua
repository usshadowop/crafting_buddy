--[[
	Crafting Buddy  -  the Best hours view of the price history window (0.90.0, Jon: when to buy the reagents, when to
	craft and sell). The "Best hours" button at the top of that window, or /cb hours [recipe].

	For every hour with a price (History.lua's own readings first, the AH data feed for the other hours; three weeks),
	a craft is worked out as Prices.lua does it today, at that hour's prices: what it makes after the cut, less the
	reagents (a vendor's price where that is lower; a reagent you make yourself from its own where the settings say so),
	less the expected deposits. From those:
	  - by hour of day: each hour is compared with the middle (median) of its own day, so a price that climbs all week
	    does not make the last hours look good; an hour's value is the usual value plus its middle difference;
	  - the best time is the best B.BLOCK hours in a row; `wins` is on how many days it beat the middle of its day;
	  - by weekday: the middle of what was seen at that hour on that weekday.

	A best hour always comes out, also of pure chance: on 2 January 2027, with 9 days of the feed, the best hours of the
	odd days were no better than any other hour on the even days (176 recipes: 50% up, 50% down). So the window says
	"proven" only from B.PROVEN_DAYS days and B.PROVEN_SHARE of them. Nothing here changes a cost, a post or a purchase,
	and nothing is sent to the auction house or saved.
]]

local CB = _G.CraftingBuddy
local H, P, R, UI, HL = CB.History, CB.Prices, CB.Recipes, CB.UI, CB.HistoryList
local Money = CB.Money
local B = { results = {}, queue = {}, kind = "sold" }
CB.BestHours = B

B.BLOCK = 3            -- hours in a row that make a "best time"
B.DAY_HOURS = 12       -- a day counts when this many of its hours have a value
B.MIN_DAYS = 2         -- fewer days than this: no answer
B.PROVEN_DAYS, B.PROVEN_SHARE = 14, 0.8
B.MAX_REAGENTS = 8

-------------------------------------------------------------------------------
-- The sums
-------------------------------------------------------------------------------

local function Median(list)
	local n = #list
	if n == 0 then return nil end
	table.sort(list)
	if n % 2 == 1 then return list[(n + 1) / 2] end
	return (list[n / 2] + list[n / 2 + 1]) / 2
end

-- an item's price per hour: [day * 24 + hour] = copper. An own hour counts as the average of its readings, which is
-- what the feed's single reading is comparable with (the lowest of many readings is always lower).
local function Series(id, cache)
	local s = cache[id]
	if s then return s end
	s = {}
	for _, c in ipairs((H.AllCells(id))) do s[c.day * 24 + c.hour] = c.avg or c.min end
	cache[id] = s
	return s
end

-- a unit's cost at an hour: P.UnitCost's rule at that hour's prices
local function UnitAt(id, key, depth, ctx)
	local buy = Series(id, ctx.cache)[key]
	local vendor = ctx.vendor[id]
	if vendor == nil then vendor = P.VendorPrice(id) or false; ctx.vendor[id] = vendor end
	if vendor and (not buy or vendor < buy) then buy = vendor end
	local m = ctx.makeSub and depth <= P.MAKE_DEPTH and ctx.makers[id]
	if not m then return buy end
	local make = B.CostAt(m.rec, key, depth, ctx)
	make = make and make / (m.rec.make or 1)
	if make and (ctx.makeAlways or (buy and make < buy)) then return make end
	return buy
end

-- the reagents of one craft at an hour; nil when one has no price then. The recipe itself (depth 1) buys them as they
-- are when that is close enough in price (P.Near), as the main window does.
function B.CostAt(rec, key, depth, ctx)
	local cost, any = 0, false
	local buy = depth == 1 and ctx.near and 0 or nil
	for _, g in ipairs(rec.reagents or {}) do
		if not g.opt or ctx.optional then
			local p = UnitAt(g.id, key, depth + 1, ctx)
			if not p then return nil end
			cost, any = cost + p * (g.n or 0), true
			local b = buy and UnitAt(g.id, key, P.MAKE_DEPTH + 1, ctx) -- (past the depth: the bought price alone)
			buy = b and buy + b * (g.n or 0) or nil
		end
	end
	local listing = ctx.listing or 0
	if any and buy and P.Near(buy + listing, cost + listing) then return buy end
	return any and cost or nil
end

-- What a series says by hour of day. sign 1: high is good (a sale, a profit), -1: low is good (a cost).
-- Returns { mid, days, hours = { [h] = { v, n, wins } }, best = { h, v, wins, days } }; hours and best are empty
-- with too few days.
function B.ByHour(series, sign)
	local all, byDay = {}, {}
	for key, v in pairs(series) do
		all[#all + 1] = v
		local day = math.floor(key / 24)
		byDay[day] = byDay[day] or {}
		byDay[day][#byDay[day] + 1] = v
	end
	local r = { mid = Median(all), days = 0, hours = {} }
	local dayMid = {}
	for day, list in pairs(byDay) do
		if #list >= B.DAY_HOURS then dayMid[day] = Median(list); r.days = r.days + 1 end
	end
	if r.days < B.MIN_DAYS then return r end
	local diffs = {}
	for h = 0, 23 do diffs[h] = {} end
	for key, v in pairs(series) do
		local mid = dayMid[math.floor(key / 24)]
		if mid then table.insert(diffs[key % 24], v - mid) end
	end
	for h = 0, 23 do
		local list = diffs[h]
		if #list >= B.MIN_DAYS then
			local wins = 0
			for _, d in ipairs(list) do if d * sign > 0 then wins = wins + 1 end end
			r.hours[h] = { v = r.mid + Median(list), n = #list, wins = wins }
		end
	end
	for h = 0, 23 do
		local sum, full = 0, true
		for i = 0, B.BLOCK - 1 do
			local c = r.hours[(h + i) % 24]
			if c then sum = sum + c.v else full = false break end
		end
		local v = sum / B.BLOCK
		if full and (not r.best or (v - r.best.v) * sign > 0) then r.best = { h = h, v = v } end
	end
	if r.best then
		local b = r.best
		b.wins, b.days = 0, 0
		for day, mid in pairs(dayMid) do
			local sum, n = 0, 0
			for i = 0, B.BLOCK - 1 do
				local v = series[day * 24 + (b.h + i) % 24]
				if v then sum, n = sum + v, n + 1 end
			end
			if n > 0 then
				b.days = b.days + 1
				if (sum / n - mid) * sign > 0 then b.wins = b.wins + 1 end
			end
		end
	end
	return r
end
function B.Proven(best) return best and best.days >= B.PROVEN_DAYS and best.wins >= best.days * B.PROVEN_SHARE or false end

-- by weekday (1 Monday .. 7 Sunday): { { mid, days, hours = { [h] = { v, n } } }, ... }
function B.Weekday(day) return (day + 3) % 7 + 1 end -- (day 0, 1 January 1970, was a Thursday)
function B.ByWeekday(series)
	local out, lists = {}, {}
	for d = 1, 7 do out[d] = { days = 0, hours = {} }; lists[d] = { all = {}, seen = {} } end
	for key, v in pairs(series) do
		local day, h = math.floor(key / 24), key % 24
		local d = B.Weekday(day)
		local l = lists[d]
		l.all[#l.all + 1] = v
		l[h] = l[h] or {}
		table.insert(l[h], v)
		if not l.seen[day] then l.seen[day] = true; out[d].days = out[d].days + 1 end
	end
	for d = 1, 7 do
		out[d].mid = Median(lists[d].all)
		for h = 0, 23 do
			local l = lists[d][h]
			if l then out[d].hours[h] = { v = Median(l), n = #l } end
		end
	end
	return out
end

local function Context(cache)
	local s = CB.S()
	return { cache = cache or {}, vendor = {}, makeSub = s.makeSub, makeAlways = s.makeAlways, near = s.buyNear, optional = s.optional, makers = s.makeSub and R.Makers() or {} }
end

-- everything the view shows of a recipe. full: the weekdays and the reagents too (the list needs only the sums)
function B.Recipe(rec, ctx, full)
	if not (rec and rec.out) then return nil end
	ctx = ctx or Context()
	local make = rec.make or 1
	local listing = CB.Sales.ListingCost(rec.out) * make
	ctx.listing = listing
	local sale, cost, profit = {}, {}, {}
	for key, price in pairs(Series(rec.out, ctx.cache)) do sale[key] = CB.House.Net(price * make) end
	-- (the cost is looked at in every hour any of the reagents was priced, not only those with a sale price)
	local keys = {}
	for _, g in ipairs(rec.reagents or {}) do
		for key in pairs(Series(g.id, ctx.cache)) do keys[key] = true end
	end
	for key in pairs(sale) do keys[key] = true end
	for key in pairs(keys) do
		cost[key] = B.CostAt(rec, key, 1, ctx)
		if cost[key] and sale[key] then profit[key] = sale[key] - cost[key] - listing end
	end
	local r = { listing = listing, sale = B.ByHour(sale, 1), cost = B.ByHour(cost, -1), profit = B.ByHour(profit, 1) }
	if r.sale.mid and r.cost.mid then r.usual = r.sale.mid - r.cost.mid - listing end
	if r.sale.best and r.cost.best then r.timed = r.sale.best.v - r.cost.best.v - listing end
	if full then
		r.week = B.ByWeekday(profit)
		r.reagents = {}
		for _, g in ipairs(rec.reagents or {}) do
			if (not g.opt or ctx.optional) and #r.reagents < B.MAX_REAGENTS then
				local s = {}
				for key in pairs(keys) do s[key] = UnitAt(g.id, key, 2, ctx) end
				r.reagents[#r.reagents + 1] = { id = g.id, n = g.n or 0, by = B.ByHour(s, -1) }
			end
		end
	end
	return r
end

-------------------------------------------------------------------------------
-- The list at the left: this character's recipes, the best first, worked out one a frame
-------------------------------------------------------------------------------

local KINDS = { "sold", "queued", "all" }
local KIND_TEXT = { sold = "Sold", queued = "Queued", all = "All" }
B.KIND_TIP = "Which recipes are listed, the most profit first: Sold (you sold one in the last 30 days), Queued, or All. Click to switch. A recipe nobody buys can still show a big profit under All."
function B.KindText() return KIND_TEXT[B.kind] end
function B.NextKind()
	for i, k in ipairs(KINDS) do
		if k == B.kind then B.kind = KINDS[i % #KINDS + 1] break end
	end
end

local function SoldIDs()
	local out, from = {}, time() - 30 * 86400
	for _, e in ipairs(CB.db.sales and CB.db.sales.sold or {}) do if e.id and (e.t or 0) >= from then out[e.id] = true end end
	return out
end

-- what the results hang on: another hour, house, recipe read or setting works them out again
local function Stamp()
	local s = CB.S()
	return table.concat({ CB.House.PriceHouse(), math.floor(time() / 3600), R.version, CB.CharKey() or "", tostring(s.makeSub), tostring(s.makeAlways), tostring(s.buyNear and s.buyNearPct), tostring(s.optional) }, "/")
end
function B.Prepare()
	local stamp = Stamp()
	if B.stamp == stamp and B.ctx then return end
	B.stamp, B.ctx, B.results, B.queue, B.shown = stamp, Context(), {}, {}, nil
	R.Each(function(id, rec) if rec.out and not R.IsHidden(id) then B.queue[#B.queue + 1] = id end end)
end
-- works out the next recipe of the queue; false when there is none left
function B.Step()
	local id = table.remove(B.queue, 1)
	if not id then return false end
	B.results[id] = B.Recipe(R.Get(id), B.ctx) or {}
	return true
end

function B.List(filter)
	local out, unnamed = {}, false
	local sold = B.kind == "sold" and SoldIDs()
	R.Each(function(id, rec)
		if not rec.out or R.IsHidden(id) then return end
		if sold and not sold[rec.out] then return end
		if B.kind == "queued" and not R.Queued(id) then return end
		local name = rec.name or CB.ItemName(rec.out)
		if not name then unnamed = true; name = CB.ItemLabel(rec.out) end
		if filter ~= "" and not name:lower():find(filter, 1, true) then return end
		local r = B.results[id]
		local v = r and r.timed
		out[#out + 1] = { id = rec.out, recipeID = id, name = name, v = v,
			text = v and ((v < 0 and "|cffff4040" or "|cffffffff") .. Money(v) .. "|r") or (r and "|cff888888-|r" or "|cff888888...|r") }
	end)
	table.sort(out, function(a, b)
		if (a.v ~= nil) ~= (b.v ~= nil) then return a.v ~= nil end
		if a.v ~= b.v then return a.v > b.v end
		if a.name ~= b.name then return a.name < b.name end
		return a.recipeID < b.recipeID
	end)
	return out, unnamed
end

-- "18:00-21:00"
function B.Span(h) return ("%02d:00-%02d:00"):format(h, (h + B.BLOCK) % 24) end

function B.RowTip(recipeID)
	local r = B.results[recipeID]
	if not r then GameTooltip:AddLine("Being worked out.", 0.7, 0.7, 0.7) return end
	if not r.timed then GameTooltip:AddLine("Not enough hours with a price for what it makes and for every reagent.", 0.7, 0.7, 0.7, true) return end
	GameTooltip:AddDoubleLine("Profit a craft, at the best times", Money(r.timed), 1, 0.82, 0, 1, 1, 1)
	GameTooltip:AddDoubleLine("Profit a craft, usually", Money(r.usual), 1, 0.82, 0, 1, 1, 1)
	GameTooltip:AddDoubleLine("Buy the reagents", B.Span(r.cost.best.h), 1, 0.82, 0, 1, 1, 1)
	GameTooltip:AddDoubleLine("Sell", B.Span(r.sale.best.h), 1, 0.82, 0, 1, 1, 1)
	GameTooltip:AddLine("A click shows it hour by hour.", 0.6, 0.6, 0.6, true)
end

-------------------------------------------------------------------------------
-- The view
-------------------------------------------------------------------------------

local win, hui = H.frame, H.ui
local LEFT, LABEL_W, CELL_W, CELL_H, TOP = H.LIST_W + 12, 156, 22, 14, -64
local DAYS = { "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday" }
local FIRST_DAY_ROW = 3 + B.MAX_REAGENTS + 2
local ROWS = FIRST_DAY_ROW + 6

local panel = CreateFrame("Frame", "CraftingBuddyBestHours", win)
panel:SetAllPoints(win)
panel:Hide()
local bui = { rows = {} }
B.frame, B.ui = panel, bui

for h = 0, 23 do
	UI.Text(panel, "GameFontDisableSmall", "TOPLEFT", LEFT + LABEL_W + h * CELL_W + 3, TOP + 14, ("%02d"):format(h))
end

local function CellTip(self)
	local d, h = self.row.data, self.hour
	local c = d and d.hours[h]
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(("%s, %02d:00"):format(d and d.title or "?", h))
	if not c then
		GameTooltip:AddLine("Too few prices at that hour.", 0.7, 0.7, 0.7)
	elseif d.week then
		GameTooltip:AddDoubleLine("Profit a craft", Money(c.v), 1, 0.82, 0, 1, 1, 1)
		GameTooltip:AddLine(("Seen on %d %s(s)."):format(c.n, d.title), 0.6, 0.6, 0.6, true)
	else
		GameTooltip:AddDoubleLine(d.what, Money(c.v), 1, 0.82, 0, 1, 1, 1)
		GameTooltip:AddDoubleLine("Any hour", Money(d.mid), 1, 0.82, 0, 1, 1, 1)
		GameTooltip:AddLine(("Better than the middle of its day on %d of %d days."):format(c.wins, c.n), 0.6, 0.6, 0.6, true)
	end
	GameTooltip:Show()
end

for i = 1, ROWS do
	local row = { cells = {} }
	bui.rows[i] = row
	local y = TOP - (i - 1) * CELL_H
	local label = CreateFrame("Button", nil, panel)
	label:SetSize(LABEL_W - 4, CELL_H)
	label:SetPoint("TOPLEFT", LEFT, y)
	label.text = UI.Text(label, "GameFontHighlightSmall", "LEFT", 0, 0, "")
	label.text:SetWidth(LABEL_W - 6)
	label.text:SetJustifyH("LEFT")
	label.text:SetWordWrap(false)
	label:SetScript("OnClick", function() if row.data and row.data.id then H.Show(row.data.id) end end)
	UI.Tip(label, function() return row.data and row.data.tip end)
	row.label = label
	for h = 0, 23 do
		local b = CreateFrame("Button", nil, panel)
		b:SetSize(CELL_W - 2, CELL_H - 2)
		b:SetPoint("TOPLEFT", LEFT + LABEL_W + h * CELL_W, y)
		b.tex = b:CreateTexture(nil, "ARTWORK")
		b.tex:SetAllPoints(b)
		b.row, b.hour = row, h
		b:SetScript("OnEnter", CellTip)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		row.cells[h] = b
	end
end
bui.weekHead = UI.Text(panel, "GameFontNormalSmall", "TOPLEFT", LEFT, TOP - (FIRST_DAY_ROW - 2) * CELL_H - 1, "Profit a craft by weekday")
bui.lines = {}
for i = 1, 4 do
	local l = UI.Text(panel, i == 4 and "GameFontDisableSmall" or "GameFontHighlightSmall", "BOTTOMLEFT", LEFT, 12 + (4 - i) * 14, "")
	l:SetPoint("RIGHT", panel, "RIGHT", -12, 0)
	l:SetJustifyH("LEFT")
	l:SetWordWrap(false)
	bui.lines[i] = l
end

-- colours the cells of rows from..to on one scale; good: 1 when high is good. The dearest and cheapest twentieth are
-- cut off, so one odd hour does not wash the rest out; a row that hardly moves (under 1%) is one colour.
local function Colour(from, to, good)
	local vals = {}
	for i = from, to do
		local d = bui.rows[i].data
		for h = 0, 23 do if d and d.hours[h] then vals[#vals + 1] = d.hours[h].v end end
	end
	table.sort(vals)
	local lo, hi = vals[math.floor(#vals * 0.05) + 1], vals[math.ceil(#vals * 0.95)]
	local flat = not lo or hi - lo <= 0.01 * math.max(math.abs(lo), math.abs(hi))
	for i = from, to do
		local d = bui.rows[i].data
		for h = 0, 23 do
			local cell = bui.rows[i].cells[h]
			local c = d and d.hours[h]
			if not d then cell:Hide()
			else
				cell:Show()
				if not c then cell.tex:SetColorTexture(0.15, 0.15, 0.15, 1)
				elseif flat then cell.tex:SetColorTexture(0.45, 0.45, 0.2, 1)
				else
					local t = (c.v - lo) / (hi - lo)
					cell.tex:SetColorTexture(H.Ramp(good == 1 and 1 - t or t))
				end
			end
		end
	end
end

local function SetRow(i, data, text)
	local row = bui.rows[i]
	row.data = data
	row.label.text:SetText(text or "")
	if data then row.label:Show() else row.label:Hide() end
end
local function Days(best) return ("%d of %d days"):format(best.wins, best.days) end

function B.Draw()
	if not (CB.prices and panel:IsShown()) then return end
	local rec = B.recipeID and R.Get(B.recipeID)
	for i = 1, 4 do bui.lines[i]:SetText("") end
	if not rec then
		win.title:SetText("Best hours")
		for i = 1, ROWS do SetRow(i) end
		Colour(1, ROWS, 1)
		bui.weekHead:Hide()
		bui.lines[1]:SetText(#B.List("") > 0 and "Click a recipe at the left." or "No recipe to show: open your profession window once, or switch the list with the button at its top.")
		return
	end
	if not (B.shown and B.shownID == B.recipeID) then B.shown, B.shownID = B.Recipe(rec, B.ctx, true), B.recipeID end
	local r = B.shown
	local name = rec.name or CB.ItemLabel(rec.out)
	win.title:SetText(("Best hours: %s (%s auction house, your local time)"):format(name, CB.House.PriceHouse()))
	local function Data(by, title, what, tip, id) return { hours = by.hours, mid = by.mid or 0, title = title, what = what, tip = tip, id = id } end
	SetRow(1, Data(r.profit, "Profit a craft", "Profit, bought and sold then", "What one craft earns when the reagents are bought and it is sold at that hour: after the cut, the reagents and the expected deposits."), "|cffffd100Profit a craft|r")
	SetRow(2, Data(r.sale, "Sale", "A craft sells for, after the cut", "What one craft sells for at that hour's lowest listing, after the auction house's cut. Green: dear, good for you. Click for its three weeks.", rec.out), "Sells for")
	SetRow(3, Data(r.cost, "All reagents", "Reagents of a craft", "What the reagents of one craft cost at that hour. Green: cheap."), "Reagents cost")
	for i = 1, B.MAX_REAGENTS do
		local g = r.reagents[i]
		local label = g and CB.ItemLabel(g.id)
		SetRow(3 + i, g and Data(g.by, label, "Each", ("%s, %d a craft: the price of one at that hour (a vendor's where that is lower, or made from its own reagents where your settings say so). Green: cheap. Click for its three weeks."):format(label, g.n), g.id) or nil,
			g and ("  %d %s"):format(g.n, label))
	end
	SetRow(FIRST_DAY_ROW - 1)
	local least, most
	for d = 1, 7 do
		local w = r.week[d]
		least, most = math.min(least or w.days, w.days), math.max(most or w.days, w.days)
		SetRow(FIRST_DAY_ROW + d - 1, { hours = w.hours, title = DAYS[d], week = true,
			tip = w.mid and ("%s: %s a craft in the middle, seen on %d %s(s)."):format(DAYS[d], Money(w.mid), w.days, DAYS[d]) or "No hour with every price yet." },
			("%s  %s"):format(DAYS[d]:sub(1, 3), w.mid and Money(w.mid) or "-"))
	end
	bui.weekHead:Show()
	for i = 1, 3 + B.MAX_REAGENTS do Colour(i, i, i <= 2 and 1 or -1) end
	Colour(FIRST_DAY_ROW - 1, FIRST_DAY_ROW - 1, 1)
	Colour(FIRST_DAY_ROW, FIRST_DAY_ROW + 6, 1)
	if not r.timed then
		bui.lines[1]:SetText(("Not enough prices yet: %d full day(s) for the sale, %d for the reagents (at least %d of each)."):format(r.sale.days, r.cost.days, B.MIN_DAYS))
		return
	end
	local sell, buy = r.sale.best, r.cost.best
	bui.lines[1]:SetText(("Buy the reagents %s (%s a craft), sell %s (%s after the cut)."):format(B.Span(buy.h), Money(buy.v), B.Span(sell.h), Money(sell.v)))
	bui.lines[2]:SetText(("Profit a craft at those times: %s. At any hour: %s."):format(Money(r.timed), Money(r.usual)))
	local sure = B.Proven(buy) and B.Proven(sell)
	bui.lines[3]:SetText((sure and "|cff00ff00Steady:|r " or "|cffff8800Not proven yet:|r ") .. ("cheaper than the rest of the day on %s, dearer on %s%s"):format(Days(buy), Days(sell),
		sure and "." or (". It takes %d days and %d%% of them."):format(B.PROVEN_DAYS, B.PROVEN_SHARE * 100)))
	bui.lines[4]:SetText(("Each weekday seen %s time(s)%s."):format(least == most and tostring(least) or (least .. " to " .. most), least < 3 and ": too few to tell one weekday from another" or ""))
end

-------------------------------------------------------------------------------
-- In and out of the view
-------------------------------------------------------------------------------

local toggle
-- (the other view, without opening or closing the window)
local function Switch(on)
	B.on = on
	HL.ui.offset = 0
	if on then hui.grid:Hide(); panel:Show() else panel:Hide(); hui.grid:Show() end
	toggle:SetText(on and "Price history" or "Best hours")
	if not on then B.ctx, B.stamp, B.shown = nil, nil, nil end -- (its prices by the hour: megabytes)
end
function B.Leave() if B.on then Switch(false) end end

function B.Select(recipeID)
	B.recipeID = recipeID
	B.Draw()
	HL.Draw()
end

-- opens the view on a recipe: the one asked for, the one that makes the item on show, the last one, or the list's first
function B.Open(recipeID)
	if not CB.prices then return end
	if not B.on then
		Switch(true)
		local m = not recipeID and hui.id and R.Makers()[hui.id]
		if m then recipeID = m.recipeID end
	end
	win:Show()
	if not win:IsShown() then return end -- (paused)
	B.Prepare()
	if B.kind == "sold" and #B.List("") == 0 then B.kind = "all" end
	recipeID = recipeID or (B.recipeID and R.Get(B.recipeID) and B.recipeID)
	if not recipeID then local first = B.List("")[1]; recipeID = first and first.recipeID end
	B.Select(recipeID)
end

toggle = UI.Button(win, "CraftingBuddyBestHoursButton", "Best hours", 110, function()
	if not B.on then B.Open() return end
	local rec = B.recipeID and R.Get(B.recipeID)
	B.Leave()
	hui.id = rec and rec.out or hui.id
	H.Draw()
	HL.Reveal(hui.id)
end, function()
	return B.on and "Back to the three weeks, hour by hour, of one item." or "Best hours: for each recipe, the hours its reagents are cheapest, the hours it sells for most, and the profit a craft by hour and by weekday."
end)
toggle:SetPoint("TOPLEFT", H.LIST_W + 12, -27)
bui.toggle = toggle

-- one recipe a frame while the view is open; the list is redrawn as they come in, and all starts again each hour
local nextLook = 0
panel:SetScript("OnUpdate", function()
	if CB.paused or not CB.prices then return end
	if B.Step() then
		HL.Refresh()
	elseif GetTime() >= nextLook then
		nextLook = GetTime() + 5
		if B.stamp ~= Stamp() then B.Prepare(); B.Draw() end
	end
end)

CB.Command("hours", function(rest)
	local t = CB.Trim(rest)
	if t == "" then
		if win:IsShown() and B.on then win:Hide() else B.Open() end
		return
	end
	local r = R.Find(t)
	if not r then CB.Print("/cb hours <recipe>: no recipe of this character (or more than one) starts with that.") return end
	B.Open(r.id)
end, "hours [recipe] - the best hours to buy the reagents and to sell, by hour and weekday")
