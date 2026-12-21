-- Options.lua: the settings window and the AddOns page match, each option has a "?" icon.
local T = ...
local W, check = T.W, T.check
local CB = CraftingBuddy
local O = CB.Options

print("== options in two places, built from one list")
do
	local cat
	for _, c in ipairs(W.settings.addOn) do if c.name == "Crafting Buddy" then cat = c end end
	check(cat and cat.canvas, "a page under Options > AddOns (a canvas page)")
	local nOpts = 0
	for _, o in ipairs(CB.OPTIONS) do if o.key then nOpts = nOpts + 1; check(type(o.help) == "string" and #o.help > 20, "option '" .. o.label .. "' has help text") end end
	check(nOpts >= 3, "there are options")
	-- the same controls, in the same order, on both
	local function controls(frame)
		local list = {}
		for _, k in ipairs({ frame:GetChildren() }) do if k.option then list[#list + 1] = k.option.key end end
		return table.concat(list, ",")
	end
	local a, b = controls(O.windowContent), controls(O.pageContent)
	check(a ~= "" and a == b, "the settings window and the page list the same options in the same order: " .. a)
	-- a change in one shows in the other
	O.window:Show()
	O.Set("optional", true)
	check(CB.S().optional == true, "an option set")
	O.Set("optional", false)
	O.page.OnDefault()
	check(CB.S().makeSub == true and CB.S().makeEach == 1, "the page's Defaults button puts the defaults back")
	O.window:Hide()
end

print("== the minimap button: shown to start with, the option hides it")
do
	local b = _G.CraftingBuddyMinimapButton
	check(b and b:IsShown(), "shown after login")
	CB.Options.Set("minimap", false)
	check(not b:IsShown(), "the option hides it")
	W.slash("minimap on")
	check(b:IsShown() and CB.S().minimap == true, "/cb minimap on shows it again")
	local before = CraftingBuddyFrame:IsShown()
	b:GetScript("OnClick")(b, "LeftButton")
	check(CraftingBuddyFrame:IsShown() ~= before, "left-click opens or closes the main window")
	b:GetScript("OnClick")(b, "LeftButton")
	b:GetScript("OnClick")(b, "RightButton")
	check(CraftingBuddySettings:IsShown(), "right-click: the settings window")
	CraftingBuddySettings:Hide()
	local found
	for _, o in ipairs(CB.OPTIONS) do if o.key == "minimap" then found = o end end
	check(found and found.help, "the option is listed (both settings places) with its help")
end

print("== the settings window never runs off the screen: the options scroll")
do
	O.window:Show()
	check(O.window:GetHeight() <= CB.UI.MaxHeight(), "no taller than most of the screen: " .. O.window:GetHeight())
	check(O.windowContent:GetHeight() >= O.contentHeight, "every option is in the scrolling list")
	O.window:Hide()
end

print("== shift-click on the minimap button opens the Vendor finder")
do
	local b = _G.CraftingBuddyMinimapButton
	local v = CB.Vendors.frame
	v:Hide()
	W.shift = true
	b:GetScript("OnClick")(b, "LeftButton")
	W.shift = false
	check(v:IsShown(), "shift-click: the Vendor finder opens")
	b:GetScript("OnClick")(b, "LeftButton") -- (a plain click: the main window, not the finder)
	check(v:IsShown(), "a plain click leaves it")
	v:Hide()
	CB.Window.frame:Hide()
end

print("== the settings window's X stays above its scroll list (0.52.1)")
do
	local sw = CB.Options.window
	sw:Show()
	local x = sw.CloseButton
	check(x and x:GetFrameLevel() >= sw:GetFrameLevel() + 30, "the X sits 30 levels over the window, above the option rows")
	sw:Hide()
end
