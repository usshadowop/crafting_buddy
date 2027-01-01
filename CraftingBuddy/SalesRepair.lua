--[[
	Crafting Buddy  -  sales counted wrongly before 0.73.0, put right once (S.Repair, run at login from Sales.lua)

	Until 0.73.0 a sale could be booked from the Auctions tab two days after its mail had been counted, and a mail
	could be swallowed by another sale of the same item (Sales.lua, S.TakeWaiting and S.TakeBooked). S.FIX is the
	owner's record from 17 to 24 Dec 2026 against TradeSkillMaster's list of sales, which has each crafted item sold as
	often as it was made: drop = the second copies, add = the sales that were missing. The purchased goods in drop
	(Silk Cloth, Runecloth, Bristle Whisker Catfish) were in a mail of the same price each.
	Nothing is changed unless every row to drop is there, so any other record is left alone. The ledger's lots follow by
	themselves: S.Restore puts back what is still held, S.Reconcile takes off what is gone.
]]

local CB = _G.CraftingBuddy
local S, L = CB.Sales, CB.Ledger

S.FIX = {
	id = "sales-2026-12-24",
	-- what waited for a mail taken by then waits no longer
	before = 1798168300,
	-- { itemID, time, units, gross }
	drop = {
		{ 11287, 1797545508, 1, 1081 }, { 10051, 1797562268, 1, 15796 }, { 10051, 1797562279, 1, 15796 }, { 10019, 1797563851, 1, 14997 },
		{ 253664, 1797567132, 1, 498 }, { 2569, 1797567156, 1, 749 }, { 10051, 1797567158, 1, 15796 }, { 2569, 1797567162, 1, 749 },
		{ 11287, 1797571767, 1, 167 }, { 10041, 1797613866, 1, 29799 }, { 4593, 1797731803, 4, 32 }, { 4317, 1797877148, 1, 9798 },
		{ 4317, 1797880791, 1, 9798 }, { 6264, 1797986654, 1, 3399 }, { 6264, 1797986840, 1, 3399 }, { 10048, 1797986960, 1, 7979 },
		{ 6264, 1797986965, 1, 3399 }, { 10026, 1797987849, 1, 14997 }, { 14047, 1797988040, 48, 23520 }, { 4317, 1797988184, 1, 7075 },
		{ 10036, 1797988246, 1, 18597 }, { 4317, 1797988260, 1, 7075 }, { 10048, 1797990509, 1, 7978 }, { 4310, 1797990839, 1, 1593 },
		{ 10036, 1797991255, 1, 18594 }, { 10048, 1797991426, 1, 7978 }, { 10026, 1797991991, 1, 14894 }, { 10036, 1797992057, 1, 18597 },
		{ 10048, 1797992248, 1, 7978 }, { 10048, 1797992293, 1, 7978 }, { 4317, 1797999508, 1, 7071 }, { 4311, 1798137712, 1, 4999 },
		{ 10048, 1798138205, 1, 6398 }, { 10026, 1798140904, 1, 16799 }, { 4306, 1798151979, 20, 3880 }, { 4306, 1798151979, 20, 3900 },
		{ 4306, 1798151994, 20, 4020 }, { 4306, 1798152008, 20, 3980 }, { 4306, 1798152017, 20, 3980 }, { 4306, 1798152027, 8, 1592 },
		{ 4306, 1798152226, 20, 3980 },
	},
	-- { itemID, time, gross, cut, cost }: one unit each, the cost what the ones made until then cost on average
	add = {
		{ 10051, 1797540369, 15747, 787, 13366 }, { 253664, 1797541961, 1097, 54, 254 }, { 253667, 1797542503, 16899, 844, 15382 },
		{ 10036, 1797543260, 15008, 750, 14887 }, { 2569, 1797543287, 899, 44, 180 }, { 11287, 1797543302, 958, 47, 258 },
		{ 10036, 1797543356, 15008, 750, 14887 }, { 10051, 1797543736, 15746, 787, 13367 }, { 4317, 1797543835, 7088, 354, 5058 },
		{ 10026, 1797544128, 14748, 737, 10020 }, { 2569, 1797544242, 897, 44, 173 }, { 4317, 1797544458, 7086, 354, 5058 },
		{ 4317, 1797544744, 7087, 354, 5058 }, { 10019, 1797545692, 19288, 964, 12206 }, { 10036, 1797545882, 17509, 875, 14887 },
		{ 10026, 1797546054, 14747, 737, 10020 }, { 10026, 1797546071, 14749, 737, 10020 }, { 10048, 1797546151, 5077, 253, 3439 },
		{ 10048, 1797546687, 5077, 253, 3465 }, { 4311, 1797546924, 5010, 250, 2680 }, { 10036, 1797546956, 17509, 875, 14785 },
		{ 4311, 1797547008, 5011, 250, 2680 }, { 10019, 1797547032, 19286, 964, 12206 }, { 10021, 1797547037, 23075, 1153, 15916 },
		{ 2569, 1797547194, 797, 39, 174 }, { 10036, 1797547436, 17509, 875, 14785 }, { 10021, 1797547463, 23075, 1153, 15916 },
		{ 10021, 1797547492, 23075, 1153, 15916 }, { 10036, 1797547654, 17509, 875, 14785 }, { 10048, 1797548137, 5077, 253, 3465 },
		{ 6264, 1797566097, 3598, 179, 3685 }, { 10041, 1797567643, 30097, 1504, 23026 }, { 10048, 1797570972, 4696, 234, 3465 },
		{ 4317, 1797572366, 8799, 439, 5131 }, { 4317, 1797572504, 8798, 439, 5152 }, { 6264, 1797573184, 3499, 174, 3685 },
		{ 10036, 1797574437, 18999, 949, 14905 }, { 4317, 1797574976, 8797, 439, 5148 }, { 4317, 1797575242, 8797, 439, 5148 },
		{ 4310, 1797879364, 1582, 79, 1884 }, { 10048, 1797881232, 4993, 249, 3413 }, { 10048, 1797881528, 4992, 249, 3413 },
		{ 10048, 1797882272, 4993, 249, 3413 }, { 4311, 1798000060, 4499, 224, 2634 }, { 10021, 1798009927, 19499, 974, 16837 },
		{ 10021, 1798010323, 19499, 974, 16837 }, { 10048, 1798010436, 7968, 398, 3604 }, { 10026, 1798010575, 16084, 804, 10278 },
		{ 4311, 1798015316, 4499, 224, 2634 }, { 22246, 1798033147, 19974, 998, 14673 }, { 10021, 1798034510, 19499, 974, 16837 },
		{ 10027, 1798035759, 10896, 544, 9630 },
	},
}

