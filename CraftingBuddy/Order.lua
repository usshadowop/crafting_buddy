--[[
	Crafting Buddy  -  the shopping order and the Buy button (FOUNDATION.md goals 4 and 6, Choice A: Crafting Buddy
	buys its own mats, one purchase per press, no sniping, Jon 2026-12-17).

	* The order is what the queue needs (Prices.Need: the make-first plan included), less what you have (bags, bank
	  as last read, bought and still in the mail). One line per item: need, have, still to buy, the price now, the cap.
	  It follows the market: the make-or-buy choice for an intermediate is worked out again from the newest prices
	  every time the order is drawn or a press buys, and materials already held are made into the intermediate
	  before any of it is bought.
	* The cap of a line: the buy equation (Buy at most, in the options: "Usual*1.25" to start with; words Usual,
	  Lowest, Vendor, DBMarket, DBMinBuyout, DBRegionSaleAvg, DBRegionMarketAvg; min(), max(), numbers, money like
	  2g50s), and never at or over a vendor's price (Jon's rule): one copper under it. A line with a vendor price and
	  nothing listed under it reads "buy from vendor"; at an open vendor "Buy vendor items" buys those lines there.
	* Buying. While the order window is open at the auction house, the next line still short has its listings read
	  (one request, through the gate like the price reader, and before it). A press of Buy (the button, or the key
	  bound under Key Bindings > AddOns) buys from what was read: a commodity is one StartCommoditiesPurchase of the
	  units at or under the cap, up to what is still needed (90% of what is there when that is all of it: a purchase
	  is all or nothing [game]), confirmed on its quote only when the quoted total is within units x cap (the quoted
	  unit price is most likely an average [source, unverified]); a piece of gear is one PlaceBid on the cheapest
	  listing at or under the cap. Restricted calls run only inside the press [doc]; nothing is searched inside it.
	  After a failed purchase the house answers errors for about 0.3 s [game]: the next press waits that out. A
	  press that finds the gate busy says so; it is not queued. Gold that covers only part buys what it covers.
	* A purchase goes into the ledger at the price paid, and into "in the mail" until its mail is taken (the "Auction
	  won" mails are counted whenever the mailbox is open).
]]

local CB = _G.CraftingBuddy
local P, R, G, UI = CB.Prices, CB.Recipes, CB.Gate, CB.UI
local Print, Money = CB.Print, CB.Money

local O = { lines = {}, prep = nil, inflight = nil, searched = {} }
CB.Order = O

O.DEFAULT_EQ = "Usual*1.25"
O.PREP_FRESH = 20     -- listings read this long ago are still good for a press
O.FAIL_WAIT = 0.4     -- after a failed purchase [game: 0.3 s of errors]

CB.AddOption({ header = "Buying" })
CB.AddOption({ key = "buyEq", kind = "text", label = "Buy at most", default = O.DEFAULT_EQ, width = 200,
	check = function(v) return O.Compile(v) ~= nil, "not an equation (words: Usual, Lowest, Vendor, DBMarket, DBMinBuyout, DBRegionSaleAvg; min(), max(), numbers, money such as 2g50s)" end,
	help = "The most the Buy button pays for a unit of a reagent, as an equation. Usual is the median of the lowest price over the last three days of Crafting Buddy's readings (TSM's DBMarket until there are some, then the lowest listing now). Usual*1.25 pays up to a quarter over the usual price. Other words: Lowest (the lowest listing now), Vendor, DBMarket, DBMinBuyout, DBRegionSaleAvg, DBRegionMarketAvg; min(a, b), max(a, b); money such as 2g50s. A vendor-sold reagent is never bought at or over the vendor's price, whatever this says." })
CB.AddOption({ key = "vendorOver", kind = "check", label = "Buy vendor mats here over the vendor price", default = false,
	help = "Unticked: a reagent a vendor sells (thread, vials, dye) is never bought at the auction house at or over the vendor's price; the order says to buy it from the vendor. Ticked: the auction house may have it up to the % below over the vendor's price, so everything can be bought without leaving the auction house." })
CB.AddOption({ key = "vendorOverPct", kind = "number", label = "Up to % over the vendor price", default = 25, min = 0, max = 1000, width = 50,
	help = "With the box above ticked: the most over the vendor's price a vendor-sold reagent may cost at the auction house, in percent. 25: up to a quarter over it." })
CB.AddOption({ key = "vendorAuto", kind = "check", label = "Buy vendor mats when a vendor opens", default = true,
	help = "When you open a vendor, buys the reagents the shopping order says to buy from a vendor (thread, vials, dye) that this vendor sells, only as many as the queue still needs, and says in chat what it bought." })
CB.AddOption({ key = "buyPaused", kind = "check", label = "Pause new crafts (the queue is still bought)", default = false,
	help = "Called Pause buying until 0.79.3. Ticked: sell down what you hold. The crafts already queued are still bought for and made, but nothing new goes on the queue: no restocking and no Auto mode crafts until you untick it. Posting goes on. The same tick box is at the bottom of the Shopping window.",
	onChange = function() O.Redraw() end })
CB.AddOption({ key = "buySound", kind = "check", label = "Coin sound after each purchase", default = true,
	help = "Plays the loot-coin sound when a purchase goes through." })

-------------------------------------------------------------------------------
-- The buy equation
-------------------------------------------------------------------------------

O.WORDS = {
	usual = function(id) return (CB.History and CB.History.Usual(id)) or CB.TSM("DBMarket", id) or O.Lowest(id) end,
	lowest = function(id) return O.Lowest(id) end,
	vendor = function(id) return P.VendorPrice(id) end,
	dbmarket = function(id) return CB.TSM("DBMarket", id) end,
	dbminbuyout = function(id) return CB.TSM("DBMinBuyout", id) end,
	dbregionsaleavg = function(id) return CB.TSM("DBRegionSaleAvg", id) end,
	dbregionmarketavg = function(id) return CB.TSM("DBRegionMarketAvg", id) end,
}
-- the lowest listing now: own or Item Sniper's live reading only
function O.Lowest(id)
	local v, source = P.AhPrice(id)
	if source == "low" or source == "isn" then return v end
	return nil
end

