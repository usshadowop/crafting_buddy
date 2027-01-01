--[[
	Crafting Buddy  -  stock targets and restocking (Jon, 2026-12-17).

	* A target per crafted item ("keep 5 stocked"), per character. Stock = bags + bank (as last read) + bought and in
	  the mail + this character's own auctions of it. Own auctions are read with QueryOwnedAuctions when the auction
	  house opens and after each post (one request, through the gate); between reads, posts, sales and returned
	  auctions recorded since (Sales.lua) are added and taken off.
	* Restock: when stock is under the target and the item still pays (its profit after the cut, with the materials
	  bought or made as the plan says, meets the Selling minimum: Minimum profit % and Minimum profit (gold), or just
	  above cost with "Craft at anything above cost"), the shortfall's crafts are put on the queue. The queue then
	  drives the shopping order (materials, intermediates made first) and the crafting window as for any queued
	  recipe. An item that no longer pays is not restocked; the Stock window says why.
	* The next step: one press of the Step key, or a turn of the scroll wheel (an option), does whichever is next, one
	  protected action per press: at the auction house, buy the next reagent; with nothing to buy, post the next
	  crafted item (only with the Selling window on); with a profession window open, make the next craft.

	Saved per character: chars[c].stock[itemID] = target; chars[c].onAH[itemID] = { n, sold, t } (the last read: units up, units shown as sold).
]]

local CB = _G.CraftingBuddy
local P, R, G, UI = CB.Prices, CB.Recipes, CB.Gate, CB.UI
local Print, Money = CB.Print, CB.Money

local St = { lines = {} }
CB.Stock = St

CB.AddOption({ header = "Stock" })
CB.AddOption({ key = "stockOn", kind = "check", label = "Restock to the stock targets", default = true,
	help = "When an item with a stock target (the Stock window, or /cb stock <item> <n>) falls under it, and it still pays under the Selling minimum, the crafts to make up the difference go on the queue: the shopping order then buys the materials and the crafting window makes them." })
CB.AddOption({ key = "stockMaxValue", kind = "money", label = "Max stock value (no new stock over it)", default = nil, width = 80,
	help = "While the crafted goods you hold (bags, bank, mail and up for sale) are worth this much or more at today's prices, nothing new is queued to restock, and restock crafts not started yet are taken off the queue: sell some first. Empty: no limit. Also on the main window, top right. Recipes you tick yourself are not held back.",
	onChange = function() St.Run() end })
CB.AddOption({ key = "autoOn", kind = "check", label = "Auto mode: stock every recipe that passes the filters", default = false,
	help = "Ticked: every recipe the main window shows with its filters as they are now (station, Min rate, Min profit, Max cost, Can make now, Skill-ups only, I hold the output; hidden recipes left out) gets the stock count below as its target. As prices move and one starts to pay under your Selling minimum, its crafts go on the queue by themselves; the next step (key or scroll wheel) then buys, crafts and posts them. A target you set for an item by hand wins over this count." })
CB.AddOption({ key = "autoStock", kind = "number", label = "Auto mode: keep this many of each", default = 3, min = 1, max = 200, width = 40,
	help = "The stock count Auto mode gives every recipe that passes the filters. Also on the main window, bottom left (Auto keeps). A recipe with a number of its own in its Crafts box keeps that many instead.",
	onChange = function() if CB.Window and CB.Window.Refresh then CB.Window.Refresh() end; St.Run() end })
-- (0.26.0, Jon) what the automation (the next-step key and the scroll wheel) may do: tick as much or as little as you like
CB.AddOption({ header = "Automation: what the next-step key and wheel do" })
CB.AddOption({ key = "autoBuy", kind = "check", label = "Buy", default = true,
	help = "Ticked: the next-step key and the scroll wheel buy the queue's materials at the auction house. Unticked: they never buy; the Buy button and key still do." })
CB.AddOption({ key = "autoCraft", kind = "check", label = "Craft", default = true,
	help = "Ticked: the next-step key and the scroll wheel make the next craft (and open its profession window when it is closed). Unticked: they never craft; the Craft button and key still do." })
CB.AddOption({ key = "autoPost", kind = "check", label = "Sell (post)", default = true,
	help = "Ticked: the next-step key and the scroll wheel post your crafted goods (with the Selling window on). Unticked: they never post; the Post button and key still do." })
CB.AddOption({ key = "cancelAuto", kind = "check", label = "Cancel", default = false,
	help = "Off to start with. Ticked: when there is nothing to post, the next-step key and the scroll wheel cancel the next auction of yours that others have undercut (Settings > Selling: Cancel when more than N are ahead, or Aggressive mode), one per press. The game lets a cancel happen only from a key press or click, so it never cancels on its own." })
