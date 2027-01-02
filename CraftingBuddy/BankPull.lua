--[[
	Crafting Buddy  -  takes the queue's materials out of the bank when it opens (0.92.0; Jon: "automatically pull out
	the mats it needs from my bank when I open the bank, like buying from the vendor").

	* What: C.BankPickups (Crafter.lua), the list the "Pick up from your bank" pop-up shows: what the crafts not held
	  still need less what the bags hold, and a station (a Spinning Wheel) that is in the bank. Never more than that.
	* How: one move at a time, the next once the game has shown the last one done. SplitContainerItem for part of a
	  stack, PickupContainerItem for a whole one, then PickupContainerItem on a stack in the bags it fits on, or on an
	  empty slot. No restriction is listed for either [doc, forever branch, 1.60.1]. Never UseContainerItem: it would
	  use the item if the bank were gone.
	* It waits while something else is on the cursor, and stops when the bank closes, the bags are full or the addon is
	  paused. Anything left is said in chat.
]]

local CB = _G.CraftingBuddy
local B, C = CB.Bank, CB.Crafter
local Print = CB.Print

local Pull = {}
CB.BankPull = Pull

Pull.OPEN_WAIT = 0.5 -- after the bank opens (as at a vendor)
Pull.STEP = 0.1      -- between looks at a move on its way
Pull.MOVE_WAIT = 3   -- a move not seen done by then has failed
Pull.TRIES = 3       -- failed moves in a row before it gives up

CB.AddOption({ header = "Bank" })
CB.AddOption({ key = "bankAuto", kind = "check", label = "Take out mats when the bank opens", default = true,
	help = "When you open your bank, moves the materials the queued crafts still need from the bank to your bags, only as many as are missing, and says in chat what it took. A station a craft waits for (a Spinning Wheel) is taken too. Crafts on hold are left out. /cb bank does the same by hand while the bank is open." })

-------------------------------------------------------------------------------
-- Slots
-------------------------------------------------------------------------------

local function Info(bag, slot)
	local i = C_Container.GetContainerItemInfo(bag, slot)
	if type(i) == "table" and i.itemID and not CB.Secret(i.itemID) then return i end
	return nil
end

-- the bank stack to take from: one that is no more than is wanted first (a whole stack), the biggest of those;
-- otherwise the smallest. busy = true: some are there, but locked just now
local function Source(id, want)
	local best, busy
	for _, bag in ipairs(B.Bags()) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local i = Info(bag, slot)
			if i and i.itemID == id then
				local n = math.max(1, tonumber(i.stackCount) or 1)
				if i.isLocked then busy = true
				else
					local whole = n <= want
					if not best or (whole and (not best.whole or n > best.n)) or (not whole and not best.whole and n < best.n) then
						best = { bag = bag, slot = slot, n = n, whole = whole }
					end
				end
			end
		end
	end
	return best, busy
end

-- may this item go in that bag? A profession bag takes its own kind only
local function Fits(id, bag)
	local _, family = C_Container.GetContainerNumFreeSlots(bag)
	if not family or family == 0 then return true end
	local mine = C_Item and C_Item.GetItemFamily and C_Item.GetItemFamily(id)
	return mine and bit and bit.band(mine, family) ~= 0 or false
end

-- where n of it go in the bags: onto a stack with room for all of them, otherwise an empty slot; nil: no room
local function Target(id, n)
	local max = C_Item and C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(id) or 1
	local empty
	for bag = 0, NUM_BAG_SLOTS or 4 do
		local fits
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local i = Info(bag, slot)
			if i then
				if i.itemID == id and not i.isLocked and (i.stackCount or 1) + n <= max then return { bag = bag, slot = slot, had = i.stackCount or 1 } end
			elseif not empty and not C_Container.GetContainerItemID(bag, slot) then
				if fits == nil then fits = Fits(id, bag) end
				if fits then empty = { bag = bag, slot = slot, had = 0 } end
			end
		end
	end
	return empty
end

-------------------------------------------------------------------------------
-- The run: Pull.run = { list = { { id, left, took } }, i, move, fails, full }
-------------------------------------------------------------------------------

