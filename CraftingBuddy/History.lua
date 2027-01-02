--[[
	Crafting Buddy  -  price history: three weeks, by the hour, per auction house (FOUNDATION.md goal 5; Jon:
	"keep 3 weeks, hourly", 2026-12-16), and the heat map.

	Storage, kept small: CraftingBuddyPricesDB[house].hist[itemID][day] = "h,min,sum,n,qty;h,min,sum,n,qty;..." where
	day is the local day number, h the local hour (0-23), min the lowest price read that hour, sum and n the sum and
	count of the readings (for the average), qty the most units seen listed that hour. A day older than 21 days is
	dropped at login and once a day after. A reading of "none listed" counts as qty 0 with no price.

	The heat map (/cb heat <item>, or ctrl-click a recipe): days down (newest at the top), hours across, each cell
	coloured by the lowest price of that hour (green cheap, red dear) or by the units listed; a tooltip per cell; and
	the cheapest and dearest hour of the day on average (best to buy, best to sell). The left of the window is the
	item list (HistoryList.lua).
]]

local CB = _G.CraftingBuddy
local H = {}
CB.History = H
local Money = CB.Money

H.KEEP_DAYS = 21

-- local time: seconds the local clock is ahead of UTC (from the game's own date; 0 where it cannot say)
function H.Offset()
	if H.offset then return H.offset end
	local ok, lt, ut = pcall(function() return date("*t"), date("!*t") end)
	if ok and type(lt) == "table" and type(ut) == "table" then
		lt.isdst = false
		local okA, a = pcall(time, lt)
		local okB, b = pcall(time, ut)
		H.offset = (okA and okB and a and b) and (a - b) or 0
	else
		H.offset = 0
	end
	return H.offset
end
function H.DayHour(t)
	local lt = (t or time()) + H.Offset()
	return math.floor(lt / 86400), math.floor(lt / 3600) % 24
end

local function HouseTable(house)
	local pdb = CB.prices
	if not pdb then return nil end
	house = house or CB.House.PriceHouse()
	pdb[house] = type(pdb[house]) == "table" and pdb[house] or {}
	local h = pdb[house]
	if type(h.now) ~= "table" then h.now = {} end
	if type(h.hist) ~= "table" then h.hist = {} end
	return h
end
H.HouseTable = HouseTable

-- "h,min,sum,n,qty;..." <-> { [h] = { min, sum, n, qty } }
function H.Parse(s)
	local t = {}
	for h, mn, sum, n, qty in tostring(s or ""):gmatch("(%d+),(%-?%d*),(%d+),(%d+),(%d+)") do
		t[tonumber(h)] = { min = tonumber(mn), sum = tonumber(sum), n = tonumber(n), qty = tonumber(qty) }
	end
	return t
end
function H.Pack(t)
	local parts = {}
	for h = 0, 23 do
		local c = t[h]
		if c then parts[#parts + 1] = ("%d,%s,%d,%d,%d"):format(h, c.min and tostring(math.floor(c.min)) or "", math.floor(c.sum or 0), c.n or 0, c.qty or 0) end
	end
	return table.concat(parts, ";")
end

-- one reading: low (nil: none listed), qty listed, at time t
function H.Add(id, low, qty, t, house)
	local ht = HouseTable(house)
	if not (ht and id) then return end
	if low and not (low < 1e11) then return end -- (0.65.1) not a price (Reader.lua, Rd.MAX): it would break the sum
	local day, hour = H.DayHour(t)
	local item = ht.hist[id]
	if type(item) ~= "table" then item = {}; ht.hist[id] = item end
	local cells = H.Parse(item[day])
	local c = cells[hour] or { sum = 0, n = 0, qty = 0 }
	if low and low > 0 then
		c.min = c.min and math.min(c.min, low) or low
		c.sum, c.n = (c.sum or 0) + low, (c.n or 0) + 1
	end
	c.qty = math.max(c.qty or 0, qty or 0)
	cells[hour] = c
	item[day] = H.Pack(cells)
end

-- drop the days older than three weeks (every house)
function H.Prune(now)
	local pdb = CB.prices
	if not pdb then return 0 end
	local today = H.DayHour(now)
	local dropped = 0
	for _, ht in pairs(pdb) do
		if type(ht) == "table" and type(ht.hist) == "table" then
			for id, days in pairs(ht.hist) do
				local any = false
				for day in pairs(days) do
					if day < today - H.KEEP_DAYS then days[day] = nil; dropped = dropped + 1 else any = true end
				end
				if not any then ht.hist[id] = nil end
			end
			-- a reading older than the history is no use either
			for id, r in pairs(ht.now or {}) do
				if (r.t or 0) < (now or time()) - H.KEEP_DAYS * 86400 then ht.now[id] = nil end
			end
		end
	end
	return dropped
end
CB.On("CB_LOGIN", function() H.Prune() end)
CB.Every(3600, function() if CB.prices then H.Prune() end end)

-- every hour cell of an item over the last `days` days: list of { day, hour, min, avg, qty, n }
function H.Cells(id, days, house)
	local ht = HouseTable(house)
	local out = {}
	if not (ht and ht.hist[id]) then return out end
	local today = H.DayHour()
	for day, s in pairs(ht.hist[id]) do
		if day > today - (days or H.KEEP_DAYS) then
			for h, c in pairs(H.Parse(s)) do
				out[#out + 1] = { day = day, hour = h, min = c.min, avg = (c.n or 0) > 0 and c.sum / c.n or nil, qty = c.qty, n = c.n }
			end
		end
	end
	return out
end

-- The usual price: the median of the hourly lowest prices over the last `days` days (3 to start with); nil with
-- fewer than 3 hours read
function H.Usual(id, days, house)
	local mins = {}
	for _, c in ipairs(H.Cells(id, days or 3, house)) do if c.min then mins[#mins + 1] = c.min end end
	if #mins < 3 then return nil end
	table.sort(mins)
	local m = #mins
	if m % 2 == 1 then return mins[(m + 1) / 2] end
	return (mins[m / 2] + mins[m / 2 + 1]) / 2
end

-- The cheapest and the dearest hour of the day: the average of the hourly lowest per hour of day. Returns
-- cheapHour, cheapPrice, dearHour, dearPrice (nil with fewer than 6 hours of the day read). Hours not read come from
-- the feed (WebHistory.lua).
function H.BestHours(id, house)
	local by = {}
	for _, c in ipairs((H.AllCells(id, house))) do
		if c.min then
			local b = by[c.hour] or { sum = 0, n = 0 }
			b.sum, b.n = b.sum + c.min, b.n + 1
			by[c.hour] = b
		end
	end
	local nHours = 0
	local cheap, cheapP, dear, dearP
	for h, b in pairs(by) do
		nHours = nHours + 1
		local avg = b.sum / b.n
		if not cheapP or avg < cheapP then cheap, cheapP = h, avg end
		if not dearP or avg > dearP then dear, dearP = h, avg end
	end
	if nHours < 6 then return nil end
	return cheap, cheapP, dear, dearP
end

function H.BestText(id)
	local cheap, cheapP, dear, dearP = H.BestHours(id)
	if not cheap then return nil end
	return ("Cheapest around %02d:00 (%s on average), dearest around %02d:00 (%s)."):format(cheap, Money(cheapP), dear, Money(dearP))
end

-------------------------------------------------------------------------------
-- The heat map window
-------------------------------------------------------------------------------

local UI = CB.UI
H.LIST_W = 250 -- (0.88.0) the item list's share of the window, left of the grid
local CELL_W, CELL_H, GRID_X, GRID_Y = 26, 14, H.LIST_W + 64, -64
local hw = UI.Window("CraftingBuddyHeatMap", { title = "Price history", width = GRID_X + 24 * CELL_W + 20, height = -GRID_Y + H.KEEP_DAYS * CELL_H + 70, x = 120, y = 0 })
H.frame = hw
local hui = { cells = {}, mode = "price" }
H.ui = hui
-- (0.90.0) everything of the heat map sits on this frame: the Best hours view (BestHours.lua) takes its place
local grid = CreateFrame("Frame", nil, hw)
grid:SetAllPoints(hw)
hui.grid = grid

for h = 0, 23 do
	local l = UI.Text(grid, "GameFontDisableSmall", "TOPLEFT", GRID_X + h * CELL_W + 4, GRID_Y + 14, ("%02d"):format(h))
	l:SetWidth(CELL_W)
end
hui.days = {}
for row = 1, H.KEEP_DAYS do
	hui.days[row] = UI.Text(grid, "GameFontDisableSmall", "TOPLEFT", H.LIST_W + 12, GRID_Y - (row - 1) * CELL_H - 1, "")
	hui.cells[row] = {}
	for h = 0, 23 do
		local b = CreateFrame("Button", nil, grid)
		b:SetSize(CELL_W - 2, CELL_H - 2)
		b:SetPoint("TOPLEFT", GRID_X + h * CELL_W, GRID_Y - (row - 1) * CELL_H)
		b.tex = b:CreateTexture(nil, "ARTWORK")
		b.tex:SetAllPoints(b)
		b:SetScript("OnEnter", function(self)
			local c = self.cell
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(("%s, %02d:00"):format(self.dayText or "?", self.hour or 0))
			if c then
				GameTooltip:AddDoubleLine("Lowest", c.min and Money(c.min) or "none listed", 1, 0.82, 0, 1, 1, 1)
				if c.avg then GameTooltip:AddDoubleLine("Average of the lowest", Money(c.avg), 1, 0.82, 0, 1, 1, 1) end
				GameTooltip:AddDoubleLine("Units listed (most seen)", tostring(c.qty or 0), 1, 0.82, 0, 1, 1, 1)
				if c.web then GameTooltip:AddLine("From the AH data feed: one reading an hour.", 0.6, 0.6, 0.6, true)
				else GameTooltip:AddDoubleLine("Your readings", tostring(c.n or 0), 1, 0.82, 0, 1, 1, 1) end
			else
				GameTooltip:AddLine("Not read that hour.", 0.7, 0.7, 0.7)
			end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		hui.cells[row][h] = b
	end
end
hui.best = UI.Text(grid, "GameFontHighlightSmall", "BOTTOMLEFT", H.LIST_W + 12, 34, "")
hui.best:SetPoint("RIGHT", grid, "RIGHT", -12, 0)
hui.best:SetJustifyH("LEFT")
hui.source = UI.Text(grid, "GameFontDisableSmall", "BOTTOMLEFT", H.LIST_W + 12, 50, "")
hui.legend = UI.Text(grid, "GameFontDisableSmall", "BOTTOMLEFT", H.LIST_W + 12, 16, "")
local modeButton = UI.Button(grid, "CraftingBuddyHeatMode", "Colour: price", 120, function()
	hui.mode = hui.mode == "price" and "qty" or "price"
	H.Draw()
end, "Colour the cells by the lowest price of the hour (green cheap, red dear) or by the units listed (green many, red few).")
modeButton:SetPoint("BOTTOMRIGHT", -12, 10)
hui.modeButton = modeButton

-- green (t = 0) to red (t = 1)
local function Ramp(t)
	t = math.max(0, math.min(1, t))
	return math.min(1, 2 * t), math.min(1, 2 * (1 - t)), 0.1
end
H.Ramp = Ramp

function H.Draw()
	local id = hui.id
	if not id then hui.best:SetText("No prices recorded yet: open the auction house with Read prices on.") return end
	hw.title:SetText("Price history: " .. CB.ItemLabel(id) .. " (" .. CB.House.PriceHouse() .. " auction house, last " .. H.KEEP_DAYS .. " days)")
	local cells, own, web = H.AllCells(id)
	local today = H.DayHour()
	local grid = {}
	local lo, hi
	for _, c in ipairs(cells) do
		local row = today - c.day + 1
		if row >= 1 and row <= H.KEEP_DAYS then
			grid[row] = grid[row] or {}
			grid[row][c.hour] = c
			local v = hui.mode == "price" and c.min or c.qty
			if v then lo = lo and math.min(lo, v) or v; hi = hi and math.max(hi, v) or v end
		end
	end
	for row = 1, H.KEEP_DAYS do
		local t = (today - row + 1) * 86400 - H.Offset() + 43200
		local dayText = row == 1 and "today" or (row == 2 and "yesterday" or date("%a %d", t))
		hui.days[row]:SetText(dayText)
		for h = 0, 23 do
			local b = hui.cells[row][h]
			local c = grid[row] and grid[row][h]
			b.cell, b.hour, b.dayText = c, h, dayText
			local v = c and (hui.mode == "price" and c.min or c.qty)
			if v and lo and hi then
				local frac = hi > lo and (v - lo) / (hi - lo) or 0.5
				if hui.mode == "qty" then frac = 1 - frac end
				b.tex:SetColorTexture(Ramp(frac))
			elseif c then
				b.tex:SetColorTexture(0.35, 0.1, 0.1, 1) -- (read, none listed)
			else
				b.tex:SetColorTexture(0.15, 0.15, 0.15, 1)
			end
		end
	end
	hui.best:SetText(H.BestText(id) or "Not enough readings yet for the best hours (six hours of the day are needed).")
	hui.source:SetText(web > 0 and ("%d hour(s) from your own readings, %d from the AH data feed (up to %s)."):format(own, web, date("%a %d, %H:%M", H.WebNow(id).t)) or "")
	hui.legend:SetText(lo and (hui.mode == "price" and ("Green %s, red %s. Dark red: read, none listed. Grey: not read."):format(Money(lo), Money(hi))
		or ("Green %d units listed, red %d."):format(hi, lo)) or "No readings yet: open the auction house with Read prices on.")
	modeButton:SetText(hui.mode == "price" and "Colour: price" or "Colour: units listed")
end

function H.Show(id)
	if not id then return end
	hui.id = id
	if CB.BestHours then CB.BestHours.Leave() end -- (an item asked for by name or click: its three weeks)
	hw:Show()
	H.Draw()
	if CB.HistoryList then CB.HistoryList.Reveal(id) end
end
CB.On("CB_PRICES", function() if hw:IsShown() and grid:IsShown() then H.Draw() end end)

CB.Command("heat", function(rest)
	local t = CB.Trim(rest)
	if t == "" then CB.HistoryList.Toggle() return end
	local id = tonumber(t) or tonumber(t:match("item:(%d+)"))
	if not id then
		local r = CB.Recipes.Find(t)
		if r then id = r.rec.out end
		if not id then
			CB.Recipes.Each(function(_, rec)
				for _, g in ipairs(rec.reagents or {}) do
					if not id and (CB.ItemName(g.id) or ""):lower() == t:lower() then id = g.id end
				end
			end)
		end
	end
	if not id then CB.Print("/cb heat <item link, item ID, recipe or reagent name>: the item's price history.") return end
	H.Show(id)
end, "heat [item] - the price history window; with an item, that item's (or ctrl-click a recipe)")