-- "Usual*1.25" -> a function(itemID) giving copper, or nil (and why) for text that is not an equation
local compiled = {}
function O.Compile(text)
	text = CB.Trim(text)
	if text == "" then return nil, "empty" end
	if compiled[text] then return compiled[text] end
	local expr = text:lower()
	-- money words first: 2g50s, 30s, 5c
	expr = expr:gsub("(%d+%.?%d*)g(%d*)s?(%d*)c?", function(g, s, c)
		return tostring((tonumber(g) or 0) * 10000 + (tonumber(s) or 0) * 100 + (tonumber(c) or 0))
	end)
	expr = expr:gsub("(%d+)s(%d*)c?", function(s, c) return tostring(tonumber(s) * 100 + (tonumber(c) or 0)) end)
	expr = expr:gsub("(%d+)c", "%1")
	if expr:find("[^%w%s%.%*%+%-/%(%),]") then return nil, "unexpected character" end
	local bad
	expr = expr:gsub("%a[%w]*", function(w)
		if w == "min" or w == "max" then return w end
		if O.WORDS[w] then return 'v("' .. w .. '")' end
		bad = w
		return w
	end)
	if bad then return nil, "unknown word " .. bad end
	local loader = loadstring or load
	local chunk = loader("return " .. expr)
	if not chunk then return nil, "not an equation" end
	local env = { min = math.min, max = math.max }
	local fn = function(id)
		env.v = function(w)
			local val = O.WORDS[w](id)
			if not val then error("novalue") end
			return val
		end
		if setfenv then setfenv(chunk, env) end
		local ok, v = pcall(chunk)
		if ok and type(v) == "number" and v == v and v > 0 then return math.floor(v) end
		return nil
	end
	compiled[text] = fn
	return fn
end

