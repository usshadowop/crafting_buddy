--[[
	Crafting Buddy  -  leftovers for Item Sniper (0.68.0, Jon: "I end a Crafting Buddy session but still have leftover
	inventory"; he wants to sell it from Item Sniper without going back and forth).

	* CraftingBuddy.Leftovers(): what this character has in the bags that is free to sell, or up for sale or on its way
	  back by mail (0.80.0), a row per item. Item Sniper's
	  "Crafting Buddy leftovers" window lists the rows, and its auto post asks again before each round and posts at
	  most n units, so n follows the queue. Nothing is asked of the auction house here. A row:
	      id         the item
	      n          units free to sell: in the bags the auction house posts from, and not kept for the queue
	                 0 when it is all up or in the mail (an Item Sniper before 1.196.0 leaves such a row out)
	      onAH       (0.80.0) units up on the auction house as last read; nil when none
	      mail       (0.80.0) units known to be in the mail; nil when none
	      kind       "craft" (crafted to sell), "added" (Add an item to sell), "material" (bought at the auction house
	                 or made for the queue, and no longer needed)
	      cost       copper a unit, materials only; nil when not known
	      listing    the deposits expected to be lost before a unit sells, copper a unit
	      usual      History.Usual: the usual lowest price; nil with too little history
	      setPrice   the "Nothing listed" price; nil when none
	      hold       true: under what it cost, and crafting it does not pay today either (the Selling window's hold)
	      liquidate  true: Liquidate is ticked, for everything or for this item
	      underDays  days under cost, once they reach "Flag goods under cost after"
	  Never listed: what binds when picked up, vendor goods (thread, dye), what the ledger does not know.
	* What the queue keeps (Lo.Kept) is every reagent of the crafts still to make, and of the parts to make first for
	  them. A recipe held because it no longer pays keeps nothing (Recipes.lua, R.Held), as everywhere else.
	* CraftingBuddy.VendorGoods() (0.95.0): what the Selling window last said "vendor" for (after the cut it brings no more
	  than a vendor pays), for Item Sniper's Sell to vendor window. Remembered in CraftingBuddyDB.vendorGoods[id] =
	  { t, low, price, net, cut, vendor } (Lo.NoteVendor, from Post.lua's Po.Build), so it is there at a vendor far from the
	  auction house; the next verdict that is not "vendor" takes it off. A row is that and id, n: crafted or added units
	  in the bags that the queue does not need. Nothing while Crafting Buddy is paused.
	* "Sell in Item Sniper" on the Crafting and the Selling window, and /cb leftovers: ItemSniper.ShowLeftovers(); a
	  second click closes the window. The buttons show only with an Item Sniper that has it.
]]

local CB = _G.CraftingBuddy
local P, R, L, UI = CB.Prices, CB.Recipes, CB.Ledger, CB.UI
local Print = CB.Print

local Lo = { buttons = {} }
CB.Handover = Lo

-- units per item in the bags the auction house posts from (0 to 4: never the reagent bag, see Post.lua)
local function MainBags()
	local t = {}
	for bag = 0, 4 do
		for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
			local id = C_Container.GetContainerItemID(bag, slot)
			if id and not CB.Secret(id) then
				local info = C_Container.GetContainerItemInfo(bag, slot)
				t[id] = (t[id] or 0) + (info and tonumber(info.stackCount) or 1)
			end
		end
	end
	return t
end

-- units in the bags the queue still takes, per item. An alternative reagent is kept for what the first one lacks.
function Lo.Kept()
	local kept = {}
	local optional = CB.S().optional
	local function keep(id, units)
		local take = math.min(units, math.max(0, CB.InBags(id) - (kept[id] or 0)))
		kept[id] = (kept[id] or 0) + take
		return units - take
	end
	local function crafts(rec, n)
		for _, r in ipairs(rec and rec.reagents or {}) do
			if not r.opt or optional then
				local short = keep(r.id, (r.n or 0) * n)
				for _, alt in ipairs(r.alts or {}) do short = keep(alt, short) end
			end
		end
	end
	R.Each(function(rid, rec)
		local left = R.Left(rid)
		if left > 0 and not R.Held(rid) then crafts(rec, left) end
	end)
	local _, _, plan = P.Need() -- (the parts to make first)
	for rid, n in pairs(plan.crafts) do crafts(R.Get(rid), n) end
	return kept
end

-- what the ledger says of an item's lots: units this character has to sell, and their kind; nil: nothing to sell
local function Ours(list, isPart, me)
	local crafted, added, material = 0, 0, 0
	for _, lot in ipairs(list) do
		local s, q = tostring(lot.s), lot.q or 0
		if lot.ch == me then
			if s:find("^craft") then crafted = crafted + q
			elseif s == "added" then added = added + q
			elseif s:find("^made") then -- (a finished good is for sale however it was filed: Ledger.lua, L.Crafted)
				if isPart then material = material + q else crafted = crafted + q end
			elseif s == "ah" and isPart then material = material + q end
		end
	end
	local n = crafted + added + material
	if n <= 0 then return nil end
	return n, crafted > 0 and "craft" or added > 0 and "added" or "material"
end

-- under what it cost at today's price, and crafting it does not pay either: the Selling window keeps it (Post.lua)
local function Hold(id, cost, setPrice, makers)
	local m = cost and makers[id]
	if not m then return nil end
	local reading = P.Reading(id)
	local price = reading and not reading.low and setPrice or P.UnitPrice(id)
	if not price or CB.House.Net(price) > cost then return nil end
	return not CB.Stock.Pays(m.rec) or nil -- (asked last: it prices every reagent)
end

function Lo.Rows()
	local rows = {}
	if not CB.db then return rows end
	local me, bags = CB.CharKey(), MainBags()
	local part = {}
	R.Each(function(_, rec) for _, r in ipairs(rec.reagents or {}) do if r.id then part[r.id] = true end end end)
	local maybeUp = CB.Stock.MaybeUp()
	local kept, makers -- (worked out only when there is something to sell)
	for id, list in pairs(L.DB().lots) do
		local ours, kind = nil, nil
		local up = maybeUp[id] and CB.Stock.OnAH(id) or 0
		local mail = select(3, P.Have(id)) or 0
		if (bags[id] or up > 0 or mail > 0) and not CB.BoP(id) then ours, kind = Ours(list, part[id], me) end
		if ours then
			local n = 0
			if bags[id] then
				kept = kept or Lo.Kept()
				n = math.max(0, math.min(ours, bags[id], CB.InBags(id) - (kept[id] or 0)))
			end
			up, mail = math.min(ours, up), math.min(ours, mail)
			if n > 0 or up > 0 or mail > 0 then
				makers = makers or R.Makers()
				local cost, listing = L.GetCost(id), CB.Sales.ListingCost(id)
				local setPrice = CB.Post.SetPrices()[id]
				local liquidate = (CB.S().postLiquidate or CB.Post.LiqDB()[id]) and true or nil
				rows[#rows + 1] = { id = id, n = n, onAH = up > 0 and up or nil, mail = mail > 0 and mail or nil, kind = kind, cost = cost, listing = listing, usual = CB.History.Usual(id),
					setPrice = setPrice, liquidate = liquidate, underDays = CB.Post.DaysUnder(id, liquidate),
					hold = not liquidate and kind ~= "material" and Hold(id, cost and cost + listing, setPrice, makers) or nil }
			end
		end
	end
	table.sort(rows, function(a, b) return a.id < b.id end)
	return rows
end
function CB.Leftovers() return Lo.Rows() end -- (the call Item Sniper makes)

-- a Selling line's verdict (Post.lua): "vendor" is remembered, "read" (no fresh price) says nothing, others forget it
function Lo.NoteVendor(l)
	local db = CB.db
	if l.status == "read" then return end
	if l.status ~= "vendor" then
		if db.vendorGoods then db.vendorGoods[l.id] = nil end
		return
	end
	db.vendorGoods = db.vendorGoods or {}
	db.vendorGoods[l.id] = { t = time(), low = l.low, price = l.price, net = math.floor(CB.House.Net(l.price)), cut = CB.House.Cut(), vendor = l.vendor }
end

function CB.VendorGoods()
	local rows = {}
	local db = CB.db
	if not db or not db.vendorGoods or CB.UserPaused() then return rows end
	local part, kept -- (worked out only when one is in the bags)
	for id, e in pairs(db.vendorGoods) do
		local have = CB.InBags(id)
		if have > 0 and not CB.Post.IsRemoved(id) then
			if not part then
				part, kept = {}, Lo.Kept()
				R.Each(function(_, rec) for _, r in ipairs(rec.reagents or {}) do if r.id then part[r.id] = true end end end)
			end
			local n = math.min(L.Crafted(id, nil, not part[id]), have - (kept[id] or 0))
			if n > 0 then rows[#rows + 1] = { id = id, n = n, t = e.t, low = e.low, price = e.price, net = e.net, cut = e.cut, vendor = e.vendor } end
		end
	end
	table.sort(rows, function(a, b) return a.id < b.id end)
	return rows
end

-------------------------------------------------------------------------------
-- The way over: the buttons and /cb leftovers
-------------------------------------------------------------------------------

local function CanShow()
	local IS = CB.ItemSniper()
	return IS and type(IS.ShowLeftovers) == "function" and IS or nil
end

-- opens Item Sniper's leftovers window (and its selling window beside it); a second click closes the leftovers window
function Lo.Toggle()
	local IS = CanShow()
	if not IS then Print("this needs Item Sniper 1.183.0 or newer.") return false end
	local window = IS.Leftovers
	if window and window.isShown and window.isShown() then window.hide() return false end
	if not IS.ShowLeftovers() then Print("Item Sniper is paused: untick Pause in its settings first.") return false end
	return true
end

local function AddButton(name, win)
	local b = UI.Button(win, name, "Sell in Item Sniper", 130, function() Lo.Toggle() end,
		"Opens Item Sniper's leftovers window: what you crafted, and the materials the queue no longer needs, to take into its selling window. Nothing is posted by this click. A second click closes it.")
	Lo.buttons[#Lo.buttons + 1] = b
	return b
end
AddButton("CraftingBuddyCrafterToItemSniper", CB.Crafter.frame):SetPoint("RIGHT", _G.CraftingBuddyMarketButton, "LEFT", -6, 0)
do
	local b = AddButton("CraftingBuddySellingToItemSniper", CB.Post.frame)
	b:SetPoint("RIGHT", _G.CraftingBuddyAddItemOpen, "LEFT", -6, 0)
	CB.Post.ui.cancelText:SetPoint("RIGHT", b, "LEFT", -8, 0) -- (the line beside it ends before the new button)
end
function Lo.Apply()
	for _, b in ipairs(Lo.buttons) do b:SetShown(CanShow() and true or false) end
end
CB.On("CB_LOGIN", function() Lo.Apply() end)

CB.Command("leftovers", function() Lo.Toggle() end, "leftovers - sell what is left in the bags from Item Sniper (its leftovers window)")
