--[[
	Crafting Buddy  -  prices: the ladder every price shown or bought at comes from, what a craft costs and earns, and
	what the queue needs (ported from Item Sniper's Craft.lua, 1.164.0: unitPrice, ahPrice, vendorPrice, unitCost,
	makeCost, profit, need, cost; Jon's rules: live first, TSM after; craft reagents when cheaper when both prices are
	known; a vendor-sold reagent is never bought at the auction house at or over the vendor's price).

	The ladder, nearest first:
	  AhPrice(id)    own reading of the lowest listing, while it is fresh (Reader.lua; "low")
	                 -> Item Sniper's lowest listing, when it has a fresh one (ItemSniper.Lowest, optional; "isn")
	                 -> TradeSkillMaster DBMinBuyout, DBMarket, DBRegionSaleAvg, the first with a value ("tsm")
	                 -> own reading up to three days old ("old")
	  VendorPrice(id) seen at a vendor's window ("seen") -> TSM VendorBuy ("tsm")
	  UnitPrice(id)  the lower of the two ("vendor" when the vendor wins)
	  UnitCost(id)   the cheaper of UnitPrice and making it with your own recipe (three deep), only with Craft
	                 reagents when cheaper on and both prices known
	Near(buy, cost) (0.91.0) buy every reagent of a craft as it is: that costs at most the owner's % over the cheapest way
]]

local CB = _G.CraftingBuddy
local P = {}
CB.Prices = P
local R = CB.Recipes

P.LIVE = 30 * 60      -- a reading this young is "live"
P.OLD = 3 * 86400     -- an older one still prices an item nothing else prices, up to this age
P.MAKE_DEPTH = 3
P.TSM_SOURCES = { "DBMinBuyout", "DBMarket", "DBRegionSaleAvg" }
P.SOURCE_TEXT = { low = "lowest listing", isn = "Item Sniper's lowest listing", tsm = "TSM", old = "an old reading", usual = "the usual price (the lowest listing looks like a bait)", vendor = "vendor", seen = "vendor", make = "made" }

-- the reading kept for an item at the house the prices are for: { low, qty, t } (low nil: none listed)
function P.Reading(id, house)
	local pdb = CB.prices
	if not (pdb and id) then return nil end
	local h = pdb[house or CB.House.PriceHouse()]
	return h and h.now and h.now[id] or nil
end

-- the auction house's price alone. Returns copper, its source and the reading's age (seconds) when it has one.
function P.AhPrice(id)
	if not id then return nil end
	local r = P.Reading(id)
	local now = time()
	local own = r and r.low and r.low > 0 and now - (r.t or 0) <= P.LIVE and r or nil
	-- Item Sniper's reading, when its build offers one: the fresher of the two wins
	local IS = CB.ItemSniper()
	if IS and type(IS.Lowest) == "function" then
		local ok, v, age = pcall(IS.Lowest, id)
		age = tonumber(age) or 0
		if ok and type(v) == "number" and v > 0 and v < 1e11 and age <= P.LIVE and (not own or age < now - (own.t or 0)) then return v, "isn", age end
	end
	if own then return own.low, "low", now - (own.t or 0) end
	for _, source in ipairs(P.TSM_SOURCES) do
		local v = CB.TSM(source, id)
		if v and v > 0 then return v, "tsm" end
	end
	if r and r.low and r.low > 0 and now - (r.t or 0) <= P.OLD then return r.low, "old", now - (r.t or 0) end
	return nil
end

-- What a vendor charges for a unit: seen at a vendor's window, else TSM's VendorBuy. nil when no vendor is known.
function P.VendorPrice(id)
	if not (id and CB.db) then return nil end
	local seen = CB.db.vendorBuy[id]
	if seen and (seen.unit or 0) > 0 then return seen.unit, "seen" end
	local v = CB.TSM("VendorBuy", id)
	if v and v > 0 then return v, "tsm" end
	return nil
end

-- the most an item may be bought for at the auction house when a vendor sells it: one copper under the vendor;
-- with "Buy vendor mats at the auction house over the vendor price" ticked (Jon, 2026-12-17: so everything can be
-- done without leaving the auction house), up to that % over the vendor's price
function P.VendorCap(id)
	local v = P.VendorPrice(id)
	if not v then return nil end
	if CB.db and CB.S().vendorOver then
		return math.floor(v * (1 + (tonumber(CB.S().vendorOverPct) or 0) / 100)), true
	end
	return math.max(0, math.floor(v) - 1), false
end

-- (0.58.0, Jon: recipes blinked in and out of the list as the lowest listing jumped between a bait and the real
-- price) The price a craft's cost and value are worked out at is steadier than the newest reading:
--   - the middle (median) of the readings of the last P.STEADY_SECS seconds (own and Item Sniper's, up to
--     P.STEADY_N of them), not only the newest one;
--   - a likely bait is left out, as Item Sniper's auto post does: a price more than P.BAIT_PCT % under the item's
--     usual lowest (History.Usual, the middle of 3 days of hourly lowest) gives way to the usual price. (0.65.0,
--     Jon) unless enough units are listed down there: then it is the new floor, and counts (Floor.lua).
-- This is for working out costs and profit only: buying still takes the cheapest listing when the queue needs it.
P.STEADY_SECS = 10 * 60
P.STEADY_N = 5
P.BAIT_PCT = 20
P.recent = {}
function P.Note(id, v, t)
	if not (id and v and v > 0) then return end
	t = t or time()
	local list = P.recent[id] or {}
	P.recent[id] = list
	local last = list[#list]
	if last and last.v == v and math.abs(last.t - t) < 2 then return end
	list[#list + 1] = { v = v, t = t }
	while #list > P.STEADY_N or (list[1] and list[1].t < time() - P.STEADY_SECS) do table.remove(list, 1) end
end
function P.Steady(id, v, source, age)
	if not v or (source ~= "low" and source ~= "isn") then return v, source end
	P.Note(id, v, time() - (age or 0))
	local vals = {}
	for _, x in ipairs(P.recent[id] or {}) do if x.t >= time() - P.STEADY_SECS then vals[#vals + 1] = x.v end end
	if #vals == 0 then vals[1] = v end
	table.sort(vals)
	local m = #vals
	local mid = m % 2 == 1 and vals[(m + 1) / 2] or (vals[m / 2] + vals[m / 2 + 1]) / 2
	local usual = CB.History and CB.History.Usual and CB.History.Usual(id)
	if usual and mid < usual * (1 - P.BAIT_PCT / 100) then
		local floor = CB.Floor and CB.Floor.Price(id, mid, time() - (age or 0))
		if floor then return floor, source end
		return usual, "usual"
	end
	return mid, source
end

-- the lower of the auction house's and the vendor's price, with its source and age
function P.UnitPrice(id)
	local price, source, age = P.AhPrice(id)
	price, source = P.Steady(id, price, source, age)
	local vendor = P.VendorPrice(id)
	if vendor and (not price or vendor < price) then return vendor, "vendor" end
	return price, source, age
end

-- What one unit of an item costs when made with rec: its reagents at UnitCost over how many the recipe makes; an
-- optional slot only with Count optional reagents. nil when a reagent has no price.
function P.MakeCost(rec, depth, makers)
	if not rec or (rec.make or 1) <= 0 then return nil end
	local optional = CB.S().optional
	local cost, any = 0, false
	for _, r in ipairs(rec.reagents or {}) do
		if not r.opt or optional then
			local p = P.UnitCost(r.id, (depth or 1) + 1, makers)
			if not p then return nil end
			cost, any = cost + p * (r.n or 0), true
		end
	end
	if not any then return nil end
	return cost / (rec.make or 1)
end

-- What a unit costs you: the cheaper of buying it and making it with your own recipe. Returns the price, "buy" or
-- "make", and the maker when making wins. Making wins only when both have a price (a thin reading never switches
-- the list by itself).
function P.UnitCost(id, depth, makers)
	local buy = P.UnitPrice(id)
	depth = depth or 1
	if not CB.S().makeSub or depth > P.MAKE_DEPTH then return buy, buy and "buy" or nil end
	makers = makers or R.Makers()
	local m = makers[id]
	local make = m and P.MakeCost(m.rec, depth, makers)
	-- (0.46.0, Jon) "Always craft reagents": made whenever its own reagents have a price, cheaper or not
	if make and CB.S().makeAlways then return make, "make", m end
	if make and buy and make < buy then return make, "make", m end
	return buy, buy and "buy" or nil
end

-- (0.91.0, Jon: "if the buy mats is only 10% more expensive than craft mats it will just buy mats") Is a craft with
-- every reagent bought as it is (buy) close enough to its cheapest way (cost) to skip making the reagents? One answer
-- for the whole craft, on the figures of the main window's row, so the row shows why. Only with "craft if cheaper".
function P.Near(buy, cost)
	local s = CB.S()
	if not (s.buyNear and s.makeSub and not s.makeAlways and buy and cost) then return false end
	return buy <= cost * (1 + (tonumber(s.buyNearPct) or 0) / 100) + 1e-6
end

-- seconds of crafting that units of an item take, its own made reagents included (depth as in UnitCost); nil when a
-- craft's length is not known
local function MakeSecs(id, units, depth, makers)
	local m = makers[id]
	local secs = m and CB.Crafter.TimeAbout(m.recipeID)
	if not secs then return nil end
	local crafts = units / (m.rec.make or 1)
	local total = secs * crafts
	for _, r in ipairs(m.rec.reagents or {}) do
		if (not r.opt or CB.S().optional) and makers[r.id] and select(2, P.UnitCost(r.id, depth + 1, makers)) == "make" then
			local more = MakeSecs(r.id, (r.n or 0) * crafts, depth + 1, makers)
			if not more then return nil end
			total = total + more
		end
	end
	return total
end

-- (0.91.0, Jon) the crafting time one craft saves when the reagents you can make are bought: seconds (nil: a length is
-- not known), and whether it has a reagent you can make at all
function P.SavedSecs(rec, makers)
	makers = makers or R.Makers()
	local total, any = 0, false
	for _, g in ipairs(rec and rec.reagents or {}) do
		if makers[g.id] and (not g.opt or CB.S().optional) then
			any = true
			local secs = MakeSecs(g.id, g.n or 0, 2, makers)
			total = total and secs and total + secs or nil
		end
	end
	return any and total or nil, any
end

-- (0.46.0, Jon) the cost of one craft both ways, for the main window's two columns: buy = every reagent bought as it
-- is (the bolts); make = each reagent one of your recipes makes made from its own reagents (the cloth), the rest
-- bought. make is nil when no reagent is one you can make. Both include the posting cost, as Cost does.
function P.CostWays(rec, makers)
	if not (rec and rec.out) then return nil end
	makers = makers or R.Makers()
	local optional = CB.S().optional
	local buy, make, any = 0, 0, false
	for _, g in ipairs(rec.reagents or {}) do
		if not g.opt or optional then
			local b = P.UnitPrice(g.id)
			local m = makers[g.id]
			local mk = m and P.MakeCost(m.rec, 2, makers)
			if m then any = true end
			if buy then buy = b and (buy + b * (g.n or 0)) or nil end
			if make then
				local u = mk or (not m and b) or nil
				make = u and (make + u * (g.n or 0)) or nil
			end
		end
	end
	local listing = CB.Sales and CB.Sales.ListingCost and CB.Sales.ListingCost(rec.out) * (rec.make or 1) or 0
	return buy and (buy + listing) or nil, (any and make) and (make + listing) or nil, any
end

-- What one craft earns: value = output at UnitPrice x how many it makes, after the cut; cost = reagents at
-- UnitCost; profit = value - cost (only when everything has a price); margin = profit / cost. near (0.91.0): the
-- reagents it would make are bought instead (P.Near), and cost is that; over = how much dearer that is, as a fraction.
function P.Profit(rec, makers)
	if not (rec and rec.out) then return nil end
	local outPrice, outSource = P.UnitPrice(rec.out)
	local r = { outPrice = outPrice, outSource = outSource, cost = 0, unpriced = 0 }
	if outPrice then r.value = CB.House.Net(outPrice * (rec.make or 1)) else r.noValue = true end
	local optional = CB.S().optional
	makers = makers or (CB.S().makeSub and R.Makers() or nil)
	local buyAll = 0
	for _, g in ipairs(rec.reagents or {}) do
		if not g.opt or optional then
			local p, how = P.UnitCost(g.id, 2, makers)
			if p then r.cost = r.cost + p * (g.n or 0); if how == "make" then r.made = (r.made or 0) + 1 end
			else r.unpriced = r.unpriced + 1 end
			local b = how == "make" and P.UnitPrice(g.id) or how == "buy" and p
			buyAll = buyAll and b and buyAll + b * (g.n or 0) or nil
		end
	end
	if r.unpriced > 0 then r.cost = nil end
	-- (0.32.0, Jon) the cost includes posting: the deposits lost on listings that do not sell (Sales.ListingCost)
	r.listing = CB.Sales and CB.Sales.ListingCost and CB.Sales.ListingCost(rec.out) * (rec.make or 1) or 0
	if r.cost then
		r.cost = r.cost + r.listing
		if r.made and buyAll and P.Near(buyAll + r.listing, r.cost) then
			r.near, r.over = true, r.cost > 0 and (buyAll + r.listing) / r.cost - 1 or 0
			r.cost, r.made = buyAll + r.listing, nil
		end
	end
	if r.value and r.cost then
		r.profit = r.value - r.cost
		if r.cost > 0 then r.margin = r.profit / r.cost end
	end
	return r
end

-- TradeSkillMaster's region sale rate of an item (0 to 1), or nil
function P.SaleRate(id)
	if not id then return nil end
	local v = CB.TSMFraction("DBRegionSaleRate", id)
	return (type(v) == "number" and v >= 0) and v or nil
end

-- the Profit cell's text: green when it pays, red when it loses, grey "?" when something has no price
function P.ProfitText(p)
	if not (p and p.profit) then return "|cff888888?|r" end
	if p.profit >= 0 then return "|cff00ff00" .. CB.Money(p.profit) .. "|r" end
	return "|cffff4040" .. CB.Money(p.profit) .. "|r"
end

-------------------------------------------------------------------------------
-- What you have of an item: bags, the bank as last read, and what you bought that is still in the mail
-------------------------------------------------------------------------------

P.MAIL_KEEP = 31 * 86400
function P.Have(id)
	local held = CB.InBags(id)
	local bank = CB.Bank and CB.Bank.Count(id) or 0
	local mail = 0
	local ch = CB.db and CB.Char()
	local m = ch and ch.inMail and ch.inMail[id]
	if m and time() - (m.t or 0) > P.MAIL_KEEP then ch.inMail[id], m = nil, nil end
	if m then mail = m.n or 0 end
	return held + bank + mail, held + bank, mail
end

-------------------------------------------------------------------------------
-- What the queue needs
-------------------------------------------------------------------------------

-- The reagents of the queued recipes for the crafts still to make: need[itemID] = units, the IDs in the order first
-- met, and the plan: plan.crafts[recipeID] = crafts of an intermediate to make first (plan.order lists them),
-- plan.made[itemID] = units of an intermediate the queue takes, plan.makers. A reagent your own recipe makes:
--   * cheaper made than bought (both priced): its own reagents go on the list for what you do not hold of it;
--   * otherwise it is bought, less what you hold, less what the reagents you already hold for it can make (so
--     materials in your bags are never left idle while the finished reagent is bought).
-- (0.91.0) A recipe whose reagents are bought because that is close enough (P.Near) takes the second way for them.
function P.Need()
	local need, order = {}, {}
	local plan = { crafts = {}, order = {}, made = {} }
	local makeSub = CB.S().makeSub
	local makers = makeSub and R.Makers() or {}
	plan.makers = makers
	local optional = CB.S().optional
	local counted, spent = {}, {} -- (counted[id]: what is left of what you hold of an item, shared by the recipes that take it; spent: units of held mats promised already)
	local near = false
	local function add(id, units, depth, buying)
		local m = makeSub and depth <= P.MAKE_DEPTH and makers[id]
		if m then
			local how = buying and "buy" or select(2, P.UnitCost(id, depth, makers))
			-- (0.41.1) what you hold of it is shared by every recipe that takes it: each takes from what is left.
			-- (Before, only the first recipe got any: the next one made all it took again, and so on without end.)
			if not counted[id] then counted[id] = P.Have(id) end
			local use = math.min(counted[id], units)
			counted[id] = counted[id] - use
			local short = units - use
			plan.made[id] = (plan.made[id] or 0) + units
			if short <= 0 then return end
			local crafts = math.ceil(short / (m.rec.make or 1))
			if how ~= "make" then
				-- bought: but make what the materials already held allow
				local can = nil
				for _, r in ipairs(m.rec.reagents or {}) do
					if (not r.opt or optional) and (r.n or 0) > 0 then
						local held = P.Have(r.id) - (spent[r.id] or 0)
						local c = math.max(0, math.floor(held / r.n))
						if not can or c < can then can = c end
					end
				end
				can = math.min(can or 0, crafts)
				if can > 0 then
					for _, r in ipairs(m.rec.reagents or {}) do
						if not r.opt or optional then spent[r.id] = (spent[r.id] or 0) + r.n * can end
					end
				end
				local buyUnits = short - can * (m.rec.make or 1)
				crafts = can
				if buyUnits > 0 then
					if not need[id] then order[#order + 1] = id end
					need[id] = (need[id] or 0) + buyUnits
				end
				if crafts <= 0 then return end
				if not plan.crafts[m.recipeID] then plan.order[#plan.order + 1] = m.recipeID end
				plan.crafts[m.recipeID] = (plan.crafts[m.recipeID] or 0) + crafts
				return -- (its materials are held already: nothing to buy for them)
			end
			if not plan.crafts[m.recipeID] then plan.order[#plan.order + 1] = m.recipeID end
			plan.crafts[m.recipeID] = (plan.crafts[m.recipeID] or 0) + crafts
			for _, r in ipairs(m.rec.reagents or {}) do
				if not r.opt or optional then add(r.id, r.n * crafts, depth + 1) end
			end
			return
		end
		if not need[id] then order[#order + 1] = id end
		need[id] = (need[id] or 0) + units
	end
	R.Each(function(id, rec)
		local left = R.Left(id)
		if left > 0 and R.Held(id) then plan.held = plan.held or {}; plan.held[id] = true; left = 0 end
		if left > 0 then
			local buying = makeSub and CB.S().buyNear and (P.Profit(rec, makers) or {}).near
			near = near or buying
			for _, r in ipairs(rec.reagents or {}) do
				if not r.opt or optional then add(r.id, r.n * left, 1, buying) end
			end
		end
	end)
	-- (0.91.0) one recipe can now buy a reagent another makes: the held materials promised to the first are not there
	-- for the second, so they count as needed too
	if near then for id, n in pairs(spent) do if need[id] then need[id] = need[id] + n end end end
	P.plan = plan
	return need, order, plan
end

-- "66 Bolt of Mageweave, 3 Bolt of Silk Cloth": what is to be made first; "" when nothing
function P.PlanText(plan, max)
	plan = plan or P.plan
	if not (plan and #plan.order > 0) then return "" end
	local bits = {}
	max = math.min(max or #plan.order, #plan.order)
	for i = 1, max do
		local rid = plan.order[i]
		local rec = R.Get(rid)
		bits[#bits + 1] = ("%d %s"):format(plan.crafts[rid] * ((rec and rec.make) or 1), rec and rec.name or ("recipe " .. rid))
	end
	return table.concat(bits, ", ") .. (#plan.order > max and ", ..." or "")
end

-- The materials cost of the queue: total = every unit it needs at UnitPrice; toBuy = the units you do not hold;
-- rows per reagent; unpriced = reagents with no price (left out of both sums). nil when nothing is queued.
function P.Cost()
	local need, order = P.Need()
	if #order == 0 then return nil end
	local rows, total, toBuy, unpriced = {}, 0, 0, 0
	for _, id in ipairs(order) do
		local price, source = P.UnitPrice(id)
		local have = P.Have(id)
		local row = { id = id, need = need[id], have = have, price = price, source = source }
		if price then
			row.cost = price * need[id]
			total = total + row.cost
			toBuy = toBuy + price * math.max(0, need[id] - have)
		else
			unpriced = unpriced + 1
		end
		rows[#rows + 1] = row
	end
	return { total = total, toBuy = toBuy, rows = rows, unpriced = unpriced }
end

-- When the prices were read: over every item this character's recipes name, the newest and oldest live reading
-- (own or Item Sniper's), how many items have one, how many items there are.
function P.ReadAt()
	local seen, total, live, newest, oldest = {}, 0, 0, nil, nil
	local function look(id)
		if not id or seen[id] then return end
		seen[id] = true
		total = total + 1
		local _, source, age = P.AhPrice(id)
		if (source == "low" or source == "isn") and age then
			live = live + 1
			if not newest or age < newest then newest = age end
			if not oldest or age > oldest then oldest = age end
		end
	end
	R.Each(function(_, rec)
		look(rec.out)
		for _, g in ipairs(rec.reagents or {}) do look(g.id) end
	end)
	return newest, oldest, live, total
end

function P.ReadAtText()
	local newest, oldest, live, total = P.ReadAt()
	if total == 0 then return "|cff888888Prices: no recipes read yet.|r" end
	if not newest then return ("|cffff8800No live price for the %d items yet: TSM, vendor or old readings only.|r"):format(total) end
	local t = ("|cffffd100Prices read|r %s ago (%s)"):format(CB.Ago(newest), date("%H:%M", time() - newest))
	if oldest and oldest - newest >= 60 then t = t .. (", oldest %s"):format(CB.Ago(oldest)) end
	return t .. ("; |cff888888%d of %d live|r"):format(live, total)
end

-------------------------------------------------------------------------------
-- Vendor prices, as seen at a vendor's window (every item it sells for gold alone)
-------------------------------------------------------------------------------

function P.ReadMerchant()
	if not (CB.db and GetMerchantNumItems) then return 0 end
	local n = 0
	for i = 1, GetMerchantNumItems() or 0 do
		local price, stack, avail, extended = CB.MerchantItem(i)
		local id = GetMerchantItemID and GetMerchantItemID(i)
		if not id and GetMerchantItemLink then
			local link = GetMerchantItemLink(i)
			id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
		end
		price, stack = tonumber(price), tonumber(stack)
		if id and price and price > 0 and stack and stack > 0 and extended ~= true then
			local was = CB.db.vendorBuy[id]
			local unit = price / stack
			CB.db.vendorBuy[id] = { unit = unit, t = time(), limited = (tonumber(avail) or -1) >= 0 or nil }
			if not was or was.unit ~= unit then n = n + 1 end
		end
	end
	if n > 0 then CB.Fire("CB_PRICES") end
	return n
end
CB.On("MERCHANT_SHOW", function() P.ReadMerchant() end)
CB.On("MERCHANT_UPDATE", function() P.ReadMerchant() end)

CB.AddOption({ header = "Recipes and costs" })
CB.AddOption({ key = "makeEach", kind = "number", label = "Crafts of each", default = 1, min = 1, max = 9999, width = 50,
	help = "How many times a recipe is queued when you tick it, unless you type a number of its own in its Crafts box." })
CB.AddOption({ key = "optional", kind = "check", label = "Count optional reagents", default = false,
	help = "The game's optional reagent slots count towards the cost and the shopping order too. Unticked, only what a recipe needs is counted." })
CB.AddOption({ key = "makeSub", kind = "check", label = "Craft reagents when cheaper", default = true,
	help = "A reagent one of your own recipes makes (a bolt from cloth) is costed both ways, bought at today's price or made from its own reagents, and made when that is cheaper. Only when both prices are known, so a thin reading never switches it by itself. Untick it (and Always craft reagents) to buy the reagents as they are: the bolts, not the cloth." })
CB.AddOption({ key = "makeAlways", kind = "check", label = "Always craft reagents", default = false,
	help = "A reagent one of your own recipes makes (a bolt from cloth) is always made from its own reagents, even when buying it is cheaper: the cloth is bought, not the bolts. Needs Craft reagents when cheaper ticked too. The main window's Reagents button switches between the three: cheaper, always buy, always craft." })
CB.AddOption({ key = "buyNear", kind = "check", label = "Buy made reagents when close in price", default = false,
	help = "When buying a craft's reagents as they are (Buy mats: the bolts) costs at most the percentage below more than the cheapest way (Craft mats: the cloth), they are bought and the crafting time is saved. Checked per recipe, at today's prices. Materials you already hold for them are still used. The dearer cost counts in Cost and Profit. Works with Reagents: craft if cheaper." })
CB.AddOption({ key = "buyNearPct", kind = "number", label = "Close in price: up to % more", default = 10, min = 0, max = 1000, width = 50,
	help = "How much more buying may cost than crafting, as a percentage of the craft's cost, before the reagents are crafted after all. 10: Craft mats at 10g, bought up to 11g." })
