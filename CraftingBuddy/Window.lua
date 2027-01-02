--[[
	Crafting Buddy  -  the main window: every recipe of this character's professions (ported from Item Sniper's
	Crafting window, Craft.lua 1.164.0, with more columns, filters and sorting: FOUNDATION.md goals 1 and 3).

	Rows: a heading per profession (skill/max, recipe count; a click folds it, shift-click folds all), then its
	recipes; or one flat list over every profession ("All professions"). Per recipe: tick box (on the queue), the
	skill-up icon and the name in the difficulty colour with [N] = how many the bags allow now, Crafts (its own
	number; empty = Crafts of each), reagents per craft, the crafting station, cost a craft, profit a craft, margin,
	TSM's region sale rate, your own sale rate (Stats.lua). A right-click hides a recipe; Show hidden lists them.
	Every column heading sorts; a second click turns the order round; the order is saved.
	Filters: search (name, output or reagent), Min rate, Min profit, Max cost, Station, Can make now, Skill-ups
	only, Show hidden. A queued (ticked) recipe always stays in the list. Show all (0.74.0) lists every recipe whatever
	the filters say; only the search and Show hidden still count. It changes the list alone, not Auto mode.
]]

local CB = _G.CraftingBuddy
local Columns = select(2, ...).Columns
local R, P, UI = CB.Recipes, CB.Prices, CB.UI
local Print, Money = CB.Print, CB.Money

local W = {}
CB.Window = W

local CW, ROWS, ROW_H, ROWS_Y = 1366, 18, 18, -136
local win = UI.Window("CraftingBuddyFrame", { title = "Crafting Buddy", width = CW, height = -ROWS_Y + ROWS * ROW_H + 70, cog = true })
UI.AddMinimizeAll(win) -- (0.33.0, S16)
UI.AddCloseAll(win) -- (0.69.0, S29)
win:EnableMouseWheel(true)
W.frame = win
local ui = { rows = {}, offset = 0, list = {}, filter = "" }
W.ui = ui

-- the columns: key (sort key), heading, x, width, justify
W.COLS = {
	{ key = "name", text = "Recipe", x = 41, w = 210 },
	{ key = "crafts", text = "Crafts", x = 254, w = 36, nosort = true },
	{ key = "reagents", text = "Reagents, per craft", x = 292, w = 138, nosort = true },
	{ key = "station", text = "Station", x = 434, w = 76 },
	{ key = "cost", text = "Cost", x = 512, w = 70, j = "RIGHT" },
	{ key = "costBuy", text = "Buy mats", x = 584, w = 70, j = "RIGHT" },
	{ key = "costMake", text = "Craft mats", x = 656, w = 70, j = "RIGHT" },
	{ key = "saved", text = "Min saved", x = 730, w = 52, j = "RIGHT" }, -- (0.91.0, Jon)
	{ key = "profit", text = "Profit", x = 784, w = 72, j = "RIGHT" },
	{ key = "margin", text = "Margin", x = 858, w = 46, j = "RIGHT" },
	{ key = "rate", text = "TSM rate", x = 906, w = 50, j = "RIGHT" },
	{ key = "myRate", text = "My rate", x = 958, w = 50, j = "RIGHT" },
	-- (0.84.0, Jon) what has sold, apart from how often it had to be listed (Stats.lua, St.Record)
	{ key = "won", text = "Profit/loss", x = 1012, w = 78, j = "RIGHT" },
	{ key = "avgProfit", text = "Avg profit", x = 1094, w = 66, j = "RIGHT" },
	{ key = "sellThrough", text = "Sell-thru", x = 1163, w = 52, j = "RIGHT" },
	{ key = "perCraft", text = "Per craft", x = 1218, w = 66, j = "RIGHT" },
	{ key = "onAH", text = "On AH", x = 1288, w = 40, j = "RIGHT" },
}
W.SORT_TEXT = { name = "name", station = "crafting station", cost = "cost a craft", costBuy = "cost a craft, its reagents bought as they are",
	costMake = "cost a craft, the reagents you can make made from their own",
	saved = "the minutes of crafting one craft saves when its reagents are bought (Buy mats) instead of made (Craft mats): an estimate from your own craft times, or the cast's length for what you never made", profit = "profit a craft",
	margin = "profit margin", rate = "TradeSkillMaster's region sale rate", myRate = "your own sale rate",
	won = "the share of your sales made at a profit (last 30 days: units sold at a profit / at a loss, the ones not paid out yet too)", avgProfit = "what a unit you sold left on average, after the cut, its cost and lost deposits (last 30 days)",
	sellThrough = "units sold for each unit crafted, cancellations left out (last 30 days)", perCraft = "net profit for each unit crafted, after the cut, the cost and every lost deposit (last 30 days)", onAH = "how many of yours are up at the auction house" }

-- how many of yours are up at the auction house (Stock.lua: the last list of your auctions, with posts and sales since)
local function OnAH(id) return id and CB.Stock and CB.Stock.OnAH and CB.Stock.OnAH(id) or nil end

-- your own sale rate of an item (Stats.lua), or nil
local function MyRate(id) return CB.Stats and CB.Stats.MyRate and CB.Stats.MyRate(id) or nil end
W.MyRate = MyRate
-- your sales of an item at a profit and at a loss (Stats.lua), or nil
local function Record(id) return CB.Stats and CB.Stats.Record and CB.Stats.Record(id) or nil end

-------------------------------------------------------------------------------
-- Top: what is known, when prices were read, the materials cost
-------------------------------------------------------------------------------

