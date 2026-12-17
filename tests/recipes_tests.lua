-- Recipes.lua and Prices.lua: reading the profession window, the queue, the price ladder, the plan.
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local R, P = CB.Recipes, CB.Prices

print("== recipes are read from the open profession window, learned ones only, never dropped")
do
	W.profs = { { name = "Tailoring", rank = 75, max = 150, line = 197 } }
	W.chat = {}
	W.openTrade({ name = "Tailoring", skill = 75, max = 150, line = 197, recipes = {
		[2963] = W.recipe(2963, "Bolt of Linen Cloth", 2996, 1, { { 2589, 2 } }, { diff = 3 }),
		[3915] = W.recipe(3915, "Brown Linen Shirt", 4344, 1, { { 2996, 1 }, { 2320, 1 } }, { diff = 0 }),
		[9999] = W.recipe(9999, "Not learned", 2589, 1, {}, { learned = false }),
	} })
	local ch = CB.Char()
	local tail = ch.profs.Tailoring
	check(tail and tail.recipes[2963] and tail.recipes[3915] and not tail.recipes[9999], "two learned recipes read, not the one not learned")
	check(tail.recipes[3915].reagents[1].id == 2996 and tail.recipes[3915].reagents[2].id == 2320, "with their reagents")
	check(tail.skill == 75 and tail.max == 150 and tail.line == 197, "and the skill")
	check(lastChat("Tailoring read, 2 recipe%(s%) known %(2 new%)") ~= nil, "chat says so")
	-- a later read with one recipe filtered away keeps it
	W.trade.recipes[2963] = nil
	W.fire("TRADE_SKILL_LIST_UPDATE"); W.run(3)
	check(tail.recipes[2963] ~= nil, "a recipe missing from a later read is kept")
	W.closeTrade()
end

print("== crafting stations: the game's answer, else the shipped guess")
do
	W.profs[2] = { name = "Blacksmithing", rank = 100, max = 150, line = 164 }
	W.items[2840] = { name = "Copper Bar", commodity = true, ilvl = 5 }
	W.items[2862] = { name = "Rough Sharpening Stone", commodity = true, ilvl = 5 }
	W.items[2835] = { name = "Rough Stone", commodity = true, ilvl = 5 }
	W.items[2844] = { name = "Copper Mace", equipment = true, ilvl = 9 }
	W.items[3470] = { name = "Rough Grinding Stone", commodity = true, ilvl = 5 }
	W.openTrade({ name = "Blacksmithing", skill = 100, max = 150, line = 164, recipes = {
		[2737] = W.recipe(2737, "Copper Mace", 2844, 1, { { 2840, 6 } }, { reqs = { { name = "Anvil", met = false, type = 0 } } }),
		[2660] = W.recipe(2660, "Rough Sharpening Stone", 2862, 1, { { 2835, 1 } }),
		[3326] = W.recipe(3326, "Rough Grinding Stone", 3470, 1, { { 2835, 2 } }),
		[2738] = W.recipe(2738, "Copper Axe", 2844, 1, { { 2840, 7 } }),
	} })
	local bs = CB.Char().profs.Blacksmithing.recipes
	check(bs[2737].station == "Anvil" and bs[2737].stationSrc == "game", "the game's requirement names the station")
	check(bs[2738].station == "Anvil" and bs[2738].stationSrc == "table", "without it, blacksmithing is guessed at an anvil")
	check(bs[2660].station == nil and bs[3326].station == nil, "sharpening and grinding stones need none")
	W.closeTrade()
	W.chat = {}
	W.trade = { name = "Blacksmithing", recipes = { [2737] = W.recipe(2737, "Copper Mace", 2844, 1, { { 2840, 6 } }, { reqs = { { name = "Anvil", met = true, type = 0 } } }) } }
	W.slash("check")
	check(lastChat("Its requirements: Anvil %(type 0, met true%)") ~= nil, "/cb check prints the requirements the game hands over")
	W.trade = nil
end