CB.AddOption({ key = "stepWheel", kind = "check", label = "Scroll wheel does the next step", default = true,
	help = "At the auction house, a turn of the scroll wheel (over the world, not over a list) buys the next reagent, or posts the next crafted item when there is nothing to buy (with the Selling window on). With a profession window open it makes the next craft. If Item Sniper also uses the wheel at the auction house, whichever addon set it last has the plain wheel: Ctrl+scroll is always Crafting Buddy's (Item Sniper uses Shift+scroll)." })

local function Ch() return CB.Char() end
local function Targets()
	local ch = Ch()
	if type(ch.stock) ~= "table" then ch.stock = {} end
	return ch.stock
end
local function OnAHTable()
	local ch = Ch()
	if type(ch.onAH) ~= "table" then ch.onAH = {} end
	return ch.onAH
end

-- units of the item up on the auction house now (the last read, with posts, sales and returns since)
function St.OnAH(id)
	local r = OnAHTable()[id]
	local n, t = r and r.n or 0, r and r.t or (Ch().onAHAt or 0) -- (not in the last list: none were up then)
	local me = CB.CharKey()
	if CB.Sales then
		local db = CB.Sales.DB()
		-- (a sale shows on the house's list as sold at once, and its mail comes later: the units the last read
		--  showed as sold are not taken off a second time when their gold is taken)
		local sold = 0
		for _, e in ipairs(db.posted) do if e.id == id and e.ch == me and e.t > t then n = n + e.n end end
		for _, e in ipairs(db.sold) do if e.id == id and e.ch == me and e.t > t then sold = sold + e.n end end
		n = n - math.max(0, sold - (r and r.sold or 0))
		for _, e in ipairs(db.returned) do if e.id == id and e.ch == me and e.t > t then n = n - e.n end end
	end
	return math.max(0, n)
end

-- (0.80.0) the items St.OnAH can have units of: in the last read, or posted since. One pass over the record, so that a
-- list of many items asks St.OnAH for these only.
function St.MaybeUp()
	local out, since, me = {}, Ch().onAHAt or 0, CB.CharKey()
	for id in pairs(OnAHTable()) do out[id] = true end
	for _, e in ipairs(CB.Sales and CB.Sales.DB().posted or {}) do
		if e.ch == me and e.t > since then out[e.id] = true end
	end
	return out
end

-- stock of an item: all, held (bags + bank + mail), on the auction house
function St.Count(id)
	local held = P.Have(id)
	local ah = St.OnAH(id)
	return held + ah, held, ah
end

-- is `value` (after the cut) enough over `cost` under the Selling minimum, for `make` items? ok, and the least that is
function St.Enough(value, cost, make)
	local s = CB.S()
	if s.postAboveCost then return value > cost, cost end
	local need = math.max(cost * (1 + (tonumber(s.postMinPct) or 0) / 100), cost + (tonumber(s.postMinGold) or 0) * (make or 1))
	return value >= need, need
end

-- does a recipe still pay under the Selling minimum? ok, and why not
function St.Pays(rec)
	local p = P.Profit(rec)
	if not (p and p.value and p.cost) then return false, "no price" end
	local make = math.max(1, rec.make or 1)
	local ok, need = St.Enough(p.value, p.cost, make)
	if ok then return true end
	if CB.S().postAboveCost then return false, "not above cost" end
	return false, ("under your minimum (%s after the cut, needs %s)"):format(Money(p.value / make), Money(need / make))
end

-- Auto mode's targets: the output of every recipe the main window's filters let through, at the Auto count
function St.AutoTargets(makers)
	local out = {}
	if not (CB.db and CB.S().autoOn and CB.Window.Passes) then return out end
	local n = math.max(1, math.floor(tonumber(CB.S().autoStock) or 3))
	local hidden = CB.Char().hidden
	R.Each(function(id, rec, pname)
		if rec.out and not hidden[id] and not R.AutoOff(id) and makers[rec.out] and makers[rec.out].recipeID == id then
			local d = { recipeID = id, rec = rec, prof = pname, picked = false, makers = makers }
			d.p = P.Profit(rec, makers)
			-- (0.47.0, Jon) a number of its own in the Crafts box wins over Auto keeps
			local own = CB.Char().autoCount and tonumber(CB.Char().autoCount[id])
			if CB.Window.Passes(d) then out[rec.out] = (own and own >= 1) and math.floor(own) or n end
		end
	end)
	return out
