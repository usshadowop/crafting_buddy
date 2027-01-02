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

-- one sale, recorded (from a mail, or by a test)
function S.Record(name, n, gross, cut, t)
	local id = S.IdOf(name)
	if not (id and S.Known(id)) then return nil end
	-- (0.67.0) units whose sale was booked from the Auctions tab already; what is left of the mail is a sale (0.73.0)
	local booked = S.TakeBooked(id, n, gross)
	if booked >= n then return nil end
	if booked > 0 then gross, cut, n = gross * (n - booked) / n, (cut or 0) * (n - booked) / n, n - booked end
	local cost, known, unknown = L.Take(id, n)
	local sale = { t = t or time(), id = id, n = n, gross = gross, cut = cut or 0, ch = CB.CharKey(), house = CB.House and CB.House.PriceHouse() or nil }
	sale.cost = cost
	if unknown > 0 then sale.unknown = unknown end
	table.insert(DB().sold, sale)
	-- (0.94.0) it sold when the Auctions tab showed it, not when its gold was taken: it stays in the day it counted in
	local seen = S.TakeWaiting(id, n, gross)
	if seen and not t then sale.t = seen end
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
-- (0.93.0) chat: the sale is known from the chat line only, so which auction it was is a guess (one of several alike).
-- The entry says so until the tab names the one sold: that one then takes its place, or the sale would count twice.
function S.SeenSold(auctionID, id, n, price, chat)
	if not (auctionID and id) or S.Known and not S.Known(id) then return end
	local w = DB().soldWaiting
	local at = w[auctionID]
	if at then
		if not chat then at.chat = nil end -- (the guess was right)
		return
	end
	local t = time()
	if not chat then
		for k, e in pairs(w) do if e.chat and not e.booked and e.id == id then t = e.t; w[k] = nil break end end
	end
	w[auctionID] = { id = id, n = n or 1, t = t, price = price, house = CB.House and CB.House.PriceHouse() or nil, chat = chat or nil,
		ch = CB.CharKey() }
	CB.Fire("CB_SALES", id, "a sale")
end
-- the game's chat line for a sale (ERR_AUCTION_SOLD_S) names the item only: an auction of it you had up, as last
-- read, is taken as the one sold (the smallest stack when several); with none read, one unit at the usual price
-- (0.93.0) the name may come as an item link: its ID is read from it
function S.SoldByChat(itemName)
	local id = tonumber(itemName:match("item:(%d+)")) or S.IdOf(itemName:match("%[(.-)%]") or itemName)
	if not (id and S.Known(id)) then return end
	local bk, best
	for k, a in pairs(S.owned) do if a.id == id and (not best or a.n < best.n) then bk, best = k, a end end
	if bk then
		S.owned[bk] = nil
		S.SeenSold(bk, id, best.n, best.price, true)
	else
		chatKeys = chatKeys + 1
		S.SeenSold("chat" .. chatKeys .. "@" .. time(), id, 1, nil, true)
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
	end, true)

end
-- what a unit of an item crafted until t cost on average (the craft record), or nil
function S.CraftCost(id, t)
	local c, n = 0, 0
	for _, m in ipairs(DB().made) do if m.id == id and m.t <= t and m.cost then c, n = c + m.cost, n + m.n end end
	return n > 0 and c / n or nil
