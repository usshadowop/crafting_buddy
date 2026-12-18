-- (0.49.0) S20, asleep: with every window closed nothing goes to the auction house, nothing is said in chat on its
-- own, the wheel is the game's; mail and sales are still recorded. S21: Escape and the Vendor finder's stand-in.
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local UI, G, S = CB.UI, CB.Gate, CB.Sales
local ah = W.ah

local function closeAll() for _, w in ipairs(UI.windows) do w:Hide() end end

print("== asleep: every window closed at the auction house sends nothing, says nothing, holds no wheel")
do
	CB.Recipes.ClearQueue()
	CB.testAwake = nil
	closeAll()
	W.run(1)
	W.fire("AUCTION_HOUSE_SHOW")
	closeAll() -- (a window the house opened by itself; Escape)
	W.run(1)
	check(CB.Awake() == false and CB.awake == false, "asleep")
	local sends = ah.sends or 0
	W.chat = {}
	W.run(30)
	check((ah.sends or 0) == sends, "30 s at the auction house: no request sent")
	check(#W.chat == 0, "nothing said in chat")
	check(next(W.overrides) == nil, "the scroll wheel is the game's")
	W.press(function() CraftingBuddy_BuyPressed("down") end)
	W.press(function() CraftingBuddy_StepPressed("down") end)
	W.press(function() CraftingBuddy_PostPressed("down") end)
	W.run(1)
	check((ah.sends or 0) == sends and #W.chat == 0, "the Buy, step and Post keys do nothing, quietly")
	W.press(function() CB.Slash("version") end)
	check(lastChat("version") ~= nil, "a slash command still answers")
	W.chat = {}
	CB.Window.frame:Show()
	W.run(1)
	check(CB.awake == true, "a window opened: awake")
	check(W.overrides.MOUSEWHEELUP == "CraftingBuddyWheelButton", "the wheel is ours again")
	check((ah.sends or 0) > sends, "and it reads (its own auctions) as when the house opens")
	closeAll()
	W.run(1)
	check(CB.awake == false and next(W.overrides) == nil, "the last window closed: asleep, the wheel given back")
	CB.Options.window:Show()
	W.run(1)
	check(CB.awake == false, "the settings window alone does not wake it")
	CB.Options.window:Hide()
	W.fire("AUCTION_HOUSE_CLOSED")
	W.run(1)
end

print("== asleep: a sale taken from the mail is still recorded")
do
	local n = #S.DB().sold
	W.fire("MAIL_SHOW")
	W.inbox = { { sender = "Auction House", subject = "Auction successful: Black Mageweave Gloves", money = 28500,
		invoice = { kind = "seller", itemName = "Black Mageweave Gloves", buyer = "Someone", bid = 30000, deposit = 300, consignment = 1500, count = 1 } } }
	W.chat = {}
	TakeInboxMoney(1)
	W.run(1)
	check(#S.DB().sold == n + 1, "the sale counted")
	check(lastChat("sold 1 Black Mageweave Gloves") ~= nil, "and chat says so (taking mail is your own act)")
	W.fire("MAIL_CLOSED")
end

print("== Escape: every window is in UISpecialFrames; the Vendor finder (a secure button) through a stand-in")
do
	local list = {}
	for _, n in ipairs(UISpecialFrames) do list[n] = true end
	local missing
	for _, w in ipairs(UI.windows) do
		if w.cbName ~= "CraftingBuddyVendors" and not list[w.cbName] then missing = w.cbName end
	end
	check(missing == nil, "every window is in the list (" .. tostring(missing) .. ")")
	check(not list.CraftingBuddyVendors and list.CraftingBuddyVendorsEscape, "the Vendor finder is not; its stand-in is")
	local v, stand = _G.CraftingBuddyVendors, _G.CraftingBuddyVendorsEscape
	v:Show()
	check(stand:IsShown(), "the stand-in shows with it")
	stand:Hide()
	check(not v:IsShown(), "Escape (the stand-in hidden) closes it out of combat")
	v:Show()
	W.combat = true
	stand:Hide()
	W.run(1)
	check(v:IsShown() and stand:IsShown(), "in combat it stays, and the stand-in is back for the next Escape")
	W.combat = false
	stand:Hide()
	check(not v:IsShown(), "after the fight Escape closes it")
end
CB.testAwake = true
