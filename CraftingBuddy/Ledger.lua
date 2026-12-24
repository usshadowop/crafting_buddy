--[[
	Crafting Buddy  -  the reagent ledger and the cost of what you make (FOUNDATION.md goal 8; Jon chose first in,
	first out, 2026-12-16).

	Lots in, per item: CraftingBuddyDB.ledger.lots[itemID] = { { q, c, s, t, ch }, ... } oldest first: q units at c
	copper each (nil: unknown), s the source ("ah" bought at the auction house, "vendor", "craft" made for the queue (for sale), "made" any other craft, "typed", "added" (0.45.0: dragged into "Add an item to sell"); a "?" after craft or made: partly guessed), t when,
	ch the character. In: every purchase at the Buy button (Order.lua), every purchase at a vendor (the game's
	BuyMerchantItem, hooked), every craft (Crafter.lua: a lot of the output at what its reagents cost). Out, first in
	first out: a craft takes its reagents' lots (this character's first), a sale takes the sold item's lots (Sales.lua).
	Units taken with no lot left (farmed, mailed in, bought before Crafting Buddy) have an unknown cost; /cb cost
	<item> <price> gives them one.

	Account-wide, tagged by character (Jon, 2026-12-16). The lots do not follow units that leave by other ways (sold
	to a vendor, mailed away, destroyed); the next craft or sale simply takes the oldest lots.
	CraftingBuddy.GetCost(itemID) (FOUNDATION.md section 11) is the unit cost of the next units out.
]]

local CB = _G.CraftingBuddy
local L = {}
CB.Ledger = L

local function DB()
	local db = CB.db
	if type(db.ledger) ~= "table" then db.ledger = {} end
	if type(db.ledger.lots) ~= "table" then db.ledger.lots = {} end
	if type(db.ledger.unknown) ~= "table" then db.ledger.unknown = {} end -- [itemID] = units taken with no lot (to price later)
	return db.ledger
end
L.DB = DB

-- units in at a unit cost (nil: unknown)
function L.Add(id, qty, unitCost, source, charKey)
	if not (CB.db and id and (tonumber(qty) or 0) > 0) then return end
	local lots = DB().lots
	lots[id] = lots[id] or {}
	table.insert(lots[id], { q = qty, c = unitCost, s = source or "?", t = time(), ch = charKey or CB.CharKey() })
	CB.Fire("CB_LEDGER", id)
end

