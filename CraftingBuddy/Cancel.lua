--[[
	Crafting Buddy  -  cancelling crafted goods that others have undercut (Jon, 2026-12-17, 0.22.0)

	Jon's rule: cancel an auction of yours when more than 2 units of other sellers stand in front of it (cheaper
	than yours), so it can go up again at the front. Built after Item Sniper's auto cancel, much simpler.

	* Which auctions: your active auctions (the list of your auctions; sold ones are left out) of items your
	  recipes make, with more than an hour left (one about to run out comes back by mail soon anyway, and its deposit
	  is lost either way).
	* The check: at the auction house, with the Selling window switched on, each such item's listings are read every
	  Cn.EVERY seconds (one request through the gate). Units of other sellers listed at or under your price are "ahead" (0.45.2, Jon: a tie counts, as
	  the auction house may show theirs first).
	  More than "Cancel when more than N are ahead" (2) makes the auction due.
	* The cancel: C_AuctionHouse.CancelAuction is restricted, so it goes only from a press: the Cancel button in the
	  Selling window, /cb cancel, the Cancel key, or (with "Auto cancel" ticked) the next-step key or scroll wheel
	  when nothing is to be posted. One auction a press. A verdict older than Cn.FRESH seconds is read again first.
	  The units come back by mail; the deposit is lost (the auction house returns it only with a sale).
	* (0.81.0, Jon) Aggressive mode (the tick box in the Selling window): instead of the rule above, an auction is due as
	  soon as yours are not the lowest (one unit of somebody else under it or at its price is enough, however little time
	  it has left), but only while the price it would go up again at makes any profit (0.82.0, Jon; the Selling minimum
	  before): more after the cut than it cost, and than a vendor pays (Cn.InWindow). Under that it is left up, and a.keep says why.
	* (0.72.0, Jon) Item Sniper's auto cancel can look after the crafted goods too, by this file's rule. While it does
	  (Cn.Covered) nothing is read, due or cancelled here, so the two never cancel the same auction. What it asks of
	  Crafting Buddy is under "For Item Sniper" at the end; the answers are the same while this addon is idle.
]]

local CB = _G.CraftingBuddy
local P, R, G, UI = CB.Prices, CB.Recipes, CB.Gate, CB.UI
local Print, Money = CB.Print, CB.Money

local Cn = { own = {}, readAt = {}, due = {}, sent = {} }
CB.Cancel = Cn

Cn.EVERY = 60     -- seconds between reads of one item's listings
Cn.FRESH = 120    -- a verdict this young may be acted on
Cn.LEFT = 3600    -- an auction with less time left than this is left to run out
Cn.TIMEOUT = 6

CB.AddOption({ key = "cancelAhead", kind = "number", label = "Cancel when more than N are ahead", default = 2, min = 0, max = 100, width = 40,
	help = "An auction of yours is due to be cancelled when more than this many units of other sellers are listed at or under its price (the same price counts: theirs may be shown first), together with your own auctions of it priced under it. 2: three or more in front of it. The Cancel button in the Selling window cancels one per press; the deposit is lost." })
CB.AddOption({ key = "cancelAggressive", kind = "check", label = "Aggressive mode: cancel whenever yours are not the lowest", default = false,
	help = "Also the Aggressive mode tick box in the Selling window. Ticked: an auction of yours is due to be cancelled as soon as somebody else lists the item for the same or less, as long as the lowest price still brings any profit at all: more after the cut than it cost (the deposits included), and more than a vendor pays. Your minimum profit does not matter here. At a loss it stays up. It takes the place of the number above. Likely baits are ignored. Each cancel loses that auction's deposit.",
	onChange = function() Cn.Restart() end })
function Cn.Aggressive() return CB.S().cancelAggressive and true or false end
-- more units than this ahead of an auction make it due
function Cn.Limit() return Cn.Aggressive() and 0 or tonumber(CB.S().cancelAhead) or 2 end
-- the rule has changed: every verdict is dropped and the listings are read anew
function Cn.Restart()
	Cn.due, Cn.readAt = {}, {}
	for _, a in ipairs(Cn.own) do a.ahead, a.judged, a.keep = nil, nil, nil end
	Cn.Redraw()
end

