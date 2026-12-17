--[[
	Crafting Buddy  -  its own price reader (FOUNDATION.md goal 2).

	Item Sniper only reads what is on its watch list; Crafting Buddy wants every reagent and every output of every
	recipe (hundreds of items). The one lever is batching: C_AuctionHouse.SearchForItemKeys takes up to 100 keys for
	one request [doc, game], and each answer row (GetBrowseResults) carries the lowest price and the units listed.
	So a full read of 500 items is five requests.

	* While the auction house is open and "Read prices" is on, a pass starts when it opens and every "Read every"
	  minutes after: all the items this character's recipes name, plus the shopping order's, less those Item Sniper
	  read in the last interval (ItemSniper.Lowest, when its build has it). One request at a time, at most one every
	  1.5 s, and only when the gate is free (Gate.lua: never while Item Sniper scans, another addon sends, your hand is
	  on the game's window, or a purchase of ours is on its way).
	* Keys: Forever files commodities under a key that carries the item level [game] (a level-0 key is a different,
	  empty key). The level is taken from an answer once one has come (kept in CraftingBuddyPricesDB.keyLevel), else
	  from C_Item.GetItemInfo's item level.
	* An answer row with units: a reading { low, qty, t } and an hour in the history (History.lua). A row with 0 units
	  is ignored (the first answer may carry zero quantities [unverified]). An item of ours missing from a full answer
	  is read as "none listed" only when its key's level was learned from an earlier answer (else the key may just be
	  wrong). Browse answers to anyone else's request are read too, for the items we follow: free readings.
	* An answer that does not come in 6 s is given up.
]]

local CB = _G.CraftingBuddy
local G = CB.Gate
local Rd = { pass = nil, pending = nil, lastSend = -100, lastPass = nil }
CB.Reader = Rd

Rd.BATCH = 100
Rd.SPACING = 1.5
Rd.TIMEOUT = 6

CB.AddOption({ header = "Prices" })
CB.AddOption({ key = "readOn", kind = "check", label = "Read prices at the auction house", default = true,
	help = "While the auction house is open, Crafting Buddy reads the lowest price and the units listed of every reagent and every output of your recipes, 100 items a request, and keeps three weeks of it by the hour. It stands back whenever Item Sniper is scanning, another addon is using the auction house, or you are using the game's auction house window. Note: like any addon search, a reading replaces what the game's Browse tab lists." })
CB.AddOption({ key = "readEvery", kind = "number", label = "Read every (minutes)", default = 10, min = 2, max = 120, width = 40,
	help = "How often the prices are read again while the auction house stays open. A full read of 500 items is five requests." })

local function Pdb()
	local pdb = CB.prices
	if type(pdb.keyLevel) ~= "table" then pdb.keyLevel = {} end
	return pdb
end

