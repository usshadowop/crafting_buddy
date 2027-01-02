-- (0.92.0) BankPull.lua: the queue's materials are taken out of the bank when it opens. The bank and the bags are
-- modelled here slot by slot: a split or a pickup puts units on the cursor at once and locks the slot; the move shows
-- 0.2 s later with BAG_UPDATE_DELAYED [sim: written from how the calls are used, not seen on Forever].
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local R, C, O, B, Pull = CB.Recipes, CB.Crafter, CB.Options, CB.Bank, CB.BankPull
local CLOTH, BOLT, THREAD, SPICE, GLOVES = 4338, 4339, 2321, 2692, 10024

local real = { container = C_Container, count = C_Item.GetItemCount, max = C_Item.GetItemMaxStackSizeByID, family = C_Item.GetItemFamily, bank = C_Bank, kinds = Enum.BankType,
	auto = CB.S().autoOn, stock = CB.S().stockOn, optional = CB.S().optional }
Enum.BankType = { Character = 0, Account = 2 }
C_Bank = { FetchPurchasedBankTabData = function(kind) return { { ID = kind == 2 and 15 or 6 } } end }
local slots, size, family, pending, cur, refuse, moves
local function at(bag, slot) return slots[bag] and slots[bag][slot] end
local function total(from, to, id)
	local n = 0
	for bag, s in pairs(slots) do if bag >= from and bag <= to then for _, x in pairs(s) do if x.id == id then n = n + x.n end end end end
	return n
end
local function bags(id) return total(0, 5, id) end
local function bank(id) return total(6, 30, id) end
local function setup(t)
	slots, size, family, pending, cur, refuse, moves = {}, { [0] = 4, [6] = 8, [15] = 8 }, {}, {}, nil, false, 0
	for bag, s in pairs(t) do slots[bag] = {}; for slot, x in pairs(s) do slots[bag][slot] = { id = x[1], n = x[2] } end end
	W.cursor = nil
	W.chat = {}