end
-- sales waiting in the mail since a time, per item: { n, net (after the cut), cost, unpriced, uncosted (units with no
-- price, no cost) }, and the totals: the mail's own column and line. What counts as sold is S.EachSale's.
function S.Waiting(since)
	local by, tot = {}, { n = 0, net = 0, cost = 0, unpriced = 0, uncosted = 0 }
	for k, e in pairs(DB().soldWaiting) do
		if time() - e.t > 31 * 86400 then DB().soldWaiting[k] = nil
		elseif not e.booked and e.t >= (since or 0) then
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
			local c = L.GetCost(e.id) or S.CraftCost(e.id, e.t)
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
-- (0.94.0, Jon: "all stats that relate to sales should be based on an item that has sold but is still on the AH being
-- counted as a sold item") Every sale since a time, paid out or not: fn(sale), a sale as in DB().sold. One that is not
-- paid out yet has mail = true, the cut and cost it should have, and unpriced = true when its price is not known (the
-- chat line alone told of it). Every figure about sales goes through this, so none can leave the unpaid ones out.
function S.EachSale(since, fn)
	for _, e in ipairs(DB().sold) do if (e.t or 0) >= since then fn(e) end end
	for _, e in pairs(DB().soldWaiting) do
		if not e.booked and e.t >= since and time() - e.t <= 31 * 86400 then
			local c = L.GetCost(e.id) or S.CraftCost(e.id, e.t)
			local gross = e.price or 0
			fn({ t = e.t, id = e.id, n = e.n, gross = gross, cut = math.floor(gross - CB.House.Net(gross, e.house) + 0.5), cost = c and c * e.n or 0,
				unknown = not c and e.n or nil, ch = e.ch, house = e.house, mail = true, unpriced = not e.price or nil })
		end
	end
end
-- A mail's sale was counted: what waited for it is taken off. (0.73.0) By its price first: the one of the same units
-- and price, else units at the same price each (one mail brings several commodity auctions together), else the oldest,
-- until the mail's units are covered. Before, one entry went per mail whatever it was up at, and the entries left over
-- were booked as sales two days later: counted twice.
local function SamePrice(e, n, gross) return e.price and gross and math.abs(e.price / math.max(1, e.n) - gross / n) < 0.51 end
-- the waiting entries of an item in the order a mail of n units for gross takes them (only: a price that differs is out)
local function InOrder(id, n, gross, booked, only)
	local list = {}
	for k, e in pairs(DB().soldWaiting) do
		if e.id == id and (e.booked or false) == booked then
			local same = SamePrice(e, n, gross)
			local rank = (same and e.n == n and 1) or (same and 2) or (e.n == n and 3) or 4
			if not only or rank <= 2 then list[#list + 1] = { k = k, e = e, rank = rank } end
		end
	end
	table.sort(list, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		if a.e.t ~= b.e.t then return a.e.t < b.e.t end
		return tostring(a.k) < tostring(b.k)
	end)
	return list
end
-- n units off a list of entries; returns the units taken, and when the newest of them was seen sold
local function Consume(list, n)
	local left, seen = n, nil
	for _, x in ipairs(list) do
		if left <= 0 then break end
		local e = x.e
		local take = math.min(left, e.n or 1)
		left = left - take
		seen = math.max(seen or 0, e.t)
		if take >= (e.n or 1) then DB().soldWaiting[x.k] = nil
		else e.price, e.n = e.price and e.price * (e.n - take) / e.n or nil, e.n - take end
	end
	return n - left, seen
end
function S.TakeWaiting(id, n, gross)
	return select(2, Consume(InOrder(id, n, gross, false), n))
end
function S.WaitingUnits(id, since)
	local n = 0
	for k, e in pairs(DB().soldWaiting) do
		if time() - e.t > 31 * 86400 then DB().soldWaiting[k] = nil
		elseif e.id == id and not e.booked and e.t >= (since or 0) then n = n + e.n end
	end
	return n
end
-- the auctions you have up, as last read (auctionID -> { id, n }): for cancels made by any addon or by hand
S.owned = {}
if hooksecurefunc and C_AuctionHouse and C_AuctionHouse.CancelAuction then
	hooksecurefunc(C_AuctionHouse, "CancelAuction", function(auctionID) -- (pause-exempt: a record, Core.lua "Pause")
		if not CB.db then return end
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
	if sale.unknown or sale.unpriced then return nil end
	return (sale.gross or 0) - (sale.cut or 0) - (sale.cost or 0)
end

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
-------------------------------------------------------------------------------
-- (0.54.0, Jon: "make it catch every sale") The mailbox, watched as a whole. Before, a sale was counted from a
-- hook on TakeInboxMoney / AutoLootMailItem matched to the PLAYER_MONEY that followed: mail opened by another
-- addon, or many mails taken at once, was mostly missed (4 sales in 5, by TSM's record), and a cancelled auction's
-- mail could be counted twice. Now the inbox is read whenever it changes (MAIL_INBOX_UPDATE), and every time just
-- before a take: a seller's invoice with gold that leaves the inbox is a sale, an "Auction expired / canceled"
-- mail with its item that leaves it is a return, whoever took it, and each mail only once.
-------------------------------------------------------------------------------

-- a sale's gross from its invoice. (0.54.0) Seen in game: some commodity invoices gave the unit count where the
-- price was (81 Runecloth "sold for 81 copper" with a 21s cut). The cut is 5% or 15% of the price, so a price under
-- three times the cut is wrong: then the price is worked out from the gold in the mail (price - cut + deposit back).
function S.Gross(buyout, bid, cut, deposit, money, count)
	local g = tonumber(buyout) or tonumber(bid)
	cut = tonumber(cut) or 0
	if (not g or g <= 0 or (cut > 0 and g < cut * 3) or (count and g == count and cut > g)) and (tonumber(money) or 0) > 0 then
		g = money + cut - (tonumber(deposit) or 0)
		if cut > 0 and g < cut * 3 then g = money + cut end
	end
	return g or 0
end

-- what the inbox holds that counts: key -> { n = how many such mails, d = what one is }
function S.Snap()
	local out = {}
	if not (GetInboxNumItems and GetInboxHeaderInfo) then return out end
	local pats = Patterns()
	for i = 1, (GetInboxNumItems()) or 0 do
		local _, _, sender, subject, money, _, _, itemCount = GetInboxHeaderInfo(i)
		if type(subject) == "string" and not CB.Secret(subject) and not CB.Secret(money) then
			local key, d
			local kind, itemName, buyer, bid, buyout, deposit, consignment, _, _, _, count
			if GetInboxInvoiceInfo then kind, itemName, buyer, bid, buyout, deposit, consignment, _, _, _, count = GetInboxInvoiceInfo(i) end
			if kind == "seller" and (money or 0) > 0 and plain(itemName, buyout, consignment, count) then
				key = "sale|" .. subject .. "|" .. money
				d = { sale = true, name = itemName, n = tonumber(count) or 1, gross = S.Gross(buyout, bid, consignment, deposit, money, tonumber(count)),
					cut = consignment or 0 }
			elseif not kind and (itemCount or 0) > 0 then
				local low = subject:lower()
				for _, pat in ipairs(pats) do
					local what = low:match(pat)
					if what then
						local name, n = what:match("^(.-)%s*%((%d+)%)$")
						name, n = name or what, tonumber(n) or 1
						local id
						for nm, x in pairs(DB().names) do if nm:lower() == name then id = x end end
						if not id and GetInboxItem then
							local it = select(2, GetInboxItem(i, 1))
							if it and CB.ItemName(it) then id = it; DB().names[CB.ItemName(it)] = it end
						end
						if id then key = "back|" .. subject .. "|" .. (itemCount or 0); d = { back = true, id = id, n = n, cancel = pat == pats.cancel } end
						break
					end
				end
			end
			if key then
				local e = out[key]
				if e then e.n = e.n + 1 else out[key] = { n = 1, d = d } end
			end
		end
	end
	return out
end

-- an "Auction expired / canceled" mail taken
function S.Returned(id, n, cancel)
	if not S.Known(id) then return end
	if cancel then
		-- a cancel is counted when made (the CancelAuction hook): its mail is that one, not another
		for _, e in ipairs(DB().returned) do
			if e.mail and e.cancel and e.id == id then e.mail = nil; return end
		end
	end
	local posted = S.PostedUnits(id, 0)
	local deposits = 0
	for _, p in ipairs(DB().posted) do if p.id == id then deposits = deposits + (p.deposit or 0) end end
	local lost = posted > 0 and math.floor(deposits / posted * n + 0.5) or 0
	table.insert(DB().returned, { t = time(), id = id, n = n, lost = lost, ch = CB.CharKey(), cancel = cancel or nil })
	CB.Fire("CB_SALES", id, cancel and "a cancellation" or "an expired auction")
	if CB.Log then CB.Log(cancel and "cancel" or "expired", "%d %s came back by mail (%s)", n, CB.ItemLabel(id), cancel and "cancelled" or "expired") end
end

-- the inbox now against the last look: what left it was taken
function S.MailChanged()
	if not CB.db then S.snap = nil return end
	local now = S.Snap()
	local was = S.snap
	S.snap = now
	if not was then return end
	-- (the list emptied all at once with no take of ours seen: the game refilling it, not mail taken)
	local wasN = 0
	for _, e in pairs(was) do wasN = wasN + e.n end
	if next(now) == nil and wasN > 1 and (GetInboxNumItems and (GetInboxNumItems() or 0) == 0) and GetTime() - (S.tookAt or -100) > 5 then
		S.snap = was
		return
	end
	for key, e in pairs(was) do
		local gone = e.n - (now[key] and now[key].n or 0)
		for _ = 1, gone do
			local d = e.d
			if d.sale then S.Record(d.name, d.n, d.gross, d.cut)
			elseif d.back then S.Returned(d.id, d.n, d.cancel) end
		end
	end
end
CB.On("MAIL_SHOW", function() S.mailOpen = true; S.snap = nil; CB.After(0, S.MailChanged, true) end, true)
CB.On("MAIL_INBOX_UPDATE", function() S.taking = nil; S.MailChanged() end, true)
CB.On("MAIL_CLOSED", function() S.mailOpen = false; S.taking = nil; S.MailChanged(); S.snap = nil end)

-- (0.56.0, Jon: "queue collecting from the mailbox as an auto scroll action, so I don't have to close my windows")
-- At the mailbox the next-step key and the scroll wheel take the next auction house mail: a sale's gold, a returned
-- or cancelled auction, something won. One mail per press, and none while the last one is still on its way. Mail
-- from players and mail with a charge (COD) is left alone.
S.TAKE_GAP = 0.5
function S.NextMail()
	if not (GetInboxNumItems and GetInboxHeaderInfo) then return nil end
	local pats = Patterns()
	for i = 1, (GetInboxNumItems()) or 0 do
		local _, _, _, subject, money, cod, _, itemCount = GetInboxHeaderInfo(i)
		if (cod or 0) <= 0 and ((money or 0) > 0 or (itemCount or 0) > 0) and type(subject) == "string" and not CB.Secret(subject) then
			local kind = GetInboxInvoiceInfo and GetInboxInvoiceInfo(i)
			local ah = kind == "seller" or kind == "buyer" or kind == "seller_temp_invoice"
			if not ah then
				local low = subject:lower()
				for _, pat in ipairs(pats) do if low:match(pat) then ah = true break end end
			end
			if ah and not (kind == "seller_temp_invoice" and (money or 0) <= 0) then return i, subject end
		end
	end
	return nil
end
function S.TakeNextMail()
	if not S.mailOpen then return false end
	if S.taking and GetTime() - S.taking < 3 then Print("the last mail is still on its way; press again in a moment.") return false end
	local i, subject = S.NextMail()
	if not i then Print("nothing left to collect from the mailbox.") return false end
	S.taking = GetTime()
	AutoLootMailItem(i)
	if CB.Log then CB.Log("info", "collecting from the mailbox: %s", subject) end
	return true
end
CB.Command("collect", function() S.TakeNextMail() end, "collect - take the next auction house mail (at the mailbox)")
-- a take of ours or any addon's: look at the inbox once more first, so the mail being taken is in the last look
local function BeforeTake()
	if not CB.db then return end
	S.tookAt = GetTime()
	if S.snap then
		-- what the last look lacked is added (it came since); what left it already is counted first
		S.MailChanged()
	else
		S.snap = S.Snap()
	end
end
if hooksecurefunc then
	for _, fn in ipairs({ "TakeInboxMoney", "TakeInboxItem", "AutoLootMailItem" }) do
		if type(_G[fn]) == "function" then hooksecurefunc(fn, function() BeforeTake() end) end -- (pause-exempt: a record, Core.lua "Pause")
	end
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
	local function Hook(name, kind, confirm) hooksecurefunc(C_AuctionHouse, name, function(...) OnPost(kind, confirm, ...) end) end -- (pause-exempt: a record, Core.lua "Pause")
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
end, true) -- (a record: it runs while paused)
CB.On("AUCTION_HOUSE_POST_ERROR", function() table.remove(S.posting, 1) end, true)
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

-- profit from sales since `since`, paid out or not: after the cut, the mats' cost and lost deposits; and how many units sold with
-- no known cost (left out of the profit)
function S.ProfitSince(since)
	local p, unknown = 0, 0
	local db = DB()
	S.EachSale(since, function(e)
		local left = S.Profit(e)
		if left then p = p + left else unknown = unknown + (e.unknown or e.n) end
	end)
	for _, e in ipairs(db.returned) do if (e.t or 0) >= since then p = p - (e.lost or 0) end end
	return p, unknown
end

-- crafted goods this character still holds (bags, bank, mail, up for sale): units, worth at today's price (the
-- reading, else the usual price, else what they cost), and what they cost. A good: an item no known recipe takes as a reagent.
-- (0.81.2, Jon) Units sold whose gold is still in the mail are left out (their lots stay until the mail is taken) and
-- returned as the fifth value; withSold = true counts them in, as the stock value limit does.
function S.Unsold(withSold)
	local part = {}
	if CB.Recipes and CB.Recipes.Each then
		CB.Recipes.Each(function(_, rec) for _, r in ipairs(rec.reagents or {}) do if r.id then part[r.id] = true end end end)
	end
	local me = CB.CharKey()
	local units, worth, cost, unpriced, sold = 0, 0, 0, 0, 0
	for id, list in pairs(CB.db.ledger and CB.db.ledger.lots or {}) do
		if not part[id] then
			local n, c = 0, 0
			local gone = withSold and 0 or S.WaitingUnits(id) -- (the oldest lots: the ones the sale will take)
			for _, lot in ipairs(list) do
				if lot.ch == me and type(lot.s) == "string" and (lot.s:find("^craft") or lot.s:find("^made") or lot.s == "added") then
					local out = math.min(gone, lot.q or 0)
					gone, sold = gone - out, sold + out
					n = n + (lot.q or 0) - out; c = c + (lot.c or 0) * ((lot.q or 0) - out)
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
	return units, worth, cost, unpriced, sold
end

-------------------------------------------------------------------------------
-- (0.54.0, Jon) Repairs: sales saved with the unit count as their price, and crafted goods the ledger still holds
-- that are gone (sold or moved while Crafting Buddy did not see it)
-------------------------------------------------------------------------------

-- a sale whose price is under three times its cut was saved wrong (S.Gross): its price is worked out from the cut
function S.FixGross()
	local n = 0
	for _, e in ipairs(DB().sold) do
		local cut = tonumber(e.cut) or 0
		if cut > 0 and (tonumber(e.gross) or 0) < cut * 3 then
			local pct = CB.House and CB.House.Cut and CB.House.Cut(e.house or "faction")
			local rate = (type(pct) == "number" and pct > 0 and pct < 100) and pct / 100 or (e.house == "neutral" and 0.15 or 0.05)
			e.gross = math.floor(cut / rate + 0.5)
			e.fixed = true
			n = n + 1
		end
	end
	if n > 0 and CB.Log then CB.Log("info", "%d sale(s) saved with the unit count as the price were corrected from their cut", n) end
	return n
end
CB.On("CB_LOADED", function() if CB.db then S.FixGross() end end)

-- (0.67.0) Setting the ledger right against what you hold. Three repairs, all from Crafting Buddy's own records,
-- none from a name or a price written in the code:
--   * S.SettleWaiting: a sale seen on the Auctions tab whose gold mail was never seen taken (another addon took it,
--     or Crafting Buddy was paused) is booked as a sale after S.MAIL_WAIT, at the price the tab showed. Until
--     0.67.0 such entries stayed "in the mail" for 31 days and counted as held, so the sold units' lots were never
--     taken off (Jon's Red Mageweave Bags: 16 lots, none held). The entry stays, marked booked, so the mail, if it
--     does come, is not counted a second time.
--   * S.Restore: crafted goods in your bags or bank with no lot get their lot back from the craft record (sales.made,
--     newest crafts first: the units in hand are the newest, first in first out). Only units the record shows this
--     character crafted; anything farmed or bought gets no lot.
--   * the correction below: crafted goods the ledger holds beyond bags + bank + mail + auctions + sold-and-waiting
--     are taken off, oldest first. Since 0.67.0 only when two reads of your auctions at least S.CONFIRM apart both
--     show the shortfall, with no post, cancel, craft, sale or return of the item between them: the list the game
--     hands over right after the house opens or right after a post can be short (Jon, 2026-12-21 and 2026-12-23:
--     5 Heavy Woolen Cloaks and 3 Dreamweave Vests up for sale, then 2 Black Mageweave Shoulders just posted, were
--     "taken off" from one such read).
S.MAIL_WAIT = 48 * 3600
S.CONFIRM = 60

local function CraftedUnits(list, me)
	local units = 0
	for _, lot in ipairs(list) do
		if lot.ch == me and type(lot.s) == "string" and (lot.s:find("^craft") or lot.s:find("^made") or lot.s == "added") then units = units + (lot.q or 0) end
	end
	return units
end

-- a sale booked here, not from a mail
local function Book(id, n, gross, cut, t, house)
	local cost, known, unknown = L.Take(id, n)
	local sale = { t = t or time(), id = id, n = n, gross = gross, cut = cut or 0, ch = CB.CharKey(), house = house, booked = true }
	sale.cost = cost
	if unknown > 0 then sale.unknown = unknown end
	table.insert(DB().sold, sale)
	return sale
end

function S.SettleWaiting()
	if not CB.db then return 0 end
	local n, now = 0, time()
	for k, e in pairs(DB().soldWaiting) do
		if not e.booked and now - (e.t or now) > S.MAIL_WAIT and S.Known(e.id) then
			if e.price then
				local net = CB.House.Net(e.price, e.house)
				Book(e.id, e.n or 1, e.price, e.price - net, e.t, e.house)
				if CB.Log then CB.Log("sale", "%d %s sold on %s: the mail was never seen taken; booked as a sale for %s after the cut", e.n or 1, CB.ItemLabel(e.id), date("%d %b", e.t), Money(net)) end
			else
				if CB.Log then CB.Log("info", "%d %s sold on %s: the mail was never seen taken and the tab gave no price; counted as gone", e.n or 1, CB.ItemLabel(e.id), date("%d %b", e.t)) end
			end
			e.booked = true
			n = n + (e.n or 1)
		end
	end
	if n > 0 then CB.Fire("CB_SALES", nil, "sales booked") end
	return n
end
-- A sale mail whose sale was already booked: those units are taken off the waiting list and not counted again. Returns
-- how many of the mail's units that is. (0.73.0) Only at the price it was booked at: before, any booked sale of as many
-- units swallowed the mail, so three crafted sales of 24 Dec 2026 showed up two days late. An entry the tab gave no
-- price for was never written down as a sale, so its mail is counted.
function S.TakeBooked(id, n, gross)
	return (Consume(InOrder(id, n, gross, true, true), n))
end

-- fresh: the list of your auctions was just read, so what is up, or sold with its mail to come, counts as held too
-- (0.79.2: a lot taken off by mistake comes back while the item is still up)
function S.Restore(fresh)
	if not CB.db then return 0 end
	local me, total = CB.CharKey(), 0
	local made = DB().made
	local seen = {}
	for i = #made, 1, -1 do
		local m = made[i]
		local id = m.id
		if id and m.ch == me and not seen[id] and R.IsCraftedGood(id) then
			seen[id] = true
			local have = CB.InBags(id) + (CB.Bank and CB.Bank.Count(id) or 0)
			if fresh then have = have + (CB.Stock and CB.Stock.OnAH(id) or 0) + S.WaitingUnits(id) end
			local missing = have - L.Units(id)
			-- (never more than the record says this character crafted, less the crafted lots still in hand)
			local crafted = 0
			for _, r in ipairs(made) do if r.id == id and r.ch == me then crafted = crafted + (r.n or 0) end end
			missing = math.min(missing, crafted - CraftedUnits(L.DB().lots[id] or {}, me))
			if missing > 0 then
				local lots = L.DB().lots
				lots[id] = lots[id] or {}
				local back, cost = 0, 0
				for j = i, 1, -1 do
					local r = made[j]
					if back >= missing then break end
					if r.id == id and r.ch == me and (r.n or 0) > 0 then
						local take = math.min(missing - back, r.n)
						local unit = r.cost and r.cost / r.n or nil
						local src = (CB.Recipes.Queued and r.recipe and CB.Recipes.Queued(r.recipe)) and "craft" or "made"
						table.insert(lots[id], { q = take, c = unit, s = src, t = r.t or time(), ch = me })
						back = back + take
						cost = cost + (unit or 0) * take
					end
				end
				if back > 0 then
					total = total + back
					if CB.Log then CB.Log("info", "the ledger had no lot for %d %s you hold: put back from the craft record at %s each", back, CB.ItemLabel(id), Money(cost / back)) end
					CB.Fire("CB_LEDGER", id)
				end
			end
		end
	end
	return total
end

-- the shortfalls seen at the last read, per item: { n, t }; cleared by any move of the item
S.short = {}
CB.On("CB_LEDGER", function(id) if id then S.short[id] = nil end end)
CB.On("CB_SALES", function(id) if id then S.short[id] = nil end end)

-- Run after each read of your auctions (the On AH count is right then), and only once the bank has been read at
-- least once. Returns the units taken off.
function S.Reconcile()
	if not CB.db then return 0 end
	local ch = CB.Char()
	if not (ch.bank and ch.bank.at) then return 0 end
	S.SettleWaiting()
	S.Restore(true)
	local me = CB.CharKey()
	local P, St = CB.Prices, CB.Stock
	local total, now = 0, time()
	local shortNow = {}
	for id, list in pairs(L.DB().lots or {}) do
		if R.IsCraftedGood(id) then
			local units = CraftedUnits(list, me)
			if units > 0 then
				local held = (P and P.Have(id) or CB.InBags(id)) + (St and St.OnAH and St.OnAH(id) or 0) + S.WaitingUnits(id)
				local extra = units - held
				if extra > 0 then
					local was = S.short[id]
					if was and now - was.t >= S.CONFIRM then
						local left = math.min(extra, was.n)
						local taken = left
						for _, lot in ipairs(list) do
							if left <= 0 then break end
							if lot.ch == me and type(lot.s) == "string" and (lot.s:find("^craft") or lot.s:find("^made") or lot.s == "added") then
								local take = math.min(left, lot.q or 0)
								lot.q = (lot.q or 0) - take
								left = left - take
							end
						end
						for i = #list, 1, -1 do if (list[i].q or 0) <= 0 then table.remove(list, i) end end
						total = total + taken
						if CB.Log then CB.Log("info", "the ledger had %d %s more than you hold (bags, bank, mail, auctions), on two reads: sold or moved without Crafting Buddy seeing it; taken off", taken, CB.ItemLabel(id)) end
						if extra > taken then shortNow[id] = { n = extra - taken, t = now } end
					else
						shortNow[id] = { n = was and math.min(was.n, extra) or extra, t = was and was.t or now }
					end
				end
			end
		end
	end
	S.short = shortNow
	if total > 0 then CB.Fire("CB_SALES", nil, "the ledger corrected") end
	return total
end
-- at login too: the repairs that need no read of your auctions (a /reload brings dropped lots back at once)
CB.On("CB_LOADED", function() CB.After(3, function() if CB.db then if S.Repair then S.Repair(S.FIX); S.RepairReturns(S.FIX_RETURNS) end; S.SettleWaiting(); S.Restore() end end, true) end)