end

-- the lines and the queue: { id, target, auto, have, held, ah, short, recipe, crafts, status, why }
St.NEW_WAIT = 30
function St.Restock()
	if not CB.db then return {} end
	local lines = {}
	local makers = R.Makers()
	local all = {}
	local autos = St.AutoTargets(makers)
	for id, n in pairs(autos) do all[id] = { n, true } end
	for id, n in pairs(Targets()) do all[id] = { n, false } end -- (set by hand: wins)
	-- (an item Auto mode no longer lets through: its restock queue goes)
	for id in pairs(St.autoWas or {}) do
		if not all[id] and makers[id] then
			local q = R.Queued(makers[id].recipeID)
			if q and q.restock and (q.made or 0) == 0 then CB.Char().queue[makers[id].recipeID] = nil end
		end
	end
	St.autoWas = autos
	-- (0.57.0, Jon) a recipe new to Auto mode's list waits St.NEW_WAIT seconds, still on the list, before its mats
	-- are bought: a seller who cancels and lists again can make a craft look profitable for a moment
	St.autoSince = St.autoSince or {}
	local now = GetTime()
	for id in pairs(St.autoSince) do if not autos[id] then St.autoSince[id] = nil end end
	local soonest
	for id in pairs(autos) do
		if not St.autoSince[id] then St.autoSince[id] = now end
		local left = St.autoSince[id] + St.NEW_WAIT - now
		if left > 0 and (not soonest or left < soonest) then soonest = left end
	end
	if soonest then CB.After(soonest + 0.5, function() if St.Run then St.Run() end end) end
	-- (0.23.0, Jon) "Max stock value": the crafted goods held are worth that much already
	local over
	local cap = tonumber(CB.S().stockMaxValue)
	if cap and cap > 0 and CB.Sales and CB.Sales.Unsold then
		local _, worth = CB.Sales.Unsold(true)
		St.stockWorth = worth
		if worth >= cap then over = ("stock worth %s, your limit is %s"):format(Money(worth), Money(cap)) end
	else
		St.stockWorth = nil
	end
	St.full = over
	for id, t in pairs(all) do
		local target = t[1]
		local l = { id = id, target = target, auto = t[2] }
		l.have, l.held, l.ah = St.Count(id)
		l.short = math.max(0, target - l.have)
		local m = makers[id]
		if not m then
			l.status, l.why = "norecipe", "no recipe of this character makes it"
		elseif CB.BoP(id) then
			-- (0.40.0, Jon) binds when picked up: never stocked
			l.status, l.why = "bop", R.BOP_WHY
			local q = R.Queued(m.recipeID)
			if q and q.restock then CB.Char().queue[m.recipeID] = nil end
		else
			l.recipe = m.recipeID
			local make = math.max(1, m.rec.make or 1)
			local want = math.ceil(l.short / make)
			local q = R.Queued(m.recipeID)
			local ok, why = St.Pays(m.rec)
			if l.short <= 0 then
				l.status = "stocked"
				if q and q.restock then CB.Char().queue[m.recipeID] = nil end
			elseif not CB.S().stockOn then
				l.status = "off"
			elseif not ok then
				l.status, l.why = "nopay", why
				if q and q.restock then CB.Char().queue[m.recipeID] = nil
				elseif q and q.own then
					-- (0.75.0) ticked by hand, then raised to the target: back to the number ticked, which is made all the same
					q.crafts, q.own = q.own > 0 and q.own or nil, nil
					if R.Left(m.recipeID) <= 0 then CB.Char().queue[m.recipeID] = nil end
				end
			elseif over then
				-- (0.23.0, Jon) the stock is worth the limit already: nothing new until some sells; a restock
				-- already under way (a craft made) keeps its made count but asks for no more
				l.status, l.why = "full", over
				if q and q.restock and (q.crafts or 0) > (q.made or 0) then
					if CB.Log then CB.Log("restock", "held back %s: %s", CB.ItemLabel(id), over) end
					if (q.made or 0) == 0 then CB.Char().queue[m.recipeID] = nil else q.crafts = q.made end
				end
			elseif CB.Order.Paused() and not (q and R.Left(m.recipeID) > 0) then
				-- (0.42.0, Jon) Pause buying: selling down; nothing new is queued (what is queued already goes on)
				l.status, l.why = "sellingdown", "Pause new crafts is ticked"
			elseif CB.Order.Paused() then
				-- (0.66.0, Jon) a recipe ticked by hand while paused still means "make it": Auto mode's count,
				-- less what is held, not Crafts of each; a restock under way is not raised
				if t[2] and q and not q.restock and R.Left(m.recipeID) < want then q.crafts = (q.made or 0) + want end
				l.status, l.crafts = "queued", R.Left(m.recipeID)
			elseif t[2] and not q and now - (St.autoSince[id] or now) < St.NEW_WAIT then
				l.status = "new"
				l.why = ("new on the list: buying in %ds if the price holds"):format(math.ceil(St.autoSince[id] + St.NEW_WAIT - now))
			else
				l.status, l.crafts = "queued", want
				-- (crafts made so far count: the queue's Left is what is still to make)
				if not q then
					CB.Char().queue[m.recipeID] = { made = 0, at = time(), crafts = want, restock = true }
					if CB.Log then CB.Log("restock", "queued %d craft%s of %s: %d held of %d wanted", want, want > 1 and "s" or "", CB.ItemLabel(id), l.have, target) end
				elseif q.restock then
					q.crafts = (q.made or 0) + want
				elseif R.Left(m.recipeID) < want then
					q.own = q.own or q.crafts or 0 -- (what the owner ticked: 0 is Crafts of each)
					q.crafts = (q.made or 0) + want
				end
			end
		end
		lines[#lines + 1] = l
	end
	table.sort(lines, function(a, b) return CB.ItemLabel(a.id) < CB.ItemLabel(b.id) end)
	St.lines = lines
	return lines
end
local function QueueSig()
	local bits = {}
	for id, q in pairs(CB.Char().queue) do bits[#bits + 1] = id .. ":" .. tostring(q.crafts) .. ":" .. tostring(q.made) end
	table.sort(bits)
	return table.concat(bits, ",")
end
St.Run = UI.Throttled(function()
	if not CB.db then return end
	local before = QueueSig()
	St.Restock()
	if QueueSig() ~= before then R.Changed() end
	St.Draw()
end, 1)
CB.On("CB_RECIPES", function() if CB.S().autoOn then St.Run() end end)
CB.On("CB_OPTIONS", function() St.Run() end)
-- (the main window's filters change Auto mode's list: run again when it redraws)
do
	local W = CB.Window
	local was = W.Refresh
	W.Refresh = function(...) was(...); if CB.db and CB.S().autoOn then St.Run() end end
end
CB.On("CB_SALES", function() St.Run() end)
CB.On("CB_PRICES", function() St.Run() end)
CB.On("BAG_UPDATE_DELAYED", function() St.Run() end)
CB.On("CB_LOGIN", function() St.Run() end)

function St.SetTarget(id, n)
	n = math.floor(tonumber(n) or 0)
	if n > 0 then Targets()[id] = n else Targets()[id] = nil end
	local m = R.Makers()[id]
	if n <= 0 and m then
		local q = R.Queued(m.recipeID)
		if q and q.restock then CB.Char().queue[m.recipeID] = nil end
	end
	St.Restock()
	R.Changed()
end

-------------------------------------------------------------------------------
-- Own auctions: read when the house opens and after each post
-------------------------------------------------------------------------------

function St.ReadOwned()
	if not (C_AuctionHouse and C_AuctionHouse.QueryOwnedAuctions) then return false end
	-- (0.31.0: read whether or not you keep stock targets: the sale rate and the On AH column need it too)
	if G.Busy() then St.wantOwned = true return false end
	St.wantOwned = nil
	return G.Send(function() C_AuctionHouse.QueryOwnedAuctions({}) end)
end
function St.OnOwned()
	if not (CB.db and C_AuctionHouse.GetNumOwnedAuctions) then return end
	-- (0.79.2, Jon: a Tuxedo Jacket, a Crimson Silk Robe and a Cindercloth Robe that were up were "taken off" the
	-- ledger) nothing has been answered since the house opened: this list is not to be gone by. Read at the answer.
	St.ownedHeld = not G.Answering() or nil
	if St.ownedHeld then return end
	local counts, soldN = {}, {}
	local sold = Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
	local Sa = CB.Sales
	if Sa then Sa.owned = {} end
	for i = 1, C_AuctionHouse.GetNumOwnedAuctions() or 0 do
		local a = C_AuctionHouse.GetOwnedAuctionInfo(i)
		local id = a and a.itemKey and a.itemKey.itemID
		if id and not CB.Secret(id) and Sa and a.auctionID then
			-- (0.37.0) the price goes along: what a sale waiting in the mail is expected to bring
			local price = a.buyoutAmount or (a.unitPrice and (a.unitPrice * (a.quantity or 1)))
			if CB.Secret(price) then price = nil end
			if a.status == sold then Sa.SeenSold(a.auctionID, id, a.quantity or 1, price)
			else Sa.owned[a.auctionID] = { id = id, n = a.quantity or 1, price = price } end
		end
		if id and not CB.Secret(id) then
			if a.status ~= sold then counts[id] = (counts[id] or 0) + (a.quantity or 1)
			else soldN[id] = (soldN[id] or 0) + (a.quantity or 1) end
		end
	end
	local t = OnAHTable()
	local now = time()
	St.NoteExpired(now)
	-- (0.16.0) every item of yours, not only the stocked ones: the main window shows how many are up
	for id in pairs(t) do if not counts[id] and not soldN[id] then t[id] = nil end end
	for id in pairs(counts) do t[id] = { n = counts[id], sold = soldN[id], t = now } end
	for id in pairs(soldN) do t[id] = { n = counts[id] or 0, sold = soldN[id], t = now } end
	for id in pairs(Targets()) do if not t[id] then t[id] = { n = 0, t = now } end end
	Ch().onAHAt = now
	-- (0.54.0) the ledger's crafted goods against what you hold, now that the On AH count is fresh
	if CB.Sales and CB.Sales.Reconcile then CB.Sales.Reconcile() end
	CB.Fire("CB_ONAH")
	St.Run()
end
CB.On("OWNED_AUCTIONS_UPDATED", St.OnOwned, true) -- (a record: it runs while paused)
-- (0.38.1) An auction that has left the list without being sold or cancelled has expired: its items are on their
-- way back by mail. They count as in the mail at once (as a cancel's do), so Auto does not restock what is coming
-- back; opening the mailbox puts the true count. ch.ownedSeen[auctionID] = { id, n, ends, sold } is the last list.
function St.NoteExpired(now)
	local ch = Ch()
	local seen = ch.ownedSeen or {}
	local cur = {}
	local sold = Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
	for i = 1, C_AuctionHouse.GetNumOwnedAuctions() or 0 do
		local a = C_AuctionHouse.GetOwnedAuctionInfo(i)
		local id = a and a.itemKey and a.itemKey.itemID
		if id and a.auctionID and not CB.Secret(id) and not CB.Secret(a.auctionID) then
			local left = tonumber(a.timeLeftSeconds)
			local was = seen[a.auctionID]
			cur[a.auctionID] = { id = id, n = a.quantity or 1, sold = a.status == sold or nil,
				ends = left and (now + left) or (was and was.ends) }
		end
	end
	for aid, e in pairs(seen) do
		if not cur[aid] and not e.sold and (not e.ends or now >= e.ends - 120) then
			ch.inMail = ch.inMail or {}
			local m = ch.inMail[e.id] or { n = 0 }
			m.n, m.t = (m.n or 0) + e.n, now
			ch.inMail[e.id] = m
			if CB.Log then CB.Log("expired", "%d %s expired: counted as in the mail until you open the mailbox", e.n, CB.ItemLabel(e.id)) end
		end
	end
	ch.ownedSeen = cur
end
-- a cancel: never counted again here as expired. Crafting Buddy's own cancel is counted in the mail by Cancel.lua;
-- one made in the game's Auctions tab is counted here.
function St.ForgetOwned(auctionID)
	local ch = CB.db and Ch()
	local e = ch and ch.ownedSeen and ch.ownedSeen[auctionID]
	if not e then return end
	ch.ownedSeen[auctionID] = nil
	local Cn = CB.Cancel
	if e.sold or (Cn and Cn.sent and Cn.sent[auctionID]) then return end
	ch.inMail = ch.inMail or {}
	local m = ch.inMail[e.id] or { n = 0 }
	m.n, m.t = (m.n or 0) + e.n, time()
	ch.inMail[e.id] = m
end
if hooksecurefunc and C_AuctionHouse and C_AuctionHouse.CancelAuction then
	hooksecurefunc(C_AuctionHouse, "CancelAuction", function(auctionID) St.ForgetOwned(auctionID) end) -- (pause-exempt: a record, Core.lua "Pause")
end

CB.On("AUCTION_HOUSE_SHOW", function() St.wantOwned = true end)
CB.On("CB_PAUSED", function(on) if not on and G.open then St.wantOwned = true end end)
CB.On("AUCTION_HOUSE_AUCTION_CREATED", function() CB.After(1, function() St.wantOwned = true end) end)
CB.Every(1, function()
	if St.wantOwned and G.open and not (CB.Order.WantsGate and CB.Order.WantsGate()) then St.ReadOwned() end
end)

-------------------------------------------------------------------------------
-- The next step: buy, post or craft, one protected action per press
-------------------------------------------------------------------------------

function St.Step()
	CB.stepAt = GetTime() -- (the activity log marks what follows as done by the step key or the wheel)
	-- (0.56.0, Jon) at the mailbox: collect the next auction house mail. (0.58.1) Not at the auction house: a
	-- mailbox next to the auctioneer stays open to the game after you turn to the auctioneer (no MAIL_CLOSED), and
	-- the wheel collected mail there instead of posting [game, 0.58.0]
	local Sa = CB.Sales
	-- (0.58.1) with no auction house mail left, the press goes on to the other steps
	if Sa and Sa.mailOpen and not G.open and Sa.NextMail() then return Sa.TakeNextMail() end
	if G.open then
		-- (0.20.0, Jon) the order of the steps: post what is ready for sale, then craft (sellable crafts before the
		-- make-first parts: C.Next), then buy; reading prices for posting last. A purchase on its way finishes first.
		-- (0.14.1) a craft going on does not hold up posting or buying: they do not stop a craft [game, Jon]
		local O = CB.Order
		O.Build()
		-- (0.26.0, Jon) each step only when its Automation box is ticked
		local s = CB.S()
		local buy = s.autoBuy ~= false
		local Po = CB.Post
		local post = s.autoPost ~= false and Po and Po.On()
		if buy and O.inflight then return O.Press() end
		if post then Po.Expire() end -- (no answer: let it go)
		-- (0.53.2) a post that cannot be made (the item not found in the bags) no longer holds up crafting and buying
		if post and not Po.inflight and Po.Next() then
			local ok, why = Po.Press()
			if ok or why ~= "notfound" then return ok end
		end
		-- (0.22.0, Jon) Auto cancel: an auction others have undercut, after the posts
		local Cn = CB.Cancel
		if Po and Po.On() and Cn and s.cancelAuto and Cn.Next() then return Cn.Press() end
		if s.autoCraft ~= false and not CB.Crafter.Busy() then
			local t, _, closed = CB.Crafter.Next()
			if t or closed then return CB.Crafter.Press() end -- (closed: Press opens that profession first)
		end
		if buy and (O.prep or O.NextToRead()) then return O.Press() end
		-- (0.27.0) a post on its way: the wheel stays quiet (it said "a post is still on its way" at every tick)
		if post and Po.inflight and GetTime() - Po.inflight.at < Po.TIMEOUT then return false end
		if post and Po.NextToRead() then return Po.Press() end
		if CB.Crafter.Busy() then return false end -- (crafting, nothing else to do: quiet)
		if St.saidAt and GetTime() - St.saidAt < 5 then return false end -- (the wheel ticks fast: say it once)
		St.saidAt = GetTime()
		local _, why = CB.Crafter.Next()
		Print("nothing to buy%s now%s.", Po and Po.On() and " or post" or "", R.open and why and ("; nothing to craft: " .. why) or (not R.open and "; open your profession window to craft" or ""))
		return false
	end
	if CB.S().autoCraft == false then Print("crafting is not ticked under Automation in the settings.") return false end
	if R.open then return CB.Crafter.Press() end
	local _, _, closed = CB.Crafter.Next()
	if closed and CB.Crafter.OpenProfession(closed.prof) then return true end
	Print("open the auction house (buy, post) or a profession window (craft).")
	return false
end
function CraftingBuddy_StepPressed(keystate)
	if keystate == "up" then return end
	if CB.paused then return end -- (0.16.0) paused: see Core.lua, "Pause"
	if G.open and not CB.Awake() then return end -- (0.49.0, S20) asleep at the auction house: quietly nothing
	CB.Ask()
	St.Step()
end
BINDING_NAME_CRAFTINGBUDDY_STEP = "Crafting Buddy: the next step (buy, craft or post)"

-- the scroll wheel wants to step now: at the auction house, or with a profession window open
function St.WheelWanted()
	if not (CB.db and CB.S().stepWheel) then return false end
	if G.open and not CB.Awake() then return R.open and CB.Crafter.frame:IsShown() or false end -- (0.49.0, S20)
	if CB.Sales and CB.Sales.mailOpen and CB.Awake() then return true end -- (0.56.0: collecting at the mailbox)
	return (G.open or R.open) and true or false
end
-- (0.49.0, S20) the first window opened at the auction house starts what the house opening would have; the last
-- one closing gives the wheel back
CB.On("CB_AWAKE", function(on)
	CB.After(0, function() CB.Crafter.ApplyWheel() end)
	if on and G.open then St.ReadOwned() end
end)
CB.On("AUCTION_HOUSE_SHOW", function() CB.After(0, function() CB.Crafter.ApplyWheel() end) end)
CB.On("AUCTION_HOUSE_CLOSED", function() CB.After(0, function() CB.Crafter.ApplyWheel() end) end)
CB.On("MAIL_SHOW", function() CB.After(0, function() CB.Crafter.ApplyWheel() end) end)
CB.On("MAIL_CLOSED", function() CB.After(0, function() CB.Crafter.ApplyWheel() end) end)

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------

local SW, ROWS, ROW_H, ROWS_Y = 640, 12, 18, -92
local win = UI.Window("CraftingBuddyStock", { title = "Stock: keep crafted items stocked", width = SW, height = -ROWS_Y + ROWS * ROW_H + 40, x = -100, y = -80 })
win:EnableMouseWheel(true)
St.frame = win
local sui = { rows = {}, offset = 0 }
St.ui = sui

St.STATUS_TEXT = { stocked = "|cff00ff00stocked|r", queued = "|cffffd100restocking|r", nopay = "|cffff6060does not pay|r",
	norecipe = "|cffff8800no recipe|r", off = "|cff888888restocking off|r", full = "|cffff8800stock value full|r", new = "|cffffd100new: waiting 30s|r", bop = "|cffff4040binds on pickup|r",
	sellingdown = "|cffff8800paused: selling down|r" }

do
	UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", 12, -34, "Item:")
	local name = UI.Edit(win, "CraftingBuddyStockItem", 200, function() end, nil, "The item's name (or the start of it), or shift-click it from your bags.")
	name:SetPoint("TOPLEFT", 50, -30)
	UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", 262, -34, "Keep:")
	local n = UI.Edit(win, "CraftingBuddyStockCount", 40, function() end, nil, "How many to keep stocked (0 removes the target).")
	n:SetPoint("TOPLEFT", 300, -30)
	local set = UI.Button(win, "CraftingBuddyStockSet", "Set", 60, function()
		local id = St.Find(name:GetText())
		if not id then Print("no crafted item called '%s' (one your recipes make).", name:GetText()) return end
		St.SetTarget(id, n:GetText())
		Print("%s: keep %d stocked.", CB.ItemLabel(id), Targets()[id] or 0)
		St.Draw()
	end, "Sets the target for the item.")
	set:SetPoint("TOPLEFT", 350, -28)
	sui.name, sui.n = name, n
	sui.sum = UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", 12, -58, "")
	sui.sum:SetPoint("RIGHT", win, "RIGHT", -12, 0); sui.sum:SetJustifyH("LEFT")
	local heads = { { "Item", 0, 190 }, { "Keep", 195, 40, "RIGHT" }, { "Held", 240, 40, "RIGHT" }, { "On AH", 285, 45, "RIGHT" },
		{ "Short", 335, 40, "RIGHT" }, { "", 385, 230 } }
	St.COLS = heads
	for _, h in ipairs(heads) do
		local t = UI.Text(win, "GameFontNormalSmall", "TOPLEFT", 12 + h[2], ROWS_Y + 14, h[1])
		t:SetWidth(h[3]); t:SetJustifyH(h[4] or "LEFT")
	end
end

-- an item ID from a name, a link or a number: outputs of this character's recipes
function St.Find(text)
	text = CB.Trim(text or "")
	local id = tonumber(text) or tonumber(text:match("item:(%d+)"))
	if id then return id end
	local f = R.Find(text)
	return f and f.rec and f.rec.out or nil
end

local function Row(i)
	if sui.rows[i] then return sui.rows[i] end
	local row = CreateFrame("Button", "CraftingBuddyStockRow" .. i, win)
	row:SetSize(SW - 24, ROW_H)
	row:SetPoint("TOPLEFT", 12, ROWS_Y - (i - 1) * ROW_H)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.cells = {}
	for k, h in ipairs(St.COLS) do
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("LEFT", h[2], 0)
		fs:SetWidth(h[3]); fs:SetJustifyH(h[4] or "LEFT"); fs:SetWordWrap(false)
		row.cells[k] = fs
	end
	row:SetScript("OnEnter", function(self)
		local l = self.line
		if not l then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(CB.ItemLabel(l.id))
		GameTooltip:AddLine(("Keep %d. Held %d (bags, bank, mail), %d on the auction house."):format(l.target, l.held, l.ah), 1, 1, 1, true)
		if l.why then GameTooltip:AddLine("Not restocked: " .. l.why .. ".", 1, 0.5, 0.3, true) end
		if l.crafts then GameTooltip:AddLine(("%d craft(s) on the queue for it."):format(l.crafts), 0.8, 0.8, 0.8, true) end
		GameTooltip:AddLine("Click: put it in the boxes above to change the target.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row:SetScript("OnClick", function(self)
		if not self.line then return end
		sui.name:SetText(CB.ItemName(self.line.id) or tostring(self.line.id))
		sui.n:SetText(tostring(self.line.target))
	end)
	sui.rows[i] = row
	return row
end

function St.Draw()
	if not (CB.db and win:IsShown()) then return end
	local lines, waiting = {}, 0
	for _, l in ipairs(St.lines) do
		if l.auto and l.status ~= "queued" and l.status ~= "stocked" then waiting = waiting + 1 else lines[#lines + 1] = l end
	end
	sui.offset = math.max(0, math.min(sui.offset, #lines - ROWS))
	for i = 1, ROWS do
		local l = lines[sui.offset + i]
		local row = sui.rows[i] or (l and Row(i))
		if l then
			row.line = l
			local c = row.cells
			c[1]:SetText(CB.ItemLabel(l.id)); c[2]:SetText(tostring(l.target) .. (l.auto and " |cff888888(auto)|r" or "")); c[3]:SetText(tostring(l.held)); c[4]:SetText(tostring(l.ah))
			c[5]:SetText(l.short > 0 and ("|cffffffff%d|r"):format(l.short) or "|cff888888-|r")
			c[6]:SetText((St.STATUS_TEXT[l.status] or l.status) .. (l.crafts and (" (%d craft%s queued)"):format(l.crafts, l.crafts > 1 and "s" or "") or ""))
			row:Show()
		elseif row then
			row.line = nil
			row:Hide()
		end
	end
	local key = GetBindingKey and GetBindingKey("CRAFTINGBUDDY_STEP")
	local auto = CB.S().autoOn and ("|cffffd100Auto mode:|r %d of each recipe the filters show; %d %s. "):format(tonumber(CB.S().autoStock) or 3, waiting,
		(CB.Order.Paused() and "waiting: Pause new crafts is ticked, so nothing new is queued" or "waiting until they pay")) or ""
	local cap = tonumber(CB.S().stockMaxValue)
	if cap and cap > 0 then
		auto = (St.full and ("|cffff8800No new stock:|r %s. "):format(St.full) or ("Stock worth %s of your %s limit. "):format(Money(St.stockWorth or 0), Money(cap))) .. auto
	end
	sui.sum:SetText(auto .. ((#lines == 0 and not CB.S().autoOn) and "No targets yet: type an item and how many to keep, then Set."
		or ("Next step: %s%s."):format(key and ("the " .. key .. " key") or "/cb stepkey <key>", CB.S().stepWheel and " or the scroll wheel" or "")))
end
UI.OnShow(win, function() St.Restock(); St.Draw() end)
win:SetScript("OnMouseWheel", function(_, delta) sui.offset = math.max(0, sui.offset - delta * 3); St.Draw() end)

function St.Toggle() if win:IsShown() then win:Hide() else win:Show() end end
CB.Window.AddButton("CraftingBuddyStockButton", "Stock", 70, function() St.Toggle() end, "Stock targets: keep crafted items stocked, restocked by themselves after sales.")

CB.Command("stock", function(rest)
	local a = CB.Trim(rest)
	if a == "" then St.Toggle() return end
	local text, n = a:match("^(.-)%s+(%d+)$")
	local id = St.Find(text or a)
	if not id then Print("/cb stock <item> <n>: keep n of a crafted item stocked (0 removes it).") return end
	St.SetTarget(id, n or 0)
	Print("%s: keep %d stocked.", CB.ItemLabel(id), Targets()[id] or 0)
end, "stock [item n] - the Stock window, or keep n of a crafted item stocked")
CB.Command("stepkey", function(rest)
	local key = CB.Trim(rest):upper()
	if key == "" then Print("/cb stepkey <key>: binds the next-step key (buy, craft or post).") return end
	if InCombatLockdown and InCombatLockdown() then Print("not in combat.") return end
	SetBinding(key, "CRAFTINGBUDDY_STEP")
	if SaveBindings then SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1) end
	Print("%s does the next step.", key)
end, "stepkey <key> - the key that does the next step (buy, craft or post)")
