-- Post.lua: the Selling window, the floor over cost, above cost, liquidation; minimizing windows (UI.lua).
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local Po, L, O = CB.Post, CB.Ledger, CB.Options
local ah = W.ah
local BOLT = 4339

local function line(id) for _, l in ipairs(Po.Build()) do if l.id == id and not l.ahOnly then return l end end end -- (rows to post from; 0.55.0 adds rows for what is only up)
local function posts() return ah.posts and #ah.posts or 0 end

_G.ItemSniper = nil
CB.Recipes.ClearQueue()
W.openTrade({ name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
	[3865] = W.recipe(3865, "Bolt of Mageweave", BOLT, 1, { { 4338, 5 } }) } })
W.closeTrade()
W.setBag(BOLT, 10)
CB.db.ledger.lots[BOLT] = nil
L.Add(BOLT, 10, 5000, "craft")
W.fire("AUCTION_HOUSE_SHOW")
W.run(2)

print("== the Selling window is off to start with")
do
	check(CB.S().sellOn == false and not CraftingBuddySellingButton:IsShown(), "off: no Selling button on the main window")
	W.chat = {}
	W.slash("post")
	check(not Po.frame:IsShown() and lastChat("Selling window is off") ~= nil, "/cb post says it is off")
	local n = posts()
	W.press(function() CraftingBuddy_PostPressed("down") end)
	check(posts() == n, "the Post key does nothing")
	O.Set("sellOn", true)
	check(CraftingBuddySellingButton:IsShown(), "ticked: the button is there")
end

