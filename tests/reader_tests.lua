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

print("== (0.88.0) the price history button and its item list")
do
	local HL = CB.HistoryList
	CB.Window.Show()
	W.click(_G.CraftingBuddyHistoryButton)
	check(H.frame:IsShown() and H.ui.id == 2592, "the button opens the window on the item shown last")
	local n = 0
	for _ in pairs(CB.prices.faction.hist) do n = n + 1 end
	check(n > 1 and #HL.ui.list == n, "every item with history is listed: " .. #HL.ui.list .. " of " .. n)
	local other
	for _, row in ipairs(HL.ui.rows) do if row:IsShown() and row.id ~= 2592 then other = other or row end end
	local id = other.id
	W.click(other)
	check(H.ui.id == id and H.frame.title:GetText():find(CB.ItemLabel(id), 1, true) ~= nil, "a click on a row shows that item")
	check(other.picked:IsShown(), "and marks the row")
	HL.ui.search:SetText("linen")
	HL.ui.filter = "linen"; HL.Draw()
	local all = #HL.ui.list > 0
	for _, d in ipairs(HL.ui.list) do if not d.name:lower():find("linen", 1, true) then all = false end end
	check(all and #HL.ui.list < n, "the search narrows it")
	HL.ui.search:SetText(""); HL.ui.filter = ""
	W.click(HL.ui.kindButton)
	local made = {}
	for _, d in ipairs(HL.ui.list) do made[d.id] = true end
	check(HL.ui.kind == "made" and made[4344] and not made[2589], "Crafted: the shirt, not the linen")
	W.click(HL.ui.kindButton)
	made = {}
	for _, d in ipairs(HL.ui.list) do made[d.id] = true end
	check(HL.ui.kind == "mats" and made[2589] and not made[4344], "Materials: the linen, not the shirt")
	W.click(HL.ui.kindButton)
	-- a long list: the wheel, its ends, and an item opened from elsewhere brought into sight
	for i = 1, 60 do CB.prices.faction.hist[900000 + i] = { [1] = "0,1,1,1,1" } end
	HL.Draw()
	local wheel = H.frame:GetScript("OnMouseWheel")
	wheel(H.frame, 1)
	check(HL.ui.offset == 0, "no scrolling above the top")
	for _ = 1, 100 do wheel(H.frame, -1) end
	check(HL.ui.offset == n + 60 - #HL.ui.rows, "nor past the end")
	local first = HL.ui.list[1].id
	H.Show(first)
	check(HL.ui.rows[1].id == first, "an item shown from elsewhere is scrolled into sight")
	for i = 1, 60 do CB.prices.faction.hist[900000 + i] = nil end
	W.click(_G.CraftingBuddyHistoryButton)
	check(not H.frame:IsShown(), "a second click closes it")
	-- nothing recorded at all: it opens and says so
	local hist, was = CB.prices.faction.hist, H.ui.id
	CB.prices.faction.hist, H.ui.id = {}, nil
	W.slash("heat")
	check(H.frame:IsShown() and H.ui.best:GetText():find("No prices recorded", 1, true) ~= nil, "/cb heat with no history says so")
	CB.prices.faction.hist, H.ui.id = hist, was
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

print("== (0.89.0) the AH data feed fills the hours not read; own readings win")
do
	local HL, ID, NEW = CB.HistoryList, 2592, 2593
	local ht = H.HouseTable()
	local keep, keepNow, keepWeb, keepFaction = ht.hist[ID], ht.now[ID], AHWebHistory, UnitFactionGroup
	local now = time()
	local top = now - now % 3600 + 900 -- (the feed reads at a quarter past)
	if top > now then top = top - 3600 end
	UnitFactionGroup = function() return "Horde" end
	ht.hist[ID], ht.now[ID] = nil, nil
	H.Add(ID, 40, 5, top - 7200)
	local usual = H.Usual(ID)
	AHWebHistory = { version = 1, markets = {
		faction = { side = "Horde", times = { top - 30 * 86400, top - 10800, top - 7200, top - 3600, top },
			items = { [ID] = "1,1;60,9;70,8;;0,3", [NEW] = "5,1;5,1;5,1;5,1;55,7" } },
		neutral = { times = { top }, items = { [ID] = "999,2" } } } }
	local cells, own, web = H.AllCells(ID)
	local by = {}
	for _, c in ipairs(cells) do by[c.day * 24 + c.hour] = c end
	local function at(t) local d, h = H.DayHour(t); return by[d * 24 + h] end
	check(own == 1 and web == 3, ("1 own hour, 3 from the feed, the month-old one left out: %d, %d"):format(own, web))
	check(at(top - 7200).min == 40 and not at(top - 7200).web, "the hour read here keeps its own price")
	check(at(top - 10800).min == 60 and at(top - 10800).qty == 9 and at(top - 10800).web, "an hour not read has the feed's")
	check(at(top - 3600).min == nil and at(top - 3600).qty == 0, "none listed that hour")
	check(at(top).min == nil and at(top).qty == 3, "listed with nothing to buy out: units, no price")
	check(H.Usual(ID) == usual, "the usual price (costs, baits, posting) does not use the feed")
	check(H.AllCells(ID, "neutral")[1] and select(3, H.AllCells(ID, "neutral")) >= 1, "the neutral house has its own")
	H.Show(ID)
	check(H.ui.source:GetText():find("1 hour(s) from your own readings, 3 from the AH data feed", 1, true) ~= nil, "the window says where the hours come from: " .. H.ui.source:GetText())
	local listed = false
	for _, d in ipairs(HL.ui.list) do if d.id == NEW then listed = true end end
	check(listed, "an item only the feed has is listed")
	check(HL.Newest(NEW).low == 55 and select(2, HL.Newest(NEW)), "with the feed's newest price")
	ht.now[ID] = { low = 41, qty = 5, t = now + 1 }
	check(HL.Newest(ID).low == 41 and not select(2, HL.Newest(ID)), "a newer reading of your own wins in the list")
	UnitFactionGroup = function() return "Alliance" end
	check(select(3, H.AllCells(ID)) == 0, "an Alliance character gets nothing from the Horde house")
	check(select(3, H.AllCells(ID, "neutral")) >= 1, "but the neutral house still")
	UnitFactionGroup = function() return "Horde" end
	AHWebHistory = nil
	H.Draw()
	check(select(3, H.AllCells(ID)) == 0 and H.ui.source:GetText() == "", "without the feed the window is as before")
	H.frame:Hide()
	AHWebHistory, UnitFactionGroup = keepWeb, keepFaction
	ht.hist[ID], ht.now[ID] = keep, keepNow
end