print("== professions: one the game no longer lists is dropped with its queue")
do
	R.Pick(2737, true)
	check(R.Queued(2737) ~= nil, "Copper Mace queued")
	W.profs[2] = nil
	W.fire("SKILL_LINES_CHANGED")
	check(CB.Char().profs.Blacksmithing == nil and R.Queued(2737) == nil, "Blacksmithing dropped, and its queue entry")
	check(lastChat("no longer has Blacksmithing") ~= nil, "chat says so")
	W.profs = {}
	W.fire("SKILL_LINES_CHANGED")
	check(CB.Char().profs.Tailoring ~= nil, "an empty list (not loaded yet) drops nothing")
	W.profs = { { name = "Tailoring", rank = 80, max = 150, line = 197 }, nil, { name = "Cooking", rank = 1, max = 75, line = 185 }, { name = "Fishing", rank = 1, max = 75, line = 356 } }
	W.fire("SKILL_LINES_CHANGED")
	check(CB.Char().profs.Tailoring.skill == 80, "the skill follows the game's list")
	local unread = R.Unread()
	check(#unread == 1 and unread[1] == "Cooking", "Cooking is named as not read yet (Fishing has no recipes)")
end

print("== the queue: ticks, crafts, made")
do
	CB.S().makeEach = 2
	R.Pick(3915, true)
	check(R.Crafts(3915) == 2 and R.Left(3915) == 2, "a ticked recipe is queued for Crafts of each (2)")
	R.SetCrafts(3915, "3")
	check(R.Crafts(3915) == 3, "its own number wins")
	R.Made(3915, 1)
	check(R.Left(3915) == 2, "one made: two left")
	W.chat = {}
	R.Made(3915, 2)
	check(R.Queued(3915) == nil and lastChat("off the queue") ~= nil, "all made: off the queue, and chat says so")
	R.SetCrafts(3915, "1")
	check(R.Queued(3915) and R.Crafts(3915) == 1, "typing a number ticks it again")
	R.SetCrafts(3915, "")
	check(R.Crafts(3915) == 2, "empty: back to Crafts of each")
	R.ClearQueue()
	check(R.QueueCount() == 0, "Untick all empties the queue")
end

print("== hidden recipes")
do
	R.Pick(3915, true)
	R.Hide(3915, true)
	check(R.IsHidden(3915) and not R.Queued(3915), "hiding unticks")
	check(R.HiddenCount() == 1, "one hidden")
	W.slash("unhide brown linen")
	check(not R.IsHidden(3915), "/cb unhide by the start of its name")
end

print("== the price ladder: live first, TSM after, vendor when cheaper")
do
	_G.TSM_API = W.tsmAPI
	W.tsm = { DBMinBuyout = { [2589] = 50, [2996] = 400, [4344] = 3000 }, DBMarket = { [2320] = 30 }, VendorBuy = { [2320] = 10 }, ["DBRegionSaleRate*1000"] = { [4344] = 400 } }
	local price, source = P.UnitPrice(2589)
	check(price == 50 and source == "tsm", "no reading: TSM")
	CB.prices.faction = { now = { [2589] = { low = 40, qty = 200, t = time() - 60 } } }
	price, source = P.UnitPrice(2589)
	check(price == 40 and source == "low", "a fresh own reading comes first")
	CB.prices.faction.now[2589].t = time() - 3600
	price, source = P.UnitPrice(2589)
	check(price == 50 and source == "tsm", "an hour-old reading gives way to TSM")
	W.tsm.DBMinBuyout[2589] = nil
	price, source = P.UnitPrice(2589)
	check(price == 40 and source == "old", "with no TSM figure, the old reading")
	price, source = P.UnitPrice(2320)
	check(price == 10 and source == "vendor", "Coarse Thread: the vendor's 10c beats TSM's 30c")
	CB.db.vendorBuy[2320] = { unit = 8, t = time() }
	check(P.VendorPrice(2320) == 8 and P.VendorCap(2320) == 7, "a price seen at a vendor wins over TSM's; the cap is one copper under")
	local IS = { Lowest = function(id) if id == 2996 then return 300, 20 end end }
	_G.ItemSniper = IS
	price, source = P.UnitPrice(2996)
	check(price == 300 and source == "isn", "Item Sniper's fresh lowest listing before TSM")
	_G.ItemSniper = nil
	check(math.abs(P.SaleRate(4344) - 0.4) < 1e-9, "TSM's sale rate as a fraction (asked x1000)")
end

print("== craft reagents when cheaper, and the plan")
do
	CB.prices.faction.now[2589] = { low = 40, qty = 200, t = time() }
	-- the bolt: 400 bought, 2 x 40 = 80 made
	local cost, how = P.UnitCost(2996)
	check(cost == 80 and how == "make", "Bolt of Linen: cheaper made (80c) than bought (400c)")
	R.Pick(3915, true); R.SetCrafts(3915, "5")
	local need, order, plan = P.Need()
	check(need[2589] == 10 and need[2996] == nil and need[2320] == 5, "five shirts: 10 Linen (for the bolts) and 5 thread, no bolts bought")
	check(plan.crafts[2963] == 5 and P.PlanText(plan) == "5 Bolt of Linen Cloth", "the plan makes 5 bolts first")
	-- two bolts in the bags already
	W.setBag(2996, 2)
	need, order, plan = P.Need()
	check(need[2589] == 6 and plan.crafts[2963] == 3, "with 2 bolts held: 3 to make, 6 Linen")
	-- buying is cheaper now, but Linen in the bags still makes what it can
	CB.prices.faction.now[2996] = { low = 60, qty = 50, t = time() }
	W.setBag(2589, 4)
	need, order, plan = P.Need()
	check(need[2996] == 1 and plan.crafts[2963] == 2 and not need[2589], "bolts cheaper bought: the 4 Linen held make 2, 1 bolt is bought, no Linen")
	CB.S().makeSub = false
	need = P.Need()
	check(need[2996] == 5 and not need[2589], "Craft reagents when cheaper off: the bolts are bought as listed")
	CB.S().makeSub = true
	local p = P.Profit(R.Get(3915))
	-- shirt 3000 at TSM, 5% cut = 2850; bolt 60 + thread 8 = 68
	check(p and p.value == 2850 and p.cost == 68 and p.profit == 2782, "the profit of a shirt: 2850 after the cut, 68 of reagents")
	local c = P.Cost()
	check(c and #c.rows == 2 and c.unpriced == 0, "the materials cost has a row per reagent")
	W.setBag(2996, 0); W.setBag(2589, 0)
	R.ClearQueue()
end

print("== vendor prices are read at a vendor's window")
do
	W.merchant = { { itemID = 2321, price = 300, stack = 1, avail = -1 } }
	W.fire("MERCHANT_SHOW")
	check(CB.db.vendorBuy[2321] and CB.db.vendorBuy[2321].unit == 300, "Fine Thread: 3s, as the vendor sells it")
end

print("== copied from Item Sniper once")
do
	_G.ItemSniperDB = { craft = { chars = { ["Lochael-Forever-Normal"] = { profs = { Alchemy = { skill = 200, recipes = {
		[3170] = { name = "Elixir of Wisdom", out = 3383, make = 1, reagents = { { id = 785, n = 1 } } } } } } } },
		hidden = { ["Lochael-Forever-Normal"] = { [3170] = true } }, vendorBuy = { [3371] = { unit = 4, t = 1 } } } }
	local nChars, nRecs = R.ImportItemSniper()
	check(nChars == 1 and nRecs == 1, "one recipe of one character copied")
	check(CB.Char("Lochael-Forever-Normal").profs.Alchemy.recipes[3170].name == "Elixir of Wisdom", "kept under that character")
	check(CB.Char("Lochael-Forever-Normal").hidden[3170] and CB.db.vendorBuy[3371].unit == 4, "with its hidden recipes and vendor prices")
	nChars, nRecs = R.ImportItemSniper()
	check(nRecs == 0, "a second copy adds nothing")
	check(R.IsCraftedGood(3383) and R.IsCraftedGood(4344) and not R.IsCraftedGood(2589), "crafted goods: the outputs of any character's recipes")
	_G.ItemSniperDB = nil
end
