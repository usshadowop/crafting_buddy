-- Window.lua: the list, folds, filters, sorting, the cog.
local T = ...
local W, check, lastChat = T.W, T.check, T.lastChat
local CB = CraftingBuddy
local Win, R = CB.Window, CB.Recipes
local ui = Win.ui

local function names()
	local out = {}
	for _, d in ipairs(ui.list) do out[#out + 1] = d.head and ("#" .. d.head) or d.rec.name end
	return table.concat(out, ",")
end

print("== the main window lists the recipes by profession")
do
	W.slash("")
	check(Win.IsShown(), "/cb opens the main window")
	W.run(1)
	check(names() == "#Tailoring,Bolt of Linen Cloth,Brown Linen Shirt", "a heading, then its recipes by name: " .. names())
	local row = ui.rows[3]
	check(row.cells.name:GetText():find("Brown Linen Shirt", 1, true) ~= nil, "the shirt's row")
	check(row.cells.profit:GetText():find("|cff00ff00", 1, true) ~= nil, "its profit in green")
	check(row.cells.rate:GetText() == "0.40", "TSM's sale rate")
	W.click(ui.rows[1])
	W.run(1)
	check(names() == "#Tailoring", "a click on the heading folds it")
	W.click(ui.rows[1])
	W.run(1)
	W.click(ui.rows[3])
	check(R.Queued(3915) ~= nil, "a click on a recipe ticks it")
	W.run(1)
	check(ui.cost.text:GetText():find("Materials:", 1, true), "the materials line prices the queue")
	R.ClearQueue()
end

print("== sorting and the flat list")
do
	W.slash("sort profit")
	W.run(1)
	check(CB.S().sort == "profit" and CB.S().sortDesc, "sort by profit, highest first")
	check(names() == "#Tailoring,Brown Linen Shirt,Bolt of Linen Cloth", "the shirt earns more: " .. names())
	Win.SetSort("profit")
	W.run(1)
	check(not CB.S().sortDesc and names() == "#Tailoring,Bolt of Linen Cloth,Brown Linen Shirt", "a second click turns it round")
	CB.S().flat = true; Win.Refresh(); W.run(1)
	local hasHead = false
	for _, d in ipairs(ui.list) do if d.head then hasHead = true end end
	check(not hasHead and #ui.list == 2, "All professions: one list, no headings")
	CB.S().flat = false; CB.S().sort = "name"; CB.S().sortDesc = false; Win.Refresh(); W.run(1)
end

print("== filters")
do
	CB.S().minProfit = 1000; Win.Refresh(); W.run(1)
	check(names() == "#Tailoring,Brown Linen Shirt", "Min profit 10s: only the shirt")
	CB.S().minProfit = nil
	CB.S().minRate = 0.5; Win.Refresh(); W.run(1)
	check(names() == "", "Min rate 0.5: nothing (the shirt sells at 0.40)")
	R.Pick(2963, true); Win.Refresh(); W.run(1)
	check(names() == "#Tailoring,Bolt of Linen Cloth", "a ticked recipe always stays")
	check(ui.list[2].outside, "but it is marked as outside the filters")
	check(ui.rows[2].cells.name:GetText():find("|cffff8800", 1, true) ~= nil, "in orange")
	CB.S().minRate = nil; Win.Refresh(); W.run(1)
	check(not ui.list[2].outside, "inside the filters it is not marked")
	CB.S().minRate = 0.5
	-- (0.62.0) the button switches Min rate to your own rate
	local St = CB.Stats
	local myWas = St and St.MyRate
	if St then St.MyRate = function(id) return 0.9 end end
	R.ClearQueue(); Win.Refresh(); W.run(1)
	CraftingBuddyMinRateSource:GetScript("OnClick")(CraftingBuddyMinRateSource); W.run(1)
	check(CB.S().minRateMine and CraftingBuddyMinRateSource:GetText() == "My rate", "the button says My rate")
	check(names():find("Brown Linen Shirt", 1, true) ~= nil, "your own rate 0.90: the shirt is back")
	CraftingBuddyMinRateSource:GetScript("OnClick")(CraftingBuddyMinRateSource); W.run(1)
	check(not CB.S().minRateMine and CraftingBuddyMinRateSource:GetText() == "TSM rate" and names() == "", "again: TSM rate, nothing")
	if St then St.MyRate = myWas end
	R.ClearQueue(); CB.S().minRate = nil
	W.setBag(2589, 2); Win.Refresh(); W.run(1)
	CB.S().canMake = true; Win.Refresh(); W.run(1)
	check(names() == "#Tailoring,Bolt of Linen Cloth", "Can make now: 2 Linen make a bolt")
	CB.S().canMake = false; W.setBag(2589, 0)
	CB.S().skillUp = true; Win.Refresh(); W.run(1)
	check(names() == "#Tailoring,Brown Linen Shirt", "Skill-ups only: the grey bolt is out")
	CB.S().skillUp = false
	ui.search:SetText("thread"); ui.search._scripts.OnTextChanged(ui.search); W.run(1)
	check(names() == "#Tailoring,Brown Linen Shirt", "search finds a reagent's name")
	ui.search:SetText(""); ui.search._scripts.OnTextChanged(ui.search); W.run(1)
end

print("== Show all lists what the filters leave out, and Auto mode does not follow it (0.74.0)")
do
	local s = CB.S()
	s.minProfit = 100000000; s.minRate = 0.99; s.maxCost = 1; s.canMake = true; Win.Refresh(); W.run(1)
	check(names() == "", "the filters leave nothing")
	CraftingBuddyShowAll:SetChecked(not CraftingBuddyShowAll:GetChecked()); W.click(CraftingBuddyShowAll); W.run(1) -- (the game ticks it before OnClick)
	check(s.showAll and names() == "#Tailoring,Bolt of Linen Cloth,Brown Linen Shirt", "Show all: every recipe: " .. names())
	-- a recipe that loses money, with the 0c filter of the owner's screenshot
	local was = CB.Prices.Profit
	CB.Prices.Profit = function(...) local p = was(...); if p and p.profit then p.profit = -5000 end; return p end
	s.minProfit = 0; s.minRate = nil; s.maxCost = nil; s.canMake = false; Win.Refresh(); W.run(1)
	check(names() == "#Tailoring,Bolt of Linen Cloth,Brown Linen Shirt", "losing recipes are listed")
	s.autoOn = true
	check(next(CB.Stock.AutoTargets(R.Makers())) == nil, "Auto mode queues none of them")
	s.autoOn = false
	CraftingBuddyShowAll:SetChecked(not CraftingBuddyShowAll:GetChecked()); W.click(CraftingBuddyShowAll); W.run(1) -- (the game ticks it before OnClick)
	check(not s.showAll and names() == "", "unticked: the filters are back")
	CB.Prices.Profit = was
	s.minProfit = nil; Win.Refresh(); W.run(1)
end

print("== a right-click hides a recipe")
do
	W.click(ui.rows[2], "RightButton")
	W.run(1)
	check(R.IsHidden(2963) and names() == "#Tailoring,Brown Linen Shirt", "the bolt is hidden")
	ui.showHidden = true; Win.Refresh(); W.run(1)
	check(names() == "#Tailoring,Brown Linen Shirt,Bolt of Linen Cloth", "Show hidden lists it last")
	R.Hide(2963, false); ui.showHidden = false; W.run(1)
end

print("== the cog by the X opens the settings window")
do
	W.click(Win.frame.cog)
	check(CB.Options.window:IsShown(), "the cog opens it")
	W.click(Win.frame.cog)
	check(not CB.Options.window:IsShown(), "and closes it")
	W.escape()
	check(not Win.IsShown(), "Escape closes the main window")
end

print("== saved settings from an older build are mended on load")
do
	local s = CB.S()
	local keep = {}
	for k, v in pairs(s) do keep[k] = v end
	s.minProfit = "10s"; s.minRate = "abc"; s.maxCost = -5
	s.readSecs = "30"; s.autoStock = 0; s.sellOn = "yes"; s.postMinGold = "2g"; s.buyEq = 7
	local fixed = CB.CheckSettings(s)
	check(s.minProfit == 1000, "Min profit saved as text \"10s\" becomes 1000 copper: " .. tostring(s.minProfit))
	check(s.minRate == nil and s.maxCost == nil, "a filter that is not a number is cleared")
	check(s.readSecs == 30, "a number saved as text becomes a number")
	check(s.autoStock == 1, "a number below its minimum is raised to it")
	check(s.sellOn == false, "a tick box that is not true or false goes back to its default (off)")
	check(s.postMinGold == 20000, "gold saved as text is read")
	check(s.buyEq == CB.DEFAULTS.buyEq, "a formula that is not text goes back to the default")
	check(#fixed >= 8, "it says what it mended: " .. #fixed)
	check(#CB.CheckSettings(s) == 0, "a second check finds nothing")
	for k in pairs(s) do s[k] = nil end
	for k, v in pairs(keep) do s[k] = v end
end

print("== the main window shows how many of yours are up at the auction house")
do
	W.slash(""); W.run(1)
	local out = 4344 -- (Brown Linen Shirt)
	CB.Char().onAH = CB.Char().onAH or {}
	CB.Char().onAH[out] = { n = 3, t = time() }
	Win.Refresh(); W.run(1)
	local cell
	for _, row in ipairs(ui.rows) do if row:IsShown() and row.cells and row.cells.name:GetText():find("Brown Linen Shirt", 1, true) then cell = row.cells.onAH end end
	check(cell and cell:GetText() == "3", "On AH: 3 (" .. tostring(cell and cell:GetText()) .. ")")
	CB.Char().onAH[out] = nil
	W.escape()
end

print("== the Auto mode tick box on the main window (0.52.0)")
do
	local box = _G.CraftingBuddyAutoMode
	check(box ~= nil, "the main window has an Auto mode tick box")
	CB.Options.Set("autoOn", false)
	box:SetChecked(true); W.click(box) -- (the game ticks it before OnClick)
	check(CB.S().autoOn == true, "a click turns Auto mode on")
	box:SetChecked(false); W.click(box)
	check(CB.S().autoOn == false, "a second click turns it off")
end