do
	local info = UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", 12, -30)
	info:SetPoint("RIGHT", win, "RIGHT", -12, 0)
	info:SetJustifyH("LEFT")
	info:SetWordWrap(false)
	ui.info = info

	local read = CreateFrame("Button", "CraftingBuddyReadAt", win)
	read:SetPoint("TOPRIGHT", -48, -8)
	read:SetSize(380, 16)
	read.text = read:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	read.text:SetAllPoints(read)
	read.text:SetJustifyH("RIGHT")
	read.text:SetWordWrap(false)
	UI.Tip(read, function()
		local newest, oldest, live, total = P.ReadAt()
		local t = ("Prices come from Crafting Buddy's own reading of the auction house (Read prices, in the options), or Item Sniper's when it has a fresher one; an item without a reading in the last %d minutes falls back to TradeSkillMaster, then to an older reading, then to a vendor's price when that is lower.\n\n"):format(P.LIVE / 60)
		if newest then t = t .. ("Newest reading %s ago, oldest live one %s ago.\n"):format(CB.Ago(newest), CB.Ago(oldest)) end
		t = t .. ("%d of %d items your recipes name have a live reading."):format(live, total)
		if CB.Reader and CB.Reader.waiting and CB.Gate.open then t = t .. "\n\nThe reader is waiting: " .. (CB.Gate.REASON[CB.Reader.waiting] or CB.Reader.waiting) .. "." end
		return t .. "\n\n/cb read prices reads them now. Ctrl-click a recipe for its output's price history."
	end, "When the prices were read")
	ui.readAt = read

	local cost = CreateFrame("Button", "CraftingBuddyCostLine", win)
	cost:SetPoint("TOPLEFT", 12, -46)
	cost:SetPoint("RIGHT", win, "RIGHT", -12, 0)
	cost:SetHeight(16)
	cost.text = cost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cost.text:SetAllPoints(cost)
	cost.text:SetJustifyH("LEFT")
	cost.text:SetWordWrap(false)
	cost:SetScript("OnEnter", function(self)
		local c = P.Cost()
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText("Materials cost of the queue")
		if not c then
			GameTooltip:AddLine("Tick a recipe: it goes on the queue and its reagents are priced here.", 1, 1, 1, true)
		else
			GameTooltip:AddLine("Each reagent at today's price (source in grey); in brackets what you hold already (bags, bank, in the mail).", 0.8, 0.8, 0.8, true)
			GameTooltip:AddLine(" ")
			for _, r in ipairs(c.rows) do
				local name = CB.ItemLabel(r.id)
				if r.price then
					GameTooltip:AddDoubleLine(("%d x %s%s"):format(r.need, name, r.have > 0 and (" |cff888888(have %d)|r"):format(r.have) or ""),
						("%s  |cff888888%s, %s each|r"):format(Money(r.cost), P.SOURCE_TEXT[r.source] or r.source or "?", Money(r.price)), 1, 1, 1, 1, 1, 1)
				else
					GameTooltip:AddDoubleLine(("%d x %s"):format(r.need, name), "|cffff8800no price|r", 1, 1, 1, 1, 1, 1)
				end
			end
			local first = P.PlanText(P.plan)
			if first ~= "" then GameTooltip:AddLine("Make first: " .. first .. ".", 1, 0.82, 0, true) end
			GameTooltip:AddLine(" ")
			GameTooltip:AddDoubleLine("Everything queued", Money(c.total), 1, 0.82, 0, 1, 1, 1)
			GameTooltip:AddDoubleLine("Still to buy", Money(c.toBuy), 1, 0.82, 0, 1, 1, 1)
			if c.unpriced > 0 then GameTooltip:AddLine(("%d reagent(s) without a price are left out of these sums."):format(c.unpriced), 1, 0.53, 0, true) end
		end
		GameTooltip:Show()
	end)
	cost:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ui.cost = cost
end

-------------------------------------------------------------------------------
-- Controls: search, ticks, filters
-------------------------------------------------------------------------------

local function S() return CB.S() end
local function Changed() if W.Refresh then W.Refresh() end end

