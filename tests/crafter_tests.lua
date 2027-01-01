-- Crafter.lua: the crafting window, the next craft, counting crafts and their cost.
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local C, L, R = CB.Crafter, CB.Ledger, CB.Recipes

local function tailoring()
	return { name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
		[3865] = W.recipe(3865, "Bolt of Mageweave", 4339, 1, { { 4338, 5 } }),
		[12053] = W.recipe(12053, "Black Mageweave Gloves", 10024, 1, { { 4339, 2 }, { 2321, 2 } }),
	} }
end

print("== the crafting window: bolts first, then the gloves")
do
	R.ClearQueue()
	for _, id in ipairs({ 4338, 4339, 2321, 10024 }) do W.setBag(id, 0); CB.db.ledger.lots[id] = nil; CB.db.ledger.unknown[id] = nil end
	CB.Char().inMail = {}
	CB.db.vendorBuy[2321] = { unit = 100, t = time() }
	W.tsm.DBMarket[4338] = 1000; W.tsm.DBMarket[4339] = 9000
	R.Pick(12053, true); R.SetCrafts(12053, "2")
	local tasks = C.Build()
	check(#tasks == 2 and tasks[1].id == 3865 and tasks[1].first and tasks[1].left == 4 and tasks[2].id == 12053 and tasks[2].left == 2,
		"two lines: 4 bolts first, then 2 gloves")
	local t, why = C.Next()
	check(t == nil and why:find("Mageweave Cloth"), "nothing in the bags: it says which reagent is short (" .. tostring(why) .. ")")
	W.setBag(4338, 20); W.setBag(2321, 4)
	L.Add(4338, 20, 1000, "ah"); L.Add(2321, 4, 100, "vendor")
	t, why = C.Next()
	check(t == nil and why == "open Tailoring to make Bolt of Mageweave", "reagents held, the profession closed: open Tailoring")
	W.chat = {}
	W.press(function() CraftingBuddy_CraftPressed("down") end)
	check(#W.crafted == 0 and lastChat("open Tailoring") ~= nil, "a press with the window closed crafts nothing and says why")
end

print("== a press makes the next craft; every craft is counted, its cost into the ledger")
do
	W.chat = {}
	W.openTrade(tailoring())
	W.run(1)
	check(C.frame:IsShown(), "the crafting window opens with the profession that has something to make")
	check(W.overrides.MOUSEWHEELUP == "CraftingBuddyWheelButton", "the scroll wheel crafts while both windows are open")
	W.press(function() CraftingBuddy_CraftPressed("down") end)
	check(#W.crafted == 1 and W.crafted[1].id == 3865 and W.crafted[1].n == 2, "one press: 2 bolts, as many as the first glove needs (0.45.0)")
	check(W.bagCount(4339) == 2 and W.bagCount(4338) == 10, "bags: 2 bolts, the cloth used")
	check(L.GetCost(4339) == 5000, "each bolt cost 5 x 10s of cloth, first in, first out")
	W.run(1)
	W.press(function() CraftingBuddy_CraftPressed("down") end)
	check(#W.crafted == 2 and W.crafted[2].id == 12053 and W.crafted[2].n == 1, "the next press: the glove, as soon as its bolts are there")
	check(L.GetCost(10024) == 2 * 5000 + 2 * 100, "a glove cost 2 bolts and 2 thread: 1g2s")
	W.run(1)
	W.press(function() CraftingBuddy_CraftPressed("down") end)
	check(#W.crafted == 3 and W.crafted[3].id == 3865 and W.crafted[3].n == 2, "then back to the bolts: 2 more")
	W.run(1)
	W.press(function() CraftingBuddy_CraftPressed("down") end)
	check(#W.crafted == 4 and W.crafted[4].id == 12053 and W.crafted[4].n == 1, "and the second glove")
	check(R.Queued(12053) == nil and lastChat("all 2 crafts") ~= nil, "both made: off the queue")
	local t, why = C.Next()
	check(t == nil and why:find("nothing queued"), "nothing left to craft")
end

print("== a craft by hand in the game's window counts too; a reagent with no lot is valued at today's price")
do
	R.Pick(12053, true); R.SetCrafts(12053, "3")
	W.setBag(4339, 2); W.setBag(2321, 2)
	CB.db.ledger.lots[10024] = nil
	C_TradeSkillUI.CraftRecipe(12053, 1) -- (the game's own Create button)
	check(R.Queued(12053).made == 1, "the queue counts it")
	local lots = CB.db.ledger.lots[10024]
	check(lots and lots[1].s == "craft?" and lots[1].c == 2 * 9000 + 2 * 100, "bolts with no lot at TSM's 90s: the lot says it is partly a guess")
	W.closeTrade()
	W.run(1)
	check(next(W.overrides) == nil, "the wheel is given back when the profession window closes")
	C.frame:Hide()
	R.ClearQueue()
end

print("== a batch going on: presses between its casts start nothing (they stopped the game's repeat)")
do
	W.openTrade(tailoring())
	W.setBag(4338, 20); W.setBag(2321, 4); R.Pick(3865, true); R.SetCrafts(3865, "4")
	W.run(1)
	local n = #W.crafted
	C.last = { id = 3865, n = 4, at = GetTime(), done = 1, lastCast = GetTime() }
	W.press(function() CraftingBuddy_CraftPressed("down") end)
	check(#W.crafted == n, "1 of 4 cast, the next on its way: the press waits")
	W.run(C.BATCH_IDLE + 1)
	W.chat = {}
	W.press(function() CraftingBuddy_CraftPressed("down") end)
	check(#W.crafted == n + 1, "nothing cast for a while: the batch is over, the next press crafts")
	C.last = { id = 3865, n = 4, at = GetTime(), done = 1, lastCast = GetTime() }
	W.fire("UNIT_SPELLCAST_INTERRUPTED", "player", "x", 3865)
	check(C.last.done == C.last.n, "an interrupted batch ends at once")
	W.closeTrade(); W.run(1); C.frame:Hide(); R.ClearQueue()
end

print("== a craft whose profession is closed: a press opens that profession first")
do
	W.setBag(4338, 20); W.setBag(2321, 4); R.Pick(3865, true); R.SetCrafts(3865, "1")
	CB.Char().profs.Tailoring.line = 197
	local asked
	C_TradeSkillUI.OpenTradeSkill = function(line) asked = line; W.openTrade(tailoring()); return true end
	W.chat = {}
	local n = #W.crafted
	W.press(function() CraftingBuddy_CraftPressed("down") end)
	check(asked == 197 and lastChat("opening Tailoring") ~= nil and #W.crafted == n, "the press opens Tailoring (its skill line) and crafts nothing yet")
	W.run(1)
	C.last = nil
	W.press(function() CraftingBuddy_CraftPressed("down") end)
	check(#W.crafted == n + 1, "the next press crafts")
	W.closeTrade(); W.run(1); C.frame:Hide(); R.ClearQueue()
	CB.Options.Set("openProf", false)
	R.Pick(3865, true); asked = nil; W.chat = {}
	W.press(function() CraftingBuddy_CraftPressed("down") end)
	check(asked == nil and lastChat("open Tailoring") ~= nil, "the option off: it only says which to open")
	CB.Options.Set("openProf", true); R.ClearQueue()
	C_TradeSkillUI.OpenTradeSkill = nil
end

print("== a click on a line opens its profession and crafts all of it (0.51.0)")
do
	R.ClearQueue(); C.last = nil; C.opening = nil
	W.setBag(4338, 23); W.setBag(4339, 0); R.Pick(3865, true); R.SetCrafts(3865, "10")
	CB.Char().profs.Tailoring.line = 197
	C_TradeSkillUI.OpenTradeSkill = function() W.openTrade(tailoring()); return true end
	C.frame:Show(); C.Draw()
	local row = C.ui.rows[1]
	check(row and row.task and row.task.id == 3865, "the bolts are on the first line")
	local n = #W.crafted
	W.chat = {}
	W.click(row)
	W.run(2)
	check(#W.crafted == n + 1 and W.crafted[n + 1].id == 3865 and W.crafted[n + 1].n == 4,
		"one click: Tailoring opens and all 4 bolts the cloth allows are crafted (" .. tostring(W.crafted[n + 1] and W.crafted[n + 1].n) .. ")")
	W.run(3)
	C.last = nil
	W.setBag(4338, 2)
	C.Draw(); W.chat = {}
	W.click(C.ui.rows[1])
	check(#W.crafted == n + 1 and lastChat("bags lack") ~= nil, "not enough cloth left: nothing crafted, chat says what is short")
	-- (0.63.0) such a line still opens its profession window at the recipe
	W.closeTrade(); W.run(1); C.opening = nil
	local shown
	C_TradeSkillUI.OpenRecipe = function(id) shown = id end
	C.Draw(); W.click(C.ui.rows[1])
	check(shown == 3865, "a line that cannot be made opens the profession at its recipe")
	C_TradeSkillUI.OpenRecipe = nil; C.opening = nil
	W.closeTrade(); W.run(1); C.frame:Hide(); R.ClearQueue()
	C_TradeSkillUI.OpenTradeSkill = nil
end

print("== a ding when a batch is done and the next craft is ready")
do
	W.openTrade(tailoring()); W.run(1)
	W.setBag(4338, 20); W.setBag(2321, 4); W.setBag(4339, 0)
	R.Pick(12053, true); R.SetCrafts(12053, "1")
	C.last, C.dingAt = nil, nil
	local before = W.sounds or 0
	W.press(function() CraftingBuddy_CraftPressed("down") end)
	W.run(1)
	check(C.dingAt ~= nil and (W.sounds or 0) > before, "the bolts made, the gloves ready: ding")
	C.dingAt = nil
	W.run(5)
	W.press(function() CraftingBuddy_CraftPressed("down") end)
	W.run(1)
	check(C.dingAt == nil, "the gloves made, nothing left: no ding")
	W.closeTrade(); W.run(1); C.frame:Hide(); R.ClearQueue()
end

print("== a batch counts down in the crafting window with each craft")
do
	W.openTrade(tailoring()); W.run(1)
	R.Pick(3865, true); R.SetCrafts(3865, "4"); W.setBag(4338, 20)
	C.frame:Show(); W.run(1)
	C.last = { id = 3865, n = 4, at = GetTime(), done = 0, lastCast = GetTime() }
	W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 3865)
	W.run(0.5)
	local txt = C.ui and C.ui.next and C.ui.next:GetText() or ""
	check(txt:find("1 of 4 made, 3 left", 1, true) ~= nil, "after one craft: 1 of 4 made, 3 left (" .. txt .. ")")
	W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c2", 3865)
	W.run(0.5)
	txt = C.ui.next:GetText()
	check(txt:find("2 of 4 made, 2 left", 1, true) ~= nil, "after two: 2 of 4 made, 2 left")
	C.last = nil
	W.closeTrade(); W.run(1); C.frame:Hide(); R.ClearQueue()
end

print("== a craft is timed once and kept; the window says how long is left")
do
	CB.db.craftTime = {}
	W.openTrade(tailoring()); W.run(1)
	R.Pick(3865, true); R.SetCrafts(3865, "4"); W.setBag(4338, 20)
	C.frame:Show(); W.run(1)
	C.last = { id = 3865, n = 4, at = GetTime(), done = 0 }
	W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 3865)
	W.run(3)
	W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c2", 3865)
	check(C.Time(3865) and math.abs(C.Time(3865) - 3) < 0.01, "3 s from one craft to the next: kept (" .. tostring(C.Time(3865)) .. ")")
	W.run(0.5)
	local txt = C.ui.next:GetText()
	check(txt:find("next scroll in about", 1, true) ~= nil, "the next scroll's time is shown: " .. txt)
	check(C.ui.sub:GetText():find("Total crafting time: about", 1, true) ~= nil, "and the total: " .. C.ui.sub:GetText())
	check(C.Duration(32 * 20) == "10 min 40 s", "32 bolts x 20 s = 10 min 40 s")
	C.last = nil
	W.closeTrade(); W.run(1); C.frame:Hide(); R.ClearQueue()
end

print("== a queued craft that can be made goes before the make-first parts")
do
	W.openTrade(tailoring()); W.run(1)
	R.ClearQueue()
	R.Pick(12053, true); R.SetCrafts(12053, "3")
	W.setBag(4339, 2); W.setBag(2321, 6); W.setBag(4338, 20)
	CB.S().makeSub = true
	local tasks = C.Build()
	local hasFirst = false
	for _, t in ipairs(tasks) do if t.first then hasFirst = true end end
	local t = C.Next()
	check(hasFirst and t and t.id == 12053, "gloves (1 can be made) before the bolts for the rest: " .. tostring(t and t.rec.name))
	W.setBag(4339, 0)
	t = C.Next()
	check(t and t.id == 3865, "no bolts left: the bolts are next")
	W.closeTrade(); W.run(1); C.frame:Hide(); R.ClearQueue()
end

print("== a queued craft that now sells at a loss is held; its materials are freed; it comes back when it pays")
do
	W.openTrade(tailoring()); W.run(1)
	R.ClearQueue()
	R.Pick(12053, true); R.SetCrafts(12053, "2")
	CB.Char().queue[12053].market = true -- (queued by Market profitable, not by hand)
	W.setBag(4339, 4); W.setBag(2321, 4); W.setBag(4338, 0)
	CB.S().makeSub = false
	local now = CB.prices.faction.now
	now[4339] = { low = 10000, qty = 50, t = time() }
	now[2321] = { low = 100, qty = 50, t = time() }
	now[10024] = { low = 5000, qty = 5, t = time() } -- 2 bolts cost 2g, the gloves sell for 50s: a loss
	local tasks = C.Build()
	local t, why = C.Next()
	check(tasks[1] and tasks[1].held and not t and why:find("held"), "held at a loss: " .. tostring(why))
	local need = CB.Prices.Need()
	check(not need[4339] and not need[2321], "nothing bought for a held craft")
	now[10024] = { low = 90000, qty = 5, t = time() }
	t = C.Next()
	check(t and t.id == 12053, "pays again: made again")
	CB.S().holdLoss = false
	now[10024] = { low = 5000, qty = 5, t = time() }
	t = C.Next()
	check(t and t.id == 12053, "the option off: made even at a loss")
	CB.S().holdLoss = true
	-- (0.75.0, Jon) ticked by hand: made and bought for at a loss, with a warning on its row
	check(R.Held(12053) and not R.Warn(12053), "queued by the addon: held")
	CB.Char().queue[12053].market = nil
	t = C.Next()
	check(t and t.id == 12053 and not t.held and t.warn:find("under your minimum"), "ticked by hand: made, with the reason to warn")
	W.setBag(4339, 0); R.Changed()
	check((CB.Prices.Need() or {})[4339], "and its materials are on the shopping list")
	C.frame:Show(); C.Draw()
	check(C.ui.rows[1].cells[4]:GetText():find("under minimum", 1, true), "its row says so")
	W.setBag(4339, 4)
	now[4339], now[2321], now[10024] = nil, nil, nil
	W.closeTrade(); W.run(1); C.frame:Hide(); R.ClearQueue()
end

print("== a bind-on-pickup item is never ticked, crafted, stocked or shown")
do
	R.ClearQueue()
	local it = W.items[10024]
	it.bind = 1
	check(CB.BoP(10024) and not CB.BoP(4339), "the gloves bind on pickup, the bolts do not")
	check(R.Pick(12053, true) == false and not R.Queued(12053), "ticking them is refused")
	R.SetCrafts(12053, "3")
	check(not R.Queued(12053), "a number of crafts is refused too")
	CB.Char().queue[12053] = { made = 0, at = time() } -- (queued before this build)
	check(R.Held(12053) == R.BOP_WHY, "one queued before is held, its materials freed")
	check(not CB.Window.Filters({ recipeID = 12053, rec = R.Get(12053) }), "the main window leaves it out")
	R.Pick(3865, true)
	check(R.Queued(3865) and not R.Held(3865), "the bolts (not binding) still go")
	it.bind = nil
	R.ClearQueue()
end

print("== bolts you hold are shared by every queued recipe that takes them (no endless bolt making)")
do
	local t = tailoring()
	t.recipes[12055] = W.recipe(12055, "Red Mageweave Bag", 10050, 1, { { 4339, 4 } })
	W.openTrade(t); W.run(1)
	R.ClearQueue()
	CB.S().makeSub = true
	R.Pick(12053, true); R.SetCrafts(12053, "3")  -- 6 bolts
	R.Pick(12055, true); R.SetCrafts(12055, "3")  -- 12 bolts
	W.setBag(2321, 6); W.setBag(4338, 0)
	W.setBag(4339, 15)                           -- 18 wanted, 15 held: 3 to make
	local need, order, plan = CB.Prices.Need()
	check(plan.crafts[3865] == 3 and need[4338] == 15, "3 bolts to make, 15 cloth for them: " .. tostring(plan.crafts[3865]) .. ", " .. tostring(need[4338]))
	W.setBag(4339, 16)                           -- one more made
	need, order, plan = CB.Prices.Need()
	check(plan.crafts[3865] == 2 and need[4338] == 10, "after one more bolt: 2 left to make, 10 cloth")
	W.setBag(4339, 18)
	need, order, plan = CB.Prices.Need()
	check(not plan.crafts[3865] and not need[4338], "all 18 held: nothing more to make or buy")
	CB.S().makeSub = false
	W.closeTrade(); W.run(1); C.frame:Hide(); R.ClearQueue()
end

print("== crafts at a station come last; its reagents first; a pop-up says where to go; away from it they are passed over")
do
	local wheel = { { name = "Spinning Wheel", type = 0, met = false } }
	local function prof()
		local t = tailoring()
		t.recipes[12055] = W.recipe(12055, "Red Mageweave Bag", 10051, 1, { { 4339, 4 } }, { reqs = wheel })
		t.recipes[12056] = W.recipe(12056, "Red Mageweave Vest", 10052, 1, { { 4339, 3 } }, { reqs = wheel })
		return t
	end
	W.openTrade(prof()); W.run(1)
	R.ClearQueue()
	CB.S().makeSub = true
	for _, id in ipairs({ 4339, 10024, 10051, 10052 }) do W.setBag(id, 0) end
	W.setBag(4338, 100); W.setBag(2321, 10)
	R.Pick(12055, true); R.SetCrafts(12055, "1")
	R.Pick(12056, true); R.SetCrafts(12056, "1")
	R.Pick(12053, true); R.SetCrafts(12053, "1")
	check(R.Get(12055).station == "Spinning Wheel", "the game names the bag's station")
	local t, n = C.Next()
	check(t and t.id == 3865 and n == 2, "first the bolts for the gloves (no station): " .. tostring(t and t.rec.name) .. " x" .. tostring(n))
	W.setBag(4339, 2)
	t = C.Next()
	check(t and t.id == 12053, "then the gloves, before anything at the wheel")
	W.setBag(4339, 0); W.setBag(10024, 1); R.Made(12053, 1)
	t, n = C.Next()
	check(t and t.id == 3865 and n == 7, "then every bolt the wheel's two crafts need together: 7 (" .. tostring(n) .. ")")
	W.setBag(4339, 7)
	C.stationSig = nil
	C.stationFrame:Hide()
	local why
	t, why = C.Next()
	check(t == nil and why:find("head to a Spinning Wheel", 1, true), "all reagents in the bags, away from the wheel: " .. tostring(why))
	check(C.stationFrame:IsShown(), "a pop-up says to head to a Spinning Wheel")
	-- (0.60.0) a reagent short and in the bank, and a Spinning Wheel item in the bank: the bank pop-up says to fetch them
	W.items[99100] = { name = "Spinning Wheel" }
	CB.Char().bank = { items = { [4339] = 20, [99100] = 1 }, at = time() }
	W.setBag(4339, 4)
	C.bankSig = nil; C.bankFrame:Hide()
	t, why = C.Next()
	check(C.bankFrame:IsShown(), "bolts short and in the bank: the bank pop-up shows")
	local btxt = C.BankText(C.BankPickups(C.tasks, C.StationGroups(C.tasks)))
	check(btxt:find("3 x Bolt of Mageweave", 1, true) and btxt:find("Spinning Wheel", 1, true), "it lists 3 bolts and the Spinning Wheel: " .. btxt)
	check(why:find("in your bank", 1, true), "the reason says so too: " .. tostring(why))
	W.setBag(4339, 7); W.setBag(99100, 1)
	W.run(1.5)
	check(not C.bankFrame:IsShown(), "taken out: the pop-up goes away")
	W.setBag(99100, 0)
	CB.Char().bank = { items = {}, at = time() }
	local txt = C.StationText(C.StationGroups(C.tasks)[1])
	check(txt:find("1 x Red Mageweave Bag", 1, true) and txt:find("all reagents in your bags", 1, true), "and lists the crafts with their reagents checked")
	wheel[1].met = true
	t = C.Next()
	check(t and (t.id == 12055 or t.id == 12056), "at the wheel: its crafts are made")
	W.run(1.5)
	check(not C.stationFrame:IsShown(), "the pop-up goes away at the wheel")
	-- the game refuses a craft for want of its station: the next one is made
	wheel[1].met = nil
	C.last = { id = t.id, n = 1, at = GetTime(), done = 0 }
	W.fire("UI_ERROR_MESSAGE", 0, "Requires Spinning Wheel")
	local t2 = C.Next()
	check(C.noStation and C.noStation[t.id] and t2 and t2.id ~= t.id, "a craft refused for want of its station is passed over for the next")
	C.noStation = nil
	CB.S().makeSub = false
	W.closeTrade(); W.run(1); C.frame:Hide(); C.stationFrame:Hide(); R.ClearQueue()
end

print("== (0.77.0) items with none for sale are made before more of one that is up and the lowest")
do
	local Or, St, Po = CB.CraftOrder, CB.Stock, CB.Post
	local onAH, ownLow = St.OnAH, Po.OwnLowest
	local up, low = {}, {}
	St.OnAH = function(id) return up[id] or 0 end
	Po.OwnLowest = function(id) return low[id] end
	local t = tailoring()
	t.recipes[12055] = W.recipe(12055, "Red Mageweave Bag", 10051, 1, { { 4339, 4 } })
	t.recipes[12056] = W.recipe(12056, "Red Mageweave Vest", 10052, 1, { { 4339, 3 }, { 2321, 1 } })
	W.openTrade(t); W.run(1)
	R.ClearQueue()
	CB.S().makeSub = true
	local now = CB.prices.faction.now
	for _, id in ipairs({ 4339, 10024, 10051, 10052 }) do W.setBag(id, 0) end
	CB.Char().inMail = {}
	W.setBag(4338, 200); W.setBag(2321, 20); W.setBag(4339, 2)
	for _, id in ipairs({ 12053, 12055, 12056 }) do R.Pick(id, true); R.SetCrafts(id, "3") end
	up[10024], low[10024] = 1, 50000 -- gloves: one up, the lowest; two bolts in the bags make another
	now[10024] = { low = 50000, qty = 1, t = time() }
	local function nxt() local a, n = C.Next(); return a and a.id, n end
	local id, n = nxt()
	check(id == 3865 and n == 1, "the vest lacks one bolt: that is made, not the gloves the bags could make: " .. tostring(id) .. " x" .. tostring(n))
	W.press(function() C.Press() end); W.run(1)
	id, n = nxt()
	check(id == 12056 and n == 1, "then one vest, not three: " .. tostring(id) .. " x" .. tostring(n))
	W.press(function() C.Press() end); W.run(1)
	check(Or.Rank(R.Get(12056)) == Or.COVERED, "a vest in the bags waits to be posted: covered")
	id, n = nxt()
	check(id == 3865 and n == 4, "then the four bolts of the bag: " .. tostring(id) .. " x" .. tostring(n))
	W.press(function() C.Press() end); W.run(1)
	check(nxt() == 12055, "then the bag")
	W.press(function() C.Press() end); W.run(1)
	check(R.Left(12053) == 3 and R.Left(12055) == 2 and R.Left(12056) == 2, "one of each made, the gloves untouched")
	-- every item has one: the order of before, the rest of each batch
	W.setBag(4339, 6)
	id, n = nxt()
	check(id == 12053 and n == 3, "all covered: back to the gloves, the whole batch: " .. tostring(id) .. " x" .. tostring(n))
	-- undercut: after what has none for sale, before what is the lowest
	up[10052], low[10052] = 1, 50000; W.setBag(10052, 0)
	now[10052] = { low = 40000, qty = 1, t = time() }
	check(nxt() == 12056, "an undercut vest before more gloves")
	W.setBag(10051, 0)
	check(nxt() == 12055, "a bag with none for sale before the undercut vest")
	C.frame:Show(); C.Draw()
	local function cell(rid) for _, r in ipairs(C.ui.rows) do if r.task and r.task.id == rid then return r.cells[4]:GetText() end end end
	check(cell(12055):find("none for sale", 1, true) and cell(12056):find("undercut", 1, true) and cell(12053):find("has one", 1, true), "the lines say so")
	-- in the mail counts as covered, in the bank does not
	CB.Char().inMail = { [10051] = { n = 1, t = time() } }
	check(Or.Rank(R.Get(12055)) == Or.COVERED, "one in the mail: covered")
	CB.Char().inMail = {}
	CB.Char().bank = { items = { [10051] = 1 }, at = time() }
	check(Or.Rank(R.Get(12055)) == Or.MISSING, "one in the bank: still none on its way")
	CB.Char().bank = { items = {}, at = time() }
	-- a missing item the bags cannot finish is passed over, and no bolts are made for it meanwhile
	now[10052].low = 50000
	W.setBag(4338, 0); W.setBag(4339, 2)
	check(nxt() == 12053, "the bag's cloth is not here: the gloves go on")
	-- the option off: as before
	W.setBag(4338, 200)
	check(nxt() == 3865, "cloth again: bolts for the bag")
	CB.S().craftMissing = false
	check(nxt() == 12053, "the option off: what the bags can make now")
	CB.S().craftMissing = true
	-- (0.83.0) every part of the queue first, then the items
	W.setBag(4339, 3)
	id, n = nxt()
	check(id == 12056 or (id == 3865 and n == 1), "unticked: no more than the next item needs: " .. tostring(id) .. " x" .. tostring(n))
	C.frame:Show()
	CraftingBuddyCraftParts:SetChecked(true); CraftingBuddyCraftParts:GetScript("OnClick")(CraftingBuddyCraftParts)
	check(CB.S().craftParts == true, "the tick box on the window sets the option")
	local all
	for _, x in ipairs(C.Build()) do if x.id == 3865 then all = x.left end end
	id, n = nxt()
	check(id == 3865 and n == all and n > 4, "ticked: every bolt the queue needs in one batch: " .. tostring(n))
	W.press(function() C.Press() end); W.run(1)
	id, n = nxt()
	check(id == 12055 and n == 2, "then the items, none for sale first (the only one, so its whole batch): " .. tostring(id) .. " x" .. tostring(n))
	W.setBag(4338, 0); W.setBag(4339, 4)
	check(nxt() == 12055, "no cloth for the bolts still missing: items go on")
	W.setBag(4338, 200)
	CraftingBuddyCraftParts:SetChecked(false); CraftingBuddyCraftParts:GetScript("OnClick")(CraftingBuddyCraftParts)
	check(not CB.S().craftParts, "and unticks it")
	W.setBag(4339, 2)
	W.closeTrade(); W.run(1)
	local a, why, closed = C.Next()
	check(a == nil and closed and why:find("open Tailoring"), "the window closed: it says which to open")
	St.OnAH, Po.OwnLowest = onAH, ownLow
	now[10024], now[10052] = nil, nil
	for _, i in ipairs({ 4338, 4339, 2321, 10024, 10051, 10052 }) do W.setBag(i, 0) end
	CB.S().makeSub = false
	C.frame:Hide(); R.ClearQueue()
end

print("== Market profitable: crafts the bags can make that pay at today's prices are queued (0.50.0)")
do
	R.ClearQueue()
	CB.S().makeSub = false
	local saved = CB.Char().profs.Tailoring
	local recs = {}
	for id, w in pairs({
		[18401] = W.recipe(18401, "Bolt of Runecloth", 14048, 1, { { 14047, 5 } }),
		[18402] = W.recipe(18402, "Runecloth Belt", 13856, 1, { { 14048, 3 }, { 2321, 1 } }),
		[3865] = W.recipe(3865, "Bolt of Mageweave", 4339, 1, { { 4338, 5 } }),
	}) do recs[id] = R.RecipeFrom(w.info, w.sch, id, "Tailoring") end
	CB.Char().profs.Tailoring = { skill = 300, max = 300, recipes = recs }
	R.Changed()
	for _, id in ipairs({ 14047, 14048, 13856, 2321, 4338, 4339 }) do W.setBag(id, 0) end
	W.setBag(14047, 103); W.setBag(4338, 10)
	W.tsm.DBMarket[14047] = 500; W.tsm.DBMarket[14048] = 3000
	W.tsm.DBMarket[4338] = 1000; W.tsm.DBMarket[4339] = 3000 -- (mageweave bolts lose money)
	CB.S().minProfit = 2000 -- (Jon's 20s filter: it hid the bolts; it does not apply here)
	check(#C.MarketPlan() == 0, "Minimum profit 20% (the default): bolts at 14% over their cloth are not queued")
	CB.S().postAboveCost = true -- (Jon's setting: craft at anything above cost)
	local plan = C.MarketPlan()
	check(#plan == 1 and plan[1].id == 18401 and plan[1].n == 20, "103 runecloth: 20 bolts, the mageweave bolts left out at a loss")
	W.chat = {}
	C.MarketQueue()
	check(R.Queued(18401) and R.Crafts(18401) == 20 and not R.Queued(3865), "the bolts are queued, 20 crafts")
	check(lastChat("Market profitable queued 20 x Bolt of Runecloth") ~= nil, "chat says what it queued: " .. tostring(lastChat("Market")))
	check(#C.MarketPlan() == 0, "pressed again: the runecloth is the queue's now, nothing more to queue")
	W.setBag(14047, 3)
	W.chat = {}
	R.ClearQueue()
	C.MarketQueue()
	check(lastChat("nothing your bags can make pays") ~= nil, "3 runecloth: nothing to make, and it says so")
	CB.S().minProfit = nil; CB.S().postAboveCost = false
	CB.Char().profs.Tailoring = saved
	R.ClearQueue(); R.Changed()
end

print("== a silent UNKNOWN() refusal while we open a profession goes to the log, not chat (0.53.1)")
do
	W.chat = {}
	C.opening = { prof = "Enchanting", at = GetTime() }
	W.fire("ADDON_ACTION_BLOCKED", CB.ADDON, "UNKNOWN()")
	check(lastChat("silently blocked") == nil, "no red line in chat right after our own open")
	C.opening = nil
	W.fire("ADDON_ACTION_BLOCKED", CB.ADDON, "UNKNOWN()")
	check(lastChat("silently blocked") ~= nil, "any other time it is still reported")
end
