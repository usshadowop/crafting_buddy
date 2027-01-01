--[[
	Crafting Buddy  -  sharing the auction house's one gate (FOUNDATION.md rule 5 and section 11).

	Every auction house message goes through one throttle [game], and the owner's rule is that sniping never gets
	slower. So before Crafting Buddy sends anything (the price reader, the shopping order's listing reads, a purchase)
	it asks G.Busy(), which names the reason to wait, or nil:
	  closed      the auction house is not open
	  gate        C_AuctionHouse.IsThrottledMessageSystemReady() says no
	  itemsniper  Item Sniper says it is scanning (ItemSniper.IsScanning(), when its build has it)
	  others      another addon (or the game's window) sent a message in the last few seconds: every C_AuctionHouse
	              call that sends is watched with hooksecurefunc, ours marked, so this works with any Item Sniper
	              build and any other addon
	  hand        you are using the game's auction house window (the mouse or keyboard is in it, or you searched,
	              bought, posted or cancelled there in the last 10 s): an addon's searches would replace your browse
	              list and grey the Sell tab's button [source, game]
	  ours        a purchase of ours is on its way
	A press of the Buy button ignores "hand" (it is your hand).
]]

local CB = _G.CraftingBuddy
local G = { open = false, mine = false, lastOther = -100, lastHand = -100, lastMine = -100 }
CB.Gate = G

G.OTHERS_QUIET = 3   -- seconds with no message from anyone else before we send
G.HAND_QUIET = 10    -- seconds after a hand action at the game's window

-- (0.73.2) the last few calls that were sent, newest last, for the line in the log when a list goes blank
G.RECENT = 6
G.recent = {}
function G.Remember(who, call, arg)
	local r = G.recent
	r[#r + 1] = { at = GetTime(), who = who, call = call, id = type(arg) == "table" and arg.itemID or nil }
	if #r > G.RECENT then table.remove(r, 1) end
end
function G.RecentText()
	local out = {}
	for i = #G.recent, 1, -1 do
		local c = G.recent[i]
		out[#out + 1] = ("%s %s%s %.1f s before"):format(c.who, c.call, c.id and (" (item " .. c.id .. ")") or "", GetTime() - c.at)
	end
	return #out > 0 and table.concat(out, "; ") or "none"
end

-- the calls that send a message (quick start, section 5)
G.SENDERS = { "SendBrowseQuery", "SearchForItemKeys", "RequestMoreBrowseResults", "SendSearchQuery", "SendSellSearchQuery",
	"RefreshCommoditySearchResults", "RefreshItemSearchResults", "RequestMoreCommoditySearchResults", "RequestMoreItemSearchResults",
	"StartCommoditiesPurchase", "PlaceBid", "PostCommodity", "PostItem", "CancelAuction", "QueryOwnedAuctions", "ReplicateItems" }

do
	local hooked = false
	function G.Hook()
		if hooked or not (C_AuctionHouse and hooksecurefunc) then return end
		hooked = true
		for _, name in ipairs(G.SENDERS) do
			if type(C_AuctionHouse[name]) == "function" then
				hooksecurefunc(C_AuctionHouse, name, function(arg)
					local who
					if G.mine then G.lastMine = GetTime(); who = "Crafting Buddy"
					else
						G.lastOther = GetTime()
						G.lastOtherWho, G.lastOtherCall = G.Who(), name
						who = G.lastOtherWho or "the game or another addon"
					end
					G.Remember(who, name, arg)
					-- (0.62.1) a call while the mouse is on the game's window can empty the list under it (the
					-- rowData Lua error): the activity log names who made it
					if CB.Log and not CB.paused and G.MouseOnWindow and G.MouseOnWindow() then
						G.saidCall = G.saidCall or {}
						local k = who .. name
						if not G.saidCall[k] or GetTime() - G.saidCall[k] > 2 then
							G.saidCall[k] = GetTime()
							CB.Log("ah", "%s called %s while the mouse was on the auction house window", who, name)
						end
					end
				end)
			end
		end
	end
end
G.Hook()

-- who sent it: the first addon folder on the call stack that is not ours, or the game's own window
function G.Who()
	if type(debugstack) ~= "function" then return nil end
	local ok, st = pcall(debugstack, 3, 12, 0)
	if not ok or type(st) ~= "string" then return nil end
	for folder in st:gmatch("[Aa]dd[Oo]ns[/\\]([^/\\]+)[/\\]") do
		if folder ~= "CraftingBuddy" then
			if folder:find("^Blizzard_") then return "the game's auction house window" end
			return folder
		end
	end
	return nil
end

-- (Item Sniper's Core.ByHand, ported) the game's own window: hook what its buttons call, once it has loaded
do
	local hookedFrame = false
	local function Hand() G.lastHand = GetTime() end
	local function HookMethod(obj, name) if type(obj) == "table" and type(obj[name]) == "function" then hooksecurefunc(obj, name, Hand) end end
	function G.HookFrame()
		local f = _G.AuctionHouseFrame
		if hookedFrame or type(f) ~= "table" then return end
		hookedFrame = true
		HookMethod(f, "SendBrowseQuery"); HookMethod(f, "SetPostItem"); HookMethod(f, "StartCommoditiesPurchase")
		HookMethod(f.CommoditiesSellFrame, "SetItem"); HookMethod(f.CommoditiesSellFrame, "PostItem")
		HookMethod(f.ItemSellFrame, "SetItem"); HookMethod(f.ItemSellFrame, "PostItem")
		HookMethod(f.AuctionsFrame, "CancelSelectedAuction")
		HookMethod(f.ItemBuyFrame, "PlaceBid"); HookMethod(f.ItemBuyFrame, "BuyoutAuction")
		HookMethod(f.BuyDialog, "BuyNow")
	end
end

-- (0.73.2) A list of the game's window can keep its rows after the client has dropped the listings behind them: blank
-- rows, and the game's own tooltip code errors on each one the mouse crosses while scrolling
-- (Blizzard_AuctionHouseUtil.lua:53, "attempt to index local 'rowData' (a nil value)") [game, 1.60.1]. These are the
-- lists that use that tooltip [source: forever branch]. Their "mouse on a row" callback is wrapped to skip a row with
-- no listing. Only the tooltip path reads that callback; bidding and buying do not. It holds while paused too: it only
-- leaves out a call that would fail, and sends nothing.
G.LISTS = { { "ItemBuyFrame", "ItemList" }, { "AuctionsFrame", "ItemList" }, { "AuctionsFrame", "AllAuctionsList" }, { "AuctionsFrame", "BidsList" } }
G.BLANK_AGAIN = 30 -- seconds before the same thing is logged again
function G.BlankRow(frame)
	if CB.paused or not CB.Log then return end
	if G.blankAt and GetTime() - G.blankAt < G.BLANK_AGAIN then return end
	G.blankAt = GetTime()
	local key = frame.itemKey
	CB.Log("ah", "the auction house window's list went blank (item %s). Last calls: %s", tostring(type(key) == "table" and key.itemID or "?"), G.RecentText())
end
function G.GuardLists()
	local f = _G.AuctionHouseFrame
	if type(f) ~= "table" then return end
	for _, path in ipairs(G.LISTS) do
		local frame = f[path[1]]
		local list = type(frame) == "table" and frame[path[2]]
		local inner = type(list) == "table" and list.lineOnEnterCallback
		if type(inner) == "function" and type(list.SetLineOnEnterCallback) == "function" and not list.craftingBuddyGuard then
			list.craftingBuddyGuard = true
			list:SetLineOnEnterCallback(function(line, rowData, ...)
				if rowData == nil then G.BlankRow(frame) return end
				return inner(line, rowData, ...)
			end)
		end
	end
end

local function Inside(frame, root)
	local guard = 0
	while frame and guard < 30 do
		if frame == root then return true end
		frame = frame.GetParent and frame:GetParent() or nil
		guard = guard + 1
	end
	return false
end

-- (0.60.1) is the mouse on the game's auction house window right now? A search of ours while it hovers the window's
-- list refreshes that list under it, and the game's own tooltip code then errors (Blizzard_AuctionHouseUtil.lua:53,
-- "attempt to index local 'rowData' (a nil value)") [game, 0.60.0]
function G.MouseOnWindow()
	local root = _G.AuctionHouseFrame
	if not (root and root.IsShown and root:IsShown()) then return false end
	local focus
	if GetMouseFoci then local t = GetMouseFoci(); focus = type(t) == "table" and t[1] or nil
	elseif GetMouseFocus then focus = GetMouseFocus() end
	return (focus and Inside(focus, root)) and true or false
end

-- is your hand on the game's auction house window right now (or was it a moment ago)?
function G.Hand()
	if GetTime() - G.lastHand < G.HAND_QUIET then return true end
	local root = _G.AuctionHouseFrame
	if not (root and root.IsShown and root:IsShown()) then return false end
	local focus
	if GetMouseFoci then local t = GetMouseFoci(); focus = type(t) == "table" and t[1] or nil
	elseif GetMouseFocus then focus = GetMouseFocus() end
	if focus and Inside(focus, root) then return true end
	local kb = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
	if kb and Inside(kb, root) then return true end
	return false
end

-- Item Sniper says it is scanning (optional call: a missing one means an older build or none)
function G.ItemSniperScanning()
	local IS = CB.ItemSniper()
	if IS and type(IS.IsScanning) == "function" then
		local ok, v = pcall(IS.IsScanning)
		return ok and v and true or false
	end
	return false
end

-- (0.79.1, Jon: the Selling window sat on "checking..." for minutes) The auction house can stop answering: on
-- 2027-01-01 the gate stayed shut from about 21:20 UTC through reopens and /reloads, the game's own Auctions tab sat
-- on "Searching..." too, and requests sent anyway got no answer [game, 1.60.1]. G.ShutFor: seconds it has been seen
-- shut without a break; after G.STUCK the log gets the last calls, once a minute.
-- (0.79.2) G.Answering: false from the opening until the first answer (or the gate seen open). Until then the client
-- can still fire OWNED_AUCTIONS_UPDATED with a list that lacks auctions that are up [game]: Stock.lua waits for it.
G.STUCK = 20
local function Shut() return (C_AuctionHouse and C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady()) and true or false end
function G.ShutFor() return G.shutAt and Shut() and GetTime() - G.shutAt or 0 end
function G.Answering() return not G.open or G.answered or not Shut() end
local function Answered()
	if not G.open then return end
	G.answered = true
	if CB.Stock and CB.Stock.ownedHeld then CB.Stock.OnOwned() end
end
CB.On("AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED", Answered, true)
CB.On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function() G.shutAt = nil; Answered() end, true)
CB.Every(0.25, function()
	if not G.open then G.shutAt = nil return end
	if not Shut() then G.shutAt = nil; if not G.answered then Answered() end return end
	G.shutAt = G.shutAt or GetTime()
	if G.ShutFor() >= G.STUCK and CB.Log and GetTime() - (G.saidStuck or -100) >= 60 then
		G.saidStuck = GetTime()
		CB.Log("ah", "the auction house has not answered for %d s. Last calls: %s", G.ShutFor(), G.RecentText())
	end
end)

-- why not to send now, or nil. opts.press: a key press or click of ours (your hand does not count)
function G.Busy(opts)
	if not G.open then return "closed" end
	if CB.paused then return "asleep" end
	if CB.Awake and not CB.Awake() then return "asleep" end -- (0.49.0, S20)
	if G.hold and GetTime() < G.hold then return "ours" end
	if Shut() then return "gate" end
	if G.ItemSniperScanning() then return "itemsniper" end
	-- (a press, and the shopping order's reads, only wait for the gate and Item Sniper's scan: seen in game, Item
	-- Sniper's background reads, with its windows closed, kept the order on "another addon" for good)
	if not (opts and (opts.press or opts.buy)) and GetTime() - G.lastOther < G.OTHERS_QUIET then return "others" end
	if not (opts and opts.press) and G.Hand() then return "hand" end
	if G.MouseOnWindow() then return "mouse" end -- (0.60.1: a press too)
	return nil
end

G.REASON = { asleep = "every Crafting Buddy window is closed", closed = "the auction house is closed", gate = "the auction house is busy (throttle)", itemsniper = "Item Sniper is scanning",
	others = "another addon is using the auction house", hand = "you are using the auction house window", mouse = "the mouse is over the auction house window; move it off Blizzard's window to go on", ours = "a purchase or a post is on its way",
	order = "the shopping order reads its listings first",
	window = "the auction house window shows an item's listings; leave that list to go on" }

-- the reason in words, naming the other addon when it is known
function G.Why(why)
	if why == "others" and G.lastOtherWho then
		return ("%s is using the auction house (%s)"):format(G.lastOtherWho, G.lastOtherCall or "a request")
	end
	-- (no seconds in it: CB.Print says the same line once in 5 s, and a count made every line a new one)
	if why == "gate" and G.ShutFor() >= G.STUCK then return "the auction house is not answering" end
	return G.REASON[why] or tostring(why)
end

-- send one of ours: fn makes the call; it is marked as ours so that it does not count as someone else's
function G.Send(fn)
	if CB.paused then return false end -- (0.71.0) paused or idle: the records run, but nothing is sent
	if CB.Awake and not CB.Awake() then return false end -- (0.49.0, S20) asleep: nothing to the auction house
	G.mine = true
	local ok, err = pcall(fn)
	G.mine = false
	G.lastMine = GetTime()
	if not ok then CB.Print("|cffff4040an auction house call failed: %s|r", tostring(err)) end
	return ok
end

CB.On("AUCTION_HOUSE_SHOW", function() G.open = true; G.answered, G.shutAt = false, nil; G.Hook(); G.HookFrame(); G.GuardLists(); CB.After(0, G.GuardLists, true) end, true)
CB.On("AUCTION_HOUSE_CLOSED", function() G.open = false; G.hold = nil end)