do
	local search = CreateFrame("EditBox", "CraftingBuddySearch", win, "InputBoxTemplate")
	search:SetSize(160, 20)
	search:SetPoint("TOPLEFT", 18, -68)
	search:SetAutoFocus(false)
	search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	search:SetScript("OnTextChanged", function(self) ui.filter = CB.Trim(self:GetText()):lower(); ui.offset = 0; Changed() end)
	UI.Tip(search, "Show only the recipes whose name, what they make or a reagent has this in it.")
	UI.Text(win, "GameFontDisableSmall", "TOPLEFT", 182, -72, "search")
	ui.search = search

	local none = UI.Button(win, "CraftingBuddyUntick", "Untick all", 80, function() R.UserClearQueue() end, "Untick every recipe: the queue is emptied. With Auto mode on, they are left out of it until ticked again.")
	none:SetPoint("TOPLEFT", 226, -68)

	local opt = UI.Check(win, "CraftingBuddyOptional", "Count optional reagents", function(on) CB.Options.Set("optional", on) end,
		"Count optional reagents: the game's optional reagent slots count towards the cost and the shopping order too. Unticked, only what a recipe needs.")
	opt:SetPoint("TOPLEFT", 316, -67)
	ui.optional = opt
	-- (0.46.0, Jon) which reagents to buy: the ones you can craft made when cheaper (the default), always bought as
	-- they are (the bolts), or always made from their own (the cloth). The settings hold the same two boxes.
	local mk = UI.Button(win, "CraftingBuddyMakeSub", "", 170, function() W.CycleParts() end, function()
		return "Reagents your own recipes make (a bolt from cloth). A click switches: crafted when cheaper (both prices known), always bought as they are (buy the bolts), always crafted (buy the cloth). The Buy mats and Craft mats columns show a craft's cost both ways."
	end)
	mk:SetPoint("TOPLEFT", 470, -64)
	ui.makeSub = mk
	local flat = UI.Check(win, "CraftingBuddyFlat", "All professions in one list", function(on) S().flat = on; ui.offset = 0; Changed() end,
		"One list over every profession, so that the sort compares recipes of different professions. Unticked: a heading per profession.")
	flat:SetPoint("TOPLEFT", 650, -67)
	ui.flat = flat
	-- (0.91.0, Jon) buy the reagents you can make when that is close in price (P.Near); the settings hold the same two
	local near = UI.Check(win, "CraftingBuddyBuyNear", "Buy mats if within", function(on) CB.Options.Set("buyNear", on) end, function()
		return ("Buy mats if within this %% of Craft mats: when buying a recipe's reagents as they are (the bolts) costs at most this much more than crafting them (the cloth), they are bought and the crafting time is saved (the Min saved column). Checked per recipe at today's prices; white in the two columns is what it will do. Materials you already hold are still used.%s"):format(
			W.PartsMode() == "cheaper" and "" or "\n\n|cffff8800Does nothing now: it works with the button at the left on Reagents: craft if cheaper.|r")
	end)
	near:SetPoint("TOPLEFT", 850, -67)
	ui.buyNear = near
	local pct = UI.Edit(win, "CraftingBuddyBuyNearPct", 34, function(t)
		local v = tonumber((t:gsub("%%", "")))
		if not v or v < 0 or v > 1000 then Print("'%s' is not a percentage (10, say).", t) else CB.Options.Set("buyNearPct", v) end
	end, function() return tostring(S().buyNearPct) end, "How many % more buying the reagents may cost than crafting them. 10: Craft mats at 10g, bought up to 11g. Enter keeps it.")
	pct:SetPoint("LEFT", near.label, "RIGHT", 10, 0)
	ui.buyNearPct = pct
	local of = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	of:SetPoint("LEFT", pct, "RIGHT", 4, 0)
	of:SetText("% of Craft mats")
	ui.buyNearOf = of

	-- the filter row
	local function MoneyFilter(key, name, x, w, label, tip)
		local e = UI.Edit(win, name, w, function(t)
			if t == "" then S()[key] = nil
			else
				local v = CB.ParseMoney(t)
				if not v then Print("'%s' is not an amount of money (5g, 2g50s, 50s, or a number of gold).", t) else S()[key] = v end
			end
			ui.offset = 0; Changed()
		end, function() return S()[key] and CB.PlainMoney(S()[key]) or "" end, tip)
		e:SetPoint("TOPLEFT", x, -92)
		UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", x - 62, -96, label)
		return e
	end
	local rate = UI.Edit(win, "CraftingBuddyMinRate", 40, function(t)
		local v = tonumber(t)
		S().minRate = (v and v > 0) and v or nil
		ui.offset = 0; Changed()
	end, function() return S().minRate and ("%.2f"):format(S().minRate) or "" end,
		"Min rate: only recipes whose output sells at least this fast (0.65, say), by the rate the button at its left names: TradeSkillMaster's region sale rate or your own. A recipe with no rate is left out while it is set. Enter sets it; empty and Enter turns it off.")
	rate:SetPoint("TOPLEFT", 70, -92)
	ui.minRate = rate
	-- (0.62.0, Jon: "let me filter by min rate on TSM or my own rate") the button names the rate and switches it
	local rb = UI.Button(win, "CraftingBuddyMinRateSource", "TSM rate", 60, function()
		S().minRateMine = not S().minRateMine or nil
		ui.offset = 0; Changed()
	end, "Which sale rate Min rate checks: TSM rate (TradeSkillMaster's region sale rate) or My rate (your own, from your sales and posts). Click to switch.")
	rb:SetHeight(18)
	rb:SetPoint("TOPLEFT", 8, -93)
	ui.minRateSource = rb
	ui.minProfit = MoneyFilter("minProfit", "CraftingBuddyMinProfit", 186, 56, "Min profit",
		"Min profit: only recipes that earn at least this a craft (5g, 2g50s, 50s; 0 for every recipe that does not lose). A recipe whose profit is unknown is left out while it is set.")
	-- (0.23.0, Jon) the stock value limit (Stock.lua): also in the settings
	local mv = UI.Edit(win, "CraftingBuddyMaxStockValue", 64, function(t)
		if t == "" then S().stockMaxValue = nil
		else
			local v = CB.ParseMoney(t)
			if not v then Print("'%s' is not an amount of money (50g, 2g50s, or a number of gold).", t) else S().stockMaxValue = v end
		end
		if CB.Stock then CB.Stock.Run() end
		CB.Fire("CB_OPTIONS")
	end, function() return S().stockMaxValue and CB.PlainMoney(S().stockMaxValue) or "" end,
		"Max stock value: while the crafted goods you hold (bags, bank, mail, up for sale) are worth this much or more at today's prices, nothing new is queued to restock: sell some first. 50g, say. Empty and Enter: no limit.")
	mv:SetPoint("TOPRIGHT", -20, -67)
	UI.Text(win, "GameFontHighlightSmall", "TOPRIGHT", -90, -71, "Max stock value")
	ui.maxStock = mv
	ui.maxCost = MoneyFilter("maxCost", "CraftingBuddyMaxCost", 312, 56, "Max cost",
		"Max cost: only recipes whose reagents cost at most this a craft. A recipe whose cost is unknown is left out while it is set.")

	local st = UI.Button(win, "CraftingBuddyStation", "Station: any", 120, function(_, button)
		W.CycleStation(button == "RightButton")
	end)
	st:SetPoint("TOPLEFT", 380, -91)
	if st.RegisterForClicks then st:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
	UI.Tip(st, "Crafting station: show only the recipes made at one station (anvil, forge, ...), or with none. A click picks the next, a right-click goes back to any. The station comes from the game when it says, else from a guess by profession and name (grey in the list).")
	ui.station = st

	local can = UI.Check(win, "CraftingBuddyCanMake", "Can make now", function(on) S().canMake = on; ui.offset = 0; Changed() end,
		"Only recipes you can make at least once from what is in your bags now.")
	can:SetPoint("TOPLEFT", 508, -91)
	ui.canMake = can
	local up = UI.Check(win, "CraftingBuddySkillUp", "Skill-ups only", function(on) S().skillUp = on; ui.offset = 0; Changed() end,
		"Only recipes that can still raise your skill (orange, yellow or green), as read when the profession window was last open.")
	up:SetPoint("TOPLEFT", 612, -91)
	ui.skillUp = up
	local sh = UI.Check(win, "CraftingBuddyShowHidden", "Show hidden", function(on) ui.showHidden = on; Changed() end,
		"List the recipes you hid with a right-click, in grey, so you can bring one back (right-click it again).")
	sh:SetPoint("TOPLEFT", 712, -91)
	ui.showHiddenCheck = sh
	local own = UI.Check(win, "CraftingBuddyHoldOutput", "I hold the output", function(on) S().holdOut = on; ui.offset = 0; Changed() end,
		"Only recipes whose output you hold some of (bags and bank).")
	own:SetPoint("TOPLEFT", 820, -91)
	ui.holdOut = own
	-- (0.74.0, Jon: "a tickbox that shows all recipes ... even those that are negative profit")
	local all = UI.Check(win, "CraftingBuddyShowAll", "Show all", function(on) S().showAll = on; ui.offset = 0; Changed() end,
		"Every recipe you know, the ones that lose money too: the filters in this row (Min rate, Min profit, Max cost, station and the tick boxes) are set aside while it is ticked and come back when you untick it. The search still works. Recipes you hid stay hidden (Show hidden), and what binds when picked up is left out: it cannot be sold. Auto mode still goes by the filters.")
	all:SetPoint("TOPLEFT", 950, -91)
	ui.showAll = all

	-- the headings: a click sorts by the column, a second click turns the order round
	ui.heads = {}
	for _, col in ipairs(W.COLS) do
		local b = CreateFrame("Button", "CraftingBuddyHead_" .. col.key, win)
		b:SetPoint("TOPLEFT", 12 + col.x, ROWS_Y + 14)
		b:SetSize(col.w, 14)
		b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		b.text:SetAllPoints(b)
		b.text:SetJustifyH(col.j or "LEFT")
		b.col = col
		if not col.nosort then
			b:SetScript("OnClick", function() W.SetSort(col.key) end)
			UI.Tip(b, function()
				return ("Sort by %s. A second click turns the order round."):format(W.SORT_TEXT[col.key] or col.key)
			end)
		end
		ui.heads[#ui.heads + 1] = b
	end
	local byKey = {}
	for _, b in ipairs(ui.heads) do byKey[b.col.key] = b end
	ui.columns = Columns.New({ id = "recipes", name = "Recipes", win = win, y = ROWS_Y + 13, cols = W.COLS })
	ui.columns:Head(byKey)
end

-- (0.46.0) the reagents mode: "cheaper", "buy" or "make", from the two settings
function W.PartsMode()
	local s = S()
	if not s.makeSub then return "buy" end
	return s.makeAlways and "make" or "cheaper"
end
function W.PartsText()
	local m = W.PartsMode()
	return m == "buy" and "Reagents: buy them" or m == "make" and "Reagents: craft them" or "Reagents: craft if cheaper"
end
function W.CycleParts()
	local m = W.PartsMode()
	if m == "cheaper" then CB.Options.Set("makeSub", false); CB.Options.Set("makeAlways", false)
	elseif m == "buy" then CB.Options.Set("makeSub", true); CB.Options.Set("makeAlways", true)
	else CB.Options.Set("makeSub", true); CB.Options.Set("makeAlways", false) end
	if ui.makeSub then ui.makeSub:SetText(W.PartsText()) end
	Print("reagents you can craft: %s.", W.PartsMode() == "buy" and "bought as they are" or W.PartsMode() == "make" and "always crafted from their own reagents" or "crafted when that is cheaper")
end

-- the stations known among this character's recipes, sorted; "none" for those that need none
function W.Stations()
	local set, out = {}, {}
	R.Each(function(_, rec) set[rec.station or "none"] = true end)
	for k in pairs(set) do if k ~= "none" then out[#out + 1] = k end end
	table.sort(out)
	if set.none then out[#out + 1] = "none" end
	return out
end
function W.CycleStation(reset)
	local list = W.Stations()
	local cur = S().station
	if reset or #list == 0 then S().station = nil
	else
		local nextOne = list[1]
		for i, k in ipairs(list) do if k == cur then nextOne = list[i + 1] end end
		S().station = nextOne -- (after the last: any again)
	end
	ui.offset = 0
	Changed()
end

function W.SetSort(key)
	local s = S()
	if s.sort == key then s.sortDesc = not s.sortDesc
	else
		s.sort = key
		s.sortDesc = (key ~= "name" and key ~= "station") -- numbers: highest first to start with
	end
	Changed()
end

-------------------------------------------------------------------------------
-- The rows
-------------------------------------------------------------------------------

local function ReagentText(rec, long)
	local parts = {}
	for _, r in ipairs(rec.reagents or {}) do
		local t = ("%d %s"):format(r.n, CB.ItemLabel(r.id))
		if r.alts and long then
			local ors = {}
			for _, a in ipairs(r.alts) do ors[#ors + 1] = CB.ItemLabel(a) end
			t = t .. " (or " .. table.concat(ors, ", or ") .. ")"
		elseif r.alts then
			t = t .. " (or other)"
		end
		if r.opt then t = "|cff888888" .. t .. " (optional)|r" end
		parts[#parts + 1] = t
	end
	return table.concat(parts, ", ")
end
W.ReagentText = ReagentText

local function Cell(row, col)
	local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	fs:SetPoint("LEFT", col.x, 0)
	fs:SetWidth(col.w)
	fs:SetJustifyH(col.j or "LEFT")
	fs:SetWordWrap(false)
	return fs
end

local function Row(i)
	if ui.rows[i] then return ui.rows[i] end
	local row = CreateFrame("Button", "CraftingBuddyRow" .. i, win)
	row:SetSize(CW - 24, ROW_H)
	row:SetPoint("TOPLEFT", 12, ROWS_Y - (i - 1) * ROW_H)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.check:SetSize(20, 20)
	row.check:SetPoint("LEFT", 2, 0)
	row.check:SetScript("OnClick", function(self)
		local d = self:GetParent().data
		if d and d.recipeID then R.UserPick(d.recipeID) end
	end)
	row.skill = row:CreateTexture(nil, "ARTWORK")
	row.skill:SetSize(14, 14)
	row.skill:SetPoint("LEFT", 25, 0)
	row.fold = row:CreateTexture(nil, "ARTWORK")
	row.fold:SetSize(14, 14)
	row.fold:SetPoint("LEFT", 5, 0)
	local cells = {}
	for _, col in ipairs(W.COLS) do if col.key ~= "crafts" then cells[col.key] = Cell(row, col) end end
	row.cells = cells
	row.crafts = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
	row.crafts:SetSize(30, 16)
	row.crafts:SetPoint("LEFT", 256, 0)
	row.crafts:SetAutoFocus(false)
	if row.crafts.SetNumeric then row.crafts:SetNumeric(true) end
	if row.crafts.SetMaxLetters then row.crafts:SetMaxLetters(4) end
	if row.crafts.SetJustifyH then row.crafts:SetJustifyH("CENTER") end
	row.crafts:SetScript("OnEnterPressed", function(self)
		local d = self:GetParent().data
		if d and d.recipeID then R.SetCrafts(d.recipeID, self:GetText()) end
		self:ClearFocus()
	end)
	row.crafts:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	row.crafts:SetScript("OnEditFocusLost", function(self)
		local d = self:GetParent().data
		if d and d.recipeID then local n, own = R.Crafts(d.recipeID); self:SetText(own and tostring(n) or "") end
	end)
	UI.Tip(row.crafts, function(self)
		local d = self:GetParent().data
		if not (d and d.recipeID) then return nil end
		local n, own = R.Crafts(d.recipeID)
		local q = R.Queued(d.recipeID)
		if S().autoOn and not q then
			return ("Auto mode keeps %d of %s%s. Type a number and press Enter to keep that many of this one; empty and Enter: Auto keeps again (%d).")
				:format(own and n or math.max(1, math.floor(tonumber(S().autoStock) or 3)), d.rec.name or "this recipe", own and " (its own number)" or " (Auto keeps)", math.max(1, math.floor(tonumber(S().autoStock) or 3)))
		end
		return ("How many times to make %s: %d%s%s. Type a number and press Enter (it ticks the recipe); empty and Enter: Crafts of each again (%d).")
			:format(d.rec.name or "this recipe", n, own and " (its own number)" or " (Crafts of each)", q and ((", %d made so far"):format(q.made or 0)) or "", S().makeEach)
	end)
	if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
	row:SetScript("OnClick", function(self, button)
		local d = self.data
		if d and d.recipeID and button == "RightButton" then
			local on = R.Hide(d.recipeID)
			Print("%s is %s.", d.rec.name or "?", on and "hidden (Show hidden lists it; right-click it there to bring it back)" or "back on the list")
		elseif d and d.recipeID and IsControlKeyDown and IsControlKeyDown() and CB.History and d.rec.out then
			CB.History.Show(d.rec.out)
		elseif d and d.recipeID then R.UserPick(d.recipeID)
		elseif d and d.head then
			if IsShiftKeyDown and IsShiftKeyDown() then W.CollapseAll(not d.collapsed) else W.Collapse(d.head) end
		end
	end)
	row:SetScript("OnEnter", function(self) W.RowTooltip(self) end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ui.columns:Row(setmetatable({ crafts = row.crafts }, { __index = cells }))
	ui.rows[i] = row
	return row
end

function W.RowTooltip(self)
	local d = self.data
	if d and d.head then
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(d.head)
		GameTooltip:AddLine(("%d recipe(s) shown, %d ticked."):format(d.n, d.ticked), 1, 1, 1, true)
		GameTooltip:AddLine(d.collapsed and "A click opens it; shift-click opens every profession." or "A click folds it away; shift-click folds every profession.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
		return
	end
	if not (d and d.rec) then return end
	local rec = d.rec
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	local link = rec.out and select(2, CB.ItemName(rec.out))
	if link and link:find("|H", 1, true) then GameTooltip:SetHyperlink(link) else GameTooltip:SetText(rec.name or "?") end
	if CB.S().autoOn and R.AutoOff(d.recipeID) then GameTooltip:AddLine("Left out of Auto mode: you unticked it. Tick it to bring it back.", 1, 0.82, 0, true) end
	if d.outside then GameTooltip:AddLine("Ticked, but outside your filters (Min profit, Min rate, Max cost, ...): it stays listed because it is on the queue. Untick it to drop it.", 1, 0.55, 0.1, true) end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(("%s (%s). Makes %d."):format(rec.name or "?", d.prof, rec.make or 1), 1, 1, 1, true)
	GameTooltip:AddLine("Reagents per craft: " .. (ReagentText(rec, true) ~= "" and ReagentText(rec, true) or "none"), 0.9, 0.9, 0.9, true)
	if rec.station then
		GameTooltip:AddLine(("Crafting station: %s%s."):format(rec.station, rec.stationSrc == "table" and " (a guess by profession and name: the game did not say)" or ""), 0.8, 0.8, 0.8, true)
	end
	local makers = d.makers or R.Makers()
	local p = d.p or P.Profit(rec, makers)
	if CB.S().makeSub then
		for _, g in ipairs(rec.reagents or {}) do
			local m = makers[g.id]
			if m and m.recipeID ~= d.recipeID then
				local cost, how = P.UnitCost(g.id, 2, makers)
				local buy = P.UnitPrice(g.id)
				if how == "make" and p and p.near then
					GameTooltip:AddLine(("%s: bought (%s); making it with %s would cost %s a unit."):format(CB.ItemLabel(g.id), Money(buy), m.rec.name or "?", Money(cost)), 0.6, 0.9, 0.6, true)
				elseif how == "make" then
					GameTooltip:AddLine(("%s: cheaper made with %s (%s a unit) than bought (%s)."):format(CB.ItemLabel(g.id), m.rec.name or "?", Money(cost), buy and Money(buy) or "no price"), 0.6, 0.9, 0.6, true)
				elseif buy then
					local mc = P.MakeCost(m.rec, 2, makers)
					if mc then GameTooltip:AddLine(("%s: bought (%s); making it with %s would cost %s a unit."):format(CB.ItemLabel(g.id), Money(buy), m.rec.name or "?", Money(mc)), 0.7, 0.7, 0.7, true) end
				end
			end
		end
	end
	local saved = P.SavedSecs(rec, makers)
	if p and p.near then
		GameTooltip:AddLine(("Its reagents are bought: %.1f%% more than crafting them, within your %s%%."):format(p.over * 100, tostring(CB.S().buyNearPct)), 0.6, 0.9, 0.6, true)
	end
	if saved then
		local n = R.Crafts(d.recipeID)
		GameTooltip:AddLine(("Buying the reagents you can make saves about %s of crafting a craft%s."):format(CB.Crafter.Duration(saved), n > 1 and (", %s for %d"):format(CB.Crafter.Duration(saved * n), n) or ""), 0.8, 0.8, 0.8, true)
	end
	if p then
		if p.value then
			GameTooltip:AddLine(("Profit a craft: %s. It makes %d at %s each (%s), %s after the %d%% cut, minus reagents and posting at %s%s."):format(
				P.ProfitText(p), rec.make or 1, Money(p.outPrice), P.SOURCE_TEXT[p.outSource] or p.outSource or "?", Money(p.value),
				CB.House.Cut(), p.cost and Money(p.cost) or ("? (%d reagent(s) without a price)"):format(p.unpriced),
				(p.listing or 0) > 0 and (" (posting: " .. Money(p.listing) .. ", the deposits lost on listings that do not sell)") or ""), 0.8, 0.8, 0.8, true)
		else
			GameTooltip:AddLine("Profit a craft: what it makes has no price yet.", 0.8, 0.8, 0.8, true)
		end
	end
	local rate, mine = P.SaleRate(rec.out), rec.out and CB.Stats and CB.Stats.BothRates and CB.Stats.BothRates(rec.out)
	GameTooltip:AddLine(("Sale rate: TSM %s; yours %s."):format(rate and ("%.2f"):format(rate) or "none", mine or "none yet"), 0.8, 0.8, 0.8, true)
	local sold = Record(rec.out)
	local words = sold and CB.Stats.RecordWords(sold)
	if words then GameTooltip:AddLine("Last 30 days: " .. words, 0.8, 0.8, 0.8, true) end
	local best = CB.History and rec.out and CB.History.BestText(rec.out)
	if best then GameTooltip:AddLine("Price history: " .. best, 0.8, 0.8, 0.8, true) end
	local diff = R.Difficulty(rec)
	if diff then
		GameTooltip:AddLine(("Skill-up: |cff%s%s|r%s. As read when the profession window was last open."):format(diff.hex, diff.text,
			(rec.ups or 0) > 1 and (" (%d skill points per craft)"):format(rec.ups) or ""), 0.8, 0.8, 0.8, true)
	end
	local can, limit, short = R.Craftable(rec)
	if can then
		GameTooltip:AddLine(can > 0 and ("From your bags you can make it %d time(s); then %s runs out (%d more for another)."):format(can, CB.ItemLabel(limit), short)
			or ("You cannot make it from your bags: %d more %s needed."):format(short, CB.ItemLabel(limit)), 0.8, 0.8, 0.8, true)
	end
	if rec.out then
		local own = P.Have(rec.out)
		if own > 0 then GameTooltip:AddLine(("You hold %d of what it makes."):format(own), 0.8, 0.8, 0.8, true) end
		if CB.Ledger then
			local c = CB.Ledger.GetCost(rec.out)
			if c then GameTooltip:AddLine(("Cost of those in hand (first in, first out): %s each."):format(Money(c)), 0.8, 0.8, 0.8, true) end
		end
	end
	local q = R.Queued(d.recipeID)
	if q then GameTooltip:AddLine(("Queued: %d of %d made."):format(q.made or 0, (R.Crafts(d.recipeID))), 0.4, 0.8, 1, true) end
	GameTooltip:AddLine(d.hidden and "Hidden. A right-click brings it back." or "A click ticks it (on the queue); a right-click hides it; ctrl-click: its price history.", 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end

-------------------------------------------------------------------------------
-- Building the list
-------------------------------------------------------------------------------

function W.Collapse(pname, on)
	local c = CB.db.collapsed
	if on == nil then on = not c[pname] end
	c[pname] = on and true or nil
	Changed()
end
function W.CollapseAll(on)
	for pname in pairs(CB.Char().profs) do CB.db.collapsed[pname] = on and true or nil end
	Changed()
end

-- the figure a recipe is sorted on (nil: has none, sorted last)
local function SortValue(d, key)
	if key == "name" then return (d.rec.name or ""):lower() end
	if key == "station" then return d.rec.station and d.rec.station:lower() or nil end
	if key == "cost" then return d.p and d.p.cost end
	if key == "costBuy" or key == "costMake" then
		local b, m = P.CostWays(d.rec, d.makers)
		return key == "costBuy" and b or m
	end
	if key == "saved" then return (P.SavedSecs(d.rec, d.makers)) end
	if key == "profit" then return d.p and d.p.profit end
	if key == "margin" then return d.p and d.p.margin end
	if key == "rate" then return P.SaleRate(d.rec.out) end
	if key == "myRate" then return MyRate(d.rec.out) end
	if key == "won" or key == "avgProfit" or key == "sellThrough" or key == "perCraft" then
		local r = Record(d.rec.out)
		if not r then return nil end
		return r[key == "won" and "wonPct" or key]
	end
	if key == "onAH" then return OnAH(d.rec.out) end
end

local function Sorter(key, desc)
	return function(a, b)
		if a.hidden ~= b.hidden then return b.hidden end
		local x, y = a.sv, b.sv
		if x ~= y then
			if x == nil then return false end
			if y == nil then return true end
			if desc then return x > y end
			return x < y
		end
		return (a.rec.name or "") < (b.rec.name or "")
	end
end

-- does a recipe pass the filters? A ticked recipe always does.
-- does a recipe pass the filters? A ticked recipe is always listed, so the queue stays in sight, but when it would
-- not pass it is marked (d.outside): seen in game, a ticked recipe losing money looked as if Min profit was ignored
function W.Passes(d)
	if d.picked then
		d.outside = not W.Filters(d)
		return true
	end
	return W.Filters(d)
end
W.inList = {}
W.BAND_PCT, W.BAND_MIN = 15, 500
function W.Band(minProfit) return math.max(W.BAND_MIN, math.floor((minProfit or 0) * W.BAND_PCT / 100)) end
function W.Filters(d)
	local s = S()
	local rec = d.rec
	if rec.out and CB.BoP(rec.out) then return false end -- (0.40.0, Jon: never a bind-on-pickup item)
	if s.station then
		if s.station == "none" then if rec.station then return false end
		elseif rec.station ~= s.station then return false end
	end
	if s.skillUp and not (rec.diff and rec.diff < 3) then return false end
	if s.canMake and not ((R.Craftable(rec) or 0) > 0) then return false end
	if s.holdOut and not (rec.out and P.Have(rec.out) > 0) then return false end
	if s.minRate and ((s.minRateMine and MyRate(rec.out) or (not s.minRateMine and P.SaleRate(rec.out))) or -1) < s.minRate then return false end
	if s.minProfit then
		-- (0.58.0, Jon) a recipe on the list stays on it until its profit is clearly under Min profit (W.Band),
		-- so one price reading a little either side does not take it off and put it back
		local profit = d.p and d.p.profit
		local id = d.recipeID
		if profit and profit >= s.minProfit then
			if id then W.inList[id] = true end
		elseif profit and id and W.inList[id] and profit >= s.minProfit - W.Band(s.minProfit) then
			-- (still in: inside the band)
		else
			if id then W.inList[id] = nil end
			return false
		end
	end
	if s.maxCost and not (d.p and d.p.cost and d.p.cost <= s.maxCost) then return false end
	return true
end
-- is a recipe in the window's list? The filters' answer, or with Show all every recipe that can be sold. Kept apart
-- from W.Passes, which Auto mode (Stock.lua) asks: showing a losing recipe must never queue it.
function W.Listed(d)
	if not S().showAll then return W.Passes(d) end
	return d.picked or not (d.rec.out and CB.BoP(d.rec.out))
end
function W.Filtering()
	local s = S()
	if s.showAll then return ui.filter ~= "" end
	return (s.station or s.skillUp or s.canMake or s.holdOut or s.minRate or s.minProfit or s.maxCost or ui.filter ~= "") and true or false
end

function W.Build()
	local ch = CB.Char()
	local s = S()
	local makers = R.Makers()
	local out, flat = {}, {}
	local names = {}
	for pname in pairs(ch.profs) do names[#names + 1] = pname end
	table.sort(names)
	local key, desc = s.sort or "name", s.sortDesc and true or false
	if not W.SORT_TEXT[key] then key = "name" end
	for _, pname in ipairs(names) do
		local p = ch.profs[pname]
		local recs = {}
		for id, rec in pairs(p.recipes or {}) do
			local isHidden = ch.hidden[id] and true or false
			if not isHidden or ui.showHidden then
				local hay = ((rec.name or "") .. " " .. ((rec.out and CB.ItemName(rec.out)) or "") .. " " .. ReagentText(rec)):lower()
				if ui.filter == "" or hay:find(ui.filter, 1, true) then
					local d = { recipeID = id, rec = rec, prof = pname, picked = ch.queue[id] and true or false, hidden = isHidden, makers = makers }
					d.p = P.Profit(rec, makers)
					if W.Listed(d) then
						d.sv = SortValue(d, key)
						recs[#recs + 1] = d
						flat[#flat + 1] = d
					end
				end
			end
		end
		if not s.flat then
			table.sort(recs, Sorter(key, desc))
			if #recs > 0 then
				local ticked = 0
				for id in pairs(p.recipes or {}) do if ch.queue[id] then ticked = ticked + 1 end end
				local folded = CB.db.collapsed[pname] and true or false
				out[#out + 1] = { head = pname, n = #recs, skill = p.skill, max = p.max, collapsed = folded, ticked = ticked }
				if not folded then for _, d in ipairs(recs) do out[#out + 1] = d end end
			end
		end
	end
	if s.flat then
		table.sort(flat, Sorter(key, desc))
		out = flat
	end
	return out
end

local function DrawRecipe(row, d)
	row.fold:Hide()
	row.check:Show()
	row.check:SetChecked(d.picked)
	row.crafts:Show()
	if not row.crafts:HasFocus() then
		local n, own = R.Crafts(d.recipeID)
		row.crafts:SetText(own and tostring(n) or "")
	end
	local rec = d.rec
	local outName = rec.out and CB.ItemName(rec.out)
	local diff = R.Difficulty(rec)
	local can = R.Craftable(rec)
	local name = rec.name or "?"
	if can and can > 0 then name = name .. (" [%d]"):format(can) end
	if d.outside then name = "|cffff8800" .. name .. "|r"
	elseif d.hidden then name = "|cff888888" .. name .. " (hidden)|r"
	elseif diff then name = "|cff" .. diff.hex .. name .. "|r" end
	if diff and diff.atlas then
		local ok = row.skill.SetAtlas and pcall(row.skill.SetAtlas, row.skill, diff.atlas, true)
		if not ok and row.skill.SetColorTexture then
			row.skill:SetColorTexture(tonumber(diff.hex:sub(1, 2), 16) / 255, tonumber(diff.hex:sub(3, 4), 16) / 255, tonumber(diff.hex:sub(5, 6), 16) / 255, 1)
		end
		row.skill:Show()
	else
		row.skill:Hide()
	end
	local c = row.cells
	c.name:SetText((d.outside and "|cffff8800! |r" or "") .. name .. ((outName and outName ~= rec.name) and (" |cff888888(" .. outName .. ")|r") or "") .. ((rec.make or 1) > 1 and (" |cff888888x" .. rec.make .. "|r") or ""))
	c.reagents:SetText(ReagentText(rec))
	c.station:SetText(rec.station and (rec.stationSrc == "table" and ("|cff999999" .. rec.station .. "|r") or rec.station) or "")
	local p = d.p
	c.cost:SetText(p and p.cost and Money(p.cost) or "|cff888888?|r")
	-- (0.46.0, Jon) the cost both ways: reagents bought as they are (bolts), or the ones you can make made (cloth);
	-- the cheaper of the two is white, the dearer grey; (0.91.0) the bought one is white when it is bought for being close
	local cb, cm, can = P.CostWays(rec, d.makers)
	local function tone(v, other) if not v then return "|cff888888?|r" end; return ((other and v > other) and "|cff888888" or "|cffffffff") .. Money(v) .. "|r" end
	local near = p and p.near
	c.costBuy:SetText(tone(cb, not near and cm or nil))
	c.costMake:SetText(can and tone(cm, near and 0 or cb) or "|cff888888-|r")
	local saved, parts = P.SavedSecs(rec, d.makers)
	c.saved:SetText(saved and (near and "|cff00ff00%.1f|r" or "%.1f"):format(saved / 60) or parts and "|cff888888?|r" or "|cff888888-|r")
	c.profit:SetText(P.ProfitText(p))
	c.margin:SetText(p and p.margin and (("%s%d%%|r"):format(p.margin >= 0 and "|cff00ff00" or "|cffff4040", math.floor(p.margin * 100 + 0.5))) or "|cff888888-|r")
	local rate, mine = P.SaleRate(rec.out), MyRate(rec.out)
	c.rate:SetText(rate and ("%.2f"):format(rate) or "|cff888888-|r")
	c.myRate:SetText(mine and ("%.2f"):format(mine) or "|cff888888-|r")
	local sold = Record(rec.out)
	c.won:SetText(CB.Stats and CB.Stats.RecordText(sold) or "")
	c.avgProfit:SetText(CB.Stats and CB.Stats.Signed(sold and sold.avgProfit) or "")
	c.sellThrough:SetText(CB.Stats and CB.Stats.PctText(sold and sold.sellThrough) or "")
	c.perCraft:SetText(CB.Stats and CB.Stats.Signed(sold and sold.perCraft) or "")
	local up = OnAH(rec.out)
	c.onAH:SetText(up and up > 0 and tostring(up) or "|cff888888-|r")
end

local function DrawHead(row, d)
	row.check:Hide()
	row.crafts:Hide()
	row.skill:Hide()
	for k, fs in pairs(row.cells) do if k ~= "name" and k ~= "reagents" then fs:SetText("") end end
	row.fold:SetTexture(d.collapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
	row.fold:Show()
	row.cells.name:SetText(("|cffffd100%s|r  |cff888888%s/%s, %d%s|r"):format(d.head, tostring(d.skill or "?"), tostring(d.max or "?"), d.n, W.Filtering() and " shown" or ""))
	row.cells.reagents:SetText(d.ticked > 0 and ("|cff888888%d ticked%s|r"):format(d.ticked, d.collapsed and " (folded away)" or "") or (d.collapsed and "|cff888888folded away: click to open|r" or ""))
end

-------------------------------------------------------------------------------
-- The bottom: what is queued, Crafts of each, the other windows
-------------------------------------------------------------------------------

local summary = UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", 12, ROWS_Y - ROWS * ROW_H - 4)
summary:SetPoint("RIGHT", win, "RIGHT", -12, 0)
summary:SetJustifyH("LEFT")
summary:SetWordWrap(false)
ui.summary = summary

do
	local each = UI.Edit(win, "CraftingBuddyEach", 40, function(t)
		local n = math.floor(tonumber(t) or 0)
		if n < 1 then Print("Crafts of each: a whole number, 1 or more.") else S().makeEach = n end
		Changed()
	end, function() return tostring(S().makeEach) end,
		"Crafts of each: how many times a ticked recipe is to be made, unless it has a number of its own in its Crafts box. Enter keeps it.")
	if each.SetNumeric then each:SetNumeric(true) end
	each:SetPoint("BOTTOMLEFT", 100, 12)
	UI.Text(win, "GameFontHighlightSmall", "BOTTOMLEFT", 18, 16, "Crafts of each")
	ui.each = each
	-- (0.47.0, Jon) Auto mode's default stock count, on the window; a recipe's own Crafts number wins over it
	local auto = UI.Edit(win, "CraftingBuddyAutoKeeps", 40, function(t)
		local n = math.floor(tonumber(t) or 0)
		if n < 1 then Print("Auto keeps: a whole number, 1 or more.") else CB.Options.Set("autoStock", n) end
		Changed()
	end, function() return tostring(S().autoStock or 3) end,
		"Auto keeps: how many of each recipe Auto mode stocks, unless the recipe has a number of its own in its Crafts box. Enter keeps it.")
	if auto.SetNumeric then auto:SetNumeric(true) end
	auto:SetPoint("BOTTOMLEFT", 230, 12)
	UI.Text(win, "GameFontHighlightSmall", "BOTTOMLEFT", 160, 16, "Auto keeps")
	ui.autoKeeps = auto
	-- (0.52.0, Jon: "can we put it as a tickbox in the main window?") the Auto mode switch, beside its count
	local on = UI.Check(win, "CraftingBuddyAutoMode", "Auto mode", function(v) CB.Options.Set("autoOn", v and true or false); Changed() end,
		"Auto mode: every recipe that passes this window's filters as they are now (Show all does not count) gets the Auto keeps count as a stock target, and its crafts go on the queue by themselves while it pays. Same as the setting in the cog's Stock section. Nothing new is queued while Pause new crafts (Shopping window) is ticked; a recipe you tick by hand then still queues up to Auto keeps.")
	on:SetPoint("BOTTOMLEFT", 280, 12)
	ui.autoMode = on
end

-- other files add their buttons at the bottom right (Shopping, Crafting, Stats, ...), right to left in the order added
ui.bottom = {}
function W.AddButton(name, text, width, onClick, tip)
	local b = UI.Button(win, name, text, width, onClick, tip)
	local prev = ui.bottom[#ui.bottom]
	if prev then b:SetPoint("RIGHT", prev, "LEFT", -6, 0) else b:SetPoint("BOTTOMRIGHT", -14, 10) end
	ui.bottom[#ui.bottom + 1] = b
	return b
end

-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------

function W.DrawCost()
	if not (CB.db and win:IsShown()) then return end
	local c = P.Cost()
	local t
	if not c then
		t = "|cffffd100Materials:|r tick a recipe to queue it; what its reagents cost now shows here."
	else
		local n = #c.rows
		t = ("|cffffd100Materials:|r %s for the queue (%d reagent%s)"):format(Money(c.total), n, n == 1 and "" or "s")
		if c.toBuy < c.total then
			t = t .. (c.toBuy > 0 and (", |cff00ff00%s still to buy|r (you hold the rest)"):format(Money(c.toBuy)) or ", |cff00ff00nothing to buy|r")
		else
			t = t .. ", all of it still to buy"
		end
		if c.unpriced > 0 then t = t .. (" |cffff8800(%d without a price)|r"):format(c.unpriced) end
		local first = P.PlanText(P.plan, 2)
		if first ~= "" then t = t .. "  |cffffd100Make first:|r " .. first end
	end
	ui.cost.text:SetText(t)
	local status = CB.Reader and CB.Reader.StatusText()
	ui.readAt.text:SetText(status or P.ReadAtText())
end

function W.Draw()
	if not (CB.db and win:IsShown()) then return end
	local s = S()
	local ch = CB.Char()
	ui.list = W.Build()
	local maxOffset = math.max(0, #ui.list - ROWS)
	if ui.offset > maxOffset then ui.offset = maxOffset end
	-- what is known, and the professions never opened on this character
	local parts, total = {}, 0
	local names = {}
	for pname in pairs(ch.profs) do names[#names + 1] = pname end
	table.sort(names)
	for _, pname in ipairs(names) do
		local p = ch.profs[pname]
		local n = 0
		for _ in pairs(p.recipes or {}) do n = n + 1 end
		total = total + n
		parts[#parts + 1] = ("%s %s/%s (%d)"):format(pname, tostring(p.skill or "?"), tostring(p.max or "?"), n)
	end
	local unread = R.Unread()
	local text = total > 0 and ("%s: %s."):format(CB.CharKey(), table.concat(parts, ", ")) or ("%s: no recipes read yet."):format(CB.CharKey())
	if #unread > 0 then text = text .. (" |cffff8800Open once to read: %s.|r"):format(table.concat(unread, ", ")) end
	ui.info:SetText(text)
	for i = 1, ROWS do
		local d = ui.list[ui.offset + i]
		local row = ui.rows[i] or (d and Row(i))
		if d then
			row.data = d
			if d.head then DrawHead(row, d) else DrawRecipe(row, d) end
			row:Show()
		elseif row then
			row.data = nil
			row:Hide()
		end
	end
	for _, b in ipairs(ui.heads) do
		local col = b.col
		local arrow = ""
		if s.sort == col.key then arrow = s.sortDesc and " v" or " ^" end
		b.text:SetText((s.sort == col.key and "|cffffffff" or "") .. col.text .. arrow .. (s.sort == col.key and "|r" or ""))
	end
	ui.optional:SetChecked(s.optional and true or false)
	ui.makeSub:SetText(W.PartsText())
	ui.flat:SetChecked(s.flat and true or false)
	ui.buyNear:SetChecked(s.buyNear and true or false)
	if not ui.buyNearPct:HasFocus() then ui.buyNearPct:SetText(tostring(s.buyNearPct)) end
	local tint = W.PartsMode() == "cheaper" and 1 or 0.5 -- (grey while the Reagents button makes it do nothing)
	ui.buyNear.label:SetTextColor(tint, tint, tint)
	ui.buyNearOf:SetTextColor(tint, tint, tint)
	ui.canMake:SetChecked(s.canMake and true or false)
	ui.skillUp:SetChecked(s.skillUp and true or false)
	ui.holdOut:SetChecked(s.holdOut and true or false)
	ui.showAll:SetChecked(s.showAll and true or false)
	ui.showHiddenCheck:SetChecked(ui.showHidden and true or false)
	local nHidden = R.HiddenCount()
	ui.showHiddenCheck.label:SetText(nHidden > 0 and ("Show hidden (%d)"):format(nHidden) or "Show hidden")
	ui.station:SetText("Station: " .. (s.station or "any"))
	ui.minRateSource:SetText(s.minRateMine and "My rate" or "TSM rate")
	if not ui.minRate:HasFocus() then ui.minRate:SetText(s.minRate and ("%.2f"):format(s.minRate) or "") end
	if not ui.minProfit:HasFocus() then ui.minProfit:SetText(s.minProfit and CB.PlainMoney(s.minProfit) or "") end
	if not ui.maxCost:HasFocus() then ui.maxCost:SetText(s.maxCost and CB.PlainMoney(s.maxCost) or "") end
	if not ui.maxStock:HasFocus() then ui.maxStock:SetText(s.stockMaxValue and CB.PlainMoney(s.stockMaxValue) or "") end
	if not ui.each:HasFocus() then ui.each:SetText(tostring(s.makeEach)) end
	if ui.autoMode then ui.autoMode:SetChecked(s.autoOn and true or false) end
	if ui.autoKeeps and not ui.autoKeeps:HasFocus() then ui.autoKeeps:SetText(tostring(s.autoStock or 3)) end
	local n, crafts = R.QueueCount()
	local shown = 0
	for _, d in ipairs(ui.list) do if d.recipeID then shown = shown + 1 end end
	summary:SetText(("%d recipe(s) shown. Queue: %d recipe(s), %d craft(s) to make.%s"):format(shown, n, crafts,
		n > 0 and " Shopping lists what to buy; Crafting makes them." or " Tick the recipes you want to make."))
	W.DrawCost()
end

W.Refresh = UI.Throttled(function() W.Draw() end, 0.15)
CB.On("CB_RECIPES", function() W.Refresh() end)
CB.On("CB_PRICES", function() W.Refresh() end)
CB.On("CB_ONAH", function() W.Refresh() end)
CB.On("CB_SALES", function() W.Refresh() end)
CB.On("BAG_UPDATE_DELAYED", function() W.Refresh() end)

CB.Every(5, function() if win:IsShown() then W.DrawCost() end end)

UI.OnShow(win, function() R.SyncProfs(); W.Draw() end)
win:SetScript("OnMouseWheel", function(_, delta)
	for _, row in pairs(ui.rows) do if row.crafts:HasFocus() then row.crafts:ClearFocus() end end
	ui.offset = math.max(0, math.min(math.max(0, #ui.list - ROWS), ui.offset - delta * 3))
	W.Draw()
end)

function W.Show() win:Show() end
function W.Hide() win:Hide() end
function W.Toggle() if win:IsShown() then win:Hide() else win:Show() end end
function W.IsShown() return win:IsShown() and true or false end

CB.Command("sort", function(rest)
	local a = CB.Trim(rest)
	if not W.SORT_TEXT[a] then Print("sort by: name, station, cost, profit, margin, rate, myRate, won, avgProfit, sellThrough, perCraft, onAH (now %s%s).", S().sort, S().sortDesc and ", highest first" or "") return end
	W.SetSort(a)
	Print("sorted by %s, %s first.", W.SORT_TEXT[a], S().sortDesc and "highest" or "lowest")
end, "sort name|station|cost|profit|margin|rate|myRate|won|avgProfit|sellThrough|perCraft|onAH - the list's order (again: turned round)")

-- (0.33.0, S16) Minimize all: its look follows windows opening and closing by themselves; /cb windows minimize | expand
CB.Every(1, function() if not CB.paused then UI.RefreshMinimizeAll() end end)
CB.Command("windows", function(rest)
	rest = (rest or ""):lower()
	if rest:find("^min") then UI.MinimizeAll(true)
	elseif rest:find("^exp") or rest:find("^max") or rest:find("^res") then UI.MinimizeAll(false)
	elseif rest:find("^clo") then CB.Print("%d window(s) closed.", UI.CloseAll()) -- (0.69.0, S29)
	else CB.Print("/cb windows minimize | expand | close: every open window folds to its title bar, comes back, or closes.") end
end, "windows minimize|expand|close - fold every open window to its title bar, bring them all back, or close them all")