print("== the Selling window reads the price, then a press posts at a copper under the lowest")
do
	ah.listings[BOLT] = { { unitPrice = 7000, quantity = 20 } }
	CB.prices.faction.now[BOLT] = nil
	Po.readAt[BOLT] = nil
	CB.Gate.lastOther = -100
	Po.frame:Show()
	W.run(4)
	local l = line(BOLT)
	check(l and l.fresh and l.low == 7000 and l.price == 6999, "read: lowest 70s, posts at 69s99c")
	check(l.cost == 5000 and l.status == "post" and not l.underPaid, "over what it cost: due")
	local n = posts()
	W.press(function() CraftingBuddy_PostPressed("down") end)
	W.run(1)
	check(posts() == n + 1 and ah.posts[#ah.posts].quantity == 10 and ah.posts[#ah.posts].unitPrice == 6999, "one press: one post of all 10 at 69s99c")
	check(lastChat("posting 10 Bolt of Mageweave") ~= nil, "chat says so")
	check(#W.violations == 0, "the post ran inside the press")
end

print("== under what you paid: posted all the same at the market price (Jon: today's price decides), never under a vendor")
do
	W.setBag(BOLT, 10)
	ah.listings[BOLT] = { { unitPrice = 5000, quantity = 20 } }
	CB.prices.faction.now[BOLT] = { low = 5000, qty = 20, t = time() }
	local cloth = CB.prices.faction.now[4338]
	CB.prices.faction.now[4338] = { low = 200, qty = 500, t = time() } -- (a bolt from 5 cloth at 2s: making it pays)
	local l = line(BOLT)
	check(l.price == 4999 and l.status == "post" and l.underPaid, "49s99c after the cut is under the 50s paid, but the craft pays today: due, marked under cost")
	CB.prices.faction.now[4338] = { low = 2000, qty = 500, t = time() } -- (10s cloth: a bolt costs 50s to make, sells for less)
	check(line(BOLT).status == "hold", "under what you paid and the craft does not pay today: kept, waiting for the market")
	Po.LiqDB()[BOLT] = true
	check(line(BOLT).status == "post", "its Liquidate box sells it anyway")
	Po.LiqDB()[BOLT] = nil
	CB.prices.faction.now[4338] = { low = 200, qty = 500, t = time() }
	local it = W.items[BOLT]
	local was = it.sellPrice
	it.sellPrice = 4900
	l = line(BOLT)
	check(l.status == "vendor" and l.floor == math.ceil(4901 / 0.95), "after the cut no more than a vendor pays: not posted")
	-- (0.95.0) the verdict, kept for Item Sniper's Sell to vendor window
	local function goods() for _, g in ipairs(CB.VendorGoods()) do if g.id == BOLT then return g end end end
	local g = goods()
	check(g and g.n == l.n and g.vendor == 4900 and g.price == l.price and g.net <= 4900 and g.net == math.floor(g.net) and g.cut == 5 and g.low == l.low and g.t == time(), "VendorGoods: the bolts, as many as are for sale, with what it was judged by")
	local now = CB.prices.faction.now[BOLT]
	local read = Po.readAt[BOLT]
	now.t, Po.readAt[BOLT] = time() - 86400, nil
	check(line(BOLT).status == "read" and goods() ~= nil, "no fresh price (away from the auction house): still remembered")
	now.t, Po.readAt[BOLT] = time(), read
	W.setBag(BOLT, 0)
	check(goods() == nil, "none in the bags: no row")
	W.setBag(BOLT, 10)
	CB.S().paused = true
	check(goods() == nil, "paused: nothing is offered")
	CB.S().paused = nil
	it.sellPrice = 10
	check(line(BOLT).status == "post" and goods() == nil, "due at the auction house after all: forgotten")
	it.sellPrice = was
	ah.listings[BOLT] = { { unitPrice = 6000, quantity = 20 } }
	CB.prices.faction.now[BOLT] = { low = 6000, qty = 20, t = time() }
end

print("== liquidation: any price, a cut under the lowest, confirming the game's warning")
do
	O.Set("postLiquidate", true)
	O.Set("postLiqPct", 10)
	local l = line(BOLT)
	check(l.price == 5400 and l.status == "post", "10% under 60s: 54s, posted whatever the cost")
	for _, lot in ipairs(CB.db.ledger.lots[BOLT]) do lot.c = nil end -- (crafted, its cost unknown)
	check(line(BOLT).status == "post", "no cost needed")
	ah.postWarnBelow = 6000
	local n = posts()
	W.run(3)
	W.press(function() CraftingBuddy_PostPressed("down") end)
	W.run(1)
	check(posts() == n + 1 and ah.posts[#ah.posts].confirmed, "the game's low-price warning is confirmed while liquidating")
	O.Set("postLiquidate", false)
	ah.postWarnBelow = nil
	check(line(BOLT).status == "lowest", "yours just went up at 54s, under the lowest 60s: yours lowest, nothing more goes up")
	do
		local keep = CB.Cancel.own
		CB.Cancel.own = { { auctionID = 1, id = BOLT, unit = line(BOLT).mine, qty = 1, ahead = 12 } }
		check(line(BOLT).status == "tied", "12 of others' at the same price as yours: tied, to cancel (0.45.3)")
		CB.Cancel.own = keep
	end
	Po.own = {}
	check(line(BOLT).status == "post" and not line(BOLT).underPaid, "not liquidating, no cost known: posted at the market price all the same")
end

print("== liquidate one item (its row's box), or everything with the leftover materials")
do
	O.Set("postLiqPct", 0)
	Po.own = {}
	Po.LiqDB()[BOLT] = true
	local l = line(BOLT)
	check(l.liq and l.status == "post" and l.price == 5999, "the row's box: posted a copper under the lowest 60s, whatever it cost: " .. tostring(l.price))
	Po.LiqDB()[BOLT] = nil
	check(not line(BOLT).liq, "unticked: the normal rules again")
	-- leftover cloth Crafting Buddy bought for the queue, and thread from a vendor
	CB.db.ledger.lots[4338] = { { q = 7, c = 1000, s = "ah", t = time(), ch = CB.CharKey() } }
	W.setBag(4338, 7)
	CB.prices.faction.now[4338] = { low = 1200, qty = 50, t = time() }
	Po.readAt[4338] = time()
	check(line(4338) == nil, "not liquidating: leftover materials are not offered")
	O.Set("postLiquidate", true)
	local c = line(4338)
	check(c and c.leftover and c.n == 7 and c.status == "post" and c.price == 1199, "liquidate everything: the 7 leftover cloth go up a copper under the lowest")
	O.Set("postLiquidate", false)
	CB.db.ledger.lots[4338] = nil
	W.setBag(4338, 0)
end

print("== Item Sniper's statuses: due, yours lowest, loss, vendor")
do
	CB.db.ledger.lots[BOLT] = nil
	L.Add(BOLT, 10, 5000, "craft")
	Po.own = {}
	local r = CB.Prices.Reading(BOLT)
	local function at(low) CB.prices.faction.now[BOLT] = { low = low, qty = 10, t = time() } end
	O.Set("postAboveCost", true)
	at(9000)
	check(line(BOLT).status == "post" and Po.STATUS_TEXT.post:find("due"), "over cost: due")
	Po.own[BOLT] = { unit = 9000, t = time() }
	check(line(BOLT).status == "lowest", "yours up at the lowest: yours lowest")
	Po.own[BOLT] = { unit = 9500, t = time() }
	check(line(BOLT).status == "post", "someone lists under yours: due again")
	Po.own = {}
	at(5200)
	local cl = CB.prices.faction.now[4338]
	CB.prices.faction.now[4338] = { low = 200, qty = 500, t = time() }
	check(line(BOLT).status == "post" and line(BOLT).underPaid, "51s99c less the cut is under the 50s it cost (the craft pays today): due, marked under cost")
	CB.prices.faction.now[4338] = cl
	local it = W.items[BOLT]
	local was = it and it.sellPrice
	if it then it.sellPrice = 6000 end
	at(6000)
	check(line(BOLT).status == "vendor", "a vendor pays more than the house leaves: vendor")
	if it then it.sellPrice = was end
	O.Set("postAboveCost", false)
	CB.prices.faction.now[BOLT] = r
end

print("== every window can be minimized to its title bar and back")
do
	local win = CraftingBuddyPost
	local h = win:GetHeight()
	check(win.MinimizeButton ~= nil and CraftingBuddyFrame.MinimizeButton ~= nil and CraftingBuddySettings.MinimizeButton ~= nil, "each window has a minimize button")
	win:Show()
	local clipped
	local was = win.SetClipsChildren
	win.SetClipsChildren = function(self, v) if v then clipped = true end end
	win.MinimizeButton:GetScript("OnClick")(win.MinimizeButton)
	check(win.minimized and win:GetHeight() == CB.UI.TITLE_H, "minimized: the title bar only")
	check(not clipped, "without clipping its children (it left a strip in game)")
	local shown = 0
	for _, list in ipairs({ { win:GetChildren() }, { win:GetRegions() } }) do
		for _, o in ipairs(list) do
			if o:IsShown() and o ~= win.title and o ~= win.CloseButton and o ~= win.MinimizeButton and o ~= win.fill and o ~= win.cog then shown = shown + 1 end
		end
	end
	check(shown == 0, "the whole body is hidden: " .. shown .. " part(s) still shown")
	-- the window's code shows a row while folded: put away again
	local body
	for _, o in ipairs({ win:GetChildren() }) do if o ~= win.CloseButton and o ~= win.MinimizeButton and o ~= win.cog then body = o break end end
	body:Show()
	check(not body:IsShown(), "a part the window's code shows while folded does not appear at all (it blinked in game)")
	W.run(1)
	check(not body:IsShown(), "a part shown while folded is put away")
	win.MinimizeButton:GetScript("OnClick")(win.MinimizeButton)
	check(not win.minimized and win:GetHeight() == h, "restored")
	check(body:IsShown(), "and the body is back")
	win.SetClipsChildren = was
	win:Hide()
	W.fire("AUCTION_HOUSE_CLOSED")
	O.Set("sellOn", false)
	check(not CraftingBuddySellingButton:IsShown(), "unticked again: the button goes")
end

print("== a window's place and folded state are kept")
do
	local win = CraftingBuddyStats
	win.MinimizeButton:GetScript("OnClick")(win.MinimizeButton)
	local d = CB.db.windows and CB.db.windows.CraftingBuddyStats
	check(d and d.min == true, "folded: saved")
	win.MinimizeButton:GetScript("OnClick")(win.MinimizeButton)
	check(d.min == nil, "opened again: saved")
	d.x, d.y, d.min = 100, 500, true
	CB.UI.RestoreWindows()
	local p, _, rp, x, y = win:GetPoint(1)
	check(p == "TOPLEFT" and x == 100 and y == 500 and win.minimized, "at login: back where it was, folded")
	CB.UI.Minimize(win, false)
end

print("== windows stack: opened or clicked comes to the front, each on its own level, opaque")
do
	local a, b = CraftingBuddyStock, CraftingBuddyCrafter
	check(a._toplevel and b._toplevel, "every window is toplevel (raised when clicked)")
	check(a.fill ~= nil, "a solid fill under each window")
	a:Show(); b:Show()
	check(b._raisedAt > a._raisedAt, "the window opened last is in front")
	a:GetScript("OnMouseDown")(a)
	check(a._raisedAt > b._raisedAt, "a click brings a window to the front")
	a:Hide(); b:Hide()
end

print("== only what Crafting Buddy crafted is offered, as many as it crafted, and not a part the queue needs")
do
	CB.db.ledger.lots[BOLT] = nil
	W.setBag(BOLT, 10)
	L.Add(BOLT, 6, 3000, "ah")
	check(line(BOLT) == nil, "bolts bought, not crafted: not offered")
	L.Add(BOLT, 4, 5000, "craft")
	check(line(BOLT) and line(BOLT).n == 4, "4 crafted of the 10 in the bags: 4 offered")
	CB.Recipes.Pick(12053, true)
	local gl = CB.Recipes.Get(12053)
	if gl then
		check(line(BOLT) == nil, "the queue still needs bolts (for the gloves): not offered")
	end
	CB.Recipes.ClearQueue()
	CB.db.ledger.lots[BOLT] = nil
end

print("== a craft for the queue is for sale; a make-first part or a craft by hand is not")
do
	local L = CB.Ledger
	CB.db.ledger.lots[BOLT] = nil
	CB.Recipes.ClearQueue()
	CB.Crafter.Crafted(3865, CB.Recipes.Get(3865)) -- (bolts, not ticked: a part, or by hand)
	check(CB.db.ledger.lots[BOLT][1].s:find("^made") and L.Crafted(BOLT) == 0, "not ticked: filed as made, not offered")
	CB.Recipes.Pick(3865, true)
	CB.Crafter.Crafted(3865, CB.Recipes.Get(3865))
	check(L.Crafted(BOLT) == 1, "ticked: filed as craft, offered")
	CB.Recipes.ClearQueue()
	-- older lots: all "craft"; only a queue output or a stock target keeps it
	CB.db.ledger.lots[BOLT] = { { q = 5, c = 100, s = "craft", t = time(), ch = CB.CharKey() } }
	CB.db.ledger.lots[GLOVESX or 99999] = { { q = 2, c = 100, s = "craft", t = time(), ch = CB.CharKey() } }
	CB.Char().stock = CB.Char().stock or {}
	CB.Char().stock[99999] = 3
	L.MigrateCraftLots()
	check(CB.db.ledger.lots[BOLT][1].s == "made", "bolts, neither ticked nor stocked: made")
	check(CB.db.ledger.lots[99999][1].s == "craft", "a stock target keeps its crafts for sale")
	CB.Char().stock[99999] = nil; CB.db.ledger.lots[99999] = nil; CB.db.ledger.lots[BOLT] = nil
end

print("== a finished good filed as made is still for sale; a part filed as made is not")
do
	local PANTS = 99998
	CB.Recipes.Each(function() end)
	CB.db.ledger.lots[PANTS] = { { q = 2, c = 500000, s = "made", t = time(), ch = CB.CharKey() } }
	CB.db.ledger.lots[BOLT] = { { q = 5, c = 100, s = "made", t = time(), ch = CB.CharKey() } }
	check(CB.Ledger.Crafted(PANTS, nil, true) == 2, "goods: made lots count")
	check(CB.Ledger.Crafted(BOLT, nil, false) == 0, "parts: made lots do not")
	CB.db.ledger.lots[PANTS] = nil; CB.db.ledger.lots[BOLT] = nil
end

print("== auctions run 2 hours to start with; the 2h / 8h / 24h buttons change it")
do
	check(CB.Post.Duration and CB.Post.Duration() == 1, "2 hours (the game's index 1)")
	W.click(_G.CraftingBuddyPostHours24)
	check(CB.S().postHours == 24 and CB.Post.Duration() == 3, "24h pressed: 24 hours")
	W.click(_G.CraftingBuddyPostHours2)
	check(CB.S().postHours == 2, "back to 2")
end

print("== revenue and profit for each line; a loss in brackets")
do
	local l = { n = 2, price = 10000, cost = 12000 }
	local rev, prof = CB.Post.Potential(l)
	check(rev == 19000 and prof == 19000 - 24000, "2 at 1g: 1g90s after the cut, 50s loss")
	check(select(2, CB.Post.Potential({ n = 1, price = 100 })) == nil, "no cost: no profit shown")
end

print("== the log: a tick box per kind; chat lines and settings are logged; hidden kinds are left out")
do
	local Log = CB.ActivityLog
	CB.Print("hello from the test")
	O.Set("postMinPct", 25); O.Set("postMinPct", 20)
	local msg, set
	for _, e in ipairs(CB.db.log) do
		if e.k == "message" and e.m:find("hello from the test") then msg = true end
		if e.k == "setting" and e.m:find("set to 25") then set = true end
	end
	check(msg and set, "a chat line and a setting change are in the log")
	check(Log.Hidden("message") and not Log.Hidden("sale"), "chat messages hidden to start with, the rest shown")
	Log.frame:Show()
	check(_G.CraftingBuddyLogShow_sale and _G.CraftingBuddyLogShow_sale:GetChecked(), "a tick box per kind")
	_G.CraftingBuddyLogShow_setting:SetChecked(false); W.click(_G.CraftingBuddyLogShow_setting) -- (the game unticks it before OnClick)
	check(Log.Hidden("setting"), "unticked: hidden")
	W.click(_G.CraftingBuddyLogAll)
	check(not Log.Hidden("message"), "All: every kind")
	Log.HideDB().message = nil
	Log.frame:Hide()
end

print("== Minimize all (S16): every open window folds; once all are folded the same button brings them back")
do
	local UI = CB.UI
	local main, post = _G.CraftingBuddyFrame, CB.Post.frame
	main:Show(); post:Show()
	check(_G.CraftingBuddyFrameMinimizeAll ~= nil, "the button beside the main window's own minimize")
	W.click(_G.CraftingBuddyFrameMinimizeAll)
	check(main.minimized and post.minimized and main:IsShown() and post:IsShown(), "both folded, both still open")
	check(UI.AllFolded(), "all folded: the button now expands")
	W.click(_G.CraftingBuddyFrameMinimizeAll)
	check(not main.minimized and not post.minimized, "expanded again")
	W.slash("windows minimize")
	check(main.minimized and post.minimized, "/cb windows minimize")
	W.slash("windows expand")
	check(not main.minimized and not post.minimized, "/cb windows expand")
	main:Hide(); post:Hide()
end

print("== Close all (0.69.0, S29): the gold X closes every window, the main one too")
do
	local main, post, vend = _G.CraftingBuddyFrame, CB.Post.frame, _G.CraftingBuddyVendors
	local function open() main:Show(); post:Show(); vend:Show() end
	open()
	check(_G.CraftingBuddyFrameCloseAll ~= nil, "the button beside Minimize all")
	W.click(_G.CraftingBuddyFrameCloseAll)
	check(not main:IsShown() and not post:IsShown() and not vend:IsShown(), "all closed, the Vendor finder (secure buttons) too")
	open()
	W.slash("windows close")
	check(not main:IsShown() and not post:IsShown() and not vend:IsShown(), "/cb windows close")
end

print("== profit each and for all held; a loss in brackets")
do
	check(CB.Post.ProfitText(-150):find("%(1s 50c%)") or CB.Post.ProfitText(-150):find("%(") , "a loss in brackets")
	check(CB.Post.ProfitText(nil):find("-") ~= nil, "unknown: -")
end

print("== nothing listed: a box asks the price to sell at and how many to keep; the price is used while nobody lists it")
do
	Po.asked, Po.askQueue = {}, {}; Po.noListing.item = nil; Po.noListing:Hide()
	O.Set("sellOn", true); O.Set("postLiquidate", false); CB.Post.LiqDB()[BOLT] = nil
	W.setBag(BOLT, 10); CB.db.ledger.lots[BOLT] = nil; L.Add(BOLT, 10, 5000, "craft")
	W.fire("AUCTION_HOUSE_SHOW"); W.run(1)
	ah.listings[BOLT] = {}
	CB.prices.faction.now[BOLT] = nil
	Po.readAt[BOLT] = nil
	CB.Gate.lastOther = -100
	Po.frame:Show()
	W.run(4)
	local l = line(BOLT)
	check(l and l.listed == false, "read: nobody lists it: " .. tostring(l and l.listed) .. " " .. tostring(l and l.status))
	W.run(1)
	for _ = 1, 10 do -- (other items nobody lists come first: Skip them)
		if not Po.noListing.item or Po.noListing.item.id == BOLT then break end
		W.click(_G.CraftingBuddyNoListingSkip)
	end
	check(Po.noListing:IsShown() and Po.noListing.item and Po.noListing.item.id == BOLT, "the box asks about it")
	Po.SaveNoListing("1g20s", "4")
	check(Po.SetPrices()[BOLT] == 12000 and CB.Char().stock[BOLT] == 4, "saved: 1g20s, keep 4")
	check(not Po.noListing:IsShown(), "the box closes")
	l = line(BOLT)
	check(l.price == 12000, "posts at the price you set while nobody lists it: " .. tostring(l.price))
	W.run(4)
	check(not (Po.noListing.item and Po.noListing.item.id == BOLT), "asked once a session")
	Po.askQueue = {}; Po.noListing.item = nil; Po.noListing:Hide()
	Po.SetPrices()[BOLT] = nil; CB.Char().stock[BOLT] = nil
	Po.frame:Hide()
end

print("== hovering a Selling row shows the game's item tooltip (TSM adds to it), then Crafting Buddy's lines")
do
	local row = _G.CraftingBuddyPostRow1
	if row and row.line then
		W.tooltipLink = nil
		row:GetScript("OnEnter")(row)
		check(W.tooltipLink and W.tooltipLink:find("|Hitem:", 1, true), "the item's link was shown")
		row:GetScript("OnLeave")(row)
	else
		check(true, "(no row drawn here)")
	end
end

print("== the Selling window has an On AH column: your units of the item up now")
do
	local heads = {}
	for _, h in ipairs(Po.COLS) do heads[h[1]] = h end
	check(heads["On AH"] and heads["On AH"][2] > heads["In bags"][2] and heads["On AH"][2] < heads["Cost"][2], "On AH sits between In bags and Cost")
	local row = _G.CraftingBuddyPostRow1
	if row and row.line then check(row.cells[11]:GetText() ~= nil, "a row fills it") end
end

print("== Add an item to sell: drag it in, give its cost, and Selling posts it")
do
	O.Set("sellOn", true)
	local BELT = 14131 -- (no recipe of this character makes it)
	W.setBag(BELT, 3)
	CB.db.ledger.lots[BELT] = nil
	check(line(BELT) == nil, "an item no recipe made is not offered")
	local A = CB.AddItem
	W.slash("add")
	check(A.frame:IsShown(), "/cb add opens the box")
	W.cursor = { kind = "item", id = BELT }
	CraftingBuddyAddItemSlot:GetScript("OnReceiveDrag")(CraftingBuddyAddItemSlot)
	check(A.id == BELT and W.cursor == nil and A.count:GetText() == "3", "dropped in: the item, all 3 in the bags")
	A.cost:SetText("1g 50s")
	A.count:SetText("2")
	W.chat = {}
	check(A.Add() and lastChat("added 2 Ritual Belt") ~= nil, "added: 2 at 1g50s each")
	local l = line(BELT)
	check(l and l.n == 2 and l.matCost == 15000, "Selling offers the 2, at what was given as their cost")
	W.setBag(BELT, 0)
	CB.db.ledger.lots[BELT] = nil
	A.frame:Hide()
	O.Set("sellOn", false)
end

print("== crafted goods in the reagent bag are not offered for posting, and the step goes on (0.53.2)")
do
	CB.Recipes.ClearQueue()
	W.openTrade({ name = "Tailoring", skill = 200, max = 225, line = 197, recipes = {
		[3865] = W.recipe(3865, "Bolt of Mageweave", BOLT, 1, { { 4338, 5 } }) } })
	W.closeTrade()
	W.setBag(BOLT, 0)
	W.bags[5] = { BOLT }; W.bagCounts = W.bagCounts or {}; W.bagCounts[5] = { 12 }
	CB.db.ledger.lots[BOLT] = nil
	L.Add(BOLT, 12, 5000, "craft")
	check(CB.InBags(BOLT) == 12 and Po.InMainBags(BOLT) == 0, "12 bolts in the bags, none outside the reagent bag")
	W.chat = {}
	check(line(BOLT) == nil, "Selling does not offer them")
	check(lastChat("reagent bag") ~= nil, "and says once that the auction house will not post from the reagent bag")
	check(Po.Next() == nil, "the next step has no post to make")
	W.bags[5] = nil; W.bagCounts[5] = nil
	CB.db.ledger.lots[BOLT] = nil
end

print("== (0.55.0) Selling also lists what is only up on the AH, and cancelled auctions waiting in the mail")
do
	local St = CB.Stock
	W.setBag(BOLT, 0)
	CB.Char().onAH = { [BOLT] = { n = 3, t = time() + 5 } }
	local function any(id) for _, x in ipairs(Po.Build()) do if x.id == id then return x end end end
	local l = any(BOLT)
	check(l and l.n == 0 and l.ahOnly and (l.status == "up" or l.status == "undercut" or l.status == "lowest"), "3 bolts up, none in the bags: a row of its own (" .. tostring(l and l.status) .. ")")
	check(Po.Next() == nil or Po.Next().id ~= BOLT, "nothing is posted from it")
	-- (0.78.0, Jon) its revenue and profit are those of the auctions up, in grey; the totals do not count them
	local ownWas = Po.own[BOLT]
	Po.own[BOLT] = { unit = 1000, t = time() }
	local rev, prof, n = Po.UpPotential({ id = BOLT, n = 0, ahOnly = true, mine = 1000, cost = 1200 })
	check(rev == 2850 and prof == 2850 - 3600 and n == 3, "3 up at 10s, cost 12s: 28s50c after the cut, 7s50c loss")
	check(Po.UpPotential({ id = BOLT, n = 2, mine = 1000, cost = 1 }) == nil, "units in the bags: the row shows those")
	check(Po.UpPotential({ id = BOLT, n = 0, ahOnly = true, cost = 1 }) == nil, "your price not known: nothing shown")
	local shown = Po.frame and Po.frame:IsShown()
	if Po.frame then
		Po.frame:Show(); Po.Draw()
		local row
		for i = 1, 30 do local x = _G["CraftingBuddyPostLiq" .. i]; local w = x and x:GetParent(); if w and w.line and w.line.id == BOLT then row = w end end
		check(row and row.cells[7]:GetText() == "|cff888888" .. CB.Money(2850) .. "|r", "the row shows 28s50c in grey (" .. tostring(row and row.cells[7]:GetText()) .. ")")
		if not shown then Po.frame:Hide() end
	else check(false, "the Selling window's frame is found") end
	Po.own[BOLT] = ownWas
	CB.Char().onAH = {}
	table.insert(CB.Sales.DB().returned, { t = time(), id = BOLT, n = 2, lost = 0, ch = CB.CharKey(), cancel = true, mail = true })
	l = any(BOLT)
	check(l and l.status == "cancelled" and l.cancelMail == 2, "2 cancelled and still in the mail: a row that says so")
	table.remove(CB.Sales.DB().returned)
	-- (0.73.3) loot and materials you auction yourself get no row; what you added by hand does
	local WOOL = 987654 -- (no recipe makes it)
	CB.Char().onAH = { [WOOL] = { n = 25, t = time() + 5 }, [BOLT] = { n = 3, t = time() + 5 } }
	check(any(WOOL) == nil and any(BOLT) ~= nil, "up on the AH: a row for the craft, none for what no recipe makes")
	L.Add(WOOL, 25, 100, "ah")
	check(any(WOOL) == nil, "bought at the auction house: still none")
	L.Add(WOOL, 1, 100, "added")
	check(any(WOOL) ~= nil, "added by hand: a row")
	CB.db.ledger.lots[WOOL] = nil
	CB.Char().onAH = {}
	table.insert(CB.Sales.DB().returned, { t = time(), id = WOOL, n = 2, lost = 0, ch = CB.CharKey(), cancel = true, mail = true })
	check(any(WOOL) == nil, "cancelled and in the mail: none for what no recipe makes")
	table.remove(CB.Sales.DB().returned)
end

print("== (0.59.0) a bait listing far under the usual price is not undercut")
do
	W.setBag(BOLT, 10)
	CB.db.ledger.lots[BOLT] = nil
	L.Add(BOLT, 10, 5000, "craft")
	O.Set("sellOn", true)
	Po.LiqDB()[BOLT] = nil
	Po.own[BOLT] = nil
	local usualWas, baitWas = CB.History.Usual, CB.Prices.BAIT_PCT
	CB.History.Usual, CB.Prices.BAIT_PCT = function() return 7000 end, 20
	CB.prices.faction.now[BOLT] = { low = 1500, qty = 1, t = time() }
	CB.prices.faction.floor = {}
	check(line(BOLT).status == "read" and line(BOLT).rows, "(0.65.0) its listings are read before it is called a bait")
	CB.Floor.Note(BOLT, { { unitPrice = 1500, quantity = 1 }, { unitPrice = 7000, quantity = 500 } }, true)
	local l = line(BOLT)
	check(l and l.bait == 1500 and l.price == 6999 and l.status == "post", "15s against a usual 70s: posted at 69s99c, not under the bait")
	Po.own[BOLT] = { unit = 6999, t = time() }
	local st = line(BOLT).status
	check(st == "lowest" or st == "tied", "one of yours up at 69s99c: yours counts as lowest, no more posted (" .. tostring(st) .. ")")
	Po.own[BOLT] = nil
	CB.prices.faction.now[BOLT] = { low = 6000, qty = 20, t = time() }
	l = line(BOLT)
	check(not l.bait and l.price == 5999, "60s (14% under): a real price, undercut as before")
	Po.LiqDB()[BOLT] = true
	CB.prices.faction.now[BOLT] = { low = 1500, qty = 1, t = time() }
	check(not line(BOLT).bait, "liquidating: the bait is not looked at")
	Po.LiqDB()[BOLT] = nil
	CB.History.Usual, CB.Prices.BAIT_PCT = usualWas, baitWas
	CB.prices.faction.now[BOLT] = { low = 6000, qty = 20, t = time() }
	O.Set("sellOn", false)
	CB.db.ledger.lots[BOLT] = nil
end

print("== (0.73.4) what the auction house refuses says why, is not called yours, and does not hold up the rest")
do
	O.Set("sellOn", true)
	W.setBag(BOLT, 10)
	CB.db.ledger.lots[BOLT] = nil
	L.Add(BOLT, 10, 5000, "craft")
	Po.own, Po.failed, Po.inflight = {}, {}, nil
	CB.prices.faction.now[BOLT] = { low = 7000, qty = 20, t = time() }
	local function press() W.run(3); CB.prices.faction.now[BOLT].t = time(); W.press(function() CraftingBuddy_PostPressed("down") end) end
	check(line(BOLT).status == "post", "before: due")
	W.unsellable = { [BOLT] = true }
	check(line(BOLT).status == "refused" and Po.Next() == nil, "the game says it cannot be sold: said on the row, not posted")
	C_Container.GetContainerItemDurability = function() return 20, 60 end
	check(line(BOLT).status == "damaged", "20 of 60 durability: damaged")
	Po.frame:Show(); Po.Draw()
	check(Po.ui.next:GetText():find("damaged") ~= nil, "and the top of the window says to repair")
	local n = posts()
	press()
	check(posts() == n and not Po.inflight, "a press posts nothing")
	C_Container.GetContainerItemDurability, W.unsellable = nil, nil
	check(line(BOLT).status == "post", "repaired: due again")
	ah.postRefuse = 4
	W.chat = {}
	press()
	local l = line(BOLT)
	check(not Po.inflight and l.status == "failed" and l.why:find("ItemNotFound") and lastChat("was not posted") ~= nil, "refused inside the press: the reason in chat and on the row")
	check(Po.OwnLowest(BOLT) == nil, "it does not count as yours up")
	check(lastChat("posting 10") == nil and Po.Next() == nil, "no 'posting' line, and the turn passes to the next item")
	ah.postRefuse = nil
	W.run(Po.AGAIN + 1)
	CB.prices.faction.now[BOLT].t = time()
	check(line(BOLT).status == "post", "a minute later: tried again")
	ah.postSilent = true
	press()
	check(Po.inflight ~= nil, "no answer yet: on its way")
	W.run(Po.TIMEOUT + 1)
	CB.prices.faction.now[BOLT].t = time()
	check(not Po.inflight and line(BOLT).status == "failed" and Po.OwnLowest(BOLT) == nil, "no answer at all: given up, not called yours")
	ah.postSilent = nil
	Po.failed, Po.own = {}, {}
	n = posts()
	press()
	W.run(1)
	check(posts() == n + 1 and not Po.inflight and Po.failed[BOLT] == nil, "a good post still goes up")
	Po.own = {}
	O.Set("sellOn", false)
	CB.db.ledger.lots[BOLT] = nil
end

print("== (0.70.0) the X takes an item off the window; the Removed button puts it back")
do
	local Cn = CB.Cancel
	O.Set("sellOn", true)
	W.setBag(BOLT, 10)
	CB.db.ledger.lots[BOLT] = nil
	L.Add(BOLT, 10, 5000, "craft")
	Po.own[BOLT] = nil
	CB.prices.faction.now[BOLT] = { low = 7000, qty = 20, t = time() }
	Po.frame:Show()
	Po.Draw()
	local function rowOf(id) for i = 1, 14 do local r = _G["CraftingBuddyPostRow" .. i]; if r and r:IsShown() and r.line and r.line.id == id then return r end end end
	local function nextIs(id) local l = Po.Next(); return l and l.id == id or false end
	check(rowOf(BOLT) and nextIs(BOLT), "before: a row, next to post")
	local ownWas = Cn.own
	Cn.own = { { auctionID = 987, id = BOLT, unit = 8000, qty = 5 } }
	local rows = { { unitPrice = 7000, quantity = 50 } }
	Cn.Judge(BOLT, rows, true)
	check(Cn.due[987] ~= nil, "an undercut auction of it is due to cancel")
	W.click(rowOf(BOLT).remove)
	Po.Draw()
	check(CB.db.sellRemoved[BOLT] and not rowOf(BOLT) and not line(BOLT), "X: the row is gone, and kept so in the saved settings")
	check(not nextIs(BOLT), "it is not posted")
	check(Cn.due[987] == nil, "its auction is no longer due to cancel")
	Cn.Judge(BOLT, rows, true)
	check(Cn.due[987] == nil, "nor after the next reading")
	O.Set("postLiquidate", true)
	check(not nextIs(BOLT) and not line(BOLT), "Liquidate everything leaves it out")
	O.Set("postLiquidate", false)
	check(CraftingBuddyPostRemoved:GetText() == "Removed (1)", "the button counts it")
	W.click(CraftingBuddyPostRemoved)
	Po.Draw()
	local r = rowOf(BOLT)
	check(r and r.line.removed and r.line.n == 10 and not nextIs(BOLT), "Removed: its row shows, still not posted")
	W.click(r.remove)
	Po.Draw()
	check(not CB.db.sellRemoved[BOLT] and rowOf(BOLT) and nextIs(BOLT) and not Po.showRemoved, "+: back, and next to post")
	Po.SetRemoved(BOLT, true)
	CB.AddItem.Set(BOLT)
	CB.AddItem.cost:SetText("50s"); CB.AddItem.count:SetText("1")
	CB.AddItem.Add()
	check(not Po.IsRemoved(BOLT), "Add item puts it back too")
	Cn.own, Cn.due[987] = ownWas, nil
	Po.frame:Hide()
	O.Set("sellOn", false)
	CB.db.ledger.lots[BOLT] = nil
end
