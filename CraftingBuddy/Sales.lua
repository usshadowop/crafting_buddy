--[[
	Crafting Buddy  -  recording sales, posts, returns and crafts (FOUNDATION.md Choice B: it records crafting sales
	itself, always, whoever posted them; Jon 2026-12-17).

	* A sale is the "seller" invoice of an "Auction successful" mail (GetInboxInvoiceInfo [doc]). It is counted when
	  its gold arrives: TakeInboxMoney and AutoLootMailItem are hooked (the game's window and Open All call them),
	  the mail's invoice is read at that moment, and the sale is recorded on the PLAYER_MONEY that brings the gold
	  (quick start, mail: a refused take counts nothing, a double click counts once, three identical mails three
	  times). Only items Crafting Buddy knows are kept: outputs of any character's recipes, and anything with lots in
	  the ledger. The invoice names the item; the ID comes from the names of those items.
	* Profit of a sale: the buyout less the house's cut (consignment), less the cost of the units sold, taken from
	  the ledger first in, first out. Units with no lot leave the cost unknown until /cb cost prices them.
	* Posts: PostCommodity, PostItem and their Confirm calls are hooked (whoever calls them), counted when
	  AUCTION_HOUSE_AUCTION_CREATED answers, with their deposit. Returned auctions ("Auction expired" / "Auction
	  canceled" mails, no invoice) are counted when taken, with the deposit lost (the average deposit per unit posted
	  of that item, times the units: an estimate).
	* Sold, in the mail (0.37.0, Jon): a sale is known before its gold comes, from the Auctions tab's Sold rows (0.31.0)
	  and from the game's "A buyer has been found for your auction of X" line (CHAT_MSG_SYSTEM). It waits in
	  soldWaiting until the mail's gold is taken, and the Sales window shows it as "In mail" with the profit it should
	  bring (the price it was up at, less the cut, less the item's average cost in the ledger).
	* Crafts: each craft Crafter.lua counts (CB_CRAFTED), with its cost.

	Saved in CraftingBuddyDB.sales (account-wide): sold, made, posted, returned: lists of { t, id, n, ... }, kept 400
	days; names[itemName] = itemID.
]]

local CB = _G.CraftingBuddy
local R, L = CB.Recipes, CB.Ledger
local Print, Money = CB.Print, CB.Money

local S = { pending = {}, posting = {} }
CB.Sales = S

S.KEEP_DAYS = 400
S.TAKE_WAIT = 10 -- a take whose gold has not come in this long counts nothing

local function DB()
	local db = CB.db
	db.sales = type(db.sales) == "table" and db.sales or {}
	local s = db.sales
	for _, k in ipairs({ "sold", "made", "posted", "returned", "names", "spent", "soldWaiting", "rates" }) do
		if type(s[k]) ~= "table" then s[k] = {} end
	end
	return s
end
S.DB = DB

-------------------------------------------------------------------------------
-- Which item a name is
-------------------------------------------------------------------------------

-- the items whose sales are kept: outputs of any character's recipes, and items with ledger lots
function S.Known(id)
	if not id then return false end
	if R.IsCraftedGood(id) then return true end
	return (L.DB().lots[id] or L.DB().unknown[id]) and true or false
end

-- the item ID of a name from an invoice, or nil
function S.IdOf(name)
	if not name or name == "" then return nil end
	local names = DB().names
	if names[name] then return names[name] end
	local found
	local function try(id)
		if found or not id then return end
		local n = CB.ItemName(id)
		if n then names[n] = id end
		if n == name then found = id end
	end
	for c in pairs(CB.db.chars or {}) do
		R.Each(function(_, rec) try(rec.out) end, c)
	end
	for id in pairs(L.DB().lots) do try(id) end
	for id in pairs(L.DB().unknown) do try(id) end
	return found
end

-------------------------------------------------------------------------------
-- Sales from the mailbox
-------------------------------------------------------------------------------

local function plain(...)
	for i = 1, select("#", ...) do if CB.Secret((select(i, ...))) then return false end end
	return true
end

-- a mail's gold is being taken: read its invoice now, count it when the gold comes
local function OnTake(i)
	if not CB.db or not GetInboxInvoiceInfo then return end
	local kind, itemName, buyer, bid, buyout, deposit, consignment, _, _, _, count = GetInboxInvoiceInfo(i)
	if not plain(kind, itemName, buyout, consignment, count) or kind ~= "seller" then return end
	local _, _, sender, subject, money = GetInboxHeaderInfo(i)
	if (money or 0) <= 0 then return end -- (the gold is taken already)
	local now = GetTime()
	for _, p in ipairs(S.pending) do
		if p.index == i and p.subject == subject and p.money == money and now - p.at < 2 then return end -- (a double click)
	end
	S.pending[#S.pending + 1] = { index = i, subject = subject, money = money, at = now, name = itemName,
		gross = buyout or bid or 0, cut = consignment or 0, deposit = deposit or 0, n = tonumber(count) or 1, buyer = buyer }
end
if hooksecurefunc then
	-- (0.16.0: a paused addon records nothing)
	hooksecurefunc("TakeInboxMoney", function(i) if not CB.paused then OnTake(i) end end)
	hooksecurefunc("AutoLootMailItem", function(i) if not CB.paused then OnTake(i) end end)
end

-- one sale, recorded (from a mail, or by a test)
function S.Record(name, n, gross, cut, t)
	local id = S.IdOf(name)
	if not (id and S.Known(id)) then return nil end
	local cost, known, unknown = L.Take(id, n)
	local sale = { t = t or time(), id = id, n = n, gross = gross, cut = cut or 0, ch = CB.CharKey(), house = CB.House and CB.House.PriceHouse() or nil }
	sale.cost = cost
	if unknown > 0 then sale.unknown = unknown end
	table.insert(DB().sold, sale)
	S.TakeWaiting(id, n)
	local profit = S.Profit(sale)
	Print("sold %d %s for %s%s.", n, CB.ItemLabel(id), Money(gross - (cut or 0)),
		profit and (": profit " .. Money(profit)) or " (cost unknown: /cb cost)")
	if CB.Log then CB.Log("sale", "sold %d %s for %s after the cut%s", n, CB.ItemLabel(id), Money(gross - (cut or 0)), profit and (", profit " .. Money(profit)) or ", cost unknown") end
	CB.Fire("CB_SALES", id, "a sale")
	return sale
end

-- (0.31.0, Jon) a sale counts for the sale rate the moment the Auctions tab shows it Sold, before its mail comes:
-- soldWaiting[auctionID] = { id, n, t, price, house } until the mail's gold is taken (then it is a sale) or 31 days
-- pass. (0.37.0, Jon) the Sales window shows them too, as "In mail", with the profit they should bring.
-- A sale the game announces in chat ("A buyer has been found for your auction of X") before the Auctions tab is
-- read again is keyed "chat<n>"; the next read of the tab, or the mail, replaces it (never two for one sale).
local chatKeys = 0
function S.SeenSold(auctionID, id, n, price)
	if not (auctionID and id) or S.Known and not S.Known(id) then return end
	local w = DB().soldWaiting
	if w[auctionID] then return end
	if type(auctionID) ~= "string" then
		-- the tab names the auction: a chat entry of the same item was this sale
		for k, e in pairs(w) do if e.chat and e.id == id then w[k] = nil break end end
	end
	w[auctionID] = { id = id, n = n or 1, t = time(), price = price, house = CB.House and CB.House.PriceHouse() or nil,
		chat = type(auctionID) == "string" or nil }
	CB.Fire("CB_SALES", id, "a sale")
end
-- the game's chat line for a sale (ERR_AUCTION_SOLD_S) names the item only: an auction of it you had up, as last
-- read, is taken as the one sold (the smallest stack when several); with none read, one unit at the usual price
function S.SoldByChat(itemName)
	local id = S.IdOf(itemName)
	if not (id and S.Known(id)) then return end
	local bk, best
	for k, a in pairs(S.owned) do if a.id == id and (not best or a.n < best.n) then bk, best = k, a end end
	if bk then
		S.owned[bk] = nil
		S.SeenSold(bk, id, best.n, best.price)
	else
		chatKeys = chatKeys + 1
		S.SeenSold("chat" .. chatKeys .. "@" .. time(), id, 1, nil)
	end
	if CB.Log then CB.Log("sale", "a buyer was found for %s: its gold is on the way by mail", CB.ItemLabel(id)) end
end
do
	local function Pattern(fmt)
		return (fmt:gsub("[%%%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%%%s", "(.+)"))
	end
	local pats = { Pattern("A buyer has been found for your auction of %s.") }
	if type(ERR_AUCTION_SOLD_S) == "string" and ERR_AUCTION_SOLD_S ~= "" then table.insert(pats, 1, Pattern(ERR_AUCTION_SOLD_S)) end
	-- (not anchored: with chat timestamps on, the line starts with the time)
	CB.On("CHAT_MSG_SYSTEM", function(msg)
		if not CB.db or type(msg) ~= "string" or CB.Secret(msg) then return end
		for _, pat in ipairs(pats) do
			local name = msg:match(pat)
			if name then S.SoldByChat(name) return end
		end
	end)
end
-- sales waiting in the mail since a time, per item: { n, net (after the cut; nil while a price is unknown), cost
-- (nil while the ledger has no cost) }, and the totals
function S.Waiting(since)
	local by, tot = {}, { n = 0, net = 0, cost = 0, unpriced = 0, uncosted = 0 }
	for k, e in pairs(DB().soldWaiting) do
		if time() - e.t > 31 * 86400 then DB().soldWaiting[k] = nil
		elseif e.t >= (since or 0) then
			local r = by[e.id]
			if not r then r = { n = 0, net = 0, cost = 0, unpriced = 0, uncosted = 0 }; by[e.id] = r end
			r.n = r.n + e.n
			local price = e.price
			if not price then
				local u = CB.Prices and CB.Prices.Reading and CB.Prices.Reading(e.id)
				u = (u and u.low) or (CB.History and CB.History.Usual and CB.History.Usual(e.id))
				price = u and u * e.n or nil
			end
			if price then r.net = r.net + CB.House.Net(price, e.house) else r.unpriced = r.unpriced + e.n end
			local c = L.GetCost(e.id)
			if c then r.cost = r.cost + c * e.n else r.uncosted = r.uncosted + e.n end
		end
	end
	for _, r in pairs(by) do
		r.net = math.floor(r.net + 0.5)
		r.cost = math.floor(r.cost + 0.5)
		tot.n, tot.net, tot.cost = tot.n + r.n, tot.net + r.net, tot.cost + r.cost
		tot.unpriced, tot.uncosted = tot.unpriced + r.unpriced, tot.uncosted + r.uncosted
	end
	return by, tot
end
function S.TakeWaiting(id, n)
	local w, best, bk = DB().soldWaiting, nil, nil
	for k, e in pairs(w) do
		if e.id == id and (not best or (e.n == n) and best.n ~= n or (e.n == n) == (best.n == n) and e.t < best.t) then best, bk = e, k end
	end
	if bk then w[bk] = nil end
end
function S.WaitingUnits(id, since)
	local n = 0
	for k, e in pairs(DB().soldWaiting) do
		if time() - e.t > 31 * 86400 then DB().soldWaiting[k] = nil
		elseif e.id == id and e.t >= (since or 0) then n = n + e.n end
	end
	return n
end
-- the auctions you have up, as last read (auctionID -> { id, n }): for cancels made by any addon or by hand
S.owned = {}
if hooksecurefunc and C_AuctionHouse and C_AuctionHouse.CancelAuction then
	hooksecurefunc(C_AuctionHouse, "CancelAuction", function(auctionID)
		if CB.paused or not CB.db then return end
		local a = S.owned[auctionID]
		if not (a and S.Known(a.id)) then return end
		S.owned[auctionID] = nil
		-- counted now; its "Auction canceled" mail, when taken, is then not counted again
		local lost = math.floor((S.DepositEach(a.id) or 0) * a.n + 0.5)
		table.insert(DB().returned, { t = time(), id = a.id, n = a.n, lost = lost, ch = CB.CharKey(), cancel = true, mail = true })
		if CB.Log and lost > 0 then CB.Log("cancel", "the deposit lost on %d %s: %s", a.n, CB.ItemLabel(a.id), Money(lost)) end
		CB.Fire("CB_SALES", a.id, "a cancellation")
	end)
end

-- a sale's profit after the cut and the cost; nil while part of the cost is unknown
function S.Profit(sale)
	if sale.unknown then return nil end
	return (sale.gross or 0) - (sale.cut or 0) - (sale.cost or 0)
end

local lastMoney
CB.On("PLAYER_MONEY", function()
	local money = GetMoney()
	local gain = lastMoney and (money - lastMoney) or nil
	lastMoney = money
	if #S.pending == 0 then return end
	local now = GetTime()
	local pick
	for k, p in ipairs(S.pending) do
		if now - p.at <= S.TAKE_WAIT and (gain == nil or p.money == gain) then pick = k break end
	end
	if not pick then
		for k, p in ipairs(S.pending) do if now - p.at <= S.TAKE_WAIT then pick = k break end end
	end
	if not pick then S.pending = {} return end
	local p = table.remove(S.pending, pick)
	S.Record(p.name, p.n, p.gross, p.cut)
end)
CB.On("MAIL_SHOW", function() lastMoney = GetMoney() end)
CB.On("PLAYER_LOGIN", function() lastMoney = GetMoney() end)

-- returned auctions: "Auction expired: Name (3)", "Auction canceled: Name" (no invoice), counted when taken
local function Patterns()
	local out = {}
	for _, fmt in ipairs({ AUCTION_EXPIRED_MAIL_SUBJECT or "", AUCTION_REMOVED_MAIL_SUBJECT or "" }) do
		if fmt ~= "" then
			local pat = "^" .. fmt:lower():gsub("[%%%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%%%s", "(.+)") .. "$"
			out[#out + 1] = pat
			if fmt == AUCTION_REMOVED_MAIL_SUBJECT then out.cancel = pat end
		end
	end
	return out
end
local function OnTakeItem(i)
	if not CB.db or not GetInboxHeaderInfo then return end
	if GetInboxInvoiceInfo and GetInboxInvoiceInfo(i) then return end
	local _, _, _, subject = GetInboxHeaderInfo(i)
	if not subject or CB.Secret(subject) then return end
	for _, pat in ipairs(Patterns()) do
		local what = subject:lower():match(pat)
		if what then
			local name, n = what:match("^(.-)%s*%((%d+)%)$")
			name, n = name or what, tonumber(n) or 1
			-- (the subject is lower-cased here: the item is found by its name without case)
			local id
			for nm, x in pairs(DB().names) do if nm:lower() == name then id = x end end
			if not id then
				local it = select(2, GetInboxItem(i, 1))
				if it and CB.ItemName(it) then id = it; DB().names[CB.ItemName(it)] = it end
			end
			if id and S.Known(id) then
				if pat == Patterns().cancel then
					for _, e in ipairs(DB().returned) do
						if e.mail and e.id == id then e.mail = nil; return end
					end
				end
				local key = i .. "|" .. subject
				if S.lastReturn and S.lastReturn.key == key and GetTime() - S.lastReturn.at < 2 then return end
				S.lastReturn = { key = key, at = GetTime() }
				local posted = S.PostedUnits(id, 0)
				local deposits = 0
				for _, p in ipairs(DB().posted) do if p.id == id then deposits = deposits + (p.deposit or 0) end end
				local lost = posted > 0 and math.floor(deposits / posted * n + 0.5) or 0
				table.insert(DB().returned, { t = time(), id = id, n = n, lost = lost, ch = CB.CharKey() })
				CB.Fire("CB_SALES", id, "an expired auction")
				if CB.Log then CB.Log(pat == Patterns().cancel and "cancel" or "expired", "%d %s came back by mail (%s)", n, CB.ItemLabel(id), pat == Patterns().cancel and "cancelled" or "expired") end
			end
			return
		end
	end
end
if hooksecurefunc then
	hooksecurefunc("TakeInboxItem", function(i) if not CB.paused then OnTakeItem(i) end end)
	hooksecurefunc("AutoLootMailItem", function(i) if not CB.paused then OnTakeItem(i) end end)
end

-------------------------------------------------------------------------------
-- Posts (whoever posts), counted when the house answers
-------------------------------------------------------------------------------

local function ItemOf(loc)
	if type(loc) ~= "table" then return nil end
	if loc.itemID then return loc.itemID end
	if C_Item and C_Item.GetItemID then
		local ok, id = pcall(C_Item.GetItemID, loc)
		if ok then return id end
	end
	return nil
end
local function Deposit(kind, loc, id, duration, qty)
	local f = C_AuctionHouse and (kind == "item" and C_AuctionHouse.CalculateItemDeposit or C_AuctionHouse.CalculateCommodityDeposit)
	if not f then return 0 end
	local ok, d
	if kind == "item" then ok, d = pcall(f, loc, duration, qty) else ok, d = pcall(f, id, duration, qty) end
	return ok and tonumber(d) or 0
end
local function OnPost(kind, confirm, loc, duration, qty, a, b)
	if not CB.db then return end
	local id = ItemOf(loc)
	if not id or CB.Secret(id) or not S.Known(id) then return end
	local unit = kind == "item" and (b or a) or a
	local last = S.posting[#S.posting]
	if confirm and last and last.id == id and last.n == qty then return end -- (the confirmation of the post before)
	S.posting[#S.posting + 1] = { id = id, n = qty or 1, unit = unit, duration = duration, deposit = Deposit(kind, loc, id, duration, qty or 1), at = GetTime() }
end
if hooksecurefunc and C_AuctionHouse then
	local function Hook(name, kind, confirm) hooksecurefunc(C_AuctionHouse, name, function(...) if not CB.paused then OnPost(kind, confirm, ...) end end) end -- (0.16.0: not while paused)
	Hook("PostCommodity", "commodity", false)
	Hook("ConfirmPostCommodity", "commodity", true)
	Hook("PostItem", "item", false)
	Hook("ConfirmPostItem", "item", true)
end
CB.On("AUCTION_HOUSE_AUCTION_CREATED", function()
	local p = table.remove(S.posting, 1)
	while p and GetTime() - p.at > 30 do p = table.remove(S.posting, 1) end
	if not p then return end
	table.insert(DB().posted, { t = time(), id = p.id, n = p.n, unit = p.unit, deposit = p.deposit, ch = CB.CharKey() })
	CB.Fire("CB_SALES", p.id)
end)
CB.On("AUCTION_HOUSE_POST_ERROR", function() table.remove(S.posting, 1) end)
CB.On("AUCTION_HOUSE_CLOSED", function() S.posting = {} end)

-------------------------------------------------------------------------------
-- Crafts, repricing, pruning
-------------------------------------------------------------------------------

CB.On("CB_CRAFTED", function(id, rec, unit, make)
	if not rec.out then return end
	table.insert(DB().made, { t = time(), id = rec.out, n = make, cost = unit and unit * make or nil, recipe = id, ch = CB.CharKey() })
	CB.Fire("CB_SALES", rec.out)
end)

-- /cb cost: sales with units of no known cost get them. Returns the units priced.
function S.Reprice(id, unitCost)
	local n = 0
	for _, s in ipairs(DB().sold) do
		if s.id == id and s.unknown then
			s.cost = (s.cost or 0) + unitCost * s.unknown
			n = n + s.unknown
			s.unknown = nil
		end
	end
	if n > 0 then CB.Fire("CB_SALES", id) end
	return n
end

-- units posted of an item since a time (all characters)
-- (0.32.0, Jon) the deposit a unit of the item costs to post, as your own posts of it paid (the last 30 days, else
-- all); nil before the first post. The deposit is lost when an auction expires or is cancelled.
function S.DepositEach(id)
	local since = time() - 30 * 86400
	for _, from in ipairs({ since, 0 }) do
		local d, n = 0, 0
		for _, p in ipairs(DB().posted) do
			if p.id == id and p.t >= from and p.deposit then d = d + p.deposit; n = n + (p.n or 1) end
		end
		if n > 0 then return d / n end
	end
	return nil
end
-- what posting costs per unit sold, on average: the deposits of the listings that fail before one sells. With a
-- sale rate r, (1 - r) / r failed listings per sale (at most 3); with no rate yet, one. 0 before any post.
S.MAX_RELISTS = 3
function S.ListingCost(id)
	local d = id and S.DepositEach(id)
	if not d or d <= 0 then return 0 end
	local r = CB.Stats and CB.Stats.MyRate and CB.Stats.MyRate(id)
	local fails = (not r) and 1 or (r <= 0 and S.MAX_RELISTS) or math.min(S.MAX_RELISTS, (1 - r) / r)
	return math.floor(d * fails + 0.5)
end

function S.PostedUnits(id, since)
	local n = 0
	for _, p in ipairs(DB().posted) do if p.id == id and p.t >= (since or 0) then n = n + p.n end end
	return n
end

function S.Prune()
	if not CB.db then return end
	local cut = time() - S.KEEP_DAYS * 86400
	for _, k in ipairs({ "sold", "made", "posted", "returned", "spent" }) do
		local list, keep = DB()[k], {}
		for _, e in ipairs(list) do if (e.t or 0) >= cut then keep[#keep + 1] = e end end
		DB()[k] = keep
	end
end
CB.On("CB_LOGIN", function() S.Prune(); lastMoney = GetMoney(); S.loginAt = CB.Char().sessionAt or time() end)
-- (0.44.0, Jon) a session is the time between logouts: a /reload does not start a new one. PLAYER_ENTERING_WORLD's
-- first argument (isInitialLogin) is true only after a real login [doc]; the start is kept per character.
CB.On("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
	if not CB.db then return end
	local ch = CB.Char()
	if isInitialLogin or not ch.sessionAt then ch.sessionAt = time() end
	S.loginAt = ch.sessionAt
end)

-------------------------------------------------------------------------------
-- Money (0.21.0, Jon): what was spent on mats (auction house and vendor), profit, and unsold crafted goods, over
-- this session, today and the last 7 days. Shown at the bottom of the Shopping window.
-------------------------------------------------------------------------------

function S.Spent(id, qty, total, where)
	if not (CB.db and (tonumber(total) or 0) > 0) then return end
	table.insert(DB().spent, { t = time(), id = id, n = qty, g = total, w = where, ch = CB.CharKey() })
	CB.Fire("CB_SPENT")
end

-- the start of each span: this session (since the last real login; a /reload keeps it), today (since local midnight), the last 7 days
function S.Spans()
	local now = time()
	local d = date("*t", now)
	local midnight = now - ((d.hour or 0) * 3600 + (d.min or 0) * 60 + (d.sec or 0))
	return { session = S.loginAt or now, today = midnight, week = now - 7 * 86400 }
end

-- gold spent on mats since `since` (every character of the account)
function S.SpentSince(since)
	local g = 0
	for _, e in ipairs(DB().spent) do if (e.t or 0) >= since then g = g + (e.g or 0) end end
	return g
end

-- profit from sales since `since`: after the cut, the mats' cost and lost deposits; and how many units sold with
-- no known cost (left out of the profit)
function S.ProfitSince(since)
	local p, unknown = 0, 0
	local db = DB()
	for _, e in ipairs(db.sold) do
		if (e.t or 0) >= since then
			if e.unknown then unknown = unknown + e.unknown
			else p = p + (e.gross or 0) - (e.cut or 0) - (e.cost or 0) end
		end
	end
	for _, e in ipairs(db.returned) do if (e.t or 0) >= since then p = p - (e.lost or 0) end end
	return p, unknown
end

-- crafted goods this character still holds (bags, bank, mail, up for sale): units, worth at today's price (the
-- reading, else the usual price, else what they cost), and what they cost. A good: an item no known recipe takes as a reagent.
function S.Unsold()
	local part = {}
	if CB.Recipes and CB.Recipes.Each then
		CB.Recipes.Each(function(_, rec) for _, r in ipairs(rec.reagents or {}) do if r.id then part[r.id] = true end end end)
	end
	local me = CB.CharKey()
	local units, worth, cost, unpriced = 0, 0, 0, 0
	for id, list in pairs(CB.db.ledger and CB.db.ledger.lots or {}) do
		if not part[id] then
			local n, c = 0, 0
			for _, lot in ipairs(list) do
				if lot.ch == me and type(lot.s) == "string" and (lot.s:find("^craft") or lot.s:find("^made") or lot.s == "added") then
					n = n + (lot.q or 0); c = c + (lot.c or 0) * (lot.q or 0)
				end
			end
			if n > 0 then
				local r = CB.Prices and CB.Prices.Reading and CB.Prices.Reading(id)
				local price = (r and r.low) or (CB.History and CB.History.Usual and CB.History.Usual(id)) or CB.TSM("DBMarket", id)
				units, cost = units + n, cost + c
				-- (no price: counted at what it cost, so the stock value limit still sees it)
				if price then worth = worth + price * n else worth, unpriced = worth + c, unpriced + n end
			end
		end
	end
	return units, worth, cost, unpriced
end
