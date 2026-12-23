-- Crafting Buddy's headless tests: loads the addon the way the game does (every file the .toc lists, in order),
-- fires ADDON_LOADED and PLAYER_LOGIN, then runs one test file per feature.
local HARNESS, ADDON = ...
local W = assert(loadfile(HARNESS .. "/wow_stub.lua"))()
assert(loadfile(HARNESS .. "/cb_stub.lua"))()

for line in io.lines(ADDON .. "/CraftingBuddy.toc") do W.version = W.version or line:match("^## Version:%s*(%S+)") end

local namespace, tocFiles = {}, {}
for line in io.lines(ADDON .. "/CraftingBuddy.toc") do
	local file = line:match("^%s*([%w_%-]+%.lua)%s*$")
	if file then tocFiles[#tocFiles + 1] = file end
end
assert(tocFiles[1] == "Core.lua", "the .toc lists Core.lua first")
assert(tocFiles[#tocFiles] == "Options.lua", "the .toc lists Options.lua last (it builds the options every file added)")
for _, file in ipairs(tocFiles) do
	local chunk = assert(loadfile(ADDON .. "/" .. file))
	chunk("CraftingBuddy", namespace)
end

local failures = 0
local function check(cond, msg)
	if cond then print("  ok   " .. msg) else failures = failures + 1; print("  FAIL " .. msg) end
end
local function lastChat(pat)
	for i = #W.chat, 1, -1 do if W.chat[i]:find(pat) then return W.chat[i] end end
end

CraftingBuddy.testAwake = true -- (S20: the tests run awake; asleep_tests.lua turns it off)
W.fire("ADDON_LOADED", "CraftingBuddy")
W.fire("PLAYER_LOGIN")
check(CraftingBuddyDB and CraftingBuddyDB.settings, "saved variables made at ADDON_LOADED")

local T = { W = W, check = check, lastChat = lastChat, ADDON = ADDON, HARNESS = HARNESS, tocFiles = tocFiles }

print("== the version: the .toc and the changelog say the same")
do
	check(W.version and W.version:match("^%d+%.%d+%.%d+$") ~= nil, "the .toc has a MAJOR.MINOR.PATCH version: " .. tostring(W.version))
	local f = io.open(ADDON .. "/../CHANGELOG.md")
	local first, noBuild = nil, {}
	local entries = 0
	if f then
		local cur
		for line in f:lines() do
			local v = line:match("^## (%d+%.%d+%.%d+)")
			if v then entries = entries + 1; first = first or v; cur = v; noBuild[v] = true end
			if cur and line:match("^Build:") then
				if entries == 1 or line:match("/archive/%x+%.zip") then noBuild[cur] = nil end
			end
		end
		f:close()
	end
	check(first == W.version, "the newest changelog entry is the .toc's version (" .. tostring(first) .. ")")
	local missing = {}
	for v in pairs(noBuild) do if v ~= first then missing[#missing + 1] = v end end
	check(#missing == 0, "every entry but the newest has a Build line with its commit's zip: " .. table.concat(missing, ", "))
	CraftingBuddy.Options.window:Show()
	check(CraftingBuddy.Options.window.title:GetText() == "Crafting Buddy v" .. W.version, "the settings window's top line shows the version")
	CraftingBuddy.Options.window:Hide()
end

print("== the whisper sound is never used")
do
	local bad = {}
	for _, file in ipairs(tocFiles) do
		local fh = io.open(ADDON .. "/" .. file)
		local text = fh:read("*a"); fh:close()
		if text:find("TELL_MESSAGE", 1, true) then bad[#bad + 1] = file end
	end
	check(#bad == 0, "no addon file names SOUNDKIT.TELL_MESSAGE: " .. table.concat(bad, ", "))
end
do -- (0.49.1) assigning a Blizzard global (SlashCmdList = ...) taints it and blocks every macro the game runs
	local bad = {}
	for _, file in ipairs(tocFiles) do
		local f = io.open(ADDON .. "/" .. file)
		local text = f and f:read("*a") or ""
		if f then f:close() end
		for line in text:gmatch("[^\n]+") do
			if line:match("^%s*SlashCmdList%s*=") or line:match("^%s*UISpecialFrames%s*=") or line:match("^%s*StaticPopupDialogs%s*=") then bad[#bad + 1] = file .. ": " .. line end
		end
	end
	check(#bad == 0, "no addon file assigns a Blizzard table global: " .. table.concat(bad, ", "))
end

-- (0.58.0) the steady price (a median of recent readings, baits left out) has its own tests in steady_tests.lua;
-- the older tests set a price and read it back at once
CraftingBuddy.Prices.STEADY_N, CraftingBuddy.Prices.BAIT_PCT = 1, 100
for _, name in ipairs({ "recipes_tests.lua", "window_tests.lua", "reader_tests.lua", "order_tests.lua", "crafter_tests.lua", "sales_tests.lua", "post_tests.lua", "stock_tests.lua", "options_tests.lua", "pause_tests.lua", "layouts_tests.lua", "asleep_tests.lua", "steady_tests.lua", "floor_tests.lua", "leftovers_tests.lua" }) do
	local f = io.open(HARNESS .. "/" .. name)
	if f then
		f:close()
		print("==== " .. name)
		assert(loadfile(HARNESS .. "/" .. name))(T)
	end
end

check((W.whisperSounds or 0) == 0, "no feature played the whisper sound")
check(W.dupNames == nil, "every frame has a name of its own (" .. table.concat(W.dupNames or {}, ", ") .. ")")
check(#W.violations == 0, "no restricted call outside a key press or click: " .. table.concat(W.violations, ", "))
-- last, after every other check: it clicks every button there is, so it may leave the fake client in any state
print("==== every button that opens a window closes it on a second click (0.69.0, S30)")
do
	local windows = CraftingBuddy.UI.windows
	local function JOB() return false end
	local MIN = 12
	local buttons, bad, toggled, real = {}, {}, 0, print
	for _, f in ipairs(W.frames) do
		if (f._kind == "Button" or f._kind == "CheckButton") and f._scripts.OnClick then buttons[#buttons + 1] = f end
	end
	local function closeWindows() for _, f in ipairs(windows) do f:Hide() end end
	print = function() end -- (what the clicks print is of no interest)
	for _, b in ipairs(buttons) do
		closeWindows()
		local p = b._parent
		while p and p ~= UIParent do p:Show(); p = p._parent end
		local before, opened = {}, {}
		for _, f in ipairs(windows) do before[f] = f:IsShown() end
		local label = b:GetName() or (b.GetText and b:GetText()) or "?"
		local function click() pcall(W.press, function() b._scripts.OnClick(b, "LeftButton", false) end) end
		click()
		for _, f in ipairs(windows) do if f:IsShown() and not before[f] then opened[#opened + 1] = f end end
		if #opened > 0 and not JOB(label) then
			click()
			for _, f in ipairs(opened) do
				if f:IsShown() then bad[#bad + 1] = label .. " -> " .. tostring(f:GetName()) else toggled = toggled + 1 end
			end
		end
	end
	print = real
	closeWindows()
	check(#bad == 0, "no button leaves its window open: " .. table.concat(bad, ", "))
	check(toggled >= MIN, ("(%d buttons were seen to open and close a window)"):format(toggled))
end

print(failures == 0 and "ALL TESTS PASSED" or (failures .. " TEST(S) FAILED"))
return failures
