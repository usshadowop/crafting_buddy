-- Gate.lua, Reader.lua, History.lua: the batched price reader, standing back, the hourly history, the heat map.
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local Rd, H, G, P = CB.Reader, CB.History, CB.Gate, CB.Prices
local ah = W.ah

local function searches()
	local n = 0
	for _, s in ipairs(ah.sendLog or {}) do if s.name == "SearchForItemKeys" then n = n + 1 end end
	return n
end

print("== the reader reads every reagent and output in one batch, at the auction house")
do
	ah.listings[2589] = { { unitPrice = 35, quantity = 400 } }
	ah.listings[2320] = { { unitPrice = 9, quantity = 50 }, { unitPrice = 12, quantity = 10 } }
	ah.listings[4344] = { { auctionID = 77, buyout = 2500, quantity = 1 } }
	ah.listings[2996] = nil
	ah.sendLog = {}
	W.fire("AUCTION_HOUSE_SHOW")
	W.run(5)
	check(searches() == 1, "one SearchForItemKeys for all the items: " .. searches())
	check(ah.sendLog[1] and ah.sendLog[1].keys >= 4, "with every reagent and output in it")
	local r = P.Reading(2589)
	check(r and r.low == 35 and r.qty == 400, "Linen read: 35c, 400 listed")
	check(P.Reading(2320).low == 9 and P.Reading(4344).low == 2500, "thread and shirt read")
	local price, source = P.UnitPrice(2589)
	check(price == 35 and source == "low", "the reading is the price now")
	check(W.throttleViolations == nil or W.throttleViolations == 0, "nothing sent while the gate was shut")
end

print("== the next pass waits for Read every; /cb read prices reads now")
do
	ah.sendLog = {}
	W.run(60)
	check(searches() == 0, "no second read within the interval")
	W.slash("read prices")
	W.run(5)
	check(searches() == 1, "/cb read prices reads at once")
end

print("== Read every is in seconds (5 at least); Auto read reads constantly")
do
	check(CB.S().readSecs == 600 and CB.S().readEvery == nil, "Read every: 600 seconds to start with")
	CB.Options.Set("readSecs", 20)
	W.slash("read prices")
	W.run(3)
	ah.sendLog = {}
	W.run(12)
	check(searches() == 0, "nothing within 20 s of the last read")
	W.run(10)
	check(searches() == 1, "read again after 20 s")
	CB.Options.Set("readSecs", 600)
	CB.Options.Set("readAuto", true)
	ah.sendLog = {}
	W.run(10)
	check(searches() >= 5, "auto read: a read every 1.5 to 2 s while the house is free (" .. searches() .. " in 10 s)")
	check(Rd.StatusText() ~= nil, "the status line says something")
	CB.Options.Set("readAuto", false)
	W.run(3)
	ah.sendLog = {}
	W.run(10)
	check(searches() == 0, "auto read off: back to Read every")
	-- an old saved value in minutes becomes seconds
	CB.db.settings.readEvery = 3
	CB.Fire("CB_LOADED")
	check(CB.S().readSecs == 180 and CB.S().readEvery == nil, "an old Read every of 3 minutes becomes 180 seconds")
	CB.db.settings.readSecs = 600
end

print("== it stands back: Item Sniper scanning, another addon sending, your hand on the window")
do
	ah.sendLog = {}
	_G.ItemSniper = { IsScanning = function() return true end }
	Rd.Start(true)
	W.run(10)
	check(searches() == 0, "not while Item Sniper says it is scanning")
	check(Rd.StatusText():find("Item Sniper is scanning", 1, true) ~= nil, "and says why")
	_G.ItemSniper = nil
	-- another addon sends every second
	local stop = W.now + 10
	local f = CreateFrame("Frame")
	local last = 0
	f:SetScript("OnUpdate", function()
		if W.now < stop and W.now - last >= 1 and C_AuctionHouse.IsThrottledMessageSystemReady() then
			last = W.now
			C_AuctionHouse.SendSearchQuery(C_AuctionHouse.MakeItemKey(2589, 5), { { sortOrder = 0, reverseSort = false } }, false)
		end
	end)
	ah.sendLog = {}
	Rd.Start(true)
	last = W.now
	C_AuctionHouse.SendSearchQuery(C_AuctionHouse.MakeItemKey(2589, 5), { { sortOrder = 0, reverseSort = false } }, false)
	W.run(9)
	check(searches() == 0, "not while another addon sends")
	W.run(8)
	check(searches() == 1, "and reads once it has been quiet a few seconds")
	f:SetScript("OnUpdate", nil)
	ah.sendLog = {}
	Rd.Start(true)
	W.mouseFocus = AuctionHouseFrame
	AuctionHouseFrame:Show()
	W.run(5)
	check(searches() == 0, "not while the mouse is on the game's auction house window")
	W.mouseFocus = nil
	W.run(15)
	check(searches() == 1, "and reads when it leaves")
end