-- Units out, first in first out (this character's lots first). Returns the cost of the units taken (known part),
-- how many had a known cost, and how many had none.
function L.Take(id, qty, charKey)
	if not (CB.db and id) then return 0, 0, qty or 0 end
	local list = DB().lots[id]
	local left = qty or 0
	local cost, known = 0, 0
	charKey = charKey or CB.CharKey()
	if list then
		for pass = 1, 2 do
			local i = 1
			while left > 0 and i <= #list do
				local lot = list[i]
				if pass == 2 or lot.ch == charKey then
					local take = math.min(left, lot.q)
					if lot.c then cost, known = cost + lot.c * take, known + take end
					left = left - take
					lot.q = lot.q - take
					if lot.q <= 0 then table.remove(list, i) else i = i + 1 end
				else
					i = i + 1
				end
			end
		end
		if #list == 0 then DB().lots[id] = nil end
	end
	local unknown = (qty or 0) - known
	if left > 0 then DB().unknown[id] = (DB().unknown[id] or 0) + left end
	CB.Fire("CB_LEDGER", id)
	return cost, known, unknown
end

-- the unit cost of the next units out (weighted over the lots in hand with a known cost), and the units in lots
function L.GetCost(id, charKey)
	if not (CB.db and id) then return nil end
	local list = DB().lots[id]
	if not list then return nil, 0 end
	charKey = charKey or CB.CharKey()
	local sum, n, total = 0, 0, 0
	for pass = 1, 2 do
		for _, lot in ipairs(list) do
			if (pass == 1) == (lot.ch == charKey) then
				total = total + lot.q
				if lot.c then sum, n = sum + lot.c * lot.q, n + lot.q end
			end
		end
	end
	if n == 0 then return nil, total end
	return sum / n, total
end

-- the interface Item Sniper may call (FOUNDATION.md section 11)
function CB.GetCost(itemID) return (L.GetCost(itemID)) end
function CB.IsCraftedGood(itemID) return CB.Recipes.IsCraftedGood(itemID) end
CB.VERSION = CB.Version()

-- (settings 2) older "craft" lots of what is not a queue output or a stock target become "made"
function L.MigrateCraftLots()
	if not CB.db then return 0 end
	local sell = {}
	if CB.Recipes and CB.Recipes.Each then
		CB.Recipes.Each(function(rid, rec) if rec.out and CB.Recipes.Queued(rid) then sell[rec.out] = true end end)
	end
	for _, ch in pairs(CB.db.chars or {}) do
		for id in pairs(type(ch.stock) == "table" and ch.stock or {}) do sell[id] = true end
	end
	local n = 0
	for id, list in pairs(DB().lots) do
		if not sell[id] then
			for _, lot in ipairs(list) do
				if lot.s == "craft" then lot.s = "made"; n = n + 1 elseif lot.s == "craft?" then lot.s = "made?"; n = n + 1 end
			end
		end
	end
	return n
end
CB.On("CB_LOADED", function() if CB.migrateLots then CB.migrateLots = nil; L.MigrateCraftLots() end end)

-- units of an item this character crafted with Crafting Buddy for the queue and still holds (its "craft" lots)
-- goods = true: also the "made" lots (a finished good, which no known recipe takes as a reagent, is for sale
-- however it was filed: 0.20.0, Jon's Phoenix Pants were filed "made" once their recipe left the queue)
function L.Crafted(id, charKey, goods)
	if not CB.db then return 0 end
	local me, n = charKey or CB.CharKey(), 0
	for _, lot in ipairs(DB().lots[id] or {}) do
		if lot.ch == me and type(lot.s) == "string" and (lot.s:find("^craft") or lot.s == "added" or (goods and lot.s:find("^made"))) then
			n = n + (lot.q or 0)
		end
	end
	return n
end

-- units in hand of an item according to the lots (every character)
function L.Units(id)
	local n = 0
	for _, lot in ipairs(CB.db and DB().lots[id] or {}) do n = n + lot.q end
	return n
end

-- a cost typed by hand: units taken earlier with no lot get it (their sales and crafts are priced again by
-- Sales.lua when it has them), and new lots with an unknown cost too
function L.SetCost(id, unitCost)
	local n = 0
	for _, lot in ipairs(DB().lots[id] or {}) do if not lot.c then lot.c, lot.s = unitCost, "typed"; n = n + lot.q end end
	local u = DB().unknown[id] or 0
	DB().unknown[id] = nil
	if CB.Sales and CB.Sales.Reprice then n = n + CB.Sales.Reprice(id, unitCost) end
	CB.Fire("CB_LEDGER", id)
	return n, u
end

-------------------------------------------------------------------------------
-- Purchases at a vendor: the game's BuyMerchantItem(index, quantity), hooked
-------------------------------------------------------------------------------

function L.OnMerchantBuy(index, qty)
	if not CB.db then return end
	local price, stack, _, extended = CB.MerchantItem(index)
	local id = GetMerchantItemID and GetMerchantItemID(index)
	price, stack = tonumber(price), tonumber(stack) or 1
	if not (id and price and price > 0 and extended ~= true) then return end
	qty = tonumber(qty) or stack
	-- the units only count for an item a recipe takes (thread, dye, vials)
	if CB.Order and CB.Order.IsReagent and not CB.Order.IsReagent(id) then return end
	L.Add(id, qty, price / stack, "vendor")
	if CB.Sales and CB.Sales.Spent then CB.Sales.Spent(id, qty, price / stack * qty, "vendor") end
	if CB.Log then CB.Log("vendor", "bought %d %s from a vendor for %s", qty, CB.ItemLabel(id), CB.Money(price / stack * qty)) end
end
if hooksecurefunc and type(_G.BuyMerchantItem) == "function" then hooksecurefunc("BuyMerchantItem", function(i, q) L.OnMerchantBuy(i, q) end) end -- (pause-exempt: a record, Core.lua "Pause")

CB.Command("cost", function(rest)
	local name, money = CB.Trim(rest):match("^(.-)%s+(%S+)$")
	local copper = money and CB.ParseMoney(money)
	local id = name and (tonumber(name) or tonumber(name:match("item:(%d+)")))
	if name and not id then
		local lname = name:lower()
		for itemID in pairs(DB().lots) do if (CB.ItemName(itemID) or ""):lower() == lname then id = itemID end end
		for itemID in pairs(DB().unknown) do if (CB.ItemName(itemID) or ""):lower() == lname then id = itemID end end
		if not id then
			CB.Recipes.Each(function(_, rec)
				if rec.out and (CB.ItemName(rec.out) or ""):lower() == lname then id = rec.out end
				for _, g in ipairs(rec.reagents or {}) do if (CB.ItemName(g.id) or ""):lower() == lname then id = g.id end end
			end)
		end
	end
	if not (id and copper) then
		local bits = {}
		for itemID, n in pairs(DB().unknown) do bits[#bits + 1] = ("%s (%d)"):format(CB.ItemLabel(itemID), n) end
		CB.Print("/cb cost <item> <price each>: gives units with no known cost a cost. Units used or sold with no cost so far: %s.", #bits > 0 and table.concat(bits, ", ") or "none")
		return
	end
	local n = L.SetCost(id, copper)
	CB.Print("%s: %s each from now on for the units with no cost (%d unit(s) priced).", CB.ItemLabel(id), CB.Money(copper), n)
end, "cost <item> <price> - give units with no known cost (farmed, mailed, older) a cost")
