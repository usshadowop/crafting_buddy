--[[
	Crafting Buddy  -  your bank, remembered (ported from Item Sniper's Bank.lua, 1.164.0).

	The game shows an addon the bank only while it is open, so it is read when it opens and whenever something in it
	moves, and the last reading is kept: away from the bank that is what it holds. Forever's bank is the tabbed one
	[doc]: C_Bank.FetchPurchasedBankTabData(Enum.BankType.Character) lists the tabs bought, each a container; the
	account bank (Enum.BankType.Account) where the client has one. The older layout (BANK_CONTAINER and the bank bags)
	is read as well where it exists. A reading that finds no slot at all is never kept (it would wipe what is known).
	Kept in CraftingBuddyDB.chars[Name-Realm].bank = { items, at } and CraftingBuddyDB.accountBank.
]]

local CB = _G.CraftingBuddy
local B = { open = false }
CB.Bank = B

local function BankType(name) return Enum and Enum.BankType and Enum.BankType[name] end

local function Containers(kind)
	local ids, seen = {}, {}
	local function add(id) if type(id) == "number" and not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
	local bt = BankType(kind)
	if bt ~= nil and C_Bank and C_Bank.FetchPurchasedBankTabData then
		local ok, tabs = pcall(C_Bank.FetchPurchasedBankTabData, bt)
		if ok and type(tabs) == "table" then for _, t in ipairs(tabs) do add(t.ID) end end
	end
	if kind == "Character" then
		add(BANK_CONTAINER or -1)
		local first = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) + 1
		for b = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do add(b) end
	end
	return ids
end

-- every container of the open bank, this character's first (BankPull.lua takes from them)
function B.Bags()
	local ids = Containers("Character")
	if BankType("Account") ~= nil then for _, id in ipairs(Containers("Account")) do ids[#ids + 1] = id end end
	return ids
end

local function Read(ids)
	local t, slots = {}, 0
	if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID) then return t, 0 end
	for _, bag in ipairs(ids) do
		local n = C_Container.GetContainerNumSlots(bag) or 0
		slots = slots + n
		for slot = 1, n do
			local id = C_Container.GetContainerItemID(bag, slot)
			if type(id) == "number" and not CB.Secret(id) then
				local info = C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
				local count = (type(info) == "table" and tonumber(info.stackCount)) or 1
				t[id] = (t[id] or 0) + math.max(1, count)
			end
		end
	end
	return t, slots
end

function B.Scan()
	if not (CB.db and B.open) then return false end
	local got = false
	local items, slots = Read(Containers("Character"))
	if slots > 0 then CB.Char().bank = { items = items, at = time() }; got = true end
	if BankType("Account") ~= nil then
		local acc, aslots = Read(Containers("Account"))
		if aslots > 0 then CB.db.accountBank = { items = acc, at = time() }; got = true end
	end
	if got then CB.Fire("CB_RECIPES") end
	return got
end

-- what the bank holds of an item as last read (this character's bank and the account bank)
function B.Count(id)
	if not CB.db then return 0 end
	local mine, acc = CB.Char().bank, CB.db.accountBank
	return (mine and mine.items and mine.items[id] or 0) + (acc and acc.items and acc.items[id] or 0)
end

CB.On("BANKFRAME_OPENED", function() B.open = true; B.Scan() end, true)
CB.On("BANKFRAME_CLOSED", function() B.open = false end)
CB.On("PLAYERBANKSLOTS_CHANGED", function() B.Scan() end, true)
CB.On("BAG_UPDATE_DELAYED", function() if B.open then B.Scan() end end, true)