-- returns how many sales were taken out and how many put in, or nil when there was nothing to do
function S.Repair(fix)
	local s = S.DB()
	if type(s.repairs) ~= "table" then s.repairs = {} end
	if s.repairs[fix.id] ~= nil then return nil end
	s.repairs[fix.id] = false
	local gone = {}
	for _, d in ipairs(fix.drop) do
		local found
		for _, sale in ipairs(s.sold) do
			if not gone[sale] and sale.id == d[1] and sale.t == d[2] and sale.n == d[3] and math.abs(sale.gross - d[4]) < 1 then found = sale break end
		end
		if not found then return nil end
		gone[found] = true
	end
	local keep, ch = {}, nil
	local unknown = L.DB().unknown
	for _, sale in ipairs(s.sold) do
		if gone[sale] then
			ch = ch or sale.ch
			-- (its units were taken from the ledger a second time: the ones it had no lot for are no unknown units)
			local u = sale.unknown and unknown[sale.id]
			if u then unknown[sale.id] = u > sale.unknown and u - sale.unknown or nil end
		else
			keep[#keep + 1] = sale
		end
	end
	for _, a in ipairs(fix.add) do keep[#keep + 1] = { t = a[2], id = a[1], n = 1, gross = a[3], cut = a[4], cost = a[5], ch = ch, house = "faction" } end
	local at = {}
	for i, sale in ipairs(keep) do at[sale] = i end
	table.sort(keep, function(a, b) if a.t ~= b.t then return a.t < b.t end return at[a] < at[b] end)
	s.sold = keep
	for k, e in pairs(s.soldWaiting) do if (e.t or 0) <= fix.before then s.soldWaiting[k] = nil end end
	s.repairs[fix.id] = true
	if CB.Log then CB.Log("sale", "sales until 24 Dec put right: %d second copies taken out, %d missing ones put in", #fix.drop, #fix.add) end
	CB.Print(("sales until 24 December put right: %d were in the record twice, %d were missing."):format(#fix.drop, #fix.add))
	CB.Fire("CB_SALES", nil, "a correction")
	return #fix.drop, #fix.add
end

-------------------------------------------------------------------------------
-- (0.79.0, Jon said yes on 1 Jan 2027) Returned auctions counted wrongly, put right once: until 0.54.0 a cancelled
-- auction's mail was often counted again as expired (twice, when taken with two calls), and some expired ones were missed
-- until 0.71.0. Every "expired" row of 16 to 21 Dec is taken out; in goes what TradeSkillMaster recorded as expired until
-- 0.71.0, and the cancels it has that this record lacks, held against the units posted, sold and cancelled here.
-------------------------------------------------------------------------------

S.FIX_RETURNS = {
	id = "returns-2026-12-24",
	-- drop: { itemID, time, units }; add: { itemID, time, units, deposit lost, cancelled }
	drop = {
		{ 10042, 1797483504, 1 }, { 10042, 1797483504, 1 }, { 10048, 1797539004, 1 }, { 10048, 1797539005, 1 }, { 10026, 1797539005, 1 }, { 10026, 1797539005, 1 },
		{ 10026, 1797539005, 1 }, { 10026, 1797539006, 1 }, { 6264, 1797539006, 1 }, { 6264, 1797539006, 1 }, { 11288, 1797540821, 1 }, { 10026, 1797541692, 1 },
		{ 10026, 1797541693, 1 }, { 11288, 1797541694, 1 }, { 11288, 1797541694, 1 }, { 11288, 1797541694, 1 }, { 10042, 1797542720, 1 }, { 11287, 1797542723, 1 },
		{ 11287, 1797542723, 1 }, { 11288, 1797542724, 1 }, { 10048, 1797543033, 1 }, { 10003, 1797543455, 1 }, { 13856, 1797543456, 1 }, { 11287, 1797543459, 1 },
		{ 11287, 1797543459, 1 }, { 11287, 1797543882, 1 }, { 11287, 1797543882, 1 }, { 253664, 1797544248, 1 }, { 11287, 1797544249, 1 }, { 11287, 1797544249, 1 },
		{ 2569, 1797546790, 1 }, { 2569, 1797546790, 1 }, { 11287, 1797546790, 1 }, { 10042, 1797561796, 1 }, { 10048, 1797563892, 1 }, { 7050, 1797573307, 1 },
		{ 4317, 1797573307, 1 }, { 10036, 1797629628, 1 }, { 7050, 1797629628, 1 }, { 4311, 1797877165, 1 }, { 4311, 1797877165, 1 }, { 4317, 1797877376, 1 },
		{ 4311, 1797877376, 1 }, { 4317, 1797878027, 1 }, { 4317, 1797878027, 1 }, { 4317, 1797878027, 1 }, { 4317, 1797878028, 1 }, { 4311, 1797878028, 1 },
		{ 4310, 1797878231, 1 }, { 4310, 1797878232, 1 }, { 22246, 1797878558, 1 }, { 22246, 1797878558, 1 }, { 6264, 1797878558, 1 }, { 6264, 1797878558, 1 },
	},
	add = {
		{ 10042, 1797483504, 1, 0 }, { 6264, 1797538985, 1, 530, true }, { 10026, 1797538987, 2, 6550, true }, { 10048, 1797538988, 1, 561, true }, { 6264, 1797547428, 1, 348 },
		{ 10048, 1797549322, 1, 175 }, { 10048, 1797551203, 1, 175 }, { 6264, 1797551204, 1, 348 }, { 253667, 1797551213, 1, 62 }, { 10003, 1797552715, 1, 142 },
		{ 11287, 1797553353, 1, 5 }, { 11287, 1797554009, 1, 5 }, { 253667, 1797558674, 1, 62 }, { 10041, 1797570284, 1, 429 }, { 10048, 1797570840, 1, 149, true },
		{ 6264, 1797570844, 1, 314, true }, { 10041, 1797574344, 1, 429 }, { 4338, 1797575127, 5, 62, true }, { 7050, 1797581409, 1, 49 }, { 10041, 1797582314, 1, 429 },
		{ 7050, 1797620749, 1, 49 }, { 10036, 1797620753, 1, 486 }, { 22246, 1797887955, 1, 125 }, { 4310, 1797888436, 2, 18 }, { 10026, 1797889303, 2, 2796 },
		{ 10036, 1797889307, 1, 455 }, { 6264, 1797889476, 1, 125 }, { 4317, 1797889485, 1, 104 }, { 10026, 1798006951, 2, 1745 }, { 10026, 1798038008, 1, 802 },
		{ 10048, 1798040091, 1, 87 }, { 4311, 1798040092, 1, 23 },
	},
}

-- returns how many rows were taken out and how many put in, or nil when there was nothing to do
function S.RepairReturns(fix)
	local s = S.DB()
	if type(s.repairs) ~= "table" then s.repairs = {} end
	if s.repairs[fix.id] ~= nil then return nil end
	s.repairs[fix.id] = false
	local gone, ch = {}, nil
	for _, d in ipairs(fix.drop) do
		local found
		for _, r in ipairs(s.returned) do
			if not gone[r] and not r.cancel and r.id == d[1] and r.t == d[2] and r.n == d[3] then found = r break end
		end
		if not found then return nil end
		gone[found] = true
		ch = ch or found.ch
	end
	local keep = {}
	for _, r in ipairs(s.returned) do if not gone[r] then keep[#keep + 1] = r end end
	for _, a in ipairs(fix.add) do keep[#keep + 1] = { t = a[2], id = a[1], n = a[3], lost = a[4], cancel = a[5], ch = ch } end
	local at = {}
	for i, r in ipairs(keep) do at[r] = i end
	table.sort(keep, function(a, b) if a.t ~= b.t then return a.t < b.t end return at[a] < at[b] end)
	s.returned = keep
	s.repairs[fix.id] = true
	if CB.Stats and CB.Stats.Rebase then CB.Stats.Rebase() end
	if CB.Log then CB.Log("rate", "My rate put right: %d wrong expired rows until 21 Dec taken out, %d returns put in", #fix.drop, #fix.add) end
	CB.Print(("My rate put right: %d returned auctions were counted wrongly in December, %d rows replace them."):format(#fix.drop, #fix.add))
	CB.Fire("CB_SALES", nil, "a correction")
	return #fix.drop, #fix.add
end