-- The cap of an item: the equation, and never at or over a vendor's price. Returns cap (nil: no value),
-- vendorCapped (true when the vendor's price set it)
function O.Cap(id)
	local fn = O.Compile(CB.S().buyEq or O.DEFAULT_EQ) or O.Compile(O.DEFAULT_EQ)
	local cap = fn and fn(id)
	local vcap, over = P.VendorCap(id)
	if vcap and (over or not cap or cap >= vcap) then return vcap, true end
	return cap, false
end

-------------------------------------------------------------------------------
-- The lines
-------------------------------------------------------------------------------

-- the items the order buys (the reader reads them too)
function O.Items()
	local out = {}
	for _, l in ipairs(O.lines) do out[#out + 1] = l.id end
	return out
end
-- is it a reagent of any recipe of this character? (vendor purchases are kept in the ledger only for those)
function O.IsReagent(id)
	local yes = false
	R.Each(function(_, rec) for _, g in ipairs(rec.reagents or {}) do if g.id == id then yes = true end end end)
	return yes
end

O.NO_CAP = 1e12 -- (a forced line's cap: any price; the purchase is still checked against what was read)

-- status: "buy" (buyable now: a listing at or under the cap), "wait" (listed only over the cap), "vendor" (nothing
-- under the vendor's price: buy it there), "none" (none listed), "noprice" (no cap), "done"
function O.Build()
	local need, order, plan = P.Need()
	local lines = {}
	for _, id in ipairs(order) do
		local all, held, mail = P.Have(id)
		local left = math.max(0, need[id] - all)
		local cap, vendorCapped = O.Cap(id)
		local low = O.Lowest(id)
		-- (0.45.0, Jon) the row's Buy button buys this one over its cap: no cap for it until it is bought or 5 minutes pass
		local forced = O.forced and O.forced[id] and GetTime() - O.forced[id] < 300
		if O.forced and O.forced[id] and not forced then O.forced[id] = nil end
		local r = P.Reading(id)
		local status
		if left <= 0 then status = "done"; if O.forced then O.forced[id] = nil end; forced = false
		elseif forced then status = "buy"; cap, vendorCapped = O.NO_CAP, false
		elseif not cap then status = "noprice"
		elseif r and not r.low and (r.qty or 0) == 0 and time() - (r.t or 0) < P.LIVE then status = vendorCapped and "vendor" or "none"
		elseif low and low <= cap then status = "buy"
		elseif vendorCapped then status = "vendor"
		elseif low then status = "wait"
		else status = "buy" end -- (no live reading: the listings read before a press decide)
		-- (0.27.0, Jon) "have it all" while the units are in the bank or the mail, and the crafting window said the
		-- bags lacked them: say where they are
		local bags = CB.InBags(id)
		if status == "done" and bags < need[id] then status = "fetch" end
		lines[#lines + 1] = { id = id, need = need[id], have = all, held = held, mail = mail, bags = bags, left = left, cap = cap, vendorCapped = vendorCapped, low = low, status = status, forced = forced or nil }
	end
	O.lines = lines
	O.plan = plan
	return lines
end

-- the next line to buy: the first still short whose status allows the auction house
function O.Next()
	for _, l in ipairs(O.lines) do
		if l.left > 0 and l.cap and (l.status == "buy" or l.status == "wait") then return l end
	end
	return nil
end

-------------------------------------------------------------------------------
-- Reading the next line's listings (before a press), and the purchase (inside it)
-------------------------------------------------------------------------------

local function IsCommodity(id)
	if C_AuctionHouse and C_AuctionHouse.GetItemKeyInfo and C_AuctionHouse.MakeItemKey then
		local info = C_AuctionHouse.GetItemKeyInfo(C_AuctionHouse.MakeItemKey(id))
		if info and info.isCommodity ~= nil then return info.isCommodity end
	end
	local stack = C_Item and C_Item.GetItemInfo and select(8, C_Item.GetItemInfo(id))
	return (tonumber(stack) or 1) > 1
end
O.IsCommodity = IsCommodity

-- does the order want the gate next (the reader waits for it)?
function O.WantsGate()
	return O.want ~= nil and O.frame and O.frame:IsShown() and G.open or false
end

-- ask for the listings of a line's item (a request: only when the gate is free)
function O.Read(line)
	if not line then return false end
	local why = G.Busy({ press = O.pressing, buy = true })
	if why then O.waiting = why; return false end
	O.waiting = nil
	local id = line.id
	local commodity = IsCommodity(id)
	local sorts = { { sortOrder = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0, reverseSort = false } }
	O.reading = { id = id, commodity = commodity, at = GetTime() }
	-- A refresh only works for the item the client holds results for right now. Seen in game (0.12.1): after the
	-- reader or another addon searched something else, the refresh of Wool Cloth got no answer and the order sat on
	-- "reading the listings" for good. So, as Item Sniper does: refresh only what HasSearchResults says is held,
	-- otherwise search; and after a read with no answer, the next one is always a fresh search.
	local key = commodity and (CB.Reader and CB.Reader.Key(id) or C_AuctionHouse.MakeItemKey(id)) or C_AuctionHouse.MakeItemKey(id)
	O.reading.key = key
	local held = O.searched[id] and not (O.unanswered and O.unanswered[id])
		and C_AuctionHouse.HasSearchResults and C_AuctionHouse.HasSearchResults(key)
	O.reading.refresh = held and true or false
	G.Send(function()
		if held and commodity and C_AuctionHouse.RefreshCommoditySearchResults then C_AuctionHouse.RefreshCommoditySearchResults(id)
		elseif held and not commodity and C_AuctionHouse.RefreshItemSearchResults then C_AuctionHouse.RefreshItemSearchResults(key)
		else C_AuctionHouse.SendSearchQuery(key, sorts, false) end
	end)
	O.searched[id] = true
	return true
end

-- a read with no answer in O.READ_WAIT seconds: the next is a fresh search; two in a row and the line is passed
-- over for a minute (said in chat once), so the order moves on to the next item instead of waiting for good
O.READ_WAIT = 5
function O.ReadTimedOut()
	local rd = O.reading
	O.reading = nil
	if not rd then return end
	O.unanswered = O.unanswered or {}
	local n = (O.unanswered[rd.id] or 0) + 1
	O.unanswered[rd.id] = n
	if n >= 2 then
		O.unanswered[rd.id] = nil
		O.skip = O.skip or {}; O.skip[rd.id] = GetTime()
		Print("no answer from the auction house for %s twice; trying the next item, and this one again in a minute.", CB.ItemLabel(rd.id))
	end
	O.Redraw()
end

-- what a press would buy, from the rows just read: { id, qty, maxTotal, cap, commodity, auctionID, buyout }
function O.Decide(line, rows, commodity)
	local cap = line.cap
	local want = line.left
	if commodity then
		local avail, total = 0, 0
		local priced = {}
		for _, r in ipairs(rows) do
			local unit = r.unitPrice
			if unit and not CB.Secret(unit) and unit <= cap then
				local n = (r.quantity or 0) - (r.numOwnerItems or 0) -- (your own units are skipped by the server [game])
				if n > 0 then avail = avail + n; priced[#priced + 1] = { unit = unit, n = n } end
			end
		end
		if avail <= 0 then return nil, "nothing listed at or under " .. Money(cap) end
		local qty = want
		if avail < want * 1.1 then qty = math.max(1, math.min(want, math.floor(avail * 0.9))) end
		local left, top = qty, 0
		for _, p in ipairs(priced) do
			if left <= 0 then break end
			local take = math.min(left, p.n)
			total, left = total + take * p.unit, left - take
			if p.unit > top then top = p.unit end
		end
		-- partial gold: what it covers
		local money = GetMoney and GetMoney() or math.huge
		if total > money then
			local afford, spend = 0, 0
			for _, p in ipairs(priced) do
				local take = math.min(qty - afford, p.n, math.floor((money - spend) / p.unit))
				if take <= 0 then break end
				afford, spend = afford + take, spend + take * p.unit
			end
			if afford <= 0 then return nil, "not enough gold" end
			qty, total = afford, spend
		end
		if line.forced then
			-- over the cap by hand: the cap is the dearest unit read, and the total may move 5% before it is refused
			return { id = line.id, qty = qty, expect = total, maxTotal = math.ceil(total * 1.05), cap = top, commodity = true, forced = true, at = GetTime() }
		end
		return { id = line.id, qty = qty, expect = total, maxTotal = qty * cap, cap = cap, commodity = true, at = GetTime() }
	end
	-- gear: the cheapest listing at or under the cap (a row's buyout is one piece [game])
	local best
	for _, r in ipairs(rows) do
		if r.buyoutAmount and not CB.Secret(r.buyoutAmount) and r.buyoutAmount <= cap and not r.containsOwnerItem and (not best or r.buyoutAmount < best.buyoutAmount) then best = r end
	end
	if not best then return nil, "nothing listed at or under " .. Money(cap) end
	if GetMoney and best.buyoutAmount > GetMoney() then return nil, "not enough gold" end
	return { id = line.id, qty = 1, expect = best.buyoutAmount, cap = cap, commodity = false, auctionID = best.auctionID, buyout = best.buyoutAmount, at = GetTime() }
end

local function OnRows(itemID, isItemKey)
	local rd = O.reading
	if not rd then return end
	if isItemKey then if not (type(itemID) == "table" and itemID.itemID == rd.id) then return end
	elseif itemID ~= nil and itemID ~= rd.id then return end
	local rows = {}
	if rd.commodity then
		local n = C_AuctionHouse.GetNumCommoditySearchResults(rd.id) or 0
		if n == 0 and itemID ~= nil then return end -- (UPDATED names the item while its rows are still empty [game]: wait for RECEIVED)
		for i = 1, n do rows[#rows + 1] = C_AuctionHouse.GetCommoditySearchResultInfo(rd.id, i) end
	else
		local key = rd.key
		for i = 1, C_AuctionHouse.GetNumItemSearchResults(key) or 0 do rows[#rows + 1] = C_AuctionHouse.GetItemSearchResultInfo(key, i) end
	end
	O.reading = nil
	if O.unanswered then O.unanswered[rd.id] = nil end
	-- the lowest of what was read is a reading for the reader and the history too
	local low, qty = nil, 0
	for _, r in ipairs(rows) do
		local p = r.unitPrice or r.buyoutAmount
		if p and (not low or p < low) then low = p end
		qty = qty + (r.quantity or 1)
	end
	if CB.Reader then CB.Reader.Record(rd.id, low, qty) end
	O.Build()
	local line
	for _, l in ipairs(O.lines) do if l.id == rd.id then line = l end end
	if not line or line.left <= 0 then O.prep = nil; O.want = nil; O.Redraw() return end
	local decision, why = O.Decide(line, rows, rd.commodity)
	O.prep = decision
	O.prepWhy = why
	O.want = nil
	if not decision then line.status = "wait"; O.skip = O.skip or {}; O.skip[rd.id] = GetTime() end
	CB.Fire("CB_PRICES")
	O.Redraw()
end
CB.On("COMMODITY_SEARCH_RESULTS_RECEIVED", function() OnRows(nil) end)
CB.On("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID) OnRows(itemID) end)
CB.On("COMMODITY_SEARCH_RESULTS_ADDED", function(itemID) OnRows(itemID) end)
CB.On("ITEM_SEARCH_RESULTS_UPDATED", function(key) OnRows(key, true) end)
CB.On("ITEM_SEARCH_RESULTS_ADDED", function(key) OnRows(key, true) end)

-- the next line to read for: the first buyable one not skipped in the last minute (nothing under its cap then)
function O.NextToRead()
	for _, l in ipairs(O.lines) do
		if l.forced and l.left > 0 and not (O.skip and O.skip[l.id] and GetTime() - O.skip[l.id] < 60) then return l end
	end
	for _, l in ipairs(O.lines) do
		if l.left > 0 and l.cap and (l.status == "buy" or l.status == "wait") and not (O.skip and O.skip[l.id] and GetTime() - O.skip[l.id] < 60) then return l end
	end
	return nil
end

-- keep a decision ready while the window is open at the auction house
function O.Step()
	if not (O.frame and O.frame:IsShown() and G.open) or O.inflight then O.want = nil return end
	if O.reading and GetTime() - O.reading.at > O.READ_WAIT then O.ReadTimedOut() end
	if O.reading then return end
	local p = O.prep
	if p and GetTime() - p.at < O.PREP_FRESH then O.want = nil return end
	O.prep = nil
	local line = O.NextToRead()
	O.want = line and line.id or nil
	if line then O.Read(line) end
end
CB.Every(0.25, function() O.Step() end)

-- (0.42.0, Jon; kept on 2027-01-01, the box renamed in 0.79.3 from "Pause buying") a sell-down mode: the crafts already queued are still bought for and made, but
-- nothing new is queued (no restock, no Auto mode) until it is unticked.
-- The press. Runs the restricted call at once from what was read; never searches inside it.
function O.Paused() return CB.db and CB.S().buyPaused and true or false end

-- (0.45.0, Jon) the Buy button on a Shopping row: buys that item even over its cap (or the vendor's price). The first
-- click reads its listings; the next click (or the Buy button or key) buys from what was read.
function O.ForceBuy(id)
	O.forced = O.forced or {}
	if not O.forced[id] then O.forced[id] = GetTime() end
	local p = O.prep
	if p and p.id == id and p.forced and GetTime() - p.at < O.PREP_FRESH then return O.Press() end
	if O.prep and O.prep.id ~= id then O.prep = nil end
	if O.skip then O.skip[id] = nil end
	O.Build()
	if not G.open then Print("open the auction house to buy (the order window lists what to buy).") O.Redraw() return false end
	local line
	for _, l in ipairs(O.lines) do if l.id == id then line = l end end
	if not line or line.left <= 0 then Print("nothing left to buy of %s.", CB.ItemLabel(id)) return false end
	if O.reading and O.reading.id == id then Print("still reading the listings of %s; click again in a moment.", CB.ItemLabel(id)) return false end
	O.pressing = true
	local sent = O.Read(line)
	O.pressing = false
	Print(sent and ("reading the listings of %s (over the cap); click Buy on its row again in a moment."):format(CB.ItemLabel(id)) or ("waiting: %s."):format(G.Why(O.waiting)))
	O.Redraw()
	return false
end
-- (0.48.0, Jon) the lowest listing is more than 30% over (0.53.0: no longer under) TSM's region sale average: a yellow "!" on its row,
-- and a buy waits for Accept on a pop-up
O.ODD_PCT = 30
O.ACCEPT_FOR = 600 -- (an Accept holds for this item for ten minutes)
O.accepted = {}
function O.Odd(id, low)
	if not (id and low) or CB.Secret(low) then return nil end
	local avg = CB.TSM("DBRegionSaleAvg", id)
	if not (avg and avg > 0) then return nil end
	local pct = (low / avg - 1) * 100
	-- (0.53.0, Jon: "don't worry about low buys, those are usually bait, just buy those if needed") only a price
	-- over the average asks; one under it is bought like any other
	if pct > O.ODD_PCT then return pct, avg end
end
local function OddText(id, low, pct, avg)
	return ("%s's lowest listing, %s, is %d%% %s TSM's region sale average (%s)."):format(CB.ItemLabel(id), Money(low),
		math.floor(math.abs(pct) + 0.5), pct > 0 and "over" or "under", Money(avg))
end
O.OddText = OddText
local check = UI.Window("CraftingBuddyPriceCheck", { title = "Crafting Buddy: check this price", width = 420, height = 120, strata = "DIALOG" })
check:Hide()
O.check = check
do
	local t = UI.Text(check, "GameFontHighlight", "TOPLEFT", 14, -34, "")
	t:SetWidth(392); t:SetJustifyH("LEFT")
	check.text = t
	local ok = UI.Button(check, "CraftingBuddyPriceCheckAccept", "Accept", 100, function()
		local id = check.id
		check:Hide()
		if id then O.accepted[id] = GetTime(); O.Press() end
	end, "Buys it at this price. You are not asked again for this item for ten minutes.")
	ok:SetPoint("BOTTOMLEFT", 14, 12)
	local no = UI.Button(check, "CraftingBuddyPriceCheckCancel", "Cancel", 100, function() check:Hide(); O.prep = nil end, "Does not buy it.")
	no:SetPoint("BOTTOMRIGHT", -14, 12)
end

function O.Press()
	if not G.open then Print("open the auction house to buy (the order window lists what to buy).") return false end
	if O.inflight then Print("a purchase is still on its way.") return false end
	local p = O.prep
	if O.reading and GetTime() - O.reading.at <= O.READ_WAIT and not (p and GetTime() - p.at < O.PREP_FRESH) then
		-- (a press while a read is out does not send another: that only restarted the wait)
		Print("still reading the listings of %s; press again in a moment.", CB.ItemLabel(O.reading.id))
		return false
	end
	if not p or GetTime() - p.at >= O.PREP_FRESH then
		O.Build()
		local line = O.NextToRead()
		if not line then Print(O.Next() and "nothing listed at or under the caps right now." or "nothing left to buy at the auction house.") return false end
		O.pressing = true
		local sent = O.Read(line)
		O.pressing = false
		Print(sent and ("reading the listings of %s; press again in a moment."):format(CB.ItemLabel(line.id)) or ("waiting: %s."):format(G.Why(O.waiting)))
		return false
	end
	-- (0.48.0, Jon) an odd price waits for Accept on the pop-up
	local low = O.Lowest(p.id)
	local pct, avg = O.Odd(p.id, low)
	if pct and not (O.accepted[p.id] and GetTime() - O.accepted[p.id] < O.ACCEPT_FOR) then
		if not check:IsShown() or check.id ~= p.id then
			check.id = p.id
			check.text:SetText(OddText(p.id, low, pct, avg) .. "\n\nBuy it anyway?")
			check:Show()
			Print("|cffffd100check the price:|r %s Accept on the pop-up to buy it.", OddText(p.id, low, pct, avg))
		end
		return false
	end
	local why = G.Busy({ press = true })
	if why then Print("not now: %s. Press again in a moment.", G.Why(why)) return false end
	O.prep = nil
	if p.commodity then
		O.inflight = { id = p.id, qty = p.qty, maxTotal = p.maxTotal, cap = p.cap, at = GetTime(), commodity = true }
		G.hold = GetTime() + 6
		G.Send(function() C_AuctionHouse.StartCommoditiesPurchase(p.id, p.qty) end)
		Print("buying %d %s at up to %s each...", p.qty, CB.ItemLabel(p.id), Money(p.cap))
	else
		O.inflight = { id = p.id, qty = 1, total = p.buyout, auctionID = p.auctionID, at = GetTime(), commodity = false }
		G.hold = GetTime() + 6
		G.Send(function() C_AuctionHouse.PlaceBid(p.auctionID, p.buyout) end)
		Print("buying %s for %s...", CB.ItemLabel(p.id), Money(p.buyout))
	end
	O.Redraw()
	return true
end
function CraftingBuddy_BuyPressed(keystate)
	if keystate == "up" then return end
	if CB.paused then return end -- (0.16.0) paused: see Core.lua, "Pause"
	if not CB.Awake() then return end -- (0.49.0, S20) asleep: the key does nothing, quietly
	CB.Ask()
	O.Press()
end
BINDING_HEADER_CRAFTINGBUDDY = "Crafting Buddy"
BINDING_NAME_CRAFTINGBUDDY_BUY = "Crafting Buddy: buy the next reagent"

-- a purchase went through: ledger, in the mail, the order again
function O.Bought(id, qty, total)
	O.inflight = nil
	G.hold = nil
	local ch = CB.Char()
	ch.inMail = ch.inMail or {}
	local m = ch.inMail[id] or { n = 0 }
	m.n, m.t = (m.n or 0) + qty, time()
	ch.inMail[id] = m
	if CB.Ledger then CB.Ledger.Add(id, qty, total / qty, "ah") end
	O.spent = (O.spent or 0) + total
	if CB.Sales and CB.Sales.Spent then CB.Sales.Spent(id, qty, total, "ah") end
	if CB.S().buySound and SOUNDKIT and not CB.paused then pcall(PlaySound, SOUNDKIT.LOOT_WINDOW_COIN_SOUND, "Master") end
	Print("bought %d %s for %s (%s each).", qty, CB.ItemLabel(id), Money(total), Money(total / qty))
	if CB.Log then CB.Log("buy", "bought %d %s for %s (%s each) at the auction house", qty, CB.ItemLabel(id), Money(total), Money(total / qty)) end
	O.Build()
	CB.Fire("CB_RECIPES")
	O.Redraw()
end

CB.On("COMMODITY_PRICE_UPDATED", function(unitPrice, totalPrice)
	local f = O.inflight
	if not (f and f.commodity) or f.quoted then return end
	f.quoted = true
	if CB.Secret(totalPrice) or (tonumber(totalPrice) or math.huge) <= f.maxTotal then
		f.total = totalPrice
		C_AuctionHouse.ConfirmCommoditiesPurchase(f.id, f.qty)
	else
		C_AuctionHouse.CancelCommoditiesPurchase()
		Print("|cffff8800not bought: %d %s would cost %s, over %s (%s each). The listings moved; press again.|r", f.qty, CB.ItemLabel(f.id), Money(totalPrice), Money(f.maxTotal), Money(f.cap))
		O.inflight = nil
		G.hold = GetTime() + O.FAIL_WAIT
		O.Redraw()
	end
end)
CB.On("COMMODITY_PRICE_UNAVAILABLE", function()
	local f = O.inflight
	if not (f and f.commodity) then return end
	pcall(C_AuctionHouse.CancelCommoditiesPurchase)
	Print("|cffff8800not bought: the auction house has no price for %d %s now (sold out?). Press again.|r", f.qty, CB.ItemLabel(f.id))
	O.inflight = nil
	G.hold = GetTime() + O.FAIL_WAIT
	O.Redraw()
end)
-- (0.71.0) our purchase the answer is about. While paused nothing gives an unanswered one up (the timer below waits),
-- so its age is looked at here: Item Sniper's purchases, made while we are idle, are not ours to count
local function Inflight()
	local f = O.inflight
	if f and CB.paused and GetTime() - f.at > 10 then O.inflight = nil return nil end
	return f
end
CB.On("COMMODITY_PURCHASE_SUCCEEDED", function()
	local f = Inflight()
	if f and f.commodity then O.Bought(f.id, f.qty, f.total or f.maxTotal) end
end, true) -- (a record: it runs while paused)
CB.On("COMMODITY_PURCHASE_FAILED", function()
	local f = Inflight()
	if not (f and f.commodity) then return end
	Print("|cffff8800the purchase of %d %s failed (someone bought some of those units first). Press again.|r", f.qty, CB.ItemLabel(f.id))
	O.inflight = nil
	G.hold = GetTime() + O.FAIL_WAIT
	O.Redraw()
end, true) -- (a record: it runs while paused)
CB.On("AUCTION_HOUSE_PURCHASE_COMPLETED", function(auctionID)
	local f = Inflight()
	if f and not f.commodity and f.auctionID == auctionID then O.Bought(f.id, 1, f.total) end
end, true) -- (a record: it runs while paused)
CB.On("AUCTION_HOUSE_SHOW_ERROR", function()
	local f = Inflight()
	if f and not f.commodity then
		Print("|cffff8800the auction house refused the purchase of %s.|r", CB.ItemLabel(f.id))
		O.inflight = nil
		G.hold = GetTime() + O.FAIL_WAIT
		O.Redraw()
	end
end, true) -- (a record: it runs while paused)
CB.On("AUCTION_HOUSE_CLOSED", function() O.inflight, O.prep, O.reading, O.want = nil, nil, nil, nil; O.searched = {} end)
-- a purchase whose answer never came is given up after 10 s
CB.Every(1, function() if O.inflight and GetTime() - O.inflight.at > 10 then O.inflight = nil; G.hold = nil; O.Redraw() end end)

-------------------------------------------------------------------------------
-- Bought and in the mail: the "Auction won" mails, counted whenever the mailbox is open
-------------------------------------------------------------------------------

function O.ReadInbox()
	if not (CB.db and GetInboxNumItems and GetInboxInvoiceInfo and GetInboxItem) then return end
	local shown, total = GetInboxNumItems()
	local won = {}
	for i = 1, shown or 0 do
		if GetInboxInvoiceInfo(i) == "buyer" then
			for a = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
				local _, id, _, count = GetInboxItem(i, a)
				if id then won[id] = (won[id] or 0) + (count or 1) end
			end
		end
	end
	local ch = CB.Char()
	ch.inMail = ch.inMail or {}
	local all = (total == nil) or (total <= (shown or 0))
	local changed = false
	for id, m in pairs(ch.inMail) do
		local n = won[id] or 0
		if all or n > (m.n or 0) then
			if n ~= m.n then changed = true end
			ch.inMail[id] = n > 0 and { n = n, t = m.t or time() } or nil
		end
	end
	if changed then CB.Fire("CB_RECIPES") end
end
CB.On("MAIL_INBOX_UPDATE", function() O.ReadInbox() end, true)

-------------------------------------------------------------------------------
-- Buying the vendor lines at an open vendor (a click of yours)
-------------------------------------------------------------------------------

-- is this line one to buy from a vendor? The one test for the Vendor finder (who to visit) and the purchase at an
-- open vendor, so that a vendor the finder sent you to never refuses to buy. (0.38.0, seen in game: Fine Thread at
-- 90c from the vendor and 88c at the auction house had status "buy", the finder listed it, and the vendor bought
-- nothing.) A vendor's price is the floor, so anything a vendor is known to sell is bought there when you stand at one.
function O.FromVendor(l)
	return l.left > 0 and (l.status == "vendor" or l.vendorCapped or (CB.db and CB.db.vendorBuy and CB.db.vendorBuy[l.id])) and true or false
end

function O.BuyVendorLines(quiet)
	if not (GetMerchantNumItems and GetMerchantItemID and BuyMerchantItem) then return 0 end
	O.Build()
	local bought = 0
	for _, l in ipairs(O.lines) do
		if O.FromVendor(l) then
			for i = 1, GetMerchantNumItems() or 0 do
				if GetMerchantItemID(i) == l.id then
					local _, stack, avail = CB.MerchantItem(i)
					if tonumber(avail) == 0 then
						Print("%s: this vendor is sold out of it right now (limited stock); try again later.", CB.ItemLabel(l.id))
						bought = bought + 1 -- (it sells it: not "sells none")
						break
					end
					stack = math.max(1, tonumber(stack) or 1)
					local packs = math.ceil(l.left / stack)
					local maxStack = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(i)) or 20
					local units = packs * stack
					while units > 0 do
						local n = math.min(units, maxStack)
						BuyMerchantItem(i, n)
						units = units - n
					end
					bought = bought + 1
					Print("bought %d %s from the vendor.", packs * stack, CB.ItemLabel(l.id))
					break
				end
			end
		end
	end
	if bought == 0 and not quiet then Print("this vendor sells none of the reagents the order says to buy from a vendor.") end
	return bought
end
-- a vendor opened: buy what the order says to buy from a vendor (an option; quiet when there is nothing)
CB.On("MERCHANT_SHOW", function()
	if not (CB.db and CB.S().vendorAuto) then return end
	CB.After(0.5, function()
		if MerchantFrame and MerchantFrame.IsShown and not MerchantFrame:IsShown() then return end
		O.BuyVendorLines(true)
	end)
end)

-------------------------------------------------------------------------------
-- The order window
-------------------------------------------------------------------------------

local OW, OROWS, OROW_H, OROWS_Y = 770, 14, 18, -112
local win = UI.Window("CraftingBuddyOrder", { title = "Shopping: what the queue needs", width = OW, height = -OROWS_Y + OROWS * OROW_H + 116, x = -200, y = 60 })
win:EnableMouseWheel(true)
O.frame = win
local oui = { rows = {}, offset = 0 }
O.ui = oui

do
	local buy = UI.Button(win, "CraftingBuddyBuyButton", "Buy", 120, function() O.Press() end)
	buy:SetPoint("TOPLEFT", 12, -30)
	buy:SetHeight(30)
	UI.Tip(buy, function()
		local key = GetBindingKey and GetBindingKey("CRAFTINGBUDDY_BUY")
		return "Buys the next reagent still short: one purchase per press, at or under its cap, up to what is still needed. "
			.. (key and ("Bound to " .. key .. ".") or "Bind a key under Options > Key Bindings > AddOns > Crafting Buddy, or /cb bind <key>.")
	end)
	oui.buy = buy
	local nextLine = UI.Text(win, "GameFontHighlight", "TOPLEFT", 142, -32, "")
	nextLine:SetPoint("RIGHT", win, "RIGHT", -12, 0)
	nextLine:SetJustifyH("LEFT")
	nextLine:SetWordWrap(false)
	oui.next = nextLine
	local sub = UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", 142, -50, "")
	sub:SetPoint("RIGHT", win, "RIGHT", -12, 0)
	sub:SetJustifyH("LEFT")
	sub:SetWordWrap(false)
	oui.sub = sub
	local plan = UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", 12, -72, "")
	plan:SetPoint("RIGHT", win, "RIGHT", -12, 0)
	plan:SetJustifyH("LEFT")
	plan:SetWordWrap(false)
	oui.plan = plan
	local heads = { { "Item", 0, 200 }, { "Need", 210, 50, "RIGHT" }, { "Have", 262, 50, "RIGHT" }, { "To buy", 314, 50, "RIGHT" },
		{ "Lowest now", 370, 90, "RIGHT" }, { "Cap", 464, 80, "RIGHT" }, { "", 552, 150 } }
	O.COLS = heads
	local hs = {}
	for k, h in ipairs(heads) do
		local l = UI.Text(win, "GameFontNormalSmall", "TOPLEFT", 12 + h[2], OROWS_Y + 14, h[1])
		l:SetWidth(h[3]); l:SetJustifyH(h[4] or "LEFT")
		hs[k] = l
	end
	oui.columns = select(2, ...).Columns.New({ id = "buying", name = "Shopping order", win = win, y = OROWS_Y + 13, cols = heads, labels = { [7] = "Status" } })
	oui.columns:Head(hs)
	local vend = UI.Button(win, "CraftingBuddyBuyVendor", "Buy vendor items here", 170, function() O.BuyVendorLines() end,
		"At an open vendor: buys the lines the order says to buy from a vendor (thread, dye, vials) that this vendor sells, as many as are still needed.")
	vend:SetPoint("BOTTOMLEFT", 12, 10)
	oui.vendor = vend
	local craftB = UI.Button(win, "CraftingBuddyOrderCraft", "Crafting", 90, function() if CB.Crafter then CB.Crafter.Toggle() end end, "The crafting window: make what the queue needs, one key press at a time.")
	craftB:SetPoint("BOTTOMRIGHT", -12, 10)
	-- (0.21.0, Jon) gold now, spent, profit, unsold crafted goods
	-- (0.24.0, Jon) pause buying
	local pause = UI.Check(win, "CraftingBuddyPauseBuying", "Pause new crafts (the queue is still bought)", function(on) CB.Options.Set("buyPaused", on) end,
		"Ticked: sell down what you hold. What is already queued, and any recipe you tick yourself, is still bought for and made; nothing new is queued (no restocks, no Auto mode) until you untick it.")
	pause:SetPoint("BOTTOMLEFT", 196, 10)
	oui.pause = pause
	-- (0.27.0) three lines that never wrap (two wrapped lines drew over each other in game)
	oui.money = UI.Text(win, "GameFontHighlightSmall", "BOTTOMLEFT", 12, 72, "")
	oui.spent = UI.Text(win, "GameFontHighlightSmall", "BOTTOMLEFT", 12, 56, "")
	oui.goods = UI.Text(win, "GameFontHighlightSmall", "BOTTOMLEFT", 12, 40, "")
	for _, fs in ipairs({ oui.money, oui.spent, oui.goods }) do fs:SetWidth(OW - 24); fs:SetJustifyH("LEFT"); fs:SetWordWrap(false) end
end

O.STATUS_TEXT = { buy = "|cff00ff00buy|r", wait = "|cffffd100listed over the cap|r", vendor = "|cffff8800buy from vendor|r",
	none = "|cff888888none listed|r", noprice = "|cffff8800no price for a cap|r", done = "|cff888888have it all|r" }

local function ORow(i)
	if oui.rows[i] then return oui.rows[i] end
	local row = CreateFrame("Button", "CraftingBuddyOrderRow" .. i, win)
	row:SetSize(OW - 24, OROW_H)
	row:SetPoint("TOPLEFT", 12, OROWS_Y - (i - 1) * OROW_H)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.cells = {}
	for k, h in ipairs(O.COLS) do
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("LEFT", h[2], 0)
		fs:SetWidth(h[3]); fs:SetJustifyH(h[4] or "LEFT"); fs:SetWordWrap(false)
		row.cells[k] = fs
	end
	row:SetScript("OnEnter", function(self)
		local l = self.line
		if not l then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local link = select(2, CB.ItemName(l.id))
		if link and link:find("|H", 1, true) then GameTooltip:SetHyperlink(link) else GameTooltip:SetText(CB.ItemLabel(l.id)) end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(("The queue needs %d; you have %d (%d in bags and bank, %d bought and in the mail)."):format(l.need, l.have, l.held, l.mail), 1, 1, 1, true)
		if l.cap then GameTooltip:AddLine(("Bought at up to %s each%s."):format(Money(l.cap), l.vendorCapped and (CB.S().vendorOver and (" (up to " .. (tonumber(CB.S().vendorOverPct) or 0) .. "% over the vendor's price)") or " (one copper under the vendor's price)") or (" (Buy at most: " .. (CB.S().buyEq or O.DEFAULT_EQ) .. ")")), 0.8, 0.8, 0.8, true) end
		local pct, avg = O.Odd(l.id, l.low)
		if pct then GameTooltip:AddLine("! " .. OddText(l.id, l.low, pct, avg) .. " A buy asks you first.", 1, 0.82, 0, true) end
		local best = CB.History and CB.History.BestText(l.id)
		if best then GameTooltip:AddLine("Price history: " .. best, 0.8, 0.8, 0.8, true) end
		GameTooltip:AddLine("Ctrl-click: its price history.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local fb = CreateFrame("Button", "CraftingBuddyOrderRow" .. i .. "Buy", row, "UIPanelButtonTemplate")
	fb:SetSize(44, OROW_H)
	fb:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	fb:SetText("Buy")
	fb:SetScript("OnClick", function() if row.line then O.ForceBuy(row.line.id) end end)
	UI.Tip(fb, "Buys this one now, even over its cap (or the vendor's price): the first click reads its listings, the next buys the cheapest of them.")
	row.forceButton = fb
	row:SetScript("OnClick", function(self) if self.line and IsControlKeyDown and IsControlKeyDown() and CB.History then CB.History.Show(self.line.id) end end)
	oui.columns:Row(row.cells)
	oui.rows[i] = row
	return row
end

function O.Draw()
	if not (CB.db and win:IsShown()) then return end
	O.Build()
	local lines = O.lines
	oui.offset = math.max(0, math.min(oui.offset, #lines - OROWS))
	for i = 1, OROWS do
		local l = lines[oui.offset + i]
		local row = oui.rows[i] or (l and ORow(i))
		if l then
			row.line = l
			local c = row.cells
			c[1]:SetText((O.Odd(l.id, l.low) and "|cffffd100!|r " or "") .. CB.ItemLabel(l.id))
			c[2]:SetText(tostring(l.need))
			c[3]:SetText(l.have > 0 and tostring(l.have) or "|cff888888-|r")
			c[4]:SetText(l.left > 0 and ("|cffffffff%d|r"):format(l.left) or "|cff888888-|r")
			c[5]:SetText(l.low and Money(l.low) or "|cff888888?|r")
			c[6]:SetText(l.forced and "|cffff8800none|r" or (l.cap and Money(l.cap)) or "|cff888888?|r")
			if row.forceButton then if l.left > 0 then row.forceButton:Show() else row.forceButton:Hide() end end
			if l.status == "fetch" then
				local bank = math.max(0, (l.held or 0) - (l.bags or 0))
				local where = {}
				if bank > 0 then where[#where + 1] = bank .. " in the bank" end
				if (l.mail or 0) > 0 then where[#where + 1] = l.mail .. " in the mail" end
				c[7]:SetText(("|cffff8800have it: %s|r"):format(#where > 0 and table.concat(where, ", ") or "not in the bags"))
			elseif l.forced then
				c[7]:SetText("|cffff8800buy (over the cap)|r")
			else
				c[7]:SetText(O.STATUS_TEXT[l.status] or l.status)
			end
			row:Show()
		elseif row then
			row.line = nil
			row:Hide()
		end
	end
	local f, p = O.inflight, O.prep
	local nextText, sub
	if #lines == 0 then
		nextText = "Nothing to buy: tick recipes in the main window to queue them."
	elseif f then
		nextText = ("|cffffd100Buying|r %d %s..."):format(f.qty, CB.ItemLabel(f.id))
	elseif p then
		nextText = ("Next: |cffffffff%d %s|r for about %s (%s each at most)"):format(p.qty, CB.ItemLabel(p.id), Money(p.expect), Money(p.cap))
	elseif not G.open then
		nextText = "Open the auction house to buy. Vendor lines: Buy vendor items here, at a vendor."
	elseif O.reading then
		nextText = ("Reading the listings of %s..."):format(CB.ItemLabel(O.reading.id))
	elseif O.NextToRead() then
		nextText = ("Next: %s (waiting: %s)"):format(CB.ItemLabel(O.NextToRead().id), G.Why(O.waiting))
	else
		nextText = O.prepWhy and ("Nothing to buy now: " .. O.prepWhy .. ".") or "Nothing left to buy at the auction house."
	end
	local key = GetBindingKey and GetBindingKey("CRAFTINGBUDDY_BUY")
	local left, vendorN = 0, 0
	for _, l in ipairs(lines) do if l.left > 0 then left = left + 1; if l.status == "vendor" then vendorN = vendorN + 1 end end end
	sub = ("%d line(s) still short%s. %s"):format(left, vendorN > 0 and (", %d to buy from a vendor"):format(vendorN) or "",
		key and ("Buy key: " .. key .. ".") or "No key bound: Options > Key Bindings > AddOns, or /cb bind <key>.")
	oui.next:SetText(nextText)
	oui.sub:SetText(sub)
	local first = P.PlanText(O.plan, 4)
	oui.plan:SetText(first ~= "" and ("|cffffd100Make first:|r " .. first) or "")
	oui.buy:SetEnabled(G.open and #lines > 0 and not f)
	oui.vendor:SetEnabled(MerchantFrame and MerchantFrame.IsShown and MerchantFrame:IsShown() and vendorN > 0 or false)
	O.DrawMoney()
	oui.pause:SetChecked(O.Paused())
	oui.buy:SetEnabled(G.open and #lines > 0 and not f)
end
local function G0(v) return (v and v ~= 0) and Money(math.abs(v)) or "0" end
local function Signed(v) return (v or 0) < 0 and ("|cffff4040-" .. G0(v) .. "|r") or G0(v) end
function O.DrawMoney()
	local S = CB.Sales
	if not (S and S.Spans and CB.db) then return end
	local sp = S.Spans()
	local ps, us = S.ProfitSince(sp.session)
	local pt, ut = S.ProfitSince(sp.today)
	local pw, uw = S.ProfitSince(sp.week)
	local units, worth, cost, unpriced, sold = S.Unsold()
	oui.money:SetText(("|cffffd100Gold:|r %s     |cffffd100Spent on mats:|r this session %s, today %s, last 7 days %s"):format(
		G0(GetMoney()), G0(S.SpentSince(sp.session)), G0(S.SpentSince(sp.today)), G0(S.SpentSince(sp.week))))
	local unk = (us + ut + uw) > 0 and " |cff888888(some sales have no cost: /cb cost)|r" or ""
	local goods = units > 0 and ("%d, worth about %s (cost %s)%s"):format(units, G0(worth), G0(cost),
		unpriced > 0 and (", %d with no price"):format(unpriced) or "") or "none"
	if sold > 0 then goods = goods .. (" |cff888888(%d more sold, gold in the mail)|r"):format(sold) end
	oui.spent:SetText(("|cffffd100Profit:|r this session %s, today %s, last 7 days %s%s"):format(Signed(ps), Signed(pt), Signed(pw), unk))
	oui.goods:SetText("|cffffd100Crafted goods unsold:|r " .. goods)
end
O.Redraw = UI.Throttled(function() O.Draw() end, 0.15)
CB.On("PLAYER_MONEY", function() if CB.paused then return end if win:IsShown() then O.Redraw() end end)
CB.On("CB_SALES", function() if CB.paused then return end if win:IsShown() then O.Redraw() end end)
CB.On("CB_LEDGER", function() if CB.paused then return end if win:IsShown() then O.Redraw() end end)
CB.On("CB_RECIPES", function() O.Redraw() end)
CB.On("CB_PRICES", function() O.Redraw() end)
CB.On("BAG_UPDATE_DELAYED", function() O.Redraw() end)
CB.On("MERCHANT_SHOW", function() O.Redraw() end)
CB.On("MERCHANT_CLOSED", function() O.Redraw() end)
CB.On("AUCTION_HOUSE_SHOW", function() O.Build(); if O.lines[1] then win:Show() end end)
CB.On("AUCTION_HOUSE_CLOSED", function() O.Redraw() end)
CB.Every(2, function() if win:IsShown() then O.Redraw() end end)
UI.OnShow(win, function() O.Build(); O.Draw() end)
win:SetScript("OnMouseWheel", function(_, delta) oui.offset = math.max(0, oui.offset - delta * 3); O.Draw() end)

function O.Toggle() if win:IsShown() then win:Hide() else win:Show() end end
CB.Window.AddButton("CraftingBuddyShoppingButton", "Shopping", 90, function() O.Toggle() end, "What the queue needs, and the Buy button. It opens by itself at the auction house when the queue needs something.")

CB.Command("buy", function(rest)
	local a = CB.Trim(rest)
	if a == "" then O.Toggle() return end
	if O.Compile(a) then CB.Options.Set("buyEq", a); Print("Buy at most: %s.", a) else Print("'%s' is not an equation.", a) end
end, "buy [equation] - the shopping order / set Buy at most (Usual*1.25 to start with)")
CB.Command("bind", function(rest)
	local key = CB.Trim(rest):upper()
	if key == "" then Print("/cb bind <key>: binds the Buy key (e.g. /cb bind F9). /cb craftkey <key> binds the next-craft key.") return end
	if InCombatLockdown and InCombatLockdown() then Print("not in combat.") return end
	SetBinding(key, "CRAFTINGBUDDY_BUY")
	if SaveBindings then SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1) end
	Print("%s buys the next reagent.", key)
end, "bind <key> - the key that buys the next reagent")
