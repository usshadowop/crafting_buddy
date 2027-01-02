--[[
	Crafting Buddy  -  the sales and profit window (FOUNDATION.md Choice B, Jon 2026-12-17).

	One line per item over a time range (7 days, 30 days, 90 days, all): made, posted, sold, sold with the gold still
	in the mail (0.37.0: counted from the Auctions tab and the game's "buyer found" line), returned, the average
	price a unit sold for, your sale rate (units sold / units posted), what the sales brought in after the house's cut,
	what the units sold cost (first in, first out), deposits lost, and the profit. The heading row sorts. Export
	shows one line per sale in an edit box to copy (ctrl-A, ctrl-C). Ctrl-click a line: the item's price history.

	Stats.MyRate(itemID) is the main window's "My rate" column: of the auctions that ended in the last 30 days, the
	share that sold (sold / (sold + expired + cancelled)); nil when none ended. Each change goes into the log.
	(0.79.0) The option rateCancels off leaves the cancelled ones out, here and in this window's My rate.
]]

local CB = _G.CraftingBuddy
local S, UI = CB.Sales, CB.UI
local Money = CB.Money

local St = { range = 30 }
CB.Stats = St

St.RANGES = { 7, 30, 90, 0 } -- days; 0: all
St.RATE_DAYS = 30

-- (0.79.0, Jon: "a tickbox ... to count or don't count cancellations for our my rate")
CB.AddOption({ key = "rateCancels", kind = "check", label = "Count cancellations in My rate", default = true,
	help = "Ticked: an auction you cancel counts as one that did not sell, also when you cancel only to post it again cheaper. Unticked: My rate looks at sold against expired auctions only. Min rate follows it when it is set to My rate. The posting cost in a craft's profit always counts cancellations, because their deposits are lost either way. Hover a recipe to see both rates.",
	onChange = function() St.Rebase() end })

-- (0.31.0, Jon) of your auctions of the item that ended in the last 30 days, the share that sold: sales (counted
-- as soon as the Auctions tab shows them Sold, before the mail), against expired and cancelled ones (a cancel
-- counts when it is made). Auctions still up do not count either way. nil when none has ended.
-- cancels: count the cancelled ones (true, false); nil: as the option says
function St.MyRate(id, cancels)
	if not CB.db or not id then return nil end
	if cancels == nil then cancels = CB.S().rateCancels ~= false end
	local since = time() - St.RATE_DAYS * 86400
	local db = S.DB()
	local sold = S.WaitingUnits(id, since)
	for _, s in ipairs(db.sold) do if s.id == id and s.t >= since then sold = sold + s.n end end
	local gone = 0
	for _, r in ipairs(db.returned) do if r.id == id and r.t >= since and (cancels or not r.cancel) then gone = gone + r.n end end
	if sold + gone <= 0 then return nil end
	return sold / (sold + gone)
end
-- the rates the log compares with, worked out again without a log line: the option or a repair changed them, not a sale
function St.Rebase()
	if not CB.db then return end
	local rates = S.DB().rates
	for id in pairs(rates) do rates[id] = St.MyRate(id) end
end
-- both rates in words, for the tooltips: "0.25 counting cancellations, 0.50 without"
function St.BothRates(id)
	local function T(v) return v and ("%.2f"):format(v) or "none" end
	return ("%s counting cancellations, %s without"):format(T(St.MyRate(id, true)), T(St.MyRate(id, false)))
end
CB.On("CB_SALES", function(id, why)
	if not (CB.db and id and why) then return end
	local rate = St.MyRate(id)
	if not rate then return end
	local rates = S.DB().rates
	local was = rates[id]
	rates[id] = rate
	if was and math.abs(was - rate) < 0.005 then return end
	if CB.Log then
		CB.Log("rate", "%s changed %s's sale rate to %.2f%s", (why:gsub("^%l", string.upper)), CB.ItemLabel(id), rate,
			was and (" (was %.2f)"):format(was) or "")
	end
end)

-- (0.84.0, Jon: "a sold at profit / sold at loss counter and a ratio ... an avg profit secured column") Units sold at a
-- profit (or even) and at a loss, each sale after the cut and its cost. Units the ledger had no cost for are taken at what
-- the ones crafted until then cost on average (the craft record); never crafted before the sale: in neither.
-- avgProfit: what a unit sold left on average, with the deposits lost on listings that came back taken off as well.
local function CraftCost(id, t)
	local c, n = 0, 0
	for _, m in ipairs(S.DB().made) do if m.id == id and m.t <= t and m.cost then c, n = c + m.cost, n + m.n end end
	return n > 0 and c / n or nil
end
local function Tally(r, e)
	local p = S.Profit(e)
	if not p then
		local each = CraftCost(e.id, e.t)
		if not each then return end
		p = (e.gross or 0) - (e.cut or 0) - (e.cost or 0) - each * e.unknown
	end
	if p >= 0 then r.won = r.won + e.n else r.lostN = r.lostN + e.n end
	r.kept = r.kept + p
end
-- (0.84.0, Jon) sellThrough: units sold (in the mail too) for each unit crafted, whatever was cancelled on the way, at most
-- 1 (some were crafted before the time range). perCraft: the profit of what sold, less every deposit lost, for each unit
-- crafted; units sold whose gold is still in the mail are left out of it. Neither for a part your recipes use up.
local function Share(r, part)
	local n = r.won + r.lostN
	if n > 0 then
		r.wonPct = r.won / n
		-- (units of unknown cost carry their part of the deposits)
		r.avgProfit = (r.kept - r.lost * n / math.max(n, r.sold)) / n
	end
	if r.made > 0 and not part[r.id] then
		r.sellThrough = math.min(1, (r.sold + r.inMail) / r.made)
		local of = math.max(r.made - r.inMail, r.sold)
		if of > 0 and (n > 0 or r.sold == 0) then r.perCraft = ((r.avgProfit and r.avgProfit * r.sold) or -r.lost) / of end
	end
end
-- the items a known recipe takes as a reagent: [itemID] = true
local function Parts()
	local part = {}
	if CB.Recipes and CB.Recipes.Each then
		for who in pairs(CB.db.chars) do
			CB.Recipes.Each(function(_, rec) for _, g in ipairs(rec.reagents or {}) do if g.id then part[g.id] = true end end end, who)
		end
	end
	return part
end
-- one item's line over the last 30 days, for the main window, or nil when nothing was crafted, listed or sold: every
-- item is worked out at once and kept until a sale, post, craft or return changes it
local record, recordAt, recordTot
function St.Record(id)
	if not (CB.db and id) then return nil end
	if not record or time() - recordAt > 60 then
		record, recordAt = {}, time()
		local list, tot = St.Rows(St.RATE_DAYS)
		recordTot = tot
		for _, r in ipairs(list) do record[r.id] = r end
	end
	return record[id]
end
-- (0.85.0, Jon: "say profit where its profit and revenue where its revenue") The totals in words. Revenue: what came in
-- after the cut; Profit: that less the cost and the lost deposits. short: for the crafting window.
function St.SoldText(tot, short)
	local known = tot.won + tot.lostN
	local share = (not short and known > 0) and (", %d at a profit and %d at a loss (%d%%)"):format(tot.won, tot.lostN, math.floor(tot.won / known * 100 + 0.5)) or ""
	return ("%s|cffffd100Revenue|r %s%s, |cffffd100Profit|r %s%s"):format(short and "" or ("%d sold%s. "):format(tot.sold, share), Money(tot.net),
		short and "" or " after the cut", St.Signed(tot.profit), (not short and tot.unknown > 0) and (" (%d units of unknown cost left out of the profit)"):format(tot.unknown) or "")
end
function St.MailText(tot, short)
	if tot.inMail <= 0 then return "|cff888888In the mail: nothing sold is waiting.|r" end
	local revenue = (tot.mailNet > 0 or tot.mailUnpriced == 0) and "about " .. Money(tot.mailNet) or "?"
	local profit = (tot.pending ~= 0 or tot.pendingUnknown == 0) and "about " .. St.Signed(tot.pending) or "?"
	return ("|cff60ff60In the mail:|r %d sold, |cffffd100Revenue|r %s%s, |cffffd100Profit|r %s%s"):format(tot.inMail, revenue, short and "" or " after the cut", profit,
		(not short and tot.pendingUnknown > 0) and (" (%d units of unknown price or cost left out of the profit)"):format(tot.pendingUnknown) or "")
end
-- one line for the crafting window: the last 30 days, and the mail
function St.ShortText()
	St.Record(0)
	if not recordTot then return "" end
	return ("%d days: %s    %s"):format(St.RATE_DAYS, St.SoldText(recordTot, true), St.MailText(recordTot, true))
end
function St.Forget() record = nil end
-- "12/1 92%", green from 90% up, red under half
function St.RecordText(r)
	if not (r and r.wonPct) then return "|cff888888-|r" end
	return ("%d/%d %s%d%%|r"):format(r.won, r.lostN, St.PctColor(r.wonPct), math.floor(r.wonPct * 100 + 0.5))
end
function St.PctColor(p) return p >= 0.9 and "|cff00ff00" or p >= 0.5 and "|cffffff00" or "|cffff6060" end
function St.Signed(v)
	if not v then return "|cff888888-|r" end
	v = math.floor(v + 0.5)
	return v < 0 and ("|cffff6060-" .. Money(-v) .. "|r") or Money(v)
end
-- a line in words for the tooltips
function St.RecordWords(r)
	local out = {}
	if r.wonPct then out[#out + 1] = ("Sold at a profit: %d, at a loss: %d (%d%% at a profit). On average %s a unit, after the cut, the cost and %s of deposits lost in all."):format(
		r.won, r.lostN, math.floor(r.wonPct * 100 + 0.5), St.Signed(r.avgProfit), Money(r.lost)) end
	if r.sellThrough then
		out[#out + 1] = ("Sell-through: %d sold of %d crafted (%d%%), cancellations left out.%s"):format(r.sold + r.inMail, r.made, math.floor(r.sellThrough * 100 + 0.5),
			r.perCraft and (" Net profit for each one crafted: %s, every lost deposit taken off."):format(St.Signed(r.perCraft)) or "")
	end
	return #out > 0 and table.concat(out, " ") or nil
end
function St.PctText(p) return p and ("%s%d%%|r"):format(St.PctColor(p), math.floor(p * 100 + 0.5)) or "|cff888888-|r" end

-- the lines of the table over the last `days` days (0: all): { id, made, posted, sold, inMail, returned, gross, net,
-- cost, unknown (units sold with no cost), lost, profit (nil while unknown units remain), pending (what the sales in
-- the mail should bring; nil while one has no price or no cost) }; and the totals
function St.Rows(days)
	local since = (days and days > 0) and (time() - days * 86400) or 0
	local by, list = {}, {}
	local function row(id)
		local r = by[id]
		if not r then
			r = { id = id, made = 0, posted = 0, sold = 0, inMail = 0, returned = 0, cancelled = 0, gross = 0, net = 0, cost = 0, unknown = 0, lost = 0,
				won = 0, lostN = 0, kept = 0 }
			by[id] = r
			list[#list + 1] = r
		end
		return r
	end
	local db = S.DB()
	for _, e in ipairs(db.made) do if e.t >= since then local r = row(e.id); r.made = r.made + e.n end end
	for _, e in ipairs(db.posted) do if e.t >= since then local r = row(e.id); r.posted = r.posted + e.n end end
	for _, e in ipairs(db.returned) do if e.t >= since then local r = row(e.id); r.returned = r.returned + e.n; if e.cancel then r.cancelled = r.cancelled + e.n end; r.lost = r.lost + (e.lost or 0) end end
	for _, e in ipairs(db.sold) do
		if e.t >= since then
			local r = row(e.id)
			r.sold = r.sold + e.n
			r.gross = r.gross + (e.gross or 0)
			r.net = r.net + (e.gross or 0) - (e.cut or 0)
			r.cost = r.cost + (e.cost or 0)
			r.unknown = r.unknown + (e.unknown or 0)
			Tally(r, e)
		end
	end
	local tot = { net = 0, cost = 0, lost = 0, profit = 0, sold = 0, unknown = 0, inMail = 0, pending = 0, pendingUnknown = 0, won = 0, lostN = 0, mailNet = 0, mailUnpriced = 0 }
	local waiting, part = S.Waiting(since), Parts()
	for id, w in pairs(waiting) do
		local r = row(id)
		r.inMail, r.mailNet = w.n, w.net
		tot.mailNet, tot.mailUnpriced = tot.mailNet + w.net, tot.mailUnpriced + w.unpriced
		if w.unpriced == 0 and w.uncosted == 0 then r.pending = w.net - w.cost end
	end
	for _, r in ipairs(list) do
		tot.inMail = tot.inMail + r.inMail
		if r.pending then tot.pending = tot.pending + r.pending elseif r.inMail > 0 then tot.pendingUnknown = tot.pendingUnknown + r.inMail end
		r.avg = r.sold > 0 and r.gross / r.sold or nil
		local tried = r.posted - (CB.S().rateCancels == false and r.cancelled or 0)
		r.rate = tried > 0 and math.min(1, r.sold / tried) or nil
		Share(r, part)
		-- (0.85.0) units of unknown cost taken at the average craft cost (Tally) count as known; what is left has none
		r.unknown = r.sold - r.won - r.lostN
		if r.unknown == 0 then r.cost = r.net - r.kept end
		r.profit = r.unknown == 0 and (r.net - r.cost - r.lost) or nil
		tot.net, tot.cost, tot.lost, tot.sold = tot.net + r.net, tot.cost + r.cost, tot.lost + r.lost, tot.sold + r.sold
		tot.unknown = tot.unknown + r.unknown
		tot.won, tot.lostN = tot.won + r.won, tot.lostN + r.lostN
		-- (an item with some units of unknown cost: the profit of the others)
		tot.profit = tot.profit + (r.profit or (r.avgProfit and r.avgProfit * (r.won + r.lostN)) or 0)
	end
	return list, tot
end

-- one line per sale, oldest first, tab-separated with a heading line
function St.Export(days)
	local since = (days and days > 0) and (time() - days * 86400) or 0
	local out = { "date\titem\tunits\tbuyout\tcut\tcost\tprofit\tcharacter" }
	for _, e in ipairs(S.DB().sold) do
		if e.t >= since then
			local p = S.Profit(e)
			out[#out + 1] = table.concat({ date("%Y-%m-%d %H:%M", e.t), CB.ItemName(e.id) or ("item " .. e.id), e.n, e.gross or 0, e.cut or 0,
				e.unknown and "?" or (e.cost or 0), p or "?", e.ch or "" }, "\t")
		end
	end
	return table.concat(out, "\n")
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------

local SW, ROWS, ROW_H, ROWS_Y = 1322, 16, 18, -86
local win = UI.Window("CraftingBuddyStats", { title = "Sales and profit", width = SW, height = -ROWS_Y + ROWS * ROW_H + 70, x = 0, y = -40 })
win:EnableMouseWheel(true)
St.frame = win
local sui = { rows = {}, offset = 0, sort = "profit", desc = true }
St.ui = sui

St.COLS = {
	{ key = "name", text = "Item", x = 0, w = 200 },
	{ key = "made", text = "Made", x = 205, w = 45, j = "RIGHT" },
	{ key = "posted", text = "Posted", x = 255, w = 50, j = "RIGHT" },
	{ key = "sold", text = "Sold", x = 310, w = 45, j = "RIGHT" },
	{ key = "inMail", text = "In mail", x = 360, w = 55, j = "RIGHT" },
	{ key = "returned", text = "Back", x = 420, w = 45, j = "RIGHT" },
	{ key = "avg", text = "Avg price", x = 470, w = 80, j = "RIGHT" },
	{ key = "rate", text = "My rate", x = 555, w = 50, j = "RIGHT" },
	{ key = "net", text = "Revenue", x = 610, w = 80, j = "RIGHT" },
	{ key = "cost", text = "Cost", x = 695, w = 80, j = "RIGHT" },
	{ key = "lost", text = "Deposits", x = 780, w = 60, j = "RIGHT" },
	{ key = "profit", text = "Profit", x = 845, w = 90, j = "RIGHT" },
	{ key = "won", text = "At profit", x = 940, w = 52, j = "RIGHT" },
	{ key = "lostN", text = "At loss", x = 995, w = 46, j = "RIGHT" },
	{ key = "wonPct", text = "% profit", x = 1044, w = 50, j = "RIGHT" },
	{ key = "avgProfit", text = "Avg profit", x = 1097, w = 70, j = "RIGHT" },
	{ key = "sellThrough", text = "Sell-thru", x = 1170, w = 54, j = "RIGHT" },
	{ key = "perCraft", text = "Per craft", x = 1227, w = 70, j = "RIGHT" },
}

local function RangeText() return St.range > 0 and ("Last %d days"):format(St.range) or "All time" end

do
	local rb = UI.Button(win, "CraftingBuddyStatsRange", RangeText(), 110, function(self)
		local k = 1
		for i, d in ipairs(St.RANGES) do if d == St.range then k = i end end
		St.range = St.RANGES[k % #St.RANGES + 1]
		self:SetText(RangeText())
		St.Draw()
	end, "The time range: 7, 30, 90 days or all.")
	rb:SetPoint("TOPLEFT", 12, -30)
	sui.range = rb
	sui.total = UI.Text(win, "GameFontHighlight", "TOPLEFT", 132, -34, "")
	sui.total:SetPoint("RIGHT", win, "RIGHT", -12, 0)
	sui.total:SetJustifyH("LEFT")
	sui.mail = UI.Text(win, "GameFontHighlight", "TOPLEFT", 132, -50, "")
	sui.mail:SetPoint("RIGHT", win, "RIGHT", -12, 0)
	sui.mail:SetJustifyH("LEFT")
	for _, c in ipairs(St.COLS) do
		local h = CreateFrame("Button", nil, win)
		h:SetSize(c.w, 16)
		h:SetPoint("TOPLEFT", 12 + c.x, ROWS_Y + 16)
		local fs = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		fs:SetAllPoints(); fs:SetJustifyH(c.j or "LEFT"); fs:SetText(c.text)
		h:SetScript("OnClick", function()
			if sui.sort == c.key then sui.desc = not sui.desc else sui.sort, sui.desc = c.key, c.key ~= "name" end
			St.Draw()
		end)
	end
	local ex = UI.Button(win, "CraftingBuddyStatsExport", "Export", 90, function() St.ToggleExport() end, "One line per sale in the time range, to copy (ctrl-A, ctrl-C) into a spreadsheet.")
	ex:SetPoint("BOTTOMRIGHT", -12, 10)
	sui.note = UI.Text(win, "GameFontHighlightSmall", "BOTTOMLEFT", 12, 16, "")
	sui.note:SetPoint("RIGHT", ex, "LEFT", -10, 0)
	sui.note:SetJustifyH("LEFT")
end

local exportWin
-- (0.69.0, S30) the Export button: a second click closes the text window
function St.ToggleExport() if exportWin and exportWin:IsShown() then exportWin:Hide() else St.ShowExport() end end
function St.ShowExport()
	if not exportWin then
		exportWin = UI.Window("CraftingBuddyExport", { title = "Sales: ctrl-A, ctrl-C to copy", width = 600, height = 360 })
		local sf = CreateFrame("ScrollFrame", "CraftingBuddyExportScroll", exportWin, "UIPanelScrollFrameTemplate")
		sf:SetPoint("TOPLEFT", 12, -30); sf:SetPoint("BOTTOMRIGHT", -32, 12)
		local e = CreateFrame("EditBox", "CraftingBuddyExportBox", sf)
		e:SetMultiLine(true); e:SetFontObject(ChatFontNormal); e:SetWidth(540); e:SetAutoFocus(false)
		e:SetScript("OnEscapePressed", function(self) self:ClearFocus(); exportWin:Hide() end)
		sf:SetScrollChild(e)
		exportWin.box = e
	end
	exportWin.box:SetText(St.Export(St.range))
	exportWin:Show()
	exportWin.box:SetFocus()
	exportWin.box:HighlightText()
end

local function Row(i)
	if sui.rows[i] then return sui.rows[i] end
	local row = CreateFrame("Button", "CraftingBuddyStatsRow" .. i, win)
	row:SetSize(SW - 24, ROW_H)
	row:SetPoint("TOPLEFT", 12, ROWS_Y - (i - 1) * ROW_H)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.cells = {}
	for k, c in ipairs(St.COLS) do
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("LEFT", c.x, 0)
		fs:SetWidth(c.w); fs:SetJustifyH(c.j or "LEFT"); fs:SetWordWrap(false)
		row.cells[k] = fs
	end
	row:SetScript("OnEnter", function(self)
		local r = self.data
		if not r then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(CB.ItemLabel(r.id))
		GameTooltip:AddLine(("Sold %d of %d posted; %d came back (%d cancelled, %d expired)."):format(r.sold, r.posted, r.returned, r.cancelled, r.returned - r.cancelled), 1, 1, 1, true)
		GameTooltip:AddLine("Share of ended auctions that sold, last 30 days: " .. St.BothRates(r.id) .. ".", 0.8, 0.8, 0.8, true)
		local words = St.RecordWords(r)
		if words then GameTooltip:AddLine(words, 0.8, 0.8, 0.8, true) end
		if r.inMail > 0 then
			GameTooltip:AddLine(("%d more sold, gold still in the mail: counted as Sold once you take it%s."):format(r.inMail,
				(", revenue about " .. Money(r.mailNet or 0)) .. (r.pending and (", profit about " .. St.Signed(r.pending)) or "")), 0.4, 1, 0.4, true)
		end
		if r.unknown > 0 then GameTooltip:AddLine(("%d of the units sold have no known cost and are left out of the profit: /cb cost <item> <price> sets one."):format(r.unknown), 1, 0.6, 0.2, true) end
		GameTooltip:AddLine("Revenue = what came in after the cut. Profit = revenue - cost (first in, first out) - deposits lost on returned auctions (an estimate).", 0.7, 0.7, 0.7, true)
		GameTooltip:AddLine("Ctrl-click: price history.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row:SetScript("OnClick", function(self) if self.data and IsControlKeyDown and IsControlKeyDown() and CB.History then CB.History.Show(self.data.id) end end)
	sui.rows[i] = row
	return row
end

local function money(v) return v and v ~= 0 and Money(v) or "|cff888888-|r" end
local function num(v) return v and v > 0 and tostring(v) or "|cff888888-|r" end

function St.Draw()
	if not (CB.db and win:IsShown()) then return end
	local list, tot = St.Rows(St.range)
	for _, r in ipairs(list) do r.name = CB.ItemName(r.id) or ("item " .. r.id) end
	local key, desc = sui.sort, sui.desc
	table.sort(list, function(a, b)
		local x, y = a[key], b[key]
		if x == y or x == nil or y == nil then
			if x == nil and y ~= nil then return false end
			if y == nil and x ~= nil then return true end
			return a.name < b.name
		end
		if desc then return x > y end
		return x < y
	end)
	St.list = list
	sui.offset = math.max(0, math.min(sui.offset, #list - ROWS))
	for i = 1, ROWS do
		local r = list[sui.offset + i]
		local row = sui.rows[i] or (r and Row(i))
		if r then
			row.data = r
			local c = row.cells
			c[1]:SetText(CB.ItemLabel(r.id))
			c[2]:SetText(num(r.made)); c[3]:SetText(num(r.posted)); c[4]:SetText(num(r.sold))
			c[5]:SetText(r.inMail > 0 and ("|cff60ff60%d|r"):format(r.inMail) or "|cff888888-|r")
			c[6]:SetText(num(r.returned))
			c[7]:SetText(money(r.avg))
			c[8]:SetText(r.rate and ("%.2f"):format(r.rate) or "|cff888888-|r")
			c[9]:SetText(money(r.net)); c[10]:SetText(r.unknown > 0 and "|cffff8800?|r" or money(r.cost)); c[11]:SetText(money(r.lost))
			c[12]:SetText(r.profit and ((r.profit < 0 and "|cffff6060-" .. Money(-r.profit) .. "|r") or Money(r.profit)) or "|cffff8800?|r")
			c[13]:SetText(num(r.won)); c[14]:SetText(r.lostN > 0 and ("|cffff6060%d|r"):format(r.lostN) or num(0))
			c[15]:SetText(St.PctText(r.wonPct))
			c[16]:SetText(St.Signed(r.avgProfit))
			c[17]:SetText(St.PctText(r.sellThrough)); c[18]:SetText(St.Signed(r.perCraft))
			row:Show()
		elseif row then
			row.data = nil
			row:Hide()
		end
	end
	sui.total:SetText(RangeText() .. ": " .. St.SoldText(tot))
	sui.mail:SetText(St.MailText(tot))
	sui.note:SetText(#list == 0 and "Nothing yet: sales are recorded when you take their gold from the mail, posts when the house takes them." or
		"Sold counts when you take the gold from the mail; In mail is sold, gold on its way (the Auctions tab, or the buyer-found line in chat).")
end
St.Redraw = UI.Throttled(function() St.Draw() end, 0.2)
CB.On("CB_SALES", function() St.Forget(); St.Redraw(); if CB.Window.Refresh then CB.Window.Refresh() end end)
UI.OnShow(win, function() St.Draw() end)
win:SetScript("OnMouseWheel", function(_, delta) sui.offset = math.max(0, sui.offset - delta * 3); St.Draw() end)

function St.Toggle() if win:IsShown() then win:Hide() else win:Show() end end
CB.Window.AddButton("CraftingBuddyStatsButton", "Stats", 70, function() St.Toggle() end, "Sales and profit of what you craft.")
CB.Command("stats", function() St.Toggle() end, "stats - the sales and profit window")