-- the items to read: every reagent (and alternative) and output of this character's recipes, and the order's
function Rd.Items()
	local set, list = {}, {}
	local function add(id) if id and not set[id] then set[id] = true; list[#list + 1] = id end end
	CB.Recipes.Each(function(_, rec)
		add(rec.out)
		for _, g in ipairs(rec.reagents or {}) do
			add(g.id)
			for _, a in ipairs(g.alts or {}) do add(a) end
		end
	end)
	if CB.Order and CB.Order.Items then for _, id in ipairs(CB.Order.Items()) do add(id) end end
	table.sort(list)
	return list, set
end

-- Item Sniper read it lately (its reading is as good as ours)
local function ItemSniperFresh(id, within)
	local IS = CB.ItemSniper()
	if not (IS and type(IS.Lowest) == "function") then return false end
	local ok, v, age = pcall(IS.Lowest, id)
	return ok and type(v) == "number" and v > 0 and tonumber(age) and age < within or false
end

function Rd.Key(id)
	local lvl = Pdb().keyLevel[id]
	if not lvl and C_Item and C_Item.GetItemInfo then lvl = select(4, C_Item.GetItemInfo(id)) end
	return C_AuctionHouse.MakeItemKey(id, tonumber(lvl) or 0)
end

-- start a pass now (force: even if one ran lately)
function Rd.Start(force)
	if not (CB.db and CB.S().readOn and G.open) then return false end
	local every = (tonumber(CB.S().readEvery) or 10) * 60
	if not force and Rd.lastPass and time() - Rd.lastPass < every then return false end
	local items = Rd.Items()
	local todo = {}
	for _, id in ipairs(items) do
		if not ItemSniperFresh(id, every) then todo[#todo + 1] = id end
	end
	local batches = {}
	for i = 1, #todo, Rd.BATCH do
		local b = {}
		for j = i, math.min(i + Rd.BATCH - 1, #todo) do b[#b + 1] = todo[j] end
		batches[#batches + 1] = b
	end
	Rd.pass = { batches = batches, next = 1, items = #todo, read = 0, started = time() }
	Rd.lastPass = time()
	return true
end

-- a reading of one item
function Rd.Record(id, low, qty, t)
	t = t or time()
	local ht = CB.History.HouseTable()
	ht.now[id] = { low = low, qty = qty or 0, t = t }
	CB.History.Add(id, low, qty, t)
end

-- the batch answer, or anyone's browse answer
function Rd.OnBrowse()
	if not (CB.db and C_AuctionHouse and C_AuctionHouse.GetBrowseResults) then return end
	local rows = C_AuctionHouse.GetBrowseResults() or {}
	local _, follow = Rd.Items()
	local p = Rd.pending
	local seen = {}
	local now = time()
	local got = 0
	for _, row in ipairs(rows) do
		local key = row.itemKey
		local id = key and key.itemID
		if id and follow[id] and (row.totalQuantity or 0) > 0 and (row.minPrice or 0) > 0 and not CB.Secret(row.minPrice) then
			if not seen[id] then
				Rd.Record(id, row.minPrice, row.totalQuantity, now)
				got = got + 1
			end
			seen[id] = true
			Pdb().keyLevel[id] = key.itemLevel or 0
		end
	end
	if p then
		local full = not C_AuctionHouse.HasFullBrowseResults or C_AuctionHouse.HasFullBrowseResults()
		if full then
			for _, id in ipairs(p.ids) do
				if not seen[id] and Pdb().keyLevel[id] ~= nil then Rd.Record(id, nil, 0, now) end
			end
			if Rd.pass then Rd.pass.read = Rd.pass.read + #p.ids end
			Rd.pending = nil
		end
	end
	if got > 0 or p then CB.Fire("CB_PRICES") end
end
CB.On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function() Rd.OnBrowse() end)
CB.On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function() Rd.OnBrowse() end)

-- one step: send the next batch when the gate is free
function Rd.Step()
	if not (CB.db and G.open) then return end
	local now = GetTime()
	if Rd.pending then
		if now - Rd.pending.at > Rd.TIMEOUT then Rd.pending = nil else return end
	end
	if not Rd.pass then Rd.Start(false); if not Rd.pass then return end end
	local pass = Rd.pass
	if pass.next > #pass.batches then
		Rd.pass = nil
		CB.Fire("CB_PRICES")
		return
	end
	if now - Rd.lastSend < Rd.SPACING then return end
	if CB.Order and CB.Order.WantsGate and CB.Order.WantsGate() then return end -- (the shopping order's reads come first)
	local why = G.Busy()
	Rd.waiting = why
	if why then return end
	local ids = pass.batches[pass.next]
	local keys = {}
	for _, id in ipairs(ids) do keys[#keys + 1] = Rd.Key(id) end
	local sorts = { { sortOrder = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0, reverseSort = false } }
	Rd.pending = { ids = ids, at = now }
	Rd.lastSend = now
	pass.next = pass.next + 1
	if not G.Send(function() C_AuctionHouse.SearchForItemKeys(keys, sorts) end) then Rd.pending = nil end
end
CB.Every(0.25, function() Rd.Step() end)

CB.On("AUCTION_HOUSE_SHOW", function() Rd.pending = nil; CB.After(1, function() Rd.Start(false) end) end)
CB.On("AUCTION_HOUSE_CLOSED", function() Rd.pass, Rd.pending = nil, nil end)

-- a line on what the reader is doing, for the main window
function Rd.StatusText()
	if not CB.S().readOn then return "|cff888888Reading prices is off (options).|r" end
	if not G.open then return nil end
	local p = Rd.pass
	if p then
		local t = ("|cffffd100Reading prices:|r %d of %d items"):format(p.read, p.items)
		if Rd.waiting and not Rd.pending then t = t .. (" |cff888888(waiting: %s)|r"):format(G.REASON[Rd.waiting] or Rd.waiting) end
		return t
	end
	if Rd.lastPass then return ("|cff888888Prices read; next read in %s.|r"):format(CB.Ago(math.max(0, (tonumber(CB.S().readEvery) or 10) * 60 - (time() - Rd.lastPass)))) end
	return nil
end

CB.Command("read", function(rest)
	local a = CB.Trim(rest):lower()
	if a == "prices" or a == "now" then
		if not G.open then CB.Print("open the auction house first.") return end
		if not CB.S().readOn then CB.Print("Read prices is off in the options.") return end
		Rd.Start(true)
		CB.Print("reading the prices of %d item(s) now (%d request(s)).", Rd.pass.items, #Rd.pass.batches)
		return
	end
	local pname, n, new = CB.Recipes.Read()
	if pname then CB.Print("%s read, %d recipe(s) (%d new).", pname, n, new) else CB.Print("open one of your profession windows first (or /cb read prices at the auction house).") end
end, "read [prices] - read the open profession window now / read the auction house prices now")
