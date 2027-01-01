--[[
	Crafting Buddy  -  which queued item is made next: what is not on the auction house first (0.77.0, Jon: "the goal is
	to get the most items on the market").

	* Every queued recipe has a rank by its output (Or.Rank): MISSING, none up for sale and none in hand; UNDERCUT, yours
	  is up but somebody is under it; COVERED, yours is the lowest, or one is in the bags or the mail waiting to be posted.
	* While a recipe that is not covered can be made from what the bags hold, its bolts and other parts included, it goes
	  before every covered one (Or.Next): MISSING before UNDERCUT, and in a rank the one done soonest.
	* Gear is made one at a time while another item waits its turn, since one is enough to be on the market. The item
	  made counts as covered at once, so the next press goes on to the next item, and the rest of the batch comes after.
	* (0.83.0) "Craft all materials first" (Or.Materials, off by default): every bolt and other part of the whole queue
	  is made before any item; the items then follow in the order above.
	* With nothing of that left, C.Next (Crafter.lua) picks as it did before. Crafts at a station are left to it too.
]]

local CB = _G.CraftingBuddy
local P, R, C = CB.Prices, CB.Recipes, CB.Crafter

local Or = { MISSING = 1, UNDERCUT = 2, COVERED = 3 }
CB.CraftOrder = Or

CB.AddOption({ key = "craftMissing", kind = "check", label = "Items not on the auction house first", default = true,
	help = "Makes one of each queued item you have none of for sale before more of an item that is already up with your price the lowest. An item of yours that was undercut comes in between. The bolts and other parts an item needs are made for it first, and the quickest item goes first. Once every item is up (or in your bags to post), the rest of each batch is made. Unticked: whatever the bags can make now goes first." })

-- (0.83.0, Jon: "a checkbox to craft all reagent materials first ... an alternate mode") also on the crafting window
CB.AddOption({ key = "craftParts", kind = "check", label = "Craft all materials first", default = false,
	help = "Ticked: every bolt and other material the queue needs is crafted first, for all its items, and the items after that. Unticked: only as much is made as the next item needs, then that item. Materials whose own reagents are not in your bags are passed over until they are. Also on the crafting window, bottom left." })

function Or.On() return CB.db and CB.S().craftMissing and true or false end

-- somebody is under your lowest auction of an item (a likely bait under it does not count)
local function Undercut(id)
	local own = CB.Post and CB.Post.OwnLowest(id)
	local r = P.Reading(id)
	local low = r and r.low
	if not (own and low and low < own) then return false end
	return not (CB.Floor and CB.Floor.Suspect(id, low))
end

-- the rank of a recipe by its output. What lies in the bank is not on its way to the market, so it does not count
function Or.Rank(rec)
	local out = rec and rec.out
	if not (out and CB.Stock) then return Or.COVERED end
	local _, _, mail = P.Have(out)
	if CB.InBags(out) + mail > 0 then return Or.COVERED end
	if CB.Stock.OnAH(out) <= 0 then return Or.MISSING end
	return Undercut(out) and Or.UNDERCUT or Or.COVERED
end

-- seconds taken for a craft never timed yet: a part (a bolt), and an item
Or.PART_SECS, Or.ITEM_SECS = 10, 60

-- What one craft of a task takes from the bags, its parts made on the way: the first step that can be made now (a
-- task and how many) and the seconds in all; nil when the bags lack something no part makes.
function Or.Path(task, parts)
	local used, secs = {}, 0
	local step, stepN
	local function make(t, crafts, depth)
		if depth > P.MAKE_DEPTH + 1 or crafts > t.left then return false end
		for _, r in ipairs(t.rec.reagents or {}) do
			if not r.opt and (r.n or 0) > 0 then
				local want = r.n * crafts
				local function take(id)
					local n = math.min(want, math.max(0, CB.InBags(id) - (used[id] or 0)))
					used[id] = (used[id] or 0) + n
					want = want - n
				end
				take(r.id)
				for _, a in ipairs(r.alts or {}) do take(a) end
				if want > 0 then
					local part = parts[r.id]
					if not part or not make(part, math.ceil(want / math.max(1, part.rec.make or 1)), depth + 1) then return false end
				end
			end
		end
		secs = secs + (C.Time(t.id) or (t.first and Or.PART_SECS or Or.ITEM_SECS)) * crafts
		-- (the first one whose own reagents are all there is the one to start with: parts come before what takes them)
		if not step then step, stepN = t, crafts end
		return true
	end
	if not make(task, 1, 1) then return nil end
	return step, stepN, secs
end

-- can a press make this step: its profession is open, or the addon can open it
local function Reachable(t)
	if t.open then return true end
	local p = CB.S().openProf and CB.Char().profs[t.prof]
	return p and tonumber(p.line) and true or false
end

-- the next make-first part while "Craft all materials first" is ticked: as many as the queue needs and the bags allow.
-- A part whose profession is open goes before one that has to be opened
function Or.Materials(tasks)
	if not (CB.db and CB.S().craftParts) then return nil end
	local other
	for _, t in ipairs(tasks) do
		if t.first and t.can > 0 and not t.held and not t.rec.station then
			if t.open then return t, math.min(t.left, t.can) end
			if not other and Reachable(t) then other = t end
		end
	end
	if other then return other, math.min(other.left, other.can) end
	return nil
end

-- the next step towards an item that is not covered: a task and how many; nil when there is none
function Or.Next(tasks)
	if not Or.On() then return nil end
	local parts, list = {}, {}
	for _, t in ipairs(tasks) do if t.first and t.rec.out and not t.held and not t.rec.station then parts[t.rec.out] = t end end
	for i, t in ipairs(tasks) do
		if not t.first and not t.held and not t.rec.station and t.rank and t.rank < Or.COVERED then
			local step, n, secs = Or.Path(t, parts)
			if step and Reachable(step) then list[#list + 1] = { task = t, step = step, n = n, secs = secs, i = i } end
		end
	end
	if #list == 0 then return nil end
	table.sort(list, function(a, b)
		if a.task.rank ~= b.task.rank then return a.task.rank < b.task.rank end
		if a.step.open ~= b.step.open then return a.step.open end -- (no hopping between professions in a rank)
		if a.secs ~= b.secs then return a.secs < b.secs end
		return a.i < b.i
	end)
	local best = list[1]
	local t, n = best.step, best.n
	if t == best.task and (#list == 1 or CB.Order.IsCommodity(t.rec.out)) then n = math.min(t.left, t.can) end
	return t, n
end

-- the queue's lines in the order of their ranks, the make-first parts staying on top (C.Build)
function Or.Sort(tasks)
	if not Or.On() then return end
	local at = {}
	for i, t in ipairs(tasks) do
		at[t] = i
		if not t.first then t.rank = Or.Rank(t.rec) end
	end
	table.sort(tasks, function(a, b)
		local ra, rb = a.rank or 0, b.rank or 0
		if ra ~= rb then return ra < rb end
		return at[a] < at[b]
	end)
end

-- a word for a line of the crafting window
Or.TEXT = {
	[Or.MISSING] = " |cff66ccff(none for sale)|r",
	[Or.UNDERCUT] = " |cffffd100(undercut)|r",
	[Or.COVERED] = " |cff888888(has one)|r",
}
Or.WHY = {
	[Or.MISSING] = "None of it is for sale or in your bags: made before items that are already up.",
	[Or.UNDERCUT] = "Yours is up but undercut: made after the items with none for sale.",
	[Or.COVERED] = "Yours is the lowest, or one is waiting to be posted: more are made after the other items.",
}

CB.On("CB_ONAH", function() C.Redraw() end)
