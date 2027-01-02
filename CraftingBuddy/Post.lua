--[[
	Crafting Buddy  -  posting crafted goods (Jon, 2026-12-17): a Post button and key, one post per press, with a
	minimum over what the goods cost.

	* The lines: every output of this character's recipes that is in the bags. Each line's cost is the ledger's
	  first-in-first-out cost of the units (Ledger.GetCost).
	* The price: one copper under the lowest listing, read fresh (a reading under a minute old; else the Selling
	  window reads that one item through the gate first, like the shopping order). Nothing listed: the usual price
	  (History.Usual), else TSM's DBMarket.
	* (0.59.0, 0.65.0, Jon) a lowest listing far under the usual price: Floor.lua reads the item's listings and says
	  whether it is a bait (one or two pieces, or 100 or so of what stacks: skipped, posted under the next real
	  listing) or the new floor (more than that: undercut like any price).
	* (0.65.0, Jon) goods under what they cost for "Flag goods under cost after" days are marked red, for you to look
	  at and tick Liquidate; nothing is sold at a loss by itself.
	* (0.41.0, Jon: decide on today's prices, what you paid is for the reports) The floor: more than a vendor pays,
	  after the house's cut. What the goods cost you (first in, first out) does not hold them back: under it they
	  are posted all the same, marked "under what you paid", and the Profit columns show the loss. The minimum
	  profit settings decide what gets crafted (Stock.Pays, at today's prices), not what made goods sell for.
	* Liquidate: posts at any price, the lowest listing less "Liquidate: cut %" (nothing listed: the usual price less
	  it). No floor. If the game asks to confirm a low price, liquidation confirms; otherwise the post is dropped.
	* A press (the Post button or the key under Key Bindings > AddOns): one PostCommodity of all the units in the
	  bags (or one PostItem of one piece of gear) of the first line that may be posted, through the gate, inside the
	  press [restricted, doc]. Nothing is read inside a press except to start a read ("press again").
]]

local CB = _G.CraftingBuddy
local P, R, L, G, UI, Hs = CB.Prices, CB.Recipes, CB.Ledger, CB.Gate, CB.UI, CB.House
local Print, Money = CB.Print, CB.Money

local Po = { lines = {}, readAt = {} }
CB.Post = Po

Po.FRESH = 60      -- a reading this young is good for a price
Po.TIMEOUT = 6

CB.AddOption({ header = "Selling" })
CB.AddOption({ key = "sellOn", kind = "check", label = "Selling window (post crafted items)", default = false,
	help = "Off to start with. Ticked: the Selling button on the main window, /cb post and the Post key post what you crafted, under the rules below. Unticked: none of it does anything.",
	onChange = function() Po.Apply() end })
CB.AddOption({ key = "postMinPct", kind = "number", label = "Minimum profit %", default = 20, min = 0, max = 1000, width = 50,
	help = "Crafts and restocks an item only when what it sells for after the house's cut is at least this much over what its materials cost at today's prices. 20: at least 20% over. 0: no minimum by percent. Goods already made are posted at the market price whatever they cost you, as long as that beats a vendor." })
CB.AddOption({ key = "postMinGold", kind = "money", label = "Minimum profit (gold)", default = nil, width = 80,
	help = "Crafts and restocks an item only when it brings at least this much over its materials at today's prices, per item (such as 1g50s), after the cut. Empty: no minimum in gold. With both set, both must be met." })
CB.AddOption({ key = "postAboveCost", kind = "check", label = "Craft at anything above cost", default = false,
	help = "Ticked: crafts and restocks whenever an item brings more after the cut than its materials cost at today's prices, whatever the minimum profit says." })
CB.AddOption({ key = "postLiquidate", kind = "check", label = "Liquidate: post at any price", default = false,
	help = "Ticked: posts everything at any price, the lowest listing less the cut below, to sell fast. No minimum, no cost needed. Untick it when you are done." })
CB.AddOption({ key = "postLiqPct", kind = "number", label = "Liquidate: cut % under the lowest", default = 0, min = 0, max = 90, width = 50,
	help = "While liquidating: how far under the lowest listing to post, in percent. 0 (to start with): a copper under the lowest. 10: 10% under it." })
CB.AddOption({ key = "postFlagDays", kind = "number", label = "Flag goods under cost after (days)", default = 2, min = 0, max = 30, width = 40,
	help = "Goods in your bags that would sell for less than they cost you, for this many days, are marked red in the Selling window, so that you can check them and tick Liquidate. Nothing is sold by itself. 0: never marked." })
CB.AddOption({ key = "postHours", kind = "number", label = "Auction length (hours: 2, 8 or 24)", default = 2, min = 2, max = 24, width = 40,
	help = "How long each auction runs: 2 (the shortest, to start with), 8 or 24 hours; other numbers take the nearest. The deposit is larger for longer auctions. The Selling window's 2h / 8h / 24h buttons set it too." })

-- the duration index the game wants: 1, 2, 3 = 2, 8, 24 hours
function Po.Duration()
	local h = tonumber(CB.S().postHours) or 2
	if h <= 5 then return 1 elseif h <= 16 then return 2 end
	return 3
end

-- the lowest price after a fresh read: price, fresh (true when read within FRESH), listed (false: nothing listed)
function Po.Lowest(id)
	local r = P.Reading(id)
	local at = Po.readAt[id]
	local now = time()
	if r and r.low and now - (r.t or 0) <= Po.FRESH then return r.low, true, true end
	if at and now - at <= Po.FRESH then
		-- (read, and no row came back: nothing listed, or the reading says so)
		return nil, true, false
	end
	return r and r.low, false, nil
end

-- the price with nothing to undercut: the usual lowest of the last days, else TSM's market value
-- (0.36.0) the price you set for an item nobody lists (the "Nothing listed" box) comes first
function Po.SetPrices()
	CB.db.setPrices = type(CB.db.setPrices) == "table" and CB.db.setPrices or {}
	return CB.db.setPrices
end
local function Fallback(id)
	local own = CB.db and Po.SetPrices()[id]
	if own then return own end
	return (CB.History and CB.History.Usual(id)) or CB.TSM("DBMarket", id)
end

-- the price at which net after the cut reaches `net`
local function Gross(net) return math.ceil(net / (1 - Hs.Cut() / 100)) end

-- the lowest price of your own auctions of an item still up (from the list of your auctions, and your posts since)
Po.own = {}
function Po.OwnLowest(id)
	local o = Po.own[id]
	return o and o.unit or nil
end
CB.On("OWNED_AUCTIONS_UPDATED", function()
	if not (C_AuctionHouse and C_AuctionHouse.GetNumOwnedAuctions) then return end
	local sold = Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
	local own = {}
	for i = 1, C_AuctionHouse.GetNumOwnedAuctions() or 0 do
		local a = C_AuctionHouse.GetOwnedAuctionInfo(i)
		local id = a and a.itemKey and a.itemKey.itemID
		local unit = a and a.buyoutAmount
		if id and not CB.Secret(id) and unit and not CB.Secret(unit) and a.status ~= sold then
			if not own[id] or unit < own[id].unit then own[id] = { unit = unit, t = time() } end
		end
	end
	Po.own = own
	Po.Redraw()
end)
-- what a vendor pays for one (never posted for less after the cut: Item Sniper's "vendor")
function Po.VendorPrice(id)
	local price = C_Item and C_Item.GetItemInfo and select(11, C_Item.GetItemInfo(id))
	price = tonumber(price)
	return (price and price > 0) and price or nil
end

-- (0.65.0, Jon) since when each item has been under what it cost (this character): kept while units of it are about
-- (bags, bank, mail, auction house), cleared when it sells over cost again. Po.DaysUnder: the days, once
-- they reach the setting.
function Po.UnderSince()
	local ch = CB.Char()
	ch.underSince = type(ch.underSince) == "table" and ch.underSince or {}
	return ch.underSince
end
function Po.DaysUnder(id, liq)
	local at = Po.UnderSince()[id]
	local days = tonumber(CB.S().postFlagDays) or 2
	local held = at and (time() - at) / 86400
	return (held and days > 0 and held >= days and not liq) and math.floor(held) or nil
end
local function UnderDays(l, net)
	local since = Po.UnderSince()
	if l.fresh and net and l.cost then
		if net > l.cost then since[l.id] = nil
		elseif not since[l.id] then since[l.id] = time() end
	end
	return Po.DaysUnder(l.id, l.liq)
end

-- (0.73.3, Jon: "only crafted items should show up in this menu") what the window may list without units in the bags:
-- what a recipe of yours makes, and what you added by hand
local function OnWindow(id)
	if R.IsCraftedGood(id) then return true end
	local me = CB.CharKey()
	for _, lot in ipairs(L.DB().lots[id] or {}) do if lot.ch == me and lot.s == "added" then return true end end
	return false
end

-- the lines: { id, n, cost, low, fresh, listed, price, floor, status, commodity, mine, vendor }
function Po.Build()
	local lines, seen = {}, {}
	if not CB.db then Po.lines = lines return lines end
	local s = CB.S()
	local makers = R.Makers and R.Makers() or {} -- (0.44.0) for "does the craft pay now"
	-- (0.15.1, Jon) only what Crafting Buddy crafted is offered, and only as many as it crafted: not everything in
	-- the bags that a known recipe makes, and not a make-first part the queue still needs (bolts for the boots)
	local need, part = {}, {}
	R.Each(function(rid, rec)
		local queued = R.Queued(rid) and (R.Left(rid) or 0) > 0
		for _, r in ipairs(rec.reagents or {}) do
			if r.id then
				part[r.id] = true
				if queued then need[r.id] = (need[r.id] or 0) + 1 end
			end
		end
	end)
	-- (0.29.0, Jon) liquidate: everything (the setting, or the tick box at the top), or one item (its row's tick box)
	local liqAll = s.postLiquidate
	local liqOne = Po.LiqDB()
	local function Line(id, n, leftover)
		local l = { id = id, n = n, cost = L.GetCost(id), commodity = CB.Order.IsCommodity(id), leftover = leftover }
		-- (0.32.0, Jon) the cost includes posting: the deposits expected to be lost before a unit sells
		l.listing = CB.Sales.ListingCost(id)
		if l.cost then l.matCost = l.cost; l.cost = l.cost + l.listing end
		l.liq = liqAll or liqOne[id] or false
		return l
	end
	local candidates = {}
	R.Each(function(_, rec)
		local id = rec.out
		if not id or seen[id] then return end
		seen[id] = true
		if (need[id] or 0) > 0 or CB.BoP(id) then return end -- (0.40.0: a bind-on-pickup item cannot be auctioned)
		local crafted = L.Crafted(id, nil, not part[id])
		local n = math.min(Po.InMainBags(id), crafted)
		-- (0.53.2) the rest in the reagent bag: the auction house will not take it from there; say so once
		if n <= 0 and math.min(CB.InBags(id), crafted) > 0 then
			Po.toldReagentBag = Po.toldReagentBag or {}
			if not Po.toldReagentBag[id] then
				Po.toldReagentBag[id] = true
				Print("%s is in your reagent bag; the auction house only posts from the other bags. Move it to post it.", CB.ItemLabel(id))
			end
		end
		if n <= 0 then return end
		candidates[#candidates + 1] = Line(id, n, false)
	end)
	-- (0.45.0, Jon) items added by hand ("Add an item to sell"), whatever made them
	do
		local me = CB.CharKey()
		for id, list in pairs(CB.db.ledger and CB.db.ledger.lots or {}) do
			if not seen[id] and not CB.BoP(id) then
				local added = 0
				for _, lot in ipairs(list) do if lot.ch == me and lot.s == "added" then added = added + (lot.q or 0) end end
				local n = math.min(added, Po.InMainBags(id))
				if n > 0 then seen[id] = true; candidates[#candidates + 1] = Line(id, n, false) end
			end
		end
	end
	-- (0.29.0, Jon) liquidating everything also sells the leftover materials Crafting Buddy bought or made for the
	-- queue (wool, bolts): what the bags hold over what the queue still needs, up to what the ledger says it bought
	-- at the auction house or crafted; never vendor goods (thread, dye)
	if liqAll then
		local still = P.Need and select(1, P.Need()) or {}
		local me = CB.CharKey()
		for id, list in pairs(CB.db.ledger and CB.db.ledger.lots or {}) do
			if not seen[id] then
				local ours = 0
				for _, lot in ipairs(list) do
					if lot.ch == me and (lot.s == "ah" or lot.s == "made" or lot.s == "made?" or lot.s == "craft?" or lot.s == "craft") then ours = ours + (lot.q or 0) end
				end
				local n = math.min(ours, Po.InMainBags(id) - (still[id] or 0))
				if n > 0 and part[id] and not CB.BoP(id) then seen[id] = true; candidates[#candidates + 1] = Line(id, n, true) end
			end
		end
	end
	-- (0.70.0, Jon) what you took off this window with its X: not read, not posted, whatever else is ticked
	local removed, kept = Po.RemovedDB(), {}
	for _, l in ipairs(candidates) do if not removed[l.id] then kept[#kept + 1] = l end end
	for _, l in ipairs(kept) do
		local id = l.id
		l.low, l.fresh, l.listed = Po.Lowest(id)
		local base = l.low and (l.low - 1) or nil
		if l.fresh and l.listed == false then
			base = Fallback(id)
			if Po.AskNoListing then Po.AskNoListing(id, l) end
		end
		-- (0.59.0, Jon) a lowest listing more than Prices.BAIT_PCT % under the item's usual lowest is taken for a
		-- bait, as for the profit list: posted a copper under the usual price, not under the bait
		-- (0.65.0, Jon) only when few units stand there; many are the new floor (Floor.lua, from the item's listings)
		local usual = l.low and CB.History.Usual and CB.History.Usual(id)
		if usual and not l.liq and CB.Floor.Suspect(id, l.low) then
			local v = CB.Floor.Get(id, Po.FRESH)
			-- (someone went under what was judged since: judge again. One of yours under it is no news)
			local own = Po.OwnLowest(id)
			if v and v.raw and l.low < v.raw and not (own and own <= l.low) then v = nil end
			if v and v.low then
				base, l.market = v.low - 1, v.low
				l.bait, l.baitUnits = v.bait, v.units
				l.newFloor = CB.Floor.Suspect(id, v.low) or nil
			elseif v and v.none then l.market = l.low -- (only yours are listed)
			else
				l.bait = l.low
				base = math.floor(usual) - 1
				l.market = base + 1
				if not v and l.fresh and not CB.Floor.Failed(id) then l.fresh, l.rows = false, true end
			end
		end
		if l.liq then
			local ref = l.low or Fallback(id)
			local pct = tonumber(s.postLiqPct) or 0
			-- (0.29.0, Jon: "at whatever the lowest price is") 0%: a copper under the lowest
			l.price = ref and math.max(1, pct > 0 and math.floor(ref * (1 - pct / 100)) or (l.low and ref - 1 or ref)) or nil
		else
			l.price = base and math.max(1, base) or nil
		end
		-- (0.15.0, Jon) the statuses are Item Sniper's where they mean the same: due, yours lowest, loss, vendor,
		-- no price; Crafting Buddy's own: under your minimum, no cost, checking
		l.mine = Po.OwnLowest(id)
		l.vendor = Po.VendorPrice(id)
		if not l.liq and l.vendor then l.floor = Gross(l.vendor + 1) end
		local net = l.price and Hs.Net(l.price)
		l.flag = UnderDays(l, net)
		if not l.fresh then l.status = "read"
		elseif l.mine and l.low and l.mine <= (l.market or l.low) then
			-- (0.59.0: with a bait below, yours at or under the usual price counts as lowest)
			l.status = "lowest"
			-- (0.45.3, Jon) tied with others at the same price: not "yours lowest" when Cancel counts them ahead
			local Cn, lim = CB.Cancel, CB.Cancel.Limit()
			for _, a in ipairs(Cn and Cn.own or {}) do
				if a.id == id and a.unit == l.mine and (a.ahead or 0) > lim and not a.keep then l.status = "tied"; l.ahead = a.ahead end
			end
		elseif not l.price then l.status = "noprice"
		elseif l.liq then l.status = "post"
		elseif l.vendor and net and net <= l.vendor then l.status = "vendor"
		else
			l.status = "post"
			l.underPaid = l.cost and net <= l.cost or nil -- (posted all the same; shown, and the Profit columns say how much)
			-- (0.44.0, Jon) under what you paid only while the craft pays at today's prices; else kept until the
			-- market changes
			if l.underPaid and not l.leftover then
				local m = makers and makers[id]
				local ok = m and CB.Stock and CB.Stock.Pays and CB.Stock.Pays(m.rec)
				if m and not ok then l.status = "hold" end
			end
		end
		CB.Handover.NoteVendor(l) -- (0.95.0) a "vendor" verdict is kept for Item Sniper's Sell to vendor window (Leftovers.lua)
		-- (0.73.4) due, but the auction house does not take it from the bags, or has just refused it
		if l.status == "post" and G.open and not (Po.inflight and Po.inflight.id == id) then
			local loc, no = Po.Where(id)
			local f = Po.Failed(id)
			if not loc and no then l.status = no
			elseif f then l.status, l.why = "failed", f.why end
		end
		lines[#lines + 1] = l
	end
	-- (0.55.0, Jon: "keep them listed in the selling window, that is a good spot to see everything active") items
	-- of yours up on the auction house with none in the bags: a row each, to see; nothing is posted from them
	-- (0.73.3, Jon) crafted or added by hand only: not the loot and materials you auction yourself
	do
		local St = CB.Stock
		local listed = {}
		for _, l in ipairs(lines) do listed[l.id] = true end
		for id in pairs(removed) do listed[id] = true end -- (no row for these either)
		for id in pairs(type(CB.Char().onAH) == "table" and CB.Char().onAH or {}) do
			if not listed[id] and St and St.OnAH and St.OnAH(id) > 0 and OnWindow(id) then
				local l = { id = id, n = 0, cost = L.GetCost(id), ahOnly = true }
				l.low, l.fresh, l.listed = Po.Lowest(id)
				l.mine = Po.OwnLowest(id)
				-- (0.65.0) a bait under yours does not make it undercut
				local v = l.low and CB.Floor.Suspect(id, l.low) and CB.Floor.Get(id, CB.Cancel.FRESH)
				if v and v.bait then l.bait, l.baitUnits, l.market = v.bait, v.units, v.low or (l.mine and l.mine >= v.line and l.mine) end
				if l.mine and l.low and l.mine <= (l.market or l.low) then
					l.status = "lowest"
					local Cn, lim = CB.Cancel, CB.Cancel.Limit()
					for _, a in ipairs(Cn and Cn.own or {}) do
						if a.id == id and a.unit == l.mine and (a.ahead or 0) > lim and not a.keep then l.status = "tied"; l.ahead = a.ahead end
					end
				elseif l.mine and l.low then l.status = "undercut"
				else l.status = "up" end
				lines[#lines + 1] = l
				listed[id] = true
			end
		end
		-- (0.55.0, Jon: "keep status as cancelled so I know I need to go to the mailbox") auctions cancelled whose
		-- mail is not taken yet: said on the item's row, or a row of its own
		local me, waiting = CB.CharKey(), {}
		for _, e in ipairs(CB.Sales and CB.Sales.DB().returned or {}) do
			if e.cancel and e.mail and e.ch == me and time() - (e.t or 0) < 31 * 86400 then waiting[e.id] = (waiting[e.id] or 0) + (e.n or 1) end
		end
		for _, l in ipairs(lines) do if waiting[l.id] then l.cancelMail = waiting[l.id] end end
		for id, n in pairs(waiting) do
			if not listed[id] and OnWindow(id) then
				lines[#lines + 1] = { id = id, n = 0, cost = L.GetCost(id), ahOnly = true, status = "cancelled", cancelMail = n }
			end
		end
	end
	-- (0.65.0) no units of it left anywhere: a later batch starts its days anew
	do
		local since, shown = Po.UnderSince(), {}
		for _, l in ipairs(lines) do shown[l.id] = true end
		for id in pairs(since) do if not shown[id] and CB.Stock and CB.Stock.Count(id) <= 0 then since[id] = nil end end
	end
	if Po.showRemoved then -- (the Removed button: a row each, below the others, to put them back)
		for id in pairs(removed) do
			lines[#lines + 1] = { id = id, n = Po.InMainBags(id), cost = L.GetCost(id), ahOnly = true, removed = true, status = "removed" }
		end
	end
	table.sort(lines, function(a, b)
		if a.removed ~= b.removed then return not a.removed end
		return CB.ItemLabel(a.id) < CB.ItemLabel(b.id)
	end)
	Po.lines = lines
	return lines
end

-- the items to liquidate one by one: CB.db.liquidate[itemID] = true (the row's tick box)
function Po.LiqDB()
	CB.db.liquidate = type(CB.db.liquidate) == "table" and CB.db.liquidate or {}
	return CB.db.liquidate
end

-- (0.70.0, Jon: "sometimes i want to remove some items") the items taken off the Selling window with a row's X:
-- CB.db.sellRemoved[itemID] = true. They are not read, posted or cancelled until put back (the Removed button, or
-- Add item). Their ledger lots, stock counts and sales records are untouched.
function Po.RemovedDB()
	CB.db.sellRemoved = type(CB.db.sellRemoved) == "table" and CB.db.sellRemoved or {}
	return CB.db.sellRemoved
end
function Po.IsRemoved(id) return CB.db and Po.RemovedDB()[id] or false end
function Po.SetRemoved(id, on)
	local db = Po.RemovedDB()
	on = on and true or nil
	if db[id] == on then return end
	db[id] = on
	if CB.Cancel then CB.Cancel.Forget(id) end
	if not next(db) then Po.showRemoved = nil end
	if on then Print("%s is off the Selling window: not posted or cancelled until you put it back (the Removed button there).", CB.ItemLabel(id))
	else Print("%s is back on the Selling window.", CB.ItemLabel(id)) end
	if CB.Log then CB.Log("setting", on and "%s taken off the Selling window" or "%s put back on the Selling window", CB.ItemLabel(id)) end
	Po.Redraw()
end

function Po.Next()
	for _, l in ipairs(Po.Build()) do if l.status == "post" then return l end end
end
function Po.NextToRead()
	for _, l in ipairs(Po.lines) do
		-- (0.65.0: an item whose listings were just asked for does not hold up the others)
		if l.status == "read" and not (l.rows and CB.Floor.tried[l.id] and GetTime() - CB.Floor.tried[l.id] < CB.Floor.RETRY) then return l end
	end
end

-- read one item's lowest listing (a request through the gate)
function Po.Read(l, press)
	if l.rows then -- (0.65.0) its lowest is known; the listings say whether that is a bait
		local ok = CB.Floor.Read(l.id, press)
		Po.waiting = not ok and (CB.Cancel.waiting or "ours") or nil
		return ok
	end
	local why = G.Busy({ press = press })
	if why then Po.waiting = why return false end
	Po.waiting = nil
	local key = CB.Reader.Key(l.id)
	local sorts = { { sortOrder = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0, reverseSort = false } }
	Po.pending = { id = l.id, at = GetTime() }
	if not G.Send(function() C_AuctionHouse.SearchForItemKeys({ key }, sorts) end) then Po.pending = nil return false end
	return true
end
local function OnBrowse()
	local p = Po.pending
	if not p then return end
	if C_AuctionHouse.HasFullBrowseResults and not C_AuctionHouse.HasFullBrowseResults() then return end
	Po.pending = nil
	Po.readAt[p.id] = time()
	Po.Redraw()
end
CB.On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", OnBrowse)

-- the location of a stack of the item in the bags
-- (0.53.2, Jon: the wheel stalled on "Bolt of Runecloth is not in the bags") only bags 0 to 4: the auction house
-- does not post from the reagent bag (bag 5) [game, wow_addon_notes quick start], though the item count counts it
function Po.InMainBags(id)
	local n = 0
	if not (C_Container and C_Container.GetContainerNumSlots) then return CB.InBags(id) end
	for bag = 0, 4 do
		for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
			if C_Container.GetContainerItemID(bag, slot) == id then
				local info = C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
				n = n + ((type(info) == "table" and tonumber(info.stackCount)) or 1)
			end
		end
	end
	return n
end
-- (0.73.4) why the auction house will not take what is in a bag slot, or nil. The game refuses damaged and bound gear
-- the moment it is posted (AUCTION_HOUSE_SHOW_ERROR inside the press) [game, 1.60.1: that it refuses; the reason unseen]
local function Unsellable(loc, bag, slot)
	if not C_AuctionHouse.IsSellItemValid then return nil end
	local ok, valid = pcall(C_AuctionHouse.IsSellItemValid, loc, false)
	if ok and valid then return nil end
	if C_Container.GetContainerItemDurability then
		local cur, max = C_Container.GetContainerItemDurability(bag, slot)
		if type(cur) == "number" and type(max) == "number" and cur < max then return "damaged" end
	end
	if C_Item and C_Item.IsBound then
		local okB, bound = pcall(C_Item.IsBound, loc)
		if okB and bound then return "bound" end
	end
	return "refused"
end
-- the first stack the auction house takes; none: nil, and why not (nil, nil: none in the bags)
local function Where(id)
	local why
	for bag = 0, 4 do
		for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
			if C_Container.GetContainerItemID(bag, slot) == id then
				local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
				local no = Unsellable(loc, bag, slot)
				if not no then return loc end
				why = why or no
			end
		end
	end
	return nil, why
end
Po.Where = Where

-- (0.73.4) a post that did not go up: what the row shows for it is put back, and the item stands aside for a while so
-- that the next one gets its turn (one refused item used to be tried over and over, and nothing behind it went up)
Po.AGAIN = 60
Po.failed = {} -- [itemID] = { at = GetTime(), why = text }
function Po.Fail(why)
	local p = Po.inflight
	if not p then return end
	Po.inflight, G.hold = nil, nil
	local own = Po.own[p.id]
	if own and own == p.own then Po.own[p.id] = p.ownWas end
	Po.failed[p.id] = { at = GetTime(), why = why }
	Print("|cffff8800%s was not posted:|r %s. Trying it again in a minute; the others go on.", CB.ItemLabel(p.id), why)
	if CB.Log then CB.Log("error", "not posted: %d %s at %s: %s", p.n or 1, CB.ItemLabel(p.id), Money(p.price or 0), why) end
	Po.Redraw()
end
function Po.Failed(id)
	local f = Po.failed[id]
	if f and GetTime() - f.at >= Po.AGAIN then Po.failed[id] = nil; f = nil end
	return f
end
-- the game's name for an AUCTION_HOUSE_SHOW_ERROR number
local function ErrorName(err)
	for k, v in pairs(Enum and Enum.AuctionHouseError or {}) do if v == err then return k end end
	return "error " .. tostring(err)
end
local function Posted()
	local p = Po.inflight
	if CB.Log then CB.Log("post", "posted %d %s at %s", p.n or 1, CB.ItemLabel(p.id), Money(p.price or 0)) end
	Po.failed[p.id] = nil
	Po.inflight, G.hold = nil, nil
	Po.Redraw()
end
-- a post with no answer: the units left the bags, so it went up; or they did not, so it did not
function Po.Expire()
	local p = Po.inflight
	if not p or GetTime() - p.at < Po.TIMEOUT then return end
	if p.had - Po.InMainBags(p.id) >= (p.n or 1) then Posted() else Po.Fail("the auction house did not answer") end
end

-- a press: one post
function Po.On() return CB.db and CB.S().sellOn and true or false end
local OFF = "the Selling window is off: tick it under Selling in the settings (the cog)."

function Po.Press()
	if not Po.On() then Print(OFF) return false end
	if not G.open then Print("open the auction house to post.") return false end
	Po.Expire()
	if Po.inflight then Print("a post is still on its way.") return false end
	local l = Po.Next()
	if not l then
		local r = Po.NextToRead()
		if r then
			local sent = Po.Read(r, true)
			Print(sent and ("reading the price of %s; press again in a moment."):format(CB.ItemLabel(r.id)) or ("waiting: %s."):format(G.Why(Po.waiting)))
		else
			Print("nothing to post now (see the Selling window).")
		end
		return false
	end
	local why = G.Busy({ press = true })
	if why then Print("not now: %s. Press again in a moment.", G.Why(why)) return false end
	local loc = Where(l.id)
	if not loc then
		-- (said once a minute: the wheel ticks fast)
		Po.notFound = Po.notFound or {}
		if not Po.notFound[l.id] or GetTime() - Po.notFound[l.id] > 60 then
			Po.notFound[l.id] = GetTime()
			Print("%s is not in the bags.", CB.ItemLabel(l.id))
		end
		return false, "notfound"
	end
	local dur = Po.Duration()
	local liq = l.liq
	local qty = l.commodity and l.n or 1
	local p = { id = l.id, n = qty, price = l.price, at = GetTime(), had = Po.InMainBags(l.id), ownWas = Po.own[l.id] }
	Po.inflight = p
	if not Po.own[l.id] or l.price < Po.own[l.id].unit then p.own = { unit = l.price, t = time() }; Po.own[l.id] = p.own end
	G.hold = GetTime() + 2
	local warn
	G.Send(function()
		if l.commodity then warn = C_AuctionHouse.PostCommodity(loc, dur, qty, l.price)
		else warn = C_AuctionHouse.PostItem(loc, dur, 1, nil, l.price) end
	end)
	if warn then
		if liq then
			G.Send(function()
				if l.commodity then C_AuctionHouse.ConfirmPostCommodity(loc, dur, qty, l.price) else C_AuctionHouse.ConfirmPostItem(loc, dur, 1, nil, l.price) end
			end)
		else
			Po.Fail(("the game warns that %s is far under the usual price"):format(Money(l.price)))
			return false
		end
	end
	if Po.inflight ~= p then return false end -- (refused inside the call: Po.Fail said so)
	Print("posting %d %s at %s%s.", qty, CB.ItemLabel(l.id), Money(l.price), qty > 1 and " each" or "")
	Po.Redraw()
	return true
end
function CraftingBuddy_PostPressed(keystate)
	if keystate == "up" then return end
	if CB.paused then return end -- (0.16.0) paused: see Core.lua, "Pause"
	if not CB.Awake() then return end -- (0.49.0, S20) asleep: the key does nothing, quietly
	CB.Ask()
	Po.Press()
end
BINDING_NAME_CRAFTINGBUDDY_POST = "Crafting Buddy: post the next crafted item"

-- (0.71.0) our post the answer is about; an old one is given up (a post of Item Sniper's, made while we are idle, is not it)
local function Inflight()
	if Po.inflight and CB.paused and GetTime() - Po.inflight.at > Po.TIMEOUT then Po.inflight = nil end
	return Po.inflight
end
CB.On("AUCTION_HOUSE_AUCTION_CREATED", function()
	if not Inflight() then return end
	Posted()
end, true) -- (a record: it runs while paused)
CB.On("AUCTION_HOUSE_POST_ERROR", function()
	if not Inflight() then return end
	Po.Fail("the auction house refused it")
end, true) -- (a record: it runs while paused)
CB.On("AUCTION_HOUSE_SHOW_ERROR", function(err)
	if not Inflight() then return end
	Po.Fail(("the auction house refused it (%s)"):format(ErrorName(err)))
end, true) -- (a record: it runs while paused)
CB.On("AUCTION_HOUSE_CLOSED", function() Po.pending, Po.inflight, Po.failed = nil, nil, {} end)

-- keep the shown lines' prices fresh while the window is open at the auction house
CB.Every(0.5, function()
	if not (Po.On() and Po.frame and Po.frame:IsShown() and G.open) then return end
	Po.Expire()
	if Po.pending then
		if GetTime() - Po.pending.at > Po.TIMEOUT then Po.pending = nil end
		return
	end
	if CB.Cancel.reading then return end
	-- (0.79.1) what the reads wait for is shown (Po.Draw): a line that only said "checking..." hid it
	local was = Po.waiting
	if CB.Order.WantsGate() then Po.waiting = G.Busy({ buy = true }) or "order"
	else
		Po.Build()
		local l = Po.NextToRead()
		if l then Po.Read(l) end
	end
	if Po.waiting ~= was or Po.waiting == "gate" then Po.Redraw() end
end)

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------

local PW, ROWS, ROW_H, ROWS_Y = 1030, 14, 18, -92
local win = UI.Window("CraftingBuddyPost", { title = "Selling: post what you crafted", width = PW, height = -ROWS_Y + ROWS * ROW_H + 104, x = 200, y = -60 })
win:EnableMouseWheel(true)
Po.frame = win
local pui = { rows = {}, offset = 0 }
Po.ui = pui

Po.STATUS_TEXT = { post = "|cff66ccffdue|r", lowest = "|cff00ff00yours lowest|r", tied = "|cffff8800tied: cancel|r", loss = "|cffff4444loss|r", vendor = "|cffff8800vendor|r",
	noprice = "|cffff4444no price|r", low = "|cffffd100under your minimum|r", nocost = "|cffff8800no cost (/cb cost)|r",
	read = "|cff888888checking...|r", hold = "|cffffd100waiting for the market|r",
	undercut = "|cffff8800up, undercut|r", up = "|cff888888up|r", cancelled = "|cffff8800cancelled|r",
	removed = "|cff888888removed|r",
	damaged = "|cffff4444damaged: repair it|r", bound = "|cffff4444soulbound|r", refused = "|cffff4444AH does not take it|r",
	failed = "|cffff4444refused, trying again|r" }
Po.STATUS_HELP = {
	damaged = "the auction house does not take damaged gear. Repair it at a vendor (Repair All mends the bags too), then it is posted",
	bound = "it is bound to you: it cannot be auctioned",
	refused = "the game says the auction house does not take it from your bags",
	failed = "the last post did not go up; it is tried again within a minute, and the other items go on meanwhile",
	removed = "you took it off this window: it is not posted, and auctions of it are not cancelled. The + at its left puts it back",
	cancelled = "you cancelled it (or Auto cancel did): it is waiting in your mailbox. Take it from the mail and it can be posted again",
	undercut = "none in your bags; yours are up, and someone lists it for less. Cancel takes yours down when more than your limit are ahead, or in Aggressive mode while the lowest price still makes a profit",
	up = "none in your bags; yours are up on the auction house (no fresh reading of the lowest listing yet)",
	post = "goes up next, a copper under the lowest listing (nobody else lists it: at its usual price). Under what you paid it goes up all the same: the gold spent on its materials is gone either way, and the Profit columns show the loss",
	tied = "others are listed at your price (or under it), more than your Cancel limit: the Cancel button takes yours down, and it is posted again a copper under",
	lowest = "yours are up at the lowest price: nothing more goes up until someone lists it for less, or yours sell",
	loss = "after the auction house's cut it would bring no more than it cost: not posted",
	vendor = "after the cut it would bring no more than a vendor pays: sell it to a vendor instead",
	noprice = "nobody lists it, and it has no usual price to post at",
	low = "above cost, but under your minimum profit (Settings > Selling): not posted",
	nocost = "Crafting Buddy does not know what it cost (/cb cost sets it): not posted unless liquidating",
	read = "its price is being read",
	hold = "under what you paid, and the craft does not pay at today's prices either: kept until the market changes (tick its Liquidate box to sell it anyway)",
}

do
	local b = UI.Button(win, "CraftingBuddyPostButton", "Post", 120, function() Po.Press() end)
	b:SetPoint("TOPLEFT", 12, -30)
	b:SetHeight(30)
	UI.Tip(b, function()
		local key = GetBindingKey and GetBindingKey("CRAFTINGBUDDY_POST")
		return "Posts the next line marked post: one post per press. "
			.. (key and ("Bound to " .. key .. ".") or "Bind a key under Options > Key Bindings > AddOns > Crafting Buddy, or /cb postkey <key>.")
	end)
	pui.post = b
	-- (0.22.0, Jon) cancelling auctions others have undercut: Cancel.lua
	local cb = UI.Button(win, "CraftingBuddyCancelButton", "Cancel", 90, function() if CB.Cancel then CB.Cancel.Press() end end)
	cb:SetPoint("BOTTOMRIGHT", -12, 10)
	UI.Tip(cb, function()
		local key = GetBindingKey and GetBindingKey("CRAFTINGBUDDY_CANCEL")
		return (CB.Cancel.Aggressive() and "Aggressive mode: cancels the next auction of yours that is not the lowest while the lowest price still makes a profit: one per press. It comes back by mail; the deposit is lost. "
			or ("Cancels the next auction of yours that more than %d units of other sellers are listed under: one per press. It comes back by mail; the deposit is lost. "):format(CB.Cancel.Limit()))
			.. (key and ("Bound to " .. key .. ".") or "Bind a key under Options > Key Bindings > AddOns > Crafting Buddy.")
	end)
	pui.cancel = cb
	-- (0.45.0, Jon) an item to sell that Crafting Buddy did not craft: AddItem.lua
	local ad = UI.Button(win, "CraftingBuddyAddItemOpen", "Add item", 90, function() if CB.AddItem then CB.AddItem.Toggle() end end,
		"Opens a box to drag an item from your bags into, give what its materials cost, and sell it here like a craft.")
	-- (0.70.0, Jon) the items taken off with a row's X, to put them back
	local rm = UI.Button(win, "CraftingBuddyPostRemoved", "Removed (0)", 100, function() Po.showRemoved = not Po.showRemoved or nil; Po.Redraw() end,
		"Lists the items you took off this window with their X, below the others; the + at the left of each puts it back. Click again to hide them.")
	rm:SetPoint("RIGHT", cb, "LEFT", -6, 0)
	pui.removed = rm
	ad:SetPoint("RIGHT", rm, "LEFT", -6, 0)
	pui.cancelText = UI.Text(win, "GameFontHighlightSmall", "BOTTOMLEFT", 12, 16, "")
	pui.cancelText:SetPoint("RIGHT", ad, "LEFT", -8, 0); pui.cancelText:SetJustifyH("LEFT")
	pui.next = UI.Text(win, "GameFontHighlight", "TOPLEFT", 142, -32, "")
	pui.sub = UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", 142, -50, "")
	for _, fs in ipairs({ pui.next, pui.sub }) do fs:SetPoint("RIGHT", win, "RIGHT", fs == pui.next and -300 or -170, 0); fs:SetJustifyH("LEFT"); fs:SetWordWrap(false) end
	-- (0.29.0, Jon) liquidate everything: the same as the setting
	local la = UI.Check(win, "CraftingBuddyLiquidateAll", "Liquidate everything", function(on) CB.Options.Set("postLiquidate", on); Po.Redraw() end,
		"Ticked: every crafted item is posted at the lowest price on the auction house (a copper under it), whatever it cost, and so are the leftover materials Crafting Buddy bought or made for the queue (wool, bolts) that the queue no longer needs. Never vendor goods. Untick it when you are done. Each row's L box liquidates just that item. Items you removed with their X stay out of it.")
	la:SetPoint("TOPRIGHT", -140, -28)
	pui.liqAll = la
	-- (0.81.0, 0.81.1, Jon) Aggressive mode: the same as the setting; its rule is in Cancel.lua
	local ag = UI.Check(win, "CraftingBuddyAggressive", "Aggressive mode", function(on) CB.Options.Set("cancelAggressive", on); Po.Redraw() end, function()
		return "Ticked: an auction of yours is due to cancel as soon as somebody else lists the item for the same or less, as long as the lowest price still makes any profit (more after the cut than it cost, and than a vendor pays; your minimum profit does not matter here). "
			.. ("Unticked: only when more than %d are ahead. "):format(tonumber(CB.S().cancelAhead) or 2)
			.. "Each press of Cancel takes down one; the next-step key and the scroll wheel do too when Cancel is ticked under Automation in the settings. Each cancel loses the deposit."
	end)
	ag:SetPoint("TOPRIGHT", -270, -28) -- (its label ends before the Liquidate box)
	pui.aggressive = ag
	-- (0.31.0, Jon) the auction length, 2 hours to start with: three buttons, the one in use lit
	pui.hours = {}
	local prev
	for k, h in ipairs({ 24, 8, 2 }) do
		local b = UI.Button(win, "CraftingBuddyPostHours" .. h, h .. "h", 40, function() CB.Options.Set("postHours", h); Po.Redraw() end,
			("Auctions run %d hours. The deposit is larger for longer auctions; 2 hours sells fastest or comes back soonest."):format(h))
		if prev then b:SetPoint("RIGHT", prev, "LEFT", -2, 0) else b:SetPoint("TOPRIGHT", -12, -52) end
		prev = b
		pui.hours[h] = b
	end
	local hl = UI.Text(win, "GameFontNormalSmall", "TOPLEFT", 0, 0, "Length:")
	hl:ClearAllPoints(); hl:SetPoint("RIGHT", prev, "LEFT", -4, 0)
	-- (0.38.3, Jon) "On AH": your units of the item up at the auction house now; the 11th column, drawn beside In bags
	local heads = { { "Item", 0, 200 }, { "In bags", 205, 50, "RIGHT" }, { "Cost", 310, 80, "RIGHT" }, { "Lowest", 395, 80, "RIGHT" },
		{ "Post at", 480, 80, "RIGHT" }, { "Minimum", 565, 80, "RIGHT" },
		{ "Revenue", 650, 75, "RIGHT" }, { "Profit each", 730, 70, "RIGHT" }, { "Profit, all", 805, 75, "RIGHT" }, { "", 890, 95 },
		{ "On AH", 260, 45, "RIGHT" } }
	Po.COLS = heads
	local hs = {}
	for k, h in ipairs(heads) do
		local t = UI.Text(win, "GameFontNormalSmall", "TOPLEFT", 12 + h[2], ROWS_Y + 14, h[1])
		t:SetWidth(h[3]); t:SetJustifyH(h[4] or "LEFT")
		hs[k] = t
	end
	-- (0.33.0, Jon) a heading over each row's liquidate box
	local lh = UI.Text(win, "GameFontNormalSmall", "TOPRIGHT", 0, 0, "Liquidate")
	lh:ClearAllPoints(); lh:SetPoint("TOPRIGHT", win, "TOPRIGHT", -8, ROWS_Y + 14)
	-- (0.33.0, Jon) the total of every line: units, revenue, profit (a loss in brackets)
	pui.total, pui.liqTotal = {}, {}
	for k, h in ipairs(heads) do
		for line, t in ipairs({ pui.total, pui.liqTotal }) do
			local fs = UI.Text(win, "GameFontNormalSmall", "TOPLEFT", 12 + h[2], ROWS_Y - ROWS * ROW_H - 4 - (line - 1) * 16, "")
			fs:SetWidth(k == 1 and 300 or h[3]); fs:SetJustifyH(h[4] or "LEFT"); fs:SetWordWrap(false)
			t[k] = fs
		end
	end
	hs.liq = lh
	pui.columns = select(2, ...).Columns.New({ id = "selling", name = "Selling", win = win, y = ROWS_Y + 13, cols = heads, labels = { [10] = "Status" },
		extra = { { key = "liq", label = "Liquidate", fixed = true } } })
	pui.columns:Head(hs)
	for _, t in ipairs({ pui.total, pui.liqTotal }) do -- (but for their labels, which run on over the next column as it is)
		local cells = {}
		for k = 2, #heads do cells[k] = t[k] end
		pui.columns:Row(cells)
	end
end

local function Row(i)
	if pui.rows[i] then return pui.rows[i] end
	local row = CreateFrame("Button", "CraftingBuddyPostRow" .. i, win)
	row:SetSize(PW - 24, ROW_H)
	row:SetPoint("TOPLEFT", 12, ROWS_Y - (i - 1) * ROW_H)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.cells = {}
	row.flag = row:CreateTexture(nil, "BACKGROUND") -- (0.65.0) under cost for days: check it for liquidation
	row.flag:SetAllPoints(row); row.flag:SetColorTexture(0.7, 0.05, 0.05, 0.45); row.flag:Hide()
	for k, h in ipairs(Po.COLS) do
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		local x = k == 1 and 18 or 0 -- (room for the X)
		fs:SetPoint("LEFT", h[2] + x, 0)
		fs:SetWidth(h[3] - x); fs:SetJustifyH(h[4] or "LEFT"); fs:SetWordWrap(false)
		row.cells[k] = fs
	end
	row:SetScript("OnEnter", function(self)
		local l = self.line
		if not l then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		-- (0.38.2) the game's own item tooltip first, so TSM and other addons add their lines, then ours below
		local link = select(2, CB.ItemName(l.id))
		if link and link:find("|H", 1, true) then GameTooltip:SetHyperlink(link); GameTooltip:AddLine(" ") else GameTooltip:SetText(CB.ItemLabel(l.id)) end
		if l.cost then GameTooltip:AddLine(("Cost %s each: materials %s (first in, first out)%s."):format(Money(l.cost), Money(l.matCost or l.cost),
			(l.listing or 0) > 0 and (", posting " .. Money(l.listing) .. " (the deposits lost on listings that do not sell, from your sale rate)") or ""), 1, 1, 1, true) end
		if l.price then GameTooltip:AddLine(("At %s you get %s after the %d%% cut."):format(Money(l.price), Money(math.floor(Hs.Net(l.price))), Hs.Cut()), 1, 1, 1, true) end
		if l.floor then GameTooltip:AddLine(("The minimum: %s, so that after the cut it brings more than a vendor pays."):format(Money(l.floor)), 0.8, 0.8, 0.8, true) end
		if l.bait and l.baitUnits then GameTooltip:AddLine(("%d unit(s) from %s look like a bait (too few, far under the rest): left out, the market is at %s."):format(l.baitUnits, Money(l.bait), l.market and Money(l.market) or "its usual price"), 1, 0.82, 0, true)
		elseif l.bait then GameTooltip:AddLine(("The lowest listing, %s, is far under the usual price, and too little is known of the listings to call it the market: the usual price stands in."):format(CB.Money(l.bait)), 1, 0.82, 0, true) end
		if l.newFloor then GameTooltip:AddLine(("The market has dropped: enough units are listed around %s for it to be the new floor, not a bait."):format(Money(l.market)), 1, 0.82, 0, true) end
		if l.flag then GameTooltip:AddLine(("Under what it cost you for %d day(s) now: check it, and tick Liquidate to sell it anyway."):format(l.flag), 1, 0.3, 0.3, true) end
		if l.underPaid then GameTooltip:AddLine("Under what you paid for it: posted all the same (today's price decides; the loss shows in Profit).", 1, 0.55, 0.1, true) end
		local rev, prof = Po.Potential(l)
		local upRev, upProf, upN = Po.UpPotential(l)
		if upRev then GameTooltip:AddLine(("%d up at %s: %s after the cut if sold%s. Not in the totals."):format(upN, Money(l.mine), Money(upRev),
			upProf and (upProf >= 0 and (", " .. Money(upProf) .. " profit") or (", a loss of " .. Money(-upProf))) or ""), 0.7, 0.7, 0.7, true) end
		if rev and (l.n or 0) > 0 then GameTooltip:AddLine(("All %d at today's price: %s after the cut%s."):format(l.n or 0, Money(rev),
			prof and (prof >= 0 and (", " .. Money(prof) .. " profit") or (", a loss of " .. Money(-prof))) or ""), 1, 1, 1, true) end
		if l.status == "lowest" then
			for aid, d in pairs(CB.Cancel.due) do
				if d.a.id == l.id and not CB.Cancel.sent[aid] and not CB.Cancel.Covered() then GameTooltip:AddLine(("To cancel: another of yours, at %s, has %d ahead of it."):format(Money(d.a.unit), d.ahead), 1, 0.55, 0.1, true) end
			end
		end
		if l.mine then GameTooltip:AddLine(("Your lowest auction up: %s."):format(Money(l.mine)), 1, 1, 1, true) end
		for _, a in ipairs(CB.Cancel.own) do
			if a.id == l.id and a.keep then GameTooltip:AddLine(("Aggressive mode leaves yours at %s up: %s."):format(Money(a.unit), a.keep), 1, 0.82, 0, true) break end
		end
		if l.vendor then GameTooltip:AddLine(("A vendor pays %s."):format(Money(l.vendor)), 0.8, 0.8, 0.8, true) end
		if l.liq then GameTooltip:AddLine("Liquidating: no minimum.", 1, 0.5, 0.2, true) end
		if l.status == "read" and not G.open then GameTooltip:AddLine("The auction house is closed: its price is read when you open it. The prices shown are the last ones read.", 1, 0.82, 0, true)
		elseif Po.STATUS_HELP[l.status] then GameTooltip:AddLine((Po.STATUS_TEXT[l.status] or l.status) .. ": " .. Po.STATUS_HELP[l.status], 1, 0.82, 0, true) end
		if l.status == "read" and Po.waiting and G.open then GameTooltip:AddLine("Waiting: " .. G.Why(Po.waiting) .. ".", 1, 0.5, 0.2, true) end
		if l.why then GameTooltip:AddLine("Why: " .. l.why .. ".", 1, 0.5, 0.2, true) end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- (0.29.0, Jon) liquidate this item
	local lq = CreateFrame("CheckButton", "CraftingBuddyPostLiq" .. i, row, "UICheckButtonTemplate")
	lq:SetSize(18, 18)
	lq:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	lq:SetScript("OnClick", function(self)
		local l = row.line
		if not l then return end
		Po.LiqDB()[l.id] = self:GetChecked() and true or nil
		Po.Redraw()
	end)
	UI.Tip(lq, "Liquidate this item: post it at the lowest price on the auction house (a copper under it), whatever it cost. Stays ticked until you untick it.")
	row.liq = lq
	-- (0.70.0, Jon) the X takes the item off the window; on a removed item it is a + that puts it back
	local x = CreateFrame("Button", "CraftingBuddyPostRemove" .. i, row)
	x:SetSize(16, 16)
	x:SetPoint("LEFT", row, "LEFT", 0, 0)
	x:SetNormalFontObject("GameFontNormal")
	x:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	x:SetScript("OnClick", function()
		local l = row.line
		if l then Po.SetRemoved(l.id, not l.removed) end
	end)
	UI.Tip(x, function()
		if row.line and row.line.removed then return "Put it back: it is posted again like the others." end
		return "Take this item off the Selling window: it is not posted, and auctions of it already up are not cancelled. It stays off until you put it back (the Removed button below)."
	end)
	row.remove = x
	pui.columns:Row(setmetatable({ liq = row.liq }, { __index = row.cells }))
	pui.rows[i] = row
	return row
end

local function m(v) return v and Money(v) or "|cff888888-|r" end
-- a profit: green, or a loss in red brackets; "-" when unknown
function Po.ProfitText(p)
	if p == nil then return m(nil) end
	if p >= 0 then return ("|cff00ff00%s|r"):format(Money(p)) end
	return ("|cffff6060(%s)|r"):format(Money(-p))
end

-- (0.32.0) a line's revenue (the units in the bags at the price it would post at, else the lowest listing, after
-- the house's cut) and profit over their cost (nil while the cost is not known)
function Po.Potential(l)
	local price = l.price or l.low
	if not price then return nil, nil end
	local rev = math.floor(Hs.Net(price) * (l.n or 0))
	if not l.cost then return rev, nil end
	return rev, rev - math.floor(l.cost * (l.n or 0))
end

-- (0.78.0, Jon) a row with none in the bags: what your auctions of it bring when they sell (units up, at the lowest
-- price of yours, after the cut), the profit over their cost (nil while the cost is not known), and the units.
-- Shown in grey on the row only; the totals stay with what is in the bags
function Po.UpPotential(l)
	if not l.ahOnly or l.removed or (l.n or 0) > 0 or not l.mine then return nil end
	local up = CB.Stock and CB.Stock.OnAH and CB.Stock.OnAH(l.id) or 0
	if up <= 0 then return nil end
	local rev, prof = Po.Potential({ n = up, price = l.mine, cost = l.cost })
	return rev, prof, up
end
local function grey(v) return v and ("|cff888888%s|r"):format(v < 0 and "(" .. Money(-v) .. ")" or Money(v)) or m(nil) end

-- (0.81.1) auctions of an item due to cancel: a dearer one of yours can be, while another of yours is the lowest
function Po.DueOf(id)
	local Cn, n = CB.Cancel, 0
	if Cn.Covered() then return 0 end
	for aid, d in pairs(Cn.due) do if d.a.id == id and not Cn.sent[aid] then n = n + 1 end end
	return n
end

function Po.Draw()
	if not (CB.db and win:IsShown()) then return end
	local d = Po.Duration()
	for h, b in pairs(pui.hours or {}) do
		local on = (h == 2 and d == 1) or (h == 8 and d == 2) or (h == 24 and d == 3)
		if b.LockHighlight then if on then b:LockHighlight() else b:UnlockHighlight() end end
		b:SetText(on and ("|cff00ff00%dh|r"):format(h) or (h .. "h"))
	end
	local lines = Po.Build()
	pui.offset = math.max(0, math.min(pui.offset, #lines - ROWS))
	for i = 1, ROWS do
		local l = lines[pui.offset + i]
		local row = pui.rows[i] or (l and Row(i))
		if l then
			row.line = l
			local c = row.cells
			c[1]:SetText(CB.ItemLabel(l.id)); c[2]:SetText(tostring(l.n)); c[3]:SetText(m(l.cost))
			c[4]:SetText(l.listed == false and "|cff888888none listed|r" or m(l.low)); c[5]:SetText(m(l.price)); c[6]:SetText(m(l.floor))
			-- (0.32.0, Jon) what the units in the bags would bring at today's price after the cut, and the profit over
			-- their cost; a loss in brackets, red
			local rev, prof = Po.Potential(l)
			c[7]:SetText(rev and m(rev) or m(nil))
			local each = prof and (l.n or 0) > 0 and math.floor(prof / l.n) or nil
			c[8]:SetText(Po.ProfitText(each))
			c[9]:SetText(Po.ProfitText(prof))
			if l.ahOnly and not l.removed and (l.n or 0) <= 0 then -- (0.78.0) nothing in the bags: what is up, in grey
				local upRev, upProf, n = Po.UpPotential(l)
				c[7]:SetText(grey(upRev)); c[8]:SetText(grey(upProf and math.floor(upProf / n))); c[9]:SetText(grey(upProf))
			end
			local up = CB.Stock and CB.Stock.OnAH and CB.Stock.OnAH(l.id) or 0
			c[11]:SetText(up > 0 and tostring(up) or "|cff888888-|r")
			local wait = l.status == "read" and Po.waiting and G.open
			c[10]:SetText((l.flag and ("|cffff4444under cost %dd|r "):format(l.flag) or "") .. (l.leftover and "|cffff8800leftover|r " or "") .. (wait and "|cffff8800waiting|r" or l.status == "read" and not G.open and "|cff888888AH closed|r" or Po.STATUS_TEXT[l.status] or l.status) .. (l.bait and l.status == "post" and " |cffffd100(bait ignored)|r" or "") .. (l.newFloor and l.status == "post" and " |cffffd100(new floor)|r" or "") .. (l.underPaid and " |cffff8800(under cost)|r" or "")
				.. (l.status == "lowest" and Po.DueOf(l.id) > 0 and (" |cffff8800(%d to cancel)|r"):format(Po.DueOf(l.id)) or "")
				.. (l.cancelMail and ((l.status == "cancelled" and " |cffff8800(%d in mail)|r" or " |cffff8800+%d cancelled, in mail|r"):format(l.cancelMail)) or ""))
			if l.flag then row.flag:Show() else row.flag:Hide() end
			row.remove:SetText(l.removed and "|cff00ff00+|r" or "|cffff4444X|r")
			row.liq:SetChecked(l.liq and true or false)
			row.liq:SetEnabled(not CB.S().postLiquidate and not l.leftover and not l.ahOnly)
			row:Show()
		elseif row then
			row.line = nil
			row:Hide()
		end
	end
	-- the total line: everything in the bags, revenue at today's prices after the cut, and profit over its cost
	-- (0.34.0, Jon) and what a liquidation now would yield: everything a copper under the lowest listing
	local units, rev, prof, unknown, lrev, lprof, upAll = 0, 0, 0, 0, 0, 0, 0
	local selling = {} -- (the removed items' rows are not counted)
	for _, l in ipairs(lines) do if not l.removed then selling[#selling + 1] = l end end
	for _, l in ipairs(selling) do
		units = units + (l.n or 0)
		upAll = upAll + (CB.Stock and CB.Stock.OnAH and CB.Stock.OnAH(l.id) or 0)
		local r, p = Po.Potential(l)
		rev = rev + (r or 0)
		if p then prof = prof + p elseif r then unknown = unknown + 1 end
		local lr, lp = Po.Potential({ n = l.n, cost = l.cost, price = l.low and math.max(1, l.low - 1) or l.price })
		lrev = lrev + (lr or 0)
		lprof = lprof + (lp or 0)
	end
	for line, t in ipairs({ pui.total, pui.liqTotal }) do
		local shown = #selling > 0
		t[1]:SetText(not shown and "" or line == 1 and ("Total (%d item%s, at the prices shown)"):format(#selling, #selling == 1 and "" or "s")
			or "|cffff8800If liquidated now|r (a copper under the lowest)")
		t[2]:SetText(shown and line == 1 and tostring(units) or "")
		t[11]:SetText(shown and line == 1 and tostring(upAll) or "")
		t[7]:SetText(shown and Money(line == 1 and rev or lrev) or "")
		t[9]:SetText(shown and Po.ProfitText(line == 1 and prof or lprof) or "")
		t[10]:SetText(shown and line == 1 and unknown > 0 and ("|cff888888%d without a cost|r"):format(unknown) or "")
	end
	local nx = Po.Next()
	local away = 0
	for _ in pairs(Po.RemovedDB()) do away = away + 1 end
	pui.removed:SetText(Po.showRemoved and "Hide removed" or ("Removed (%d)"):format(away))
	pui.removed:SetEnabled(away > 0)
	if #selling == 0 then pui.next:SetText(away > 0 and "Nothing to sell but what you removed." or "Nothing crafted in the bags.")
	elseif Po.inflight then pui.next:SetText(("|cffffd100Posting|r %s..."):format(CB.ItemLabel(Po.inflight.id)))
	elseif nx then pui.next:SetText(("Next: |cffffffff%d %s|r at %s"):format(nx.commodity and nx.n or 1, CB.ItemLabel(nx.id), Money(nx.price)))
	elseif not G.open then pui.next:SetText("Open the auction house to post.")
	else
		local broken, unread = 0, 0
		for _, l in ipairs(lines) do if l.status == "read" then unread = unread + 1 end end
		for _, l in ipairs(lines) do if l.status == "damaged" then broken = broken + 1 end end
		if unread > 0 and broken == 0 then
			pui.next:SetText(Po.waiting and ("|cffff8800%d price(s) not read yet:|r %s."):format(unread, G.Why(Po.waiting) .. (Po.waiting == "gate" and G.ShutFor() >= G.STUCK and (" (%d s)"):format(G.ShutFor()) or "")) or ("Reading %d price(s)..."):format(unread))
		else pui.next:SetText(broken > 0 and ("|cffff4444%d item(s) damaged:|r repair them at a vendor to post them."):format(broken) or "Nothing may be posted now: see each line.") end
	end
	local s = CB.S()
	local rule = s.postLiquidate and ("|cffff8800Liquidating:|r %d%% under the lowest, no minimum."):format(tonumber(s.postLiqPct) or 10)
		or "Posts at the market price, whatever the goods cost you, as long as it beats a vendor."
	local key = GetBindingKey and GetBindingKey("CRAFTINGBUDDY_POST")
	local flagged = 0
	for _, l in ipairs(lines) do if l.flag then flagged = flagged + 1 end end
	if flagged > 0 then rule = ("|cffff4444%d item(s) under cost for %d+ days (red): check for Liquidate.|r"):format(flagged, tonumber(s.postFlagDays) or 2) end
	pui.sub:SetText(rule .. " " .. (key and ("Post key: " .. key .. ".") or "No key bound: /cb postkey <key>."))
	pui.post:SetEnabled(G.open and #selling > 0 and not Po.inflight)
	pui.liqAll:SetChecked(CB.S().postLiquidate and true or false)
	local Cn = CB.Cancel
	local ct = Cn and Cn.Text() or ""
	if ct == "" and G.open and Cn and #Cn.own > 0 then
		-- (0.45.4) say how many were checked, and what holds up the rest
		local checked = 0
		for _, a in ipairs(Cn.own) do if a.judged then checked = checked + 1 end end
		local left = 0
		for _, a in ipairs(Cn.own) do if a.keep then left = left + 1 end end
		ct = ("%d auction(s) of yours up, %d checked; "):format(#Cn.own, checked)
			.. (not Cn.Aggressive() and ("none has more than %d ahead of it."):format(Cn.Limit())
				or left > 0 and ("%d not the lowest but left up (hover the row)."):format(left) or "none to cancel.")
		if checked < #Cn.own then
			ct = ct .. (Cn.waiting and (" The rest wait: " .. G.Why(Cn.waiting) .. ".") or (Cn.reading and " Checking now." or ""))
		end
	end
	pui.cancelText:SetText(ct)
	pui.aggressive:SetChecked(CB.Cancel.Aggressive())
	pui.cancel:SetEnabled(G.open and Cn and Cn.Count() > 0 or false)
end
Po.Redraw = UI.Throttled(function() Po.Draw() end, 0.15)
CB.On("CB_PRICES", function() Po.Redraw() end)
CB.On("CB_OPTIONS", function() Po.Redraw() end)
CB.On("CB_LEDGER", function() Po.Redraw() end)
CB.On("CB_ONAH", function() Po.Redraw() end)
CB.On("BAG_UPDATE_DELAYED", function() Po.Redraw() end)
CB.On("AUCTION_HOUSE_CLOSED", function() Po.Redraw() end)
CB.On("UPDATE_INVENTORY_DURABILITY", function() Po.Redraw() end)
UI.OnShow(win, function() Po.Draw() end)
win:SetScript("OnMouseWheel", function(_, delta) pui.offset = math.max(0, pui.offset - delta * 3); Po.Draw() end)

function Po.Toggle()
	if not Po.On() then Print(OFF) return end
	if win:IsShown() then win:Hide() else win:Show() end
end
Po.button = CB.Window.AddButton("CraftingBuddySellingButton", "Selling", 80, function() Po.Toggle() end, "Post what you crafted: one post per press, never under your minimum profit (options, Selling).")
-- shows or hides what belongs to the Selling window, as the setting says
function Po.Apply()
	local on = Po.On()
	if Po.button then Po.button:SetShown(on) end
	if not on then win:Hide() end
end
CB.On("CB_LOGIN", function() Po.Apply() end)
CB.On("CB_LOADED", function() Po.Apply() end)

CB.Command("post", function() Po.Toggle() end, "post - the Selling window")
CB.Command("postkey", function(rest)
	local key = CB.Trim(rest):upper()
	if key == "" then Print("/cb postkey <key>: binds the Post key (e.g. /cb postkey F11).") return end
	if InCombatLockdown and InCombatLockdown() then Print("not in combat.") return end
	SetBinding(key, "CRAFTINGBUDDY_POST")
	if SaveBindings then SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1) end
	Print("%s posts the next crafted item.", key)
end, "postkey <key> - the key that posts the next crafted item")

-------------------------------------------------------------------------------
-- (0.36.0, Jon) Nothing listed: an item of yours that nobody has up at the auction house pops up a box where you
-- set the price to sell it at and how many to keep in stock. Asked once a session per item; the price is kept
-- (CraftingBuddyDB.setPrices) and used while nothing is listed.
-------------------------------------------------------------------------------

Po.asked, Po.askQueue = {}, {}
local nl = UI.Window("CraftingBuddyNoListing", { title = "Nothing listed at the auction house", width = 420, height = 214, x = 0, y = 120 })
Po.noListing = nl
nl:Hide()
local nlText = UI.Text(nl, "GameFontHighlight", "TOPLEFT", 14, -34, "")
nlText:SetPoint("RIGHT", nl, "RIGHT", -14, 0); nlText:SetJustifyH("LEFT")
local nlInfo = UI.Text(nl, "GameFontHighlightSmall", "TOPLEFT", 14, -56, "")
nlInfo:SetPoint("RIGHT", nl, "RIGHT", -14, 0); nlInfo:SetJustifyH("LEFT"); nlInfo:SetSpacing(2)
UI.Text(nl, "GameFontNormal", "TOPLEFT", 14, -128, "Sell at (each):")
local nlPrice = UI.Edit(nl, "CraftingBuddyNoListingPrice", 110, function() end, nil,
	"The price to post it at while nobody else lists it, such as 1g50s. Empty: the usual price.")
nlPrice:SetPoint("TOPLEFT", 130, -124)
UI.Text(nl, "GameFontNormal", "TOPLEFT", 14, -156, "Keep in stock:")
local nlStock = UI.Edit(nl, "CraftingBuddyNoListingStock", 50, function() end, nil,
	"How many to keep: Crafting Buddy restocks to this many when it pays. Empty or 0: no stock target.")
nlStock:SetPoint("TOPLEFT", 130, -152)

local function NextAsk()
	nl.item = table.remove(Po.askQueue, 1)
	if not nl.item then nl:Hide() return end
	local id, l = nl.item.id, nl.item.l
	nlText:SetText(("Nobody lists %s right now."):format(CB.ItemLabel(id)))
	local usual = (CB.History and CB.History.Usual(id)) or CB.TSM("DBMarket", id)
	local cost = l and l.cost
	local v = Po.VendorPrice and Po.VendorPrice(id)
	nlInfo:SetText(("You hold %d. Cost %s each. Usual price %s. A vendor pays %s.\nSet your price and stock, or Skip to decide later."):format(
		l and l.n or 0, cost and Money(cost) or "unknown", usual and Money(usual) or "unknown", v and Money(v) or "nothing"))
	local own = Po.SetPrices()[id]
	local guess = own or usual or (cost and math.ceil(cost * 1.5))
	nlPrice:SetText(guess and CB.PlainMoney(guess) or "")
	local t = CB.Char().stock and CB.Char().stock[id]
	nlStock:SetText(t and tostring(t) or "")
	nl:Show()
end
-- an item nobody lists: ask about it (once a session)
function Po.AskNoListing(id, l)
	if CB.paused or Po.asked[id] or not Po.On() then return end
	Po.asked[id] = true
	Po.askQueue[#Po.askQueue + 1] = { id = id, l = l }
	if not nl.item then CB.After(0, function() if not nl.item then NextAsk() end end) end
end
function Po.SaveNoListing(priceText, stockText)
	local it = nl.item
	if not it then return end
	local price = CB.ParseMoney(CB.Trim(priceText or ""))
	Po.SetPrices()[it.id] = (price and price > 0) and price or nil
	local n = tonumber(CB.Trim(stockText or ""))
	if CB.Stock and CB.Stock.SetTarget then CB.Stock.SetTarget(it.id, n or 0) end
	if CB.Log then
		CB.Log("setting", "%s (nobody lists it): sell at %s, keep %d in stock", CB.ItemLabel(it.id), price and Money(price) or "the usual price", n or 0)
	end
	Po.Redraw()
	NextAsk()
end
local save = UI.Button(nl, "CraftingBuddyNoListingSave", "Save", 80, function() Po.SaveNoListing(nlPrice:GetText(), nlStock:GetText()) end,
	"Keep this price and stock target.")
save:SetPoint("BOTTOMRIGHT", -14, 12)
local skip = UI.Button(nl, "CraftingBuddyNoListingSkip", "Skip", 80, function() NextAsk() end, "Not now: asked again next session.")
skip:SetPoint("RIGHT", save, "LEFT", -6, 0)
