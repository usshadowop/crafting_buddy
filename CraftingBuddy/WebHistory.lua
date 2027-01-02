--[[
	Crafting Buddy  -  the hourly prices of the AH data feed (0.89.0, Jon: "if we have more refined data use that but fall
	back on the hourly data if not"). The feed is the data-only addon AHWebData, written every hour by a script on the
	owner's PC (usshadowop/AH_data, pc/ahfeed/hourly.py): AHWebHistory.markets.faction / .neutral = { side, times = {...},
	items = { [id] = "lowest,units;..." } }, one entry per time, an empty one where none was listed.

	An hour this addon read itself always wins: it is several readings of that hour, the feed is one. Only the price
	history window and the best-hours line use the feed; H.Usual, and so costs, baits and posting, go by own readings
	as before. Nothing is saved: the game loads the file fresh at each login and /reload.
]]

local CB = _G.CraftingBuddy
local H = CB.History

-- the feed's table for a house, or nil: not installed, or the other faction's auction house
local function Market(house)
	local data = _G.AHWebHistory
	local m = type(data) == "table" and type(data.markets) == "table" and data.markets[house or CB.House.PriceHouse()]
	if type(m) ~= "table" or type(m.times) ~= "table" or type(m.items) ~= "table" then return nil end
	if m.side and UnitFactionGroup and UnitFactionGroup("player") ~= m.side then return nil end
	return m
end

function H.WebItems(house)
	local m = Market(house)
	return m and m.items or {}
end

-- the newest hour of an item in the feed: lowest (nil: none listed), units, time; nil when the feed does not have it
function H.WebNow(id, house)
	local m = Market(house)
	local s = m and m.items[id]
	if not s or #m.times == 0 then return nil end
	local low, qty = s:match("(%d+),(%d+)$")
	low = tonumber(low)
	return { low = low and low > 0 and low or nil, qty = tonumber(qty) or 0, t = m.times[#m.times] }
end

-- every hour cell of an item in the feed, as H.Cells gives them, with web = true
function H.WebCells(id, house)
	local m = Market(house)
	local s = m and m.items[id]
	local out, by = {}, {}
	if not s then return out end
	local first = H.DayHour() - H.KEEP_DAYS
	local i = 0
	for entry in (s .. ";"):gmatch("([^;]*);") do
		i = i + 1
		local t = m.times[i]
		if not t then break end
		local day, hour = H.DayHour(t)
		if day > first then
			local low, qty = entry:match("^(%d+),(%d+)$")
			low, qty = tonumber(low), tonumber(qty) or 0
			if low == 0 then low = nil end
			local key = day * 24 + hour
			local c = by[key]
			if not c then
				c = { day = day, hour = hour, qty = 0, n = 0, web = true }
				by[key] = c
				out[#out + 1] = c
			end
			if low then c.min = c.min and math.min(c.min, low) or low end
			c.qty = math.max(c.qty, qty)
		end
	end
	return out
end

-- own readings, and the feed for the hours without one. Returns the cells, how many are own, how many the feed's
function H.AllCells(id, house)
	local out = H.Cells(id, H.KEEP_DAYS, house)
	local own, have = #out, {}
	for _, c in ipairs(out) do have[c.day * 24 + c.hour] = true end
	for _, c in ipairs(H.WebCells(id, house)) do
		if not have[c.day * 24 + c.hour] then out[#out + 1] = c end
	end
	return out, own, #out - own
end