end
_G.ClearCursor = function() if cur then cur.from.lock = nil; cur = nil end; W.cursor = nil end
C_Container = {
	GetContainerNumSlots = function(bag) if bag >= 6 and not B.open then return 0 end return size[bag] or 0 end,
	GetContainerItemID = function(bag, slot) local x = at(bag, slot); return x and x.id end,
	GetContainerItemInfo = function(bag, slot) local x = at(bag, slot); return x and { itemID = x.id, stackCount = x.n, isLocked = x.lock or false } or nil end,
	GetContainerNumFreeSlots = function(bag) return 0, family[bag] or 0 end,
	SplitContainerItem = function(bag, slot, n)
		local x = at(bag, slot)
		if refuse or not x or x.lock then return end
		assert(n >= 1 and n < x.n, "a split takes part of a stack")
		x.lock = true; cur = { from = x, bag = bag, slot = slot, n = n }; W.cursor = { kind = "item", id = x.id }
	end,
	PickupContainerItem = function(bag, slot)
		local x = at(bag, slot)
		if refuse then return end
		if not cur then
			if x and not x.lock then x.lock = true; cur = { from = x, bag = bag, slot = slot, n = x.n }; W.cursor = { kind = "item", id = x.id } end
			return
		end
		assert(not x or (x.id == cur.from.id and x.n + cur.n <= 20 and not x.lock), "dropped on an empty slot or a stack with room")
		pending[#pending + 1] = { c = cur, bag = bag, slot = slot, at = W.now + 0.2 }
		if x then x.lock = true end
		moves, cur, W.cursor = moves + 1, nil, nil
	end,
	UseContainerItem = function() error("never used") end,
}
C_Item.GetItemCount = function(id) return bags(id) end
C_Item.GetItemMaxStackSizeByID = function() return 20 end
C_Item.GetItemFamily = function() return 0 end
local function run(s)
	for _ = 1, math.ceil(s / 0.1) do
		W.run(0.1)
		local landed = false
		for i = #pending, 1, -1 do
			local p = pending[i]
			if p.at <= W.now then
				table.remove(pending, i)
				local f = p.c.from
				f.n, f.lock = f.n - p.c.n, nil
				if f.n <= 0 then slots[p.c.bag][p.c.slot] = nil end
				slots[p.bag] = slots[p.bag] or {}
				local to = slots[p.bag][p.slot]
				if to then to.n, to.lock = to.n + p.c.n, nil else slots[p.bag][p.slot] = { id = f.id, n = p.c.n } end
				landed = true
			end
		end
		if landed then W.fire("BAG_UPDATE_DELAYED") end
	end
end
local function open() W.fire("BANKFRAME_OPENED") end
local function close() W.fire("BANKFRAME_CLOSED"); run(0.5) end

setup({})
O.Set("autoOn", false); O.Set("stockOn", false); O.Set("optional", false)
local char = CB.Char()
local was = { profs = char.profs, bank = char.bank, acc = CB.db.accountBank }
char.profs = {}
R.ClearQueue()
W.openTrade({ name = "Tailoring", skill = 225, max = 225, line = 197, recipes = {
	[12053] = W.recipe(12053, "Black Mageweave Gloves", GLOVES, 1, { { BOLT, 2 }, { THREAD, 2 } }) } })
W.closeTrade()

print("== the bank opens: what the queue lacks is taken out, and no more")
do
	check(CB.S().bankAuto == true, "on by default")
	R.SetCrafts(12053, "12") -- 24 bolts, 24 thread
	setup({ [0] = { { BOLT, 3 }, { 6948, 1 } }, [6] = { { BOLT, 20 }, { THREAD, 9 }, { CLOTH, 20 } }, [15] = { { BOLT, 20 } } })
	open(); run(5)
	check(bags(BOLT) == 24 and bank(BOLT) == 19, "3 bolts in the bags, 24 needed: 21 taken, over two banks (" .. bags(BOLT) .. ")")
	check(bags(THREAD) == 9 and bank(THREAD) == 0, "all 9 thread there is")
	check(bags(CLOTH) == 0, "cloth nothing needs stays")
	check(Pull.run == nil and W.cursor == nil, "done, nothing left on the cursor")
	check(lastChat("took") and lastChat("21 ") and lastChat("from the bank"), "chat says what it took")
	check(B.Count(BOLT) == 19, "the remembered bank is up to date")
	local m = moves
	close(); W.chat = {}; open(); run(2)
	check(moves == m and #W.chat == 0, "opened again with all of it in the bags: nothing moved, nothing said")
	close()
end

print("== bags full, a profession bag, a full cursor, a closed bank, a refusal")
do
	setup({ [0] = { { BOLT, 10 }, { 6948, 1 }, { 6948, 1 }, { 6948, 1 } }, [6] = { { BOLT, 14 }, { THREAD, 20 } } })
	size[1], family[1] = 4, 64 -- (an enchanting bag, say: bolts and thread do not go in)
	open(); run(5)
	check(bags(BOLT) == 10 and bags(THREAD) == 0 and lastChat("your bags are full"), "no room: says so, moves nothing")
	close()

	setup({ [6] = { { BOLT, 20 } } })
	W.cursor = { kind = "item", id = 6948 }
	open(); run(2)
	check(moves == 0 and W.cursor ~= nil, "something of yours on the cursor: it waits")
	W.cursor = nil; run(2)
	check(bags(BOLT) == 20, "and goes on once it is gone")
	close()

	setup({ [6] = { { BOLT, 20 }, { THREAD, 20 } } })
	open(); run(0.6)
	W.fire("BANKFRAME_CLOSED"); run(3)
	check(moves == 1 and Pull.run == nil and lastChat("the bank was closed"), "closed on the way: it stops and says so")

	setup({ [6] = { { BOLT, 20 } } })
	refuse = true
	open(); run(3)
	check(Pull.run == nil and lastChat("the game did not move them"), "the game refuses: three tries, then it gives up")
	close()
end

print("== held, optional, switched off, paused, by hand")
do
	local held = R.Held
	R.Held = function() return "does not pay" end
	setup({ [6] = { { BOLT, 20 } } })
	open(); run(2)
	check(moves == 0, "a craft on hold takes nothing")
	R.Held = held
	close()

	local rec = R.Get(12053)
	rec.reagents[#rec.reagents + 1] = { id = SPICE, n = 1, opt = true }
	setup({ [6] = { { SPICE, 20 } } })
	open(); run(2); close()
	check(moves == 0, "an optional reagent is left")
	O.Set("optional", true)
	open(); run(2); close()
	check(bags(SPICE) == 12, "unless optional reagents count")
	O.Set("optional", false)
	rec.reagents[#rec.reagents] = nil

	O.Set("bankAuto", false)
	setup({ [6] = { { BOLT, 20 } } })
	CB.Slash("bank")
	check(lastChat("open your bank first"), "/cb bank away from the bank says so")
	open(); run(2)
	check(moves == 0, "unticked: nothing by itself")
	CB.Slash("bank"); run(2)
	check(bags(BOLT) == 20, "/cb bank takes them")
	close()
	O.Set("bankAuto", true)

	setup({ [6] = { { BOLT, 20 } } })
	CB.SetPaused(true, true)
	open(); run(2); close()
	check(moves == 0 and #W.chat == 0, "paused: nothing moved or said")
	CB.SetPaused(false); run(1)
	check(moves == 0, "nor afterwards, the bank being closed")
end

R.ClearQueue()
C_Container, C_Item.GetItemCount, C_Item.GetItemMaxStackSizeByID, C_Item.GetItemFamily = real.container, real.count, real.max, real.family
_G.ClearCursor = function() W.cursor = nil end
C_Bank, Enum.BankType = real.bank, real.kinds
O.Set("autoOn", real.auto); O.Set("stockOn", real.stock); O.Set("optional", real.optional)
char.profs, char.bank, CB.db.accountBank = was.profs, was.bank, was.acc