-- (0.81.0) does a price still make a profit on an item, however small? true, or false and why not. An item being liquidated has no minimum.
function Cn.InWindow(id, price)
	if CB.S().postLiquidate or CB.Post.LiqDB()[id] then return true end
	local net = CB.House.Net(price)
	local vendor = CB.Post.VendorPrice(id)
	if vendor and net <= vendor then return false, ("at %s it would bring no more than a vendor pays"):format(Money(price)) end
	local cost = CB.Ledger.GetCost(id)
	if not cost then
		local m = R.Makers()[id] -- (not known: what crafting it costs and brings today)
		local p = m and P.Profit(m.rec)
		if p and p.value and p.cost and p.value > p.cost then return true end
		return false, "what it cost is not known, and crafting it makes no profit now"
	end
	cost = cost + CB.Sales.ListingCost(id)
	if net > cost then return true end
	return false, ("at %s it would bring %s after the cut, no more than the %s it cost"):format(Money(price), Money(math.floor(net)), Money(cost))
end

-- Aggressive mode's verdict: is auction a due? low: the lowest price of others (baits left out). false, and why it is
-- left up when somebody is ahead of it.
local function AggressiveDue(a, low)
	if not low or low > a.unit then return false end
	for _, b in ipairs(Cn.own) do
		if b.id == a.id and b.unit < low and not Cn.sent[b.auctionID] then return false, "another of yours is the lowest" end
	end
	local ok, why = Cn.InWindow(a.id, math.max(1, low - 1))
	if ok then return true end
	return false, why
end

-- (0.72.0) Item Sniper's auto cancel is on, live and running at this auction house, crafted goods included
function Cn.Covered()
	local IS = CB.ItemSniper()
	local AC = IS and IS.AutoCancel
	return (AC and AC.coversCrafted and AC.coversCrafted()) and true or false
end

-- the items a recipe of yours makes
local function Made()
	local out = {}
	R.Each(function(_, rec) if rec.out then out[rec.out] = true end end)
	return out
end

CB.On("OWNED_AUCTIONS_UPDATED", function()
	if CB.paused then return end
	if not (CB.db and C_AuctionHouse and C_AuctionHouse.GetNumOwnedAuctions) then return end
	local sold = Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
	local made = Made()
	local own = {}
	for i = 1, C_AuctionHouse.GetNumOwnedAuctions() or 0 do
		local a = C_AuctionHouse.GetOwnedAuctionInfo(i)
		local id = a and a.itemKey and a.itemKey.itemID
		local unit = a and a.buyoutAmount
		if id and not CB.Secret(id) and made[id] and a.status ~= sold and unit and not CB.Secret(unit) then
			own[#own + 1] = { auctionID = a.auctionID, id = id, unit = unit, qty = a.quantity or 1, key = a.itemKey,
				secs = tonumber(a.timeLeftSeconds) }
		end
	end
	-- (0.45.4) keep each auction's last verdict across the refresh of the list (it was lost at every refresh)
	local before = {}
	for _, a in ipairs(Cn.own or {}) do before[a.auctionID] = a end
	for _, a in ipairs(own) do
		local b = before[a.auctionID]
		if b then a.ahead, a.judged, a.keep = b.ahead, b.judged, b.keep end
	end
	Cn.own = own
	-- (an auction no longer on the list: sold, cancelled or run out; nothing is due for it any more)
	local live = {}
	for _, a in ipairs(own) do live[a.auctionID] = true end
	for aid in pairs(Cn.due) do if not live[aid] then Cn.due[aid] = nil end end
	for aid in pairs(Cn.sent) do if not live[aid] then Cn.sent[aid] = nil end end
	Cn.Redraw()
end)

