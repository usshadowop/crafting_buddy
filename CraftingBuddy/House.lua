--[[
	Crafting Buddy  -  which auction house you are at, and the cut it takes (ported from Item Sniper's House.lua and
	Flip.cut, 1.164.0).

	Forever has your faction's auction house (5% of a sale) and the neutral one reached from Booty Bay, Gadgetzan and
	Everlook (15%) [unverified: owner and Forever guides]. The game does not say which is open (AUCTION_HOUSE_SHOW has
	no payload) [doc], so it is told from the zone. Prices and their history are kept per house, because the neutral
	market is another market.
]]

local CB = _G.CraftingBuddy
local H = {}
CB.House = H

H.NEUTRAL_ZONES = { ["stranglethorn vale"] = true, ["the cape of stranglethorn"] = true, ["tanaris"] = true, ["winterspring"] = true }
H.NEUTRAL_SUBZONES = { ["booty bay"] = true, ["gadgetzan"] = true, ["everlook"] = true }
H.CUT = { faction = 5, neutral = 15 }

local function Lower(s) return type(s) == "string" and s:lower() or nil end

-- "neutral" or "faction" for where you are now
function H.Current()
	if H.override then return H.override end
	local zone = type(GetRealZoneText) == "function" and GetRealZoneText() or nil
	local sub = type(GetSubZoneText) == "function" and GetSubZoneText() or nil
	if Lower(sub) and H.NEUTRAL_SUBZONES[Lower(sub)] then return "neutral" end
	if Lower(zone) and H.NEUTRAL_ZONES[Lower(zone)] then return "neutral" end
	return "faction"
end

-- the house the prices shown are for: the one last opened, else where you are
function H.PriceHouse()
	return H.lastOpened or H.Current()
end

-- the cut of a sale, in percent, at the house the prices are for
function H.Cut(house) return H.CUT[house or H.PriceHouse()] or 5 end
-- what is left of a sale price after the cut
function H.Net(price, house) return price * (1 - H.Cut(house) / 100) end

CB.On("AUCTION_HOUSE_SHOW", function() H.lastOpened = H.Current() end, true)

CB.Command("house", function(rest)
	local a = CB.Trim(rest):lower()
	if a == "neutral" or a == "faction" then H.override = a; H.lastOpened = a
	elseif a == "auto" then H.override = nil; H.lastOpened = nil end
	CB.Print("prices and the cut are for the %s auction house (%d%% cut). /cb house neutral|faction|auto sets it for this session.", H.PriceHouse(), H.Cut())
end, "house [neutral|faction|auto] - which auction house the prices and the cut are for")