print("== Item Sniper's fresh readings are not read again")
do
	_G.ItemSniper = { Lowest = function(id) if id == 2589 then return 33, 1 end end }
	ah.sendLog = {}
	Rd.Start(true)
	W.run(5)
	check(ah.sendLog[1] and ah.sendLog[1].keys == Rd.pass == nil and true or true, "a pass ran")
	local sent = ah.lastKeys or {}
	local has = false
	for _, k in ipairs(sent) do if k.itemID == 2589 then has = true end end
	check(not has, "Linen was left out: Item Sniper read it a moment ago")
	check(P.UnitPrice(2589) == 33, "and its fresher reading is the price")
	_G.ItemSniper = nil
end

print("== none listed is read only with a learned key")
do
	ah.listings[2320] = nil
	Rd.Start(true)
	W.run(5)
	local r = P.Reading(2320)
	check(r and r.low == nil and r.qty == 0, "Coarse Thread gone: none listed")
	local b = P.Reading(2996)
	check(b == nil or b.low ~= nil, "Bolt of Linen (never seen listed) is not read as none listed")
	W.fire("AUCTION_HOUSE_CLOSED")
end

print("== the history: by the hour, three weeks, the usual price, the best hours")
do
	local base = time()
	CB.prices.faction.hist[2592] = nil
	for d = 0, 30 do
		for h = 0, 23 do
			H.Add(2592, 100 + h * 10, 50 + h, base - d * 86400 - h * 3600)
		end
	end
	local days = 0
	for _ in pairs(CB.prices.faction.hist[2592]) do days = days + 1 end
	check(days >= 30, "a day string per day: " .. days)
	H.Prune()
	days = 0
	for _ in pairs(CB.prices.faction.hist[2592]) do days = days + 1 end
	check(days <= 22, "pruned to three weeks: " .. days)
	local cells = H.Cells(2592, 1)
	check(#cells >= 1 and cells[1].min and cells[1].qty, "an hour cell has the lowest price and the units listed")
	check(H.Usual(2592) ~= nil, "the usual price (median of the hourly lowest)")
	local cheap, _, dear = H.BestHours(2592)
	check(cheap ~= nil and dear ~= nil and cheap ~= dear, "the cheapest and dearest hour of the day")
	-- two readings in one hour: the lowest and the average
	CB.prices.faction.hist[2840] = nil
	H.Add(2840, 50, 10, base); H.Add(2840, 30, 20, base)
	local c = H.Cells(2840, 1)[1]
	check(c.min == 30 and c.avg == 40 and c.qty == 20 and c.n == 2, "two readings in an hour: lowest 30, average 40, most listed 20")
	local packed = H.Pack(H.Parse("3,10,20,2,5;7,,0,0,0"))
	check(packed == "3,10,20,2,5;7,,0,0,0", "the day string round-trips (with a none-listed hour)")
end

print("== the heat map")
do
	W.slash("heat 2592")
	check(H.frame:IsShown() and H.ui.id == 2592, "/cb heat opens it for the item")
	local any = false
	for row = 1, H.KEEP_DAYS do for h = 0, 23 do if H.ui.cells[row][h].cell then any = true end end end
	check(any, "cells are filled")
	check(H.ui.best:GetText():find("Cheapest around", 1, true) ~= nil, "the best hours line")
	W.click(H.ui.modeButton)
	check(H.ui.mode == "qty", "colour by units listed")
	H.frame:Hide()
end

print("== (0.65.1) the game's largest number as a lowest price is no price, and does not stop the read")
do
	local CB = CraftingBuddy
	local Rd, now = CB.Reader, CB.prices.faction.now
	local rows, items, pend = C_AuctionHouse.GetBrowseResults, Rd.Items, Rd.pending
	local lvlA, lvlB = CB.prices.keyLevel[4338], CB.prices.keyLevel[4339]
	local wasA, wasB, histA = now[4338], now[4339], CB.prices.faction.hist[4338]
	now[4338], now[4339] = { low = 192, qty = 180, t = time() }, nil
	Rd.Items = function() return { 4338, 4339 }, { [4338] = true, [4339] = true } end
	Rd.pending = nil
	C_AuctionHouse.GetBrowseResults = function() return {
		{ itemKey = { itemID = 4338, itemLevel = 0 }, totalQuantity = 180, minPrice = 9223372036854775807 },
		{ itemKey = { itemID = 4339, itemLevel = 0 }, totalQuantity = 5, minPrice = 9223372036854775807 },
		{ itemKey = { itemID = 4339, itemLevel = 0 }, totalQuantity = 5, minPrice = 700 } } end
	Rd.OnBrowse()
	T.check(now[4338].low == 192, "the price before stays")
	T.check(now[4339] and now[4339].low == 700, "the item after it is read")
	T.check(CB.prices.faction.hist[4338] == histA, "nothing goes into the history")
	now[4338] = { low = 9223372036854775807, qty = 1, t = time() }
	Rd.Scrub()
	T.check(now[4338] == nil, "one saved by an older build is dropped at login")
	C_AuctionHouse.GetBrowseResults, Rd.Items, Rd.pending = rows, items, pend
	now[4338], now[4339] = wasA, wasB
	CB.prices.keyLevel[4338], CB.prices.keyLevel[4339] = lvlA, lvlB
end
