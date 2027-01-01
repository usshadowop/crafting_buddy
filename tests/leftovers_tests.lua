-- (0.68.0) Leftovers.lua: CraftingBuddy.Leftovers() (what Item Sniper's leftovers window and auto post read), and the
-- "Sell in Item Sniper" buttons.
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local L, O, Po, R = CB.Ledger, CB.Options, CB.Post, CB.Recipes
local CLOTH, BOLT, THREAD, GLOVES = 4338, 4339, 2321, 10024
local BOLTS, MAKE_GLOVES = 3865, 12053

local function row(id) for _, r in ipairs(CB.Leftovers()) do if r.id == id then return r end end end
local function lots(id, ...) CB.db.ledger.lots[id] = nil; for _, l in ipairs({ ... }) do L.Add(id, l[1], l[2], l[3], l[4]) end end
local function price(id, low) CB.prices.faction.now[id] = { low = low, qty = 50, t = time() } end

_G.ItemSniper = nil
O.Set("autoOn", false)
O.Set("stockOn", false)
CB.db.chars[CB.CharKey()].profs = {}
CB.db.chars[CB.CharKey()].stock = {}
R.ClearQueue()
W.openTrade({ name = "Tailoring", skill = 225, max = 225, line = 197, recipes = {
	[BOLTS] = W.recipe(BOLTS, "Bolt of Mageweave", BOLT, 1, { { CLOTH, 5 } }),
	[MAKE_GLOVES] = W.recipe(MAKE_GLOVES, "Black Mageweave Gloves", GLOVES, 1, { { BOLT, 2 }, { THREAD, 2 } }) } })
W.closeTrade()
CB.db.ledger.lots = {}
for id in pairs({ [CLOTH] = 1, [BOLT] = 1, [THREAD] = 1, [GLOVES] = 1 }) do W.setBag(id, 0) end
price(CLOTH, 100); price(BOLT, 600); price(THREAD, 10); price(GLOVES, 9000)

print("== what is a leftover")
do
	check(#CB.Leftovers() == 0, "nothing in the bags: no rows")
	W.setBag(CLOTH, 40); W.setBag(BOLT, 6); W.setBag(THREAD, 9); W.setBag(GLOVES, 3)
	check(#CB.Leftovers() == 0, "goods the ledger does not know (farmed) are not Crafting Buddy's to hand over")
	lots(CLOTH, { 30, 90, "ah" }); lots(BOLT, { 6, 450, "made" }); lots(THREAD, { 9, 10, "vendor" }); lots(GLOVES, { 2, 1000, "craft" }, { 1, 1000, "made" })
	local c, b, g = row(CLOTH), row(BOLT), row(GLOVES)
	check(c and c.n == 30 and c.kind == "material" and c.cost == 90, "cloth: the 30 bought, not the 10 farmed, at what they cost")
	check(b and b.n == 6 and b.kind == "material", "bolts made for the queue: a material")
	check(g and g.n == 3 and g.kind == "craft", "gloves: crafted, however the lot was filed")
	check(row(THREAD) == nil, "vendor thread is left out")
	lots(CLOTH, { 30, 90, "ah", "Someone-Else" })
	check(row(CLOTH) == nil, "another character's lot is not this one's to sell")
	lots(CLOTH, { 99, 90, "ah" })
	check(row(CLOTH).n == 40, "never more than the bags hold")
	local it = W.items[GLOVES]
	it.bind = 1
	check(row(GLOVES) == nil, "binds when picked up: left out")
	it.bind = nil
	W.setBag(THREAD, 9); lots(THREAD, { 4, 12, "added" })
	check(row(THREAD).n == 4 and row(THREAD).kind == "added", "added by hand: those units")
	lots(THREAD, { 9, 10, "vendor" })
end

print("== (0.80.0) what is up for sale or in the mail")
do
	local ch = CB.Char()
	local onAH, at, mail = ch.onAH, ch.onAHAt, ch.inMail
	W.setBag(GLOVES, 0); lots(GLOVES, { 3, 1000, "craft" })
	ch.inMail = {}
	ch.onAH, ch.onAHAt = {}, time() + 5
	check(row(GLOVES) == nil, "none in the bags, none up: no row")
	ch.onAH = { [GLOVES] = { n = 2, t = time() + 5 } }
	local g = row(GLOVES)
	check(g and g.n == 0 and g.onAH == 2 and g.kind == "craft" and g.cost == 1000, "all of it up: a row with none free and 2 on the auction house")
	W.setBag(GLOVES, 1)
	g = row(GLOVES)
	check(g.n == 1 and g.onAH == 2, "1 in the bags too: 1 free, 2 up")
	ch.onAH[GLOVES].n = 9
	check(row(GLOVES).onAH == 3, "never more than the ledger has")
	ch.onAH = { [THREAD] = { n = 5, t = time() + 5 } }
	check(row(THREAD) == nil, "vendor thread that is up is still left out")
	W.setBag(GLOVES, 0)
	ch.onAH, ch.onAHAt = {}, time() + 5
	table.insert(CB.Sales.DB().posted, { t = time() + 10, id = GLOVES, n = 1, unit = 9000, ch = CB.CharKey() })
	check(row(GLOVES) and row(GLOVES).onAH == 1, "posted since the last read: counted")
	table.remove(CB.Sales.DB().posted)
	ch.inMail = { [GLOVES] = { n = 2, t = time() } }
	g = row(GLOVES)
	check(g and g.n == 0 and g.mail == 2 and g.onAH == nil, "come back unsold, still in the mail: said")
	ch.onAH, ch.onAHAt, ch.inMail = onAH, at, mail
	W.setBag(GLOVES, 3); lots(GLOVES, { 2, 1000, "craft" }, { 1, 1000, "made" })
end

print("== what the queue still needs is kept")
do
	O.Set("holdLoss", false)
	O.Set("makeSub", true)
	lots(CLOTH, { 40, 90, "ah" })
	CB.Char().queue[MAKE_GLOVES] = { made = 0, at = time(), crafts = 2 }
	check(row(BOLT).n == 2 and row(CLOTH).n == 40, "2 gloves take 4 of the 6 bolts; no bolt is to be made, so all cloth is free")
	CB.Char().queue[MAKE_GLOVES].crafts = 5
	check(row(BOLT) == nil, "5 gloves take every bolt")
	check(row(CLOTH) and row(CLOTH).n == 20, "and 4 more are to be made first: 20 cloth kept for them, 20 free: " .. tostring(row(CLOTH) and row(CLOTH).n))
	-- bought is cheaper than made: the cloth in hand is still turned into bolts by the plan, so it is kept too
	price(BOLT, 300)
	check(row(CLOTH).n == 20, "bolts cheaper to buy: the cloth held for them is still kept: " .. tostring(row(CLOTH).n))
	price(BOLT, 600)
	CB.Char().queue[MAKE_GLOVES].made = 3
	check(row(BOLT).n == 2 and row(CLOTH).n == 40, "as crafts are made, the rest comes free")
	CB.Char().queue[MAKE_GLOVES] = { made = 0, at = time(), crafts = 5 }
	O.Set("holdLoss", true)
	CB.Char().queue[MAKE_GLOVES].market = true -- (a recipe ticked by hand is never held)
	price(GLOVES, 100)
	check(R.Held(MAKE_GLOVES) ~= nil and row(BOLT).n == 6, "a recipe held because it no longer pays keeps nothing")
	price(GLOVES, 9000)
	R.ClearQueue()
end

print("== the values that go along")
do
	local usualWas = CB.History.Usual
	CB.History.Usual = function(id) return id == BOLT and 620 or nil end
	Po.SetPrices()[GLOVES] = 12345
	check(row(BOLT).usual == 620 and row(GLOVES).usual == nil, "the usual price, nil with too little history")
	check(row(GLOVES).setPrice == 12345 and row(BOLT).setPrice == nil, "the Nothing listed price")
	check(row(GLOVES).listing == CB.Sales.ListingCost(GLOVES), "the deposits")
	Po.SetPrices()[GLOVES] = nil
	CB.History.Usual = usualWas

	check(not row(GLOVES).hold, "over its cost: no hold")
	price(GLOVES, 900)
	check(row(GLOVES).hold == true, "under its cost and the craft does not pay: hold")
	price(CLOTH, 10)
	check(not row(GLOVES).hold, "under its cost but the craft pays at today's cloth: sold, no hold")
	price(CLOTH, 100)
	check(row(CLOTH) and not row(CLOTH).hold, "a material is never held")
	Po.UnderSince()[GLOVES] = time() - 3 * 86400
	check(row(GLOVES).underDays == 3, "3 days under cost: said")
	Po.LiqDB()[GLOVES] = true
	local g = row(GLOVES)
	check(g.liquidate and not g.hold and not g.underDays, "its Liquidate box: no hold, no flag")
	Po.LiqDB()[GLOVES] = nil
	Po.UnderSince()[GLOVES] = nil
	price(GLOVES, 9000)
	local calls = #W.calls
	CB.Leftovers()
	check(#W.calls == calls, "nothing is asked of the game's restricted calls")
end

print("== Sell in Item Sniper")
do
	local a, b = _G.CraftingBuddyCrafterToItemSniper, _G.CraftingBuddySellingToItemSniper
	CB.Handover.Apply()
	check(not a:IsShown() and not b:IsShown(), "no Item Sniper: no buttons")
	W.slash("leftovers")
	check(lastChat("needs Item Sniper") ~= nil, "/cb leftovers says what it needs")
	local shown, answer = 0, true
	_G.ItemSniper = { ShowLeftovers = function() shown = shown + 1 return answer end }
	CB.Fire("CB_LOGIN")
	CB.Crafter.frame:Show()
	check(a:IsShown() and b.shown ~= false, "with it: the buttons are there")
	W.press(function() a:GetScript("OnClick")(a) end)
	W.press(function() b:GetScript("OnClick")(b) end)
	W.slash("leftovers")
	check(shown == 3, "each button and /cb leftovers open Item Sniper's window")
	local open = true
	_G.ItemSniper.Leftovers = { isShown = function() return open end, hide = function() open = false end }
	W.press(function() a:GetScript("OnClick")(a) end)
	check(not open and shown == 3, "a click while it is open closes it")
	answer = false
	W.slash("leftovers")
	check(lastChat("Item Sniper is paused") ~= nil, "paused there: chat says so")
	CB.Crafter.frame:Hide()
	_G.ItemSniper = nil
	CB.Handover.Apply()
end
CB.db.ledger.lots = {}
for _, id in ipairs({ CLOTH, BOLT, THREAD, GLOVES }) do W.setBag(id, 0) end
