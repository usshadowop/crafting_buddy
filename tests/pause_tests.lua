-- (0.16.0) Pause: the owner's off switch for every addon (research/OFF-SWITCH.md in wow_addon_notes). Ticked, the
-- addon does nothing and no window opens, without disabling it in the AddOns list and without a /reload.
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy

print("== Pause: the first option, in both places, saved")
do
	check(CB.OPTIONS[1].header == "Pause" and CB.OPTIONS[2].key == "paused" and CB.OPTIONS[2].kind == "check", "the first section of the settings is Pause, with the Pause Crafting Buddy box")
	check(CB.paused == false and CB.S().paused == false, "running to start with")
	local function has(frame) for _, k in ipairs({ frame:GetChildren() }) do if k.option and k.option.key == "paused" then return true end end end
	check(has(CB.Options.windowContent) and has(CB.Options.pageContent), "the box is on the settings window and on the Options > AddOns page")
end

print("== paused: events, timers, keys, hooks and windows stop; the switch stays within reach")
do
	local merchant, closed, timer = 0, 0, 0
	CB.On("MERCHANT_SHOW", function() merchant = merchant + 1 end)
	CB.On("MERCHANT_CLOSED", function() closed = closed + 1 end)
	CB.Window.Show()
	CB.Options.window:Hide()
	check(_G.CraftingBuddyFrame:IsShown(), "the main window is open")
	W.slash("pause")
	check(CB.paused == true and CB.S().paused == true, "/cb pause: paused, and saved so a /reload keeps it")
	check(not _G.CraftingBuddyFrame:IsShown(), "the main window hid")
	check(lastChat("paused") ~= nil, "it says so in chat")
	W.fire("MERCHANT_SHOW")
	check(merchant == 0, "an event reaches no listener")
	W.fire("MERCHANT_CLOSED")
	check(closed == 1, "but a 'closed' event does, so nothing believes a window is still open on resume")
	CB.After(0, function() timer = timer + 1 end)
	W.run(1)
	check(timer == 0, "a timer waits")
	CB.Window.Show()
	check(not _G.CraftingBuddyFrame:IsShown(), "a window asked to open stays hidden")
	local calls = #W.calls
	W.press(function() CraftingBuddy_BuyPressed("down"); CraftingBuddy_CraftPressed("down"); CraftingBuddy_PostPressed("down"); CraftingBuddy_StepPressed("down"); CraftingBuddy_TogglePressed("down") end)
	check(#W.calls == calls and not _G.CraftingBuddyFrame:IsShown(), "no key binding does anything")
	W.slash("")
	check(CB.Options.window:IsShown() and not _G.CraftingBuddyFrame:IsShown(), "a bare /cb opens the settings, not the main window")
	check(lastChat("/cb pause off") ~= nil, "and says how to resume")
	W.slash("check")
	check(lastChat("paused%.") ~= nil, "another command is refused with the same line")
	local b = _G.CraftingBuddyMinimapButton
	CB.Options.window:Hide()
	W.press(function() b:GetScript("OnClick")(b, "LeftButton") end)
	check(CB.Options.window:IsShown() and not _G.CraftingBuddyFrame:IsShown(), "the minimap button's left click opens the settings while paused")
	-- (0.64.0) the red X over the minimap icon while paused, also when the addon loads paused
	check(#b.cross == 2 and b.cross[1]:IsShown() and b.cross[2]:IsShown(), "the minimap icon wears a red X while paused")
	b.cross[1]:Hide(); b.cross[2]:Hide()
	CB.Fire("CB_LOGIN")
	check(b.cross[1]:IsShown() and b.cross[2]:IsShown(), "logging in paused shows the red X")

	-- resume from the settings box
	CB.Options.Set("paused", false)
	check(CB.paused == false and CB.S().paused == false, "unticking Pause resumes")
	check(not b.cross[1]:IsShown() and not b.cross[2]:IsShown(), "the red X leaves the minimap icon")
	check(_G.CraftingBuddyFrame:IsShown(), "the windows that were open come back")
	W.fire("MERCHANT_SHOW")
	check(merchant == 1, "events reach their listeners again")
	W.run(1)
	check(timer == 1, "the timer that waited runs")
	W.fire("MERCHANT_CLOSED")
	CB.Window.Hide()
	CB.Options.window:Hide()
end

print("== (0.71.0) paused, the books are still kept, and nothing is sent or said")
do
	local THREAD, BOLT, CLOTH = 2320, 4339, 4338
	local S = CB.Sales.DB()
	local recipes = { [3865] = W.recipe(3865, "Bolt of Mageweave", BOLT, 1, { { CLOTH, 5 } }) }
	W.openTrade({ name = "Tailoring", skill = 225, max = 225, line = 197, recipes = recipes })
	S.names["Bolt of Mageweave"] = BOLT
	CB.Ledger.Add(BOLT, 5, 500, "craft")
	CB.SetPaused(true, true)
	local chat, calls = #W.chat, #W.calls
	-- a craft
	W.setBag(CLOTH, 10)
	local made = #S.made
	W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 3865)
	check(#S.made == made + 1, "a craft made while paused is recorded")
	W.closeTrade()
	-- a purchase already confirmed, answered after the pause; and one too old to be ours
	local O = CB.Order
	local ch = CB.Char()
	O.inflight = { id = CLOTH, qty = 7, maxTotal = 700, total = 700, cap = 100, at = GetTime(), commodity = true, quoted = true }
	ch.inMail = {}
	W.fire("COMMODITY_PURCHASE_SUCCEEDED")
	check(ch.inMail[CLOTH] and ch.inMail[CLOTH].n == 7, "a purchase on its way when the pause began is recorded")
	O.inflight = { id = CLOTH, qty = 9, maxTotal = 900, total = 900, cap = 100, at = GetTime() - 11, commodity = true, quoted = true }
	W.fire("COMMODITY_PURCHASE_SUCCEEDED")
	check(ch.inMail[CLOTH].n == 7 and O.inflight == nil, "an answer long after is another addon's purchase: not counted")
	-- the bank, and a sale from the mail
	W.fire("BANKFRAME_OPENED")
	check(CB.Bank.open == true, "the bank is still read")
	W.fire("BANKFRAME_CLOSED")
	local sold = #S.sold
	W.inbox = { { sender = "Horde Auction House", subject = "Auction successful: Bolt of Mageweave", money = 1710, daysLeft = 30,
		invoice = { kind = "seller", itemName = "Bolt of Mageweave", buyer = "Bob", bid = 1800, buyout = 1800, deposit = 0, consignment = 90, count = 2 } } }
	W.fire("MAIL_SHOW"); W.fire("MAIL_INBOX_UPDATE"); W.run(0.5)
	TakeInboxMoney(1); W.run(1)
	W.fire("MAIL_CLOSED")
	check(#S.sold == sold + 1 and S.sold[#S.sold].n == 2, "a sale taken from the mail while paused is recorded")
	check(#W.chat == chat, "nothing is said in chat for any of it")
	W.fire("AUCTION_HOUSE_SHOW"); W.run(5)
	check(#W.calls == calls, "and nothing is sent to the auction house")
	check(CB.Gate.Send(function() error("sent") end) == false, "G.Send refuses while paused")
	local reads = 0
	CB.On("AUCTION_HOUSE_SHOW", function() reads = reads + 1 end)
	CB.SetPaused(false, true)
	check(reads == 1, "resumed at an auction house that opened while paused: what its opening starts, starts then")
	W.fire("AUCTION_HOUSE_CLOSED")
	CB.Window.Hide(); CB.Order.frame:Hide()
	W.inbox = {}
	W.setBag(CLOTH, 0)
end

print("== (0.71.0) idle: the AH mode switch of Item Sniper calls SetIdle; never saved, and no red X")
do
	local b = _G.CraftingBuddyMinimapButton
	W.chat = {}
	W.slash("mode crafting")
	check(lastChat("needs Item Sniper 1.188.0") ~= nil, "/cb mode without such an Item Sniper says so")
	CB.Window.Show()
	CB.SetIdle(true)
	check(CB.paused and not CB.S().paused and not CB.UserPaused() and not _G.CraftingBuddyFrame:IsShown(), "idle works as Pause does, without the saved setting")
	check(not b.cross[1]:IsShown(), "no red X")
	CB.SetIdle(false)
	check(not CB.paused and _G.CraftingBuddyFrame:IsShown(), "and the windows are back after")
	CB.SetIdle(true); CB.SetIdle(false, true)
	check(not _G.CraftingBuddyFrame:IsShown(), "closed by a switch at the auction house, a window does not open again as the house closes")
	CB.Window.Hide()
end

print("== every OnEvent and OnUpdate handler, hook and binding of the addon asks CB.paused first")
do
	-- the convention this file protects: a handler that forgets the guard runs while paused. Core.lua's one event
	-- frame and its timers carry the guard for every CB.On / CB.After / CB.Every; anything else that reacts to the
	-- game on its own (a frame of its own, a hooksecurefunc, a binding's global function) names CB.paused in its
	-- first lines. Gate.lua's hooks only note when another addon sent a request: they may keep watching.
	local bad = {}
	for _, file in ipairs(T.tocFiles) do
		local fh = io.open(T.ADDON .. "/" .. file)
		local text = fh:read("*a"); fh:close()
		local lines = {}
		for l in (text .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = l end
		for i, l in ipairs(lines) do
			local site = (l:find('SetScript%("OnEvent"') or l:find('SetScript%("OnUpdate"') or l:find("hooksecurefunc%(") or l:find("^function CraftingBuddy_%w+Pressed")) and not l:match("^%s*%-%-")
			if site and file ~= "Core.lua" and file ~= "Gate.lua" and not l:find("SetScript%(\"OnUpdate\", nil%)") then
				local near = table.concat(lines, "\n", i, math.min(#lines, i + 3))
				if not near:find("CB.paused", 1, true) and not l:find("pause-exempt", 1, true) then bad[#bad + 1] = file .. ":" .. i end
			end
		end
	end
	check(#bad == 0, "every handler, hook and binding outside Core.lua is guarded: " .. table.concat(bad, ", "))
end
