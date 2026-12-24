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
				hooksecurefunc(C_AuctionHouse, name, function()
					local who
					if G.mine then G.lastMine = GetTime(); who = "Crafting Buddy"
					else
						G.lastOther = GetTime()
						G.lastOtherWho, G.lastOtherCall = G.Who(), name
						who = G.lastOtherWho or "the game or another addon"
					end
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

-- why not to send now, or nil. opts.press: a key press or click of ours (your hand does not count)
function G.Busy(opts)
	if not G.open then return "closed" end
	if CB.paused then return "asleep" end
	if CB.Awake and not CB.Awake() then return "asleep" end -- (0.49.0, S20)
	if G.hold and GetTime() < G.hold then return "ours" end
	if C_AuctionHouse and C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then return "gate" end
	if G.ItemSniperScanning() then return "itemsniper" end
	-- (a press, and the shopping order's reads, only wait for the gate and Item Sniper's scan: seen in game, Item
	-- Sniper's background reads, with its windows closed, kept the order on "another addon" for good)
	if not (opts and (opts.press or opts.buy)) and GetTime() - G.lastOther < G.OTHERS_QUIET then return "others" end
	if not (opts and opts.press) and G.Hand() then return "hand" end
	if G.MouseOnWindow() then return "mouse" end -- (0.60.1: a press too)
	return nil
end

G.REASON = { asleep = "every Crafting Buddy window is closed", closed = "the auction house is closed", gate = "the auction house is busy (throttle)", itemsniper = "Item Sniper is scanning",
	others = "another addon is using the auction house", hand = "you are using the auction house window", mouse = "the mouse is over the auction house window; move it off Blizzard's window to go on", ours = "a purchase is on its way",
	window = "the auction house window shows an item's listings; leave that list to go on" }

-- the reason in words, naming the other addon when it is known
function G.Why(why)
	if why == "others" and G.lastOtherWho then
		return ("%s is using the auction house (%s)"):format(G.lastOtherWho, G.lastOtherCall or "a request")
	end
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

CB.On("AUCTION_HOUSE_SHOW", function() G.open = true; G.Hook(); G.HookFrame() end, true)
CB.On("AUCTION_HOUSE_CLOSED", function() G.open = false; G.hold = nil end)