local function Finish(why)
	local run = Pull.run
	Pull.run = nil
	if not run then return end
	local took, left = {}, {}
	for _, p in ipairs(run.list) do
		if p.took > 0 then took[#took + 1] = p.took .. " " .. CB.ItemLabel(p.id) end
		if p.left > 0 then left[#left + 1] = p.left .. " " .. CB.ItemLabel(p.id) end
	end
	if not CB.paused then CB.Ask() end -- (opening the bank was the player's act: the line shows even with every window closed)
	if #took > 0 then Print("took %s from the bank.", table.concat(took, ", ")) end
	if #left > 0 then Print("|cffff8800still in the bank: %s (%s).|r", table.concat(left, ", "), why or "not moved") end
	B.Scan()
end

-- has the move on its way arrived? true, false (waited too long), nil (not yet)
local function Arrived(m)
	local to = Info(m.to.bag, m.to.slot)
	if to and to.itemID == m.id and not to.isLocked and (to.stackCount or 1) >= m.to.had + m.n then return true end
	if GetTime() - m.at > Pull.MOVE_WAIT then return false end
	return nil
end

local function Move(p)
	local from, busy = Source(p.id, p.left)
	if not from then return busy and "busy" or "gone" end
	local n = math.min(p.left, from.n)
	local to = Target(p.id, n)
	if not to then return "full" end
	if n < from.n then C_Container.SplitContainerItem(from.bag, from.slot, n)
	else C_Container.PickupContainerItem(from.bag, from.slot) end
	if GetCursorInfo() ~= "item" then return "failed" end
	C_Container.PickupContainerItem(to.bag, to.slot)
	Pull.run.move = { id = p.id, n = n, to = to, at = GetTime() }
	return "moved"
end

local function Step()
	local run = Pull.run
	if not run then return end
	if not B.open then Finish("the bank was closed") return end
	local p
	if run.move then
		p = run.list[run.i]
		local done = Arrived(run.move)
		if done then
			p.took, p.left = p.took + run.move.n, p.left - run.move.n
			run.move, run.fails = nil, 0
		elseif done == false then
			run.move, run.fails = nil, run.fails + 1
			if GetCursorInfo() == "item" then ClearCursor() end -- (ours, refused: back to its slot)
		end
	end
	if run.loose then -- (a stack we lifted that reached the cursor late: put it back, or it would be waited on for good)
		run.loose = nil
		if GetCursorInfo() == "item" then ClearCursor() end
	end
	if not run.move and not GetCursorInfo() then
		while run.list[run.i] and run.list[run.i].left <= 0 do run.i = run.i + 1 end
		p = run.list[run.i]
		if not p then Finish(run.full and "your bags are full") return end
		local got = Move(p)
		if got == "gone" then run.i = run.i + 1
		elseif got == "full" then run.full = true; run.i = run.i + 1 -- (a later one may still fit on a stack)
		elseif got == "failed" then run.fails, run.loose = run.fails + 1, true end
	end
	if run.fails >= Pull.TRIES then Finish("the game did not move them") return end
	CB.After(Pull.STEP, Step)
end

-- starts taking out what the queue needs. Returns how many kinds of item there are to take
function Pull.Start()
	if Pull.run or CB.paused or not (CB.db and B.open) then return 0 end
	if not (C_Container and C_Container.SplitContainerItem and C_Container.PickupContainerItem and C_Container.GetContainerNumFreeSlots) then return 0 end
	B.Scan()
	local tasks = C.Build()
	local list = {}
	for _, p in ipairs(C.BankPickups(tasks, C.StationGroups(tasks), CB.S().optional)) do list[#list + 1] = { id = p.id, left = p.n, took = 0 } end
	if #list == 0 then return 0 end
	Pull.run = { list = list, i = 1, fails = 0 }
	Step()
	return #list
end

CB.On("BANKFRAME_OPENED", function()
	if not (CB.db and CB.S().bankAuto) then return end
	CB.After(Pull.OPEN_WAIT, function() if CB.S().bankAuto then Pull.Start() end end)
end)
CB.On("BANKFRAME_CLOSED", function() if Pull.run then Finish("the bank was closed") end end)

CB.Command("bank", function()
	if not B.open then Print("open your bank first.") return end
	if Pull.run then return end
	if Pull.Start() == 0 then Print("the bank holds nothing the queue still needs.") end
end, "bank - at your open bank: take out the materials the queue still needs")