-- the verdict on the auctions of one item, from the rows just read
-- held: rows the client had at hand, not just read
function Cn.Judge(id, rows, commodity, held)
	local aggressive, limit = Cn.Aggressive(), Cn.Limit()
	local now = time()
	-- (0.65.0) likely baits do not count as ahead: the next post would not go under them either, so cancelling for
	-- them lost the deposit and put the item back at the same price, round after round
	local v = CB.Floor and CB.Floor.Note(id, rows, commodity, held)
	local line = v and v.bait and v.line or 0
	for _, a in ipairs(Cn.own) do
		if a.id == id then
			local ahead, low = 0, nil
			for _, r in ipairs(rows) do
				local p = r.unitPrice or r.buyoutAmount
				if p and not CB.Secret(p) and p <= a.unit and p >= line then -- (0.45.2, Jon: the same price counts as ahead)
					local theirs = (r.quantity or 1) - (commodity and (r.numOwnerItems or 0) or (r.containsOwnerItem and (r.quantity or 1) or 0))
					ahead = ahead + math.max(0, theirs)
					if theirs > 0 and (not low or p < low) then low = p end
				end
			end
			-- (0.61.0, Jon: "include my own in the undercut") your own auctions of it priced under this one count too
			-- (at the same price they do not: two of yours at one price would cancel each other)
			for _, b in ipairs(Cn.own) do
				if b ~= a and b.id == id and b.unit < a.unit then ahead = ahead + (b.qty or 1) end
			end
			if CB.Log and (a.ahead ~= ahead or not a.judged) then
				CB.Log("cancel", "checked %s at %s: %d ahead of it (others' at or under it, yours under it; %d rows read)", CB.ItemLabel(id), Money(a.unit), ahead, #rows)
			end
			a.ahead, a.judged, a.keep = ahead, now, nil
			local due
			if aggressive then
				-- (too few listed to tell a bait: the next post goes by the usual price, as in Post.lua)
				if low and v and v.thin then low = math.max(low, math.floor(CB.History.Usual(id) or low)) end
				due, a.keep = AggressiveDue(a, low)
			else due = ahead > limit and (a.secs == nil or a.secs > Cn.LEFT) end
			if due and not CB.Post.IsRemoved(id) then
				Cn.due[a.auctionID] = { a = a, ahead = ahead, at = now }
			else
				Cn.due[a.auctionID] = nil
			end
		end
	end
	Cn.Redraw()
end

-- read one item's listings (a request through the gate)
local function IsCommodity(id) return CB.Order and CB.Order.IsCommodity and CB.Order.IsCommodity(id) end
function Cn.Read(id, press)
	local why = G.Busy({ press = press, buy = true })
	if why then Cn.waiting = why return false end
	Cn.waiting = nil
	local commodity = IsCommodity(id)
	-- (0.45.4) gear: the auction's own item key (item level and suffix), the one the game filed it under. A key built
	-- from the item's ID may not match it; seen in game (0.45.3): a Dreamweave Circlet with 13 others at its price
	-- was never counted as having any ahead [game; the key is the likeliest cause, unconfirmed]
	local key
	if not commodity then for _, a in ipairs(Cn.own) do if a.id == id and type(a.key) == "table" then key = a.key break end end end
	key = key or (CB.Reader and CB.Reader.Key(id)) or C_AuctionHouse.MakeItemKey(id)
	-- (0.45.5, Jon) seen in game: while the game's Auctions tab showed the Circlet's listings, Cancel's own search of
	-- the same key emptied that list (its first answer has no rows) and a tooltip on it raised a Lua error in
	-- Blizzard_AuctionHouseUtil.lua:53. So while the game's window shows an item's listings and the client holds the
	-- rows of this key, they are read as they are, with no search sent.
	if not press and Cn.WindowShowsListings() and C_AuctionHouse.HasSearchResults and C_AuctionHouse.HasSearchResults(key) then
		local rows = {}
		if commodity then
			for i = 1, C_AuctionHouse.GetNumCommoditySearchResults(id) or 0 do rows[#rows + 1] = C_AuctionHouse.GetCommoditySearchResultInfo(id, i) end
		else
			for i = 1, C_AuctionHouse.GetNumItemSearchResults(key) or 0 do rows[#rows + 1] = C_AuctionHouse.GetItemSearchResultInfo(key, i) end
		end
		Cn.readAt[id] = time()
		if #rows > 0 then Cn.Judge(id, rows, commodity, true) end
		return true
	end
	local sorts = { { sortOrder = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0, reverseSort = false } }
	Cn.reading = { id = id, key = key, commodity = commodity, at = GetTime() }
	if not G.Send(function() C_AuctionHouse.SendSearchQuery(key, sorts, false) end) then Cn.reading = nil return false end
	return true
end
-- the game's auction house window shows an item's listings now (its Auctions tab, or the Buy tab on one item)
function Cn.WindowShowsListings()
	local f = _G.AuctionHouseFrame
	if not (f and f.IsShown and f:IsShown()) then return false end
	for _, k in ipairs({ "AuctionsFrame", "ItemBuyFrame", "CommoditiesBuyFrame" }) do
		local sub = f[k]
		if type(sub) == "table" and sub.IsShown and sub:IsShown() then return true end
	end
	return false
end
local function OnRows(itemID, isItemKey)
	local rd = Cn.reading
	if not rd then return end
	if isItemKey then if not (type(itemID) == "table" and itemID.itemID == rd.id) then return end
	elseif itemID ~= nil and itemID ~= rd.id then return end
	if isItemKey == rd.commodity then return end
	local rows = {}
	if rd.commodity then
		local n = C_AuctionHouse.GetNumCommoditySearchResults(rd.id) or 0
		if n == 0 and itemID ~= nil then return end -- (UPDATED can come while the rows are still empty: wait for RECEIVED)
		for i = 1, n do rows[#rows + 1] = C_AuctionHouse.GetCommoditySearchResultInfo(rd.id, i) end
	else
		-- (0.45.4) gear that does not stack is answered with no rows first; they follow with ITEM_SEARCH_RESULTS_ADDED
		-- [sim, from Item Sniper's fake client]. Judging the empty first answer counted nobody ahead, ever.
		local n = C_AuctionHouse.GetNumItemSearchResults(rd.key) or 0
		if n == 0 and GetTime() - rd.at < Cn.TIMEOUT - 1 then return end
		for i = 1, n do rows[#rows + 1] = C_AuctionHouse.GetItemSearchResultInfo(rd.key, i) end
	end
	Cn.reading = nil
	Cn.readAt[rd.id] = time()
	Cn.Judge(rd.id, rows, rd.commodity)
end
CB.On("COMMODITY_SEARCH_RESULTS_RECEIVED", function() if CB.paused then return end OnRows(nil) end)
CB.On("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID) if CB.paused then return end OnRows(itemID) end)
CB.On("ITEM_SEARCH_RESULTS_UPDATED", function(key) if CB.paused then return end OnRows(key, true) end)
CB.On("ITEM_SEARCH_RESULTS_ADDED", function(key) if CB.paused then return end OnRows(key, true) end)
CB.On("AUCTION_HOUSE_CLOSED", function() Cn.reading = nil end)

-- the next item whose listings are older than `age` seconds
function Cn.NextToRead(age)
	local now = time()
	for _, a in ipairs(Cn.own) do
		if now - (Cn.readAt[a.id] or 0) > age then return a.id end
	end
end

-- (0.70.0) an item was taken off the Selling window or put back: what was due for it is dropped, and it is read anew
function Cn.Forget(id)
	for aid, d in pairs(Cn.due) do if d.a.id == id then Cn.due[aid] = nil end end
	Cn.readAt[id] = nil
end

-- the next auction due, with a fresh verdict, not cancelled already
function Cn.Next()
	if Cn.Covered() then return nil end
	local best
	for aid, d in pairs(Cn.due) do
		if not Cn.sent[aid] and time() - d.at <= Cn.FRESH and (not best or d.ahead > best.ahead) then best = d end
	end
	return best
end
function Cn.Count()
	if Cn.Covered() then return 0 end
	local n = 0
	for aid in pairs(Cn.due) do if not Cn.sent[aid] then n = n + 1 end end
	return n
end

-- a press: one cancel (or, when what is due needs a fresh look, one read)
function Cn.Press()
	if not G.open then Print("open the auction house to cancel.") return false end
	if Cn.Covered() then Print("%s", Cn.COVERED) return false end
	local d = Cn.Next()
	if not d then
		for aid, x in pairs(Cn.due) do
			if not Cn.sent[aid] then
				if Cn.reading then Print("still reading the listings; press again in a moment.") return false end
				local sent = Cn.Read(x.a.id, true)
				Print(sent and ("checking %s again before cancelling; press again in a moment."):format(CB.ItemLabel(x.a.id)) or ("waiting: %s."):format(G.Why(Cn.waiting)))
				return false
			end
		end
		if Cn.Aggressive() then Print("nothing to cancel: yours are the lowest, or at the lowest price they would make no profit.")
		else Print("nothing to cancel: no auction of yours has more than %d ahead of it.", Cn.Limit()) end
		return false
	end
	local why = G.Busy({ press = true })
	if why then Print("not now: %s. Press again in a moment.", G.Why(why)) return false end
	local a = d.a
	if C_AuctionHouse.CanCancelAuction and not C_AuctionHouse.CanCancelAuction(a.auctionID) then
		Print("%s cannot be cancelled now (sold, run out or has a bid).", CB.ItemLabel(a.id))
		Cn.due[a.auctionID] = nil
		if CB.Stock then CB.Stock.wantOwned = true end
		Cn.Redraw()
		return false
	end
	Cn.sent[a.auctionID] = GetTime()
	G.Send(function() C_AuctionHouse.CancelAuction(a.auctionID) end)
	-- (the units come back by mail: counted as on their way, as a purchase is)
	local ch = CB.Char()
	ch.inMail = ch.inMail or {}
	local m = ch.inMail[a.id] or { n = 0 }
	m.n, m.t = (m.n or 0) + a.qty, time()
	ch.inMail[a.id] = m
	Print("cancelling %d %s at %s: %d units are ahead of it. It comes back by mail; the deposit is lost.", a.qty, CB.ItemLabel(a.id), Money(a.unit), d.ahead)
	if CB.Log then CB.Log("cancel", "cancelled %d %s at %s: %d units ahead of it", a.qty, CB.ItemLabel(a.id), Money(a.unit), d.ahead) end
	CB.After(1, function() if CB.Stock then CB.Stock.wantOwned = true end end)
	Cn.Redraw()
	return true
end
function CraftingBuddy_CancelPressed(keystate)
	if keystate == "up" then return end
	if CB.paused then return end -- (0.16.0) paused: see Core.lua, "Pause"
	if not CB.Awake() then return end -- (0.49.0, S20) asleep: the key does nothing, quietly
	CB.Ask()
	Cn.Press()
end
BINDING_NAME_CRAFTINGBUDDY_CANCEL = "Crafting Buddy: cancel the next undercut auction"
CB.Command("cancel", function() Cn.Press() end, "cancel - cancel the next auction of yours that others are ahead of")

-- keep the verdicts fresh while the Selling window's rules are on, at the auction house
CB.Every(1, function()
	if CB.paused then return end
	if not (G.open and CB.Post and CB.Post.On()) then return end
	if Cn.Covered() then return end
	if Cn.reading then
		if GetTime() - Cn.reading.at > Cn.TIMEOUT then Cn.reading = nil end
		return
	end
	if CB.Post.pending or (CB.Order.WantsGate and CB.Order.WantsGate()) or CB.Order.reading then return end
	local id = Cn.NextToRead(Cn.EVERY)
	if id then Cn.Read(id) end
end)

-- the Selling window shows what is due (Post.lua draws the button)
Cn.COVERED = "Item Sniper's auto cancel looks after your crafted auctions now (untick Crafted in its My auctions window to cancel them here)."
function Cn.Text()
	if G.open and Cn.Covered() then return Cn.COVERED end
	local n = Cn.Count()
	if n == 0 then return "" end
	local d = Cn.Next()
	local lead = d and ("%s (%d ahead)"):format(CB.ItemLabel(d.a.id), d.ahead) or "a fresh look first"
	return ("|cffff8800%d auction(s) to cancel|r, next: %s."):format(n, lead)
end
Cn.Redraw = function() if CB.Post and CB.Post.Redraw then CB.Post.Redraw() end end

-------------------------------------------------------------------------------
-- For Item Sniper (0.72.0): what its auto cancel and auto post ask about a crafted good. Nothing is sent.
-------------------------------------------------------------------------------

-- What the rule needs to know of an item; nil when no recipe of this character makes it (it is not ours to cancel):
--   limit    more units than this ahead of an auction make it due ("Cancel when more than N are ahead"; aggressive: 0)
--   aggressive  (0.81.0) Aggressive mode: due only while CB.InProfitWindow(id, the price it would go up at) too
--   removed  taken off the Selling window with its X: never cancelled
--   lots     units the ledger has as crafted to sell: what can be put up again
--   cost     what a unit cost, the deposits expected to be lost included; nil when not known
--   usual    the usual lowest price; nil with too little history
function CB.CancelInfo(id)
	if not (CB.db and id and Made()[id]) then return nil end
	local cost = CB.Ledger.GetCost(id)
	return { limit = Cn.Limit(), aggressive = Cn.Aggressive(), removed = CB.Post.IsRemoved(id), lots = CB.Ledger.Crafted(id, nil, true),
		cost = cost and cost + CB.Sales.ListingCost(id) or nil, usual = CB.History.Usual(id) }
end

-- (0.81.0) Aggressive mode: does this price still make a profit on the item? true, or false and why not.
function CB.InProfitWindow(id, price)
	if not CB.db then return false, "not loaded yet" end
	return Cn.InWindow(id, price)
end

-- Goods under what they cost go up only while crafting them pays at today's prices (Post.lua, 0.44.0): does it?
function CB.CraftPays(id)
	local m = CB.db and R.Makers()[id]
	return (m and CB.Stock.Pays(m.rec)) and true or false
end

-- An item's listings, read by Item Sniper: the verdict of Floor.lua (a bait or a new floor). rows as the client gives them.
function CB.JudgeListings(id, rows, commodity) return CB.Floor.Note(id, rows, commodity) end

-- Is this lowest price, far under the usual one, the market's new floor by the last verdict?
function CB.IsNewFloor(id, low)
	return (CB.db and low and CB.Floor.Price(id, low) == low) and true or false
end
