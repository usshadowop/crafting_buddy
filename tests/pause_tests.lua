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
