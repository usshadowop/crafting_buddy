--[[
	Crafting Buddy  -  a bait or a new floor? (0.65.0, Jon, 2026-12-22)

	A lowest listing more than Prices.BAIT_PCT % under the item's usual price (History.Usual) is suspect: somebody's
	bait, or a market that has dropped. Jon's rule tells them apart by the units, not the price: "if there are a bunch
	listed at that price we know it's not bait"; "bait will be at most one or two big items and at most 100 or so in
	a stacked item that moves quick like runecloth".

	* The rows of a suspect item are read (Cancel.lua's Cn.Read: one request through the gate) and judged here. Walking
	  up from the cheapest, other sellers' units are counted until they pass the limit: Fl.GEAR for gear, Fl.STACK for
	  what stacks, but no more than Fl.SHARE of all that is listed (100 units is the whole market of a slow item).
	  The price where that happens is the anchor.
	* The line is BAIT_PCT % under the anchor, and never over BAIT_PCT % under the usual price (nothing at a normal
	  price is ever called a bait). What stands under the line is bait; the cheapest listing at or over it is the
	  market. So many units low down give a low line and the low price is the floor.
	* Fewer units listed in all than the limit (thin): the units cannot say, and the usual price stands in, as before.
	* Kept per auction house (CraftingBuddyPricesDB[house].floor[itemID]), so crafting away from the auction house
	  after a /reload goes by the same floor. Read by Post.lua, Prices.Steady and Cancel.lua.
]]

local CB = _G.CraftingBuddy
local P, G = CB.Prices, CB.Gate
local Fl = { want = {}, tried = {}, fails = {} }
CB.Floor = Fl

Fl.GEAR = 2          -- this many pieces can still be a bait
Fl.STACK = 100       -- the same for what stacks
Fl.SHARE = 0.2       -- and never more than this part of the units listed
Fl.PROFIT_AGE = 1800 -- a verdict is good for costs and profit up to this much older than the price reading
Fl.RETRY = 10        -- seconds before the rows of the same item are asked for again
Fl.KEEP = 3 * 86400

local function Store()
	local ht = CB.History.HouseTable()
	if not ht then return {} end
	if type(ht.floor) ~= "table" then ht.floor = {} end
	return ht.floor
end

local function UsualLine(id)
	local usual = CB.History.Usual(id)
	return usual and usual * (1 - (P.BAIT_PCT or 20) / 100), usual
end

function Fl.Suspect(id, low)
	local line = UsualLine(id)
	return (line and low and low < line) and true or false
end

-- rows (as the client gives them) -> the verdict { t, low, raw, line, bait, units, thin, none }: low the market's
-- price, raw the cheapest listing of others, bait and units what stands under the line. listed: units listed in all.
function Fl.Judge(id, rows, commodity, listed)
	local list, total, all = {}, 0, 0
	for _, r in ipairs(rows) do
		local p = r.unitPrice or r.buyoutAmount
		if p and not CB.Secret(p) and p > 0 and p < 1e11 then
			local q = r.quantity or 1
			local theirs = math.max(0, q - (commodity and (r.numOwnerItems or 0) or (r.containsOwnerItem and q or 0)))
			all = all + q
			if theirs > 0 then list[#list + 1] = { p = p, n = theirs }; total = total + theirs end
		end
	end
	local v = { t = time() }
	if #list == 0 then v.none = true return v end
	table.sort(list, function(a, b) return a.p < b.p end)
	v.raw = list[1].p
	local usualLine = UsualLine(id)
	if not usualLine or v.raw >= usualLine then v.low = v.raw return v end
	local limit = commodity and math.min(Fl.STACK, math.floor(Fl.SHARE * math.max(total, listed or 0))) or Fl.GEAR
	local count, anchor = 0, nil
	for _, r in ipairs(list) do
		count = count + r.n
		if count > limit then anchor = r.p break end
	end
	if not anchor and all < (listed or 0) then anchor = list[#list].p end -- (only the first page: the rest costs at least this)
	if anchor then v.line = math.min(anchor * (1 - (P.BAIT_PCT or 20) / 100), usualLine)
	else v.thin, v.line = true, usualLine end
	for _, r in ipairs(list) do
		if r.p < v.line then v.bait = v.bait or r.p; v.units = (v.units or 0) + r.n
		elseif not v.low then v.low = r.p end
	end
	if v.thin then v.low = nil end
	return v
end

-- The rows of an item just read (Cancel.lua). held: rows the client still had (the game's window shows a list, and no
-- search may be sent then); they can be old, so they count only when their cheapest is the lowest price just read.
function Fl.Note(id, rows, commodity, held)
	if not CB.db or #rows == 0 then return nil end
	local r = P.Reading(id)
	if held then
		local low
		for _, x in ipairs(rows) do
			local p = x.unitPrice or x.buyoutAmount
			if p and not CB.Secret(p) and p > 0 and (not low or p < low) then low = p end
		end
		if not (r and r.low == low and time() - (r.t or 0) <= 60) then return nil end
	end
	local v = Fl.Judge(id, rows, commodity, r and r.qty)
	local old = Store()[id]
	Store()[id] = v
	Fl.want[id], Fl.fails[id] = nil, nil
	if CB.Log and v.line and not (old and old.low == v.low and old.bait == v.bait) then
		CB.Log("price", "%s, far under its usual price: %s", CB.ItemLabel(id),
			v.thin and "too few listed to tell, so the usual price stands in"
			or v.bait and ("%d unit(s) from %s taken for a bait, the market is at %s"):format(v.units, CB.Money(v.bait), CB.Money(v.low))
			or ("the new floor is %s"):format(CB.Money(v.low)))
	end
	if v.line then CB.Fire("CB_PRICES") end
	return v
end

-- the verdict, when it was made within `age` seconds of `at` (now)
function Fl.Get(id, age, at)
	local v = CB.db and Store()[id]
	if v and (at or time()) - (v.t or 0) <= age then return v end
end

-- The price for costs and profit (Prices.Steady) of a suspect item: mid, the middle of its last readings, made at
-- `at`. nil: no verdict (yet); the rows are asked for.
function Fl.Price(id, mid, at)
	local v = Fl.Get(id, Fl.PROFIT_AGE, at)
	-- (cheaper than anything seen when it was judged: another drop, or another bait)
	if v and v.raw and mid < v.raw * (1 - (P.BAIT_PCT or 20) / 100) then v = nil end
	if not v then Fl.want[id] = GetTime() return nil end
	if v.thin or v.none then return nil end
	return (not v.line or mid >= v.line) and mid or v.low
end

-- ask for an item's rows. Twice without an answer: given up for five minutes (Fl.Failed), and the usual price stands in
function Fl.Read(id, press)
	local at = Fl.tried[id]
	if at and GetTime() - at < Fl.RETRY then return false end
	if CB.Cancel.reading or not CB.Cancel.Read(id, press) then return false end
	Fl.tried[id] = GetTime()
	if not CB.Cancel.reading then -- (the rows were at hand: judged already, or too old to go by)
		if not Fl.Get(id, 1) then CB.Cancel.waiting = "window" return false end
	else
		local f = Fl.fails[id] or { n = 0 }
		f.n, f.at = f.n + 1, GetTime()
		Fl.fails[id] = f
	end
	return true
end
function Fl.Failed(id)
	local f = Fl.fails[id]
	if not f or f.n < 2 then return false end
	if GetTime() - f.at > 300 then Fl.fails[id] = nil return false end
	return GetTime() - f.at > CB.Cancel.TIMEOUT
end

-- the rows wanted for costs and profit: one item at a time, behind everything else that uses the gate
CB.Every(3, function()
	if CB.paused or not (CB.db and G.open) then return end
	local Cn, Po = CB.Cancel, CB.Post
	if Cn.reading then
		if GetTime() - Cn.reading.at > Cn.TIMEOUT then Cn.reading = nil end
		return
	end
	if not next(Fl.want) or Po.pending or Po.inflight or CB.Order.reading or CB.Order.WantsGate() or G.Busy() then return end
	local best
	for id, at in pairs(Fl.want) do
		if GetTime() - at > 60 then Fl.want[id] = nil -- (nobody has asked for it since)
		elseif not Fl.Failed(id) and GetTime() - (Fl.tried[id] or -1000) >= Fl.RETRY
			and (not best or (Fl.tried[id] or 0) < (Fl.tried[best] or 0)) then best = id end
	end
	if best then Fl.Read(best) end
end)

CB.On("CB_LOGIN", function()
	for _, ht in pairs(CB.prices or {}) do
		if type(ht) == "table" and type(ht.floor) == "table" then
			for id, v in pairs(ht.floor) do if time() - (v.t or 0) > Fl.KEEP then ht.floor[id] = nil end end
		end
	end
end)
