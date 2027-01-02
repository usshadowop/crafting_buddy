--[[
	Crafting Buddy  -  the vendor finder (Jon, 2026-12-17, 0.28.0): after the auction house, a box of what the queue
	still needs from vendors, how many, who sells it, and buttons to find that vendor.

	* Who sells what: learned in game. Each time a vendor's window opens (MERCHANT_SHOW) its name, NPC id, the map and
	  where you stand, and the items it sells are kept (CB.db.vendors[npcID]). Vd.KNOWN can ship sellers for
	  vendors not visited yet (same shape, from a source checked for Forever).
	* Ping: a secure button (SecureActionButtonTemplate, type "macro"), as Ench Seller Helper's Find
	  (wow_addon_notes research/TARGET-AND-PING.md): /cleartarget, /targetexact <vendor>, /ping [@target,exists] 3.
	  (0.41.0) No raid marker: /tm on a vendor NPC is blocked (the game named SetRaidTarget, owner's screenshot). It only reaches a vendor in sight, and each ping needs its own click
	  (C_Ping.SendMacroPing is restricted), so nothing pings by itself.
	* Map pin: C_Map.SetUserWaypoint at the place the vendor was seen, tracked (C_SuperTrack), so the game's arrow
	  points the way from anywhere in the city. Not restricted: the box sets it by itself for the nearest seller when
	  it opens (the "auto start"); Next goes to the next seller, nearest first.
	* The box opens when you leave the auction house with vendor goods still short ("Vendor finder" option), and
	  with /cb vendors or the Vendors button.
]]

local CB = _G.CraftingBuddy
local UI = CB.UI
local Print, Money = CB.Print, CB.Money

local Vd = { KNOWN = {}, pick = 1 }
CB.Vendors = Vd

-- (0.33.0, Jon: capital cities only) sellers in the six capitals, from Wowhead's WoW Forever item pages, for vendors
-- not visited yet. (0.76.0, 31 Dec 2026) every capital seller of 34 crafting goods: thread, dye, bleach, salt, vials, flux,
-- coal, spices, stocks, wood, rods, seeds, Arcane Powder. No x, y: the place is not known yet (no pin; Ping still
-- works). A vendor once visited is learned in game and its own record wins. The map comes from the city's name
-- (Vd.CityMap): learned when you stand in that city, else the usual map ID.
Vd.KNOWN = {
	[3313] = { name = "Trak'gen", city = "Orgrimmar", items = { 4470, 11291 } },
	[3323] = { name = "Horthus", city = "Orgrimmar", items = { 17020, 17034, 17035 } },
	[3333] = { name = "Shankys", city = "Orgrimmar", items = { 6530 } },
	[3334] = { name = "Rekkul", city = "Orgrimmar", items = { 3371, 3372, 8925 } },
	[3335] = { name = "Hagrus", city = "Orgrimmar", items = { 17020, 17034, 17035 } },
	[3346] = { name = "Kithas", city = "Orgrimmar", items = { 4470, 6217, 11291 } },
	[3348] = { name = "Kor'geld", city = "Orgrimmar", x = 0.560, y = 0.334, items = { 3371, 3372, 8925 } },
	[3350] = { name = "Asoran", city = "Orgrimmar", items = { 4470, 11291 } },
	[3351] = { name = "Magenius", city = "Orgrimmar", items = { 17020, 17034, 17035 } },
	[3356] = { name = "Sumi", city = "Orgrimmar", items = { 2880, 3466, 3857 } },
	[3358] = { name = "Gorina", city = "Orgrimmar", items = { 2880, 3466, 3857 } },
	[3364] = { name = "Borya", city = "Orgrimmar", x = 0.630, y = 0.512, items = { 2320, 2321, 2324, 2325, 2604, 2605, 4291, 4340, 4341, 4342, 6260, 6261, 8343, 10290, 14341 } },
	[3366] = { name = "Tamar", city = "Orgrimmar", x = 0.624, y = 0.454, items = { 2320, 2321, 2325, 2604, 2605, 4289, 4291, 4340, 4341, 4342, 6260, 6261, 8343, 10290, 14341 } },
	[3367] = { name = "Felika", city = "Orgrimmar", x = 0.534, y = 0.570, items = { 2320, 2321, 2324, 2325, 2604, 2605, 2678, 2692, 2880, 3371, 3372, 3466, 3713, 3857, 4289, 4291, 4340, 4341, 4342, 4399, 4400, 6217, 6260, 6530, 8343 } },
	[3400] = { name = "Xen'to", city = "Orgrimmar", items = { 2678, 2692, 3713, 4470, 11291 } },
	[3405] = { name = "Zeal'aya", city = "Orgrimmar", items = { 3371, 3372, 8925 } },
	[3413] = { name = "Sovik", city = "Orgrimmar", items = { 2880, 3466, 4399, 4400 } },
	[5817] = { name = "Shimra", city = "Orgrimmar", x = 0.478, y = 0.806, items = { 2320, 2321, 2324, 2325, 2604, 2605, 2678, 2692, 2880, 3371, 3372, 3466, 3713, 3857, 4289, 4291, 4340, 4341, 4342, 4399, 4400, 6217, 6260, 6530, 8343 } },
	[4553] = { name = "Ronald Burch", city = "Undercity", items = { 2678, 2692, 3713, 4470, 11291 } },
	[4555] = { name = "Eleanor Rusk", city = "Undercity", items = { 4470, 11291 } },
	[4561] = { name = "Daniel Bartlett", city = "Undercity", x = 0.640, y = 0.388, items = { 2320, 2321, 2324, 2325, 2604, 2605, 2678, 2692, 2880, 3371, 3372, 3466, 3713, 3857, 4289, 4291, 4340, 4341, 4342, 4399, 4400, 6217, 6260, 6530, 8343 } },
	[4562] = { name = "Thomas Mordan", city = "Undercity", items = { 17020, 17034, 17035 } },
	[4574] = { name = "Lizbeth Cromwell", city = "Undercity", items = { 6530 } },
	[4575] = { name = "Hannah Akeley", city = "Undercity", items = { 17020, 17034, 17035 } },
	[4577] = { name = "Millie Gregorian", city = "Undercity", x = 0.704, y = 0.294, items = { 2320, 2321, 2324, 2325, 2604, 2605, 4291, 4340, 4341, 4342, 6260, 6261, 8343, 10290, 14341 } },
	[4585] = { name = "Ezekiel Graves", city = "Undercity", x = 0.754, y = 0.514, items = { 3371, 3372, 8925 } },
	[4587] = { name = "Elizabeth Van Talen", city = "Undercity", items = { 2880, 3466, 4399, 4400 } },
	[4589] = { name = "Joseph Moore", city = "Undercity", x = 0.702, y = 0.580, items = { 2320, 2321, 2325, 2604, 2605, 4289, 4291, 4340, 4341, 4342, 6260, 6261, 8343, 10290, 14341 } },
	[4597] = { name = "Samuel Van Brunt", city = "Undercity", items = { 2880, 3466, 3857 } },
	[4599] = { name = "Sarah Killian", city = "Undercity", items = { 2880, 3466, 3857 } },
	[4610] = { name = "Algernon", city = "Undercity", x = 0.514, y = 0.744, items = { 3371, 3372, 8925 } },
	[4615] = { name = "Katrina Alliestar", city = "Undercity", items = { 3371, 3372, 8925 } },
	[4617] = { name = "Thaddeus Webb", city = "Undercity", items = { 4470, 6217, 11291 } },
	[4775] = { name = "Felicia Doan", city = "Undercity", x = 0.638, y = 0.492, items = { 2320, 2321, 2324, 2604, 2605, 2678, 2692, 2880, 3371, 3372, 3466, 3713, 3857, 4289, 4291, 4399, 4400, 6217, 6260, 6530 } },
	[2999] = { name = "Taur Stonehoof", city = "Thunder Bluff", items = { 2880, 3466, 3857 } },
	[3002] = { name = "Kurm Stonehoof", city = "Thunder Bluff", items = { 2880, 3466, 3857 } },
	[3005] = { name = "Mahu", city = "Thunder Bluff", x = 0.434, y = 0.438, items = { 2320, 2321, 2324, 2325, 2604, 2605, 4289, 4291, 4340, 4341, 4342, 6260, 6261, 8343, 10290, 14341 } },
	[3010] = { name = "Mani Winterhoof", city = "Thunder Bluff", items = { 3371, 3372, 8925 } },
	[3012] = { name = "Nata Dawnstrider", city = "Thunder Bluff", items = { 4470, 6217, 11291 } },
	[3014] = { name = "Nida Winterhoof", city = "Thunder Bluff", x = 0.492, y = 0.394, items = { 3371, 3372, 8925 } },
	[3027] = { name = "Naal Mistrunner", city = "Thunder Bluff", items = { 2678, 2692, 3713, 4470, 11291 } },
	[3029] = { name = "Sewa Mistrunner", city = "Thunder Bluff", items = { 6530 } },
	[8361] = { name = "Chepi", city = "Thunder Bluff", items = { 17020, 17034, 17035 } },
	[8362] = { name = "Kuruk", city = "Thunder Bluff", items = { 4470, 11291 } },
	[8363] = { name = "Shadi Mistrunner", city = "Thunder Bluff", x = 0.404, y = 0.634, items = { 2320, 2321, 2324, 2325, 2604, 2605, 2678, 2692, 2880, 3371, 3372, 3466, 3713, 3857, 4289, 4291, 4340, 4341, 4342, 4399, 4400, 6217, 6260, 6530, 8343 } },
	[1257] = { name = "Keldric Boucher", city = "Stormwind City", x = 0.630, y = 0.748, items = { 3371, 3372, 8925, 17020, 17034, 17035 } },
	[1275] = { name = "Kyra Boucher", city = "Stormwind City", items = { 17020, 17034, 17035 } },
	[1285] = { name = "Thurman Mullby", city = "Stormwind City", items = { 4470, 11291 } },
	[1286] = { name = "Edna Mullby", city = "Stormwind City", x = 0.644, y = 0.714, items = { 2320, 2321, 2324, 2325, 2604, 2605, 2678, 2692, 2880, 3371, 3372, 3466, 3713, 3857, 4289, 4291, 4340, 4341, 4342, 4399, 4400, 6217, 6260, 6530, 8343, 8925 } },
	[1307] = { name = "Charys Yserian", city = "Stormwind City", items = { 17020, 17034, 17035 } },
	[1308] = { name = "Owen Vaughn", city = "Stormwind City", items = { 17020, 17034, 17035 } },
	[1313] = { name = "Maria Lumere", city = "Stormwind City", items = { 3371, 3372, 8925 } },
	[1318] = { name = "Jessara Cordell", city = "Stormwind City", items = { 4470, 6217, 11291 } },
	[1325] = { name = "Jasper Fel", city = "Stormwind City", items = { 3371, 3372, 8925 } },
	[1326] = { name = "Sloan McCoy", city = "Stormwind City", items = { 3371, 3372, 8925 } },
	[1347] = { name = "Alexandra Bolero", city = "Stormwind City", x = 0.532, y = 0.814, items = { 2320, 2321, 2324, 2325, 2604, 2605, 4291, 4340, 4341, 4342, 6260, 6261, 8343, 10290, 14341 } },
	[1351] = { name = "Brother Cassius", city = "Stormwind City", items = { 17020, 17034, 17035 } },
	[5483] = { name = "Erika Tate", city = "Stormwind City", items = { 2678, 2692, 3713, 4470, 11291 } },
	[5494] = { name = "Catherine Leland", city = "Stormwind City", items = { 6530 } },
	[5503] = { name = "Eldraeith", city = "Stormwind City", items = { 3371, 3372, 8925 } },
	[5512] = { name = "Kaita Deepforge", city = "Stormwind City", items = { 2880, 3466, 3857 } },
	[5514] = { name = "Brooke Stonebraid", city = "Stormwind City", items = { 2880, 3466, 3857 } },
	[5519] = { name = "Billibub Cogspinner", city = "Stormwind City", items = { 2880, 3466, 4399, 4400 } },
	[5565] = { name = "Jillian Tanner", city = "Stormwind City", items = { 2320, 2321, 2325, 2604, 2605, 4289, 4291, 4340, 4341, 4342, 6260, 6261, 8343, 10290, 14341 } },
	[4256] = { name = "Golnir Bouldertoe", city = "Ironforge", items = { 2880, 3466, 3857 } },
	[4259] = { name = "Thurgrum Deepforge", city = "Ironforge", items = { 2880, 3466, 3857 } },
	[5100] = { name = "Fillius Fizzlespinner", city = "Ironforge", x = 0.384, y = 0.734, items = { 2320, 2321, 2324, 2678, 2692, 2880, 3371, 3372, 3466, 3713, 3857, 4289, 4291, 4399, 4400, 6217, 6530 } },
	[5101] = { name = "Bryllia Ironbrand", city = "Ironforge", items = { 4470, 11291 } },
	[5110] = { name = "Barim Jurgenstaad", city = "Ironforge", items = { 17020, 17034, 17035 } },
	[5128] = { name = "Bombus Finespindle", city = "Ironforge", items = { 2320, 2321, 2325, 2604, 2605, 4289, 4291, 4340, 4341, 4342, 6260, 6261, 8343, 10290, 14341 } },
	[5138] = { name = "Gwina Stonebranch", city = "Ironforge", items = { 3371, 3372, 8925 } },
	[5151] = { name = "Ginny Longberry", city = "Ironforge", items = { 17020, 17034, 17035 } },
	[5154] = { name = "Poranna Snowbraid", city = "Ironforge", items = { 2320, 2321, 2324, 2325, 2604, 2605, 4291, 4340, 4341, 4342, 6260, 6261, 8343, 10290, 14341 } },
	[5158] = { name = "Tilli Thistlefuzz", city = "Ironforge", items = { 4470, 6217, 11291 } },
	[5160] = { name = "Emrul Riknussun", city = "Ironforge", items = { 2678, 2692, 3713, 4470, 11291 } },
	[5162] = { name = "Tansy Puddlefizz", city = "Ironforge", items = { 6530 } },
	[5163] = { name = "Burbik Gearspanner", city = "Ironforge", items = { 2320, 2321, 2324, 2678, 2692, 2880, 3371, 3372, 3466, 3713, 3857, 4289, 4291, 4399, 4400, 6217, 6530 } },
	[5169] = { name = "Tynnus Venomsprout", city = "Ironforge", items = { 3371, 3372, 8925 } },
	[5175] = { name = "Gearcutter Cogspinner", city = "Ironforge", items = { 2880, 3466, 4399, 4400 } },
	[5178] = { name = "Soolie Berryfizz", city = "Ironforge", x = 0.664, y = 0.544, items = { 3371, 3372, 8925 } },
	[8681] = { name = "Outfitter Eric", city = "Ironforge", x = 0.432, y = 0.292, items = { 2320, 2321, 2324, 2325, 2604, 2605, 4291, 4340, 4341, 4342, 6260, 6261, 8343, 10290, 14341 } },
	[3561] = { name = "Kyrai", city = "Darnassus", x = 0.324, y = 0.200, items = { 3371, 3372, 8925 } },
	[3562] = { name = "Alaindia", city = "Darnassus", items = { 17020, 17034, 17035 } },
	[4168] = { name = "Elynna", city = "Darnassus", x = 0.642, y = 0.214, items = { 2320, 2321, 2324, 2325, 2604, 2605, 4291, 4340, 4341, 4342, 6260, 6261, 8343, 10290, 14341 } },
	[4170] = { name = "Ellandrieth", city = "Darnassus", items = { 4470, 11291 } },
	[4216] = { name = "Chardryn", city = "Darnassus", items = { 3371, 3372, 8925 } },
	[4220] = { name = "Cyroen", city = "Darnassus", items = { 17020, 17034, 17035 } },
	[4222] = { name = "Voloren", city = "Darnassus", items = { 6530 } },
	[4223] = { name = "Fyldan", city = "Darnassus", items = { 2678, 2692, 3713, 4470, 11291 } },
	[4225] = { name = "Saenorion", city = "Darnassus", items = { 2320, 2321, 2325, 2604, 2605, 4289, 4291, 4340, 4341, 4342, 6260, 6261, 8343, 10290, 14341 } },
	[4226] = { name = "Ulthir", city = "Darnassus", x = 0.554, y = 0.232, items = { 3371, 3372, 8925 } },
	[4228] = { name = "Vaean", city = "Darnassus", items = { 4470, 6217, 11291 } },
	[4229] = { name = "Mythrin'dir", city = "Darnassus", x = 0.610, y = 0.174, items = { 2320, 2321, 2324, 2325, 2604, 2605, 2678, 2692, 2880, 3371, 3372, 3466, 3713, 3857, 4289, 4291, 4340, 4341, 4342, 4399, 4400, 6217, 6260, 6530, 8343 } },
	[4241] = { name = "Mydrannul", city = "Darnassus", items = { 4470 } },
}
for _, v in pairs(Vd.KNOWN) do
	local set = {}
	for _, id in ipairs(v.items) do set[id] = true end
	v.items, v.seed = set, true
end
Vd.CITY_MAPS = { ["Orgrimmar"] = 1454, ["Thunder Bluff"] = 1456, ["Undercity"] = 1458, ["Stormwind City"] = 1453,
	["Ironforge"] = 1455, ["Darnassus"] = 1457 }
-- the capitals of the other faction: their shipped sellers are left out
Vd.SIDE = { ["Orgrimmar"] = "Horde", ["Thunder Bluff"] = "Horde", ["Undercity"] = "Horde",
	["Stormwind City"] = "Alliance", ["Ironforge"] = "Alliance", ["Darnassus"] = "Alliance" }
local function OtherSide(city)
	local mine = UnitFactionGroup and UnitFactionGroup("player")
	return (mine == "Horde" or mine == "Alliance") and Vd.SIDE[city] and Vd.SIDE[city] ~= mine or false
end
function Vd.CityMap(city)
	if not city then return nil end
	local learned = CB.db and CB.db.cityMaps and CB.db.cityMaps[city]
	return learned or Vd.CITY_MAPS[city]
end
-- standing in a capital: its map ID as this client numbers it, kept for the shipped sellers
function Vd.LearnCity()
	if not (CB.db and C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo) then return end
	local map = C_Map.GetBestMapForUnit("player")
	local info = map and C_Map.GetMapInfo(map)
	if info and info.name and Vd.CITY_MAPS[info.name] then
		CB.db.cityMaps = type(CB.db.cityMaps) == "table" and CB.db.cityMaps or {}
		CB.db.cityMaps[info.name] = map
	end
end

CB.AddOption({ key = "vendorFind", kind = "check", label = "Vendor finder", default = true,
	help = "When you leave the auction house and the queue still needs goods a vendor sells (thread, dye, vials), a box pops up: what you need, how many, who sells it, a map pin to the nearest seller (set by itself) and a Ping button that targets and pings that vendor once you are near. Crafting Buddy learns who sells what each time you open a vendor." })

local function DB()
	CB.db.vendors = type(CB.db.vendors) == "table" and CB.db.vendors or {}
	return CB.db.vendors
end

local function NpcID(guid)
	if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then return nil end
	local kind, _, _, _, _, id = strsplit("-", guid)
	if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
	return tonumber(id)
end

-- the map you are on: the city's own when you stand in a part of it that has a map to itself
function Vd.HereMap()
	local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	local at = map
	for _ = 1, 4 do
		local info = at and C_Map.GetMapInfo and C_Map.GetMapInfo(at)
		if not info then break end
		if Vd.CITY_MAPS[info.name] then return at end
		at = info.parentMapID
	end
	return map or Vd.CityMap(GetRealZoneText and GetRealZoneText())
end
-- where you stand: map, x, y (0..1); the map alone when the game gives no place on it
function Vd.Here()
	local map = Vd.HereMap()
	local pos = map and C_Map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
	if not pos then return map end
	local x, y = pos:GetXY()
	return map, x, y
end

-- a vendor's window opened: remember who it is, where, and what it sells
function Vd.Learn()
	if not (CB.db and GetMerchantNumItems) then return end
	local id = NpcID(UnitGUID and UnitGUID("npc"))
	local name = UnitName and UnitName("npc")
	if not (id and type(name) == "string") or (issecretvalue and issecretvalue(name)) then return end
	local v = DB()[id] or { items = {} }
	v.name, v.t = name, time()
	local map, x, y = Vd.Here()
	if map then v.map, v.x, v.y = map, x, y end
	v.items = {}
	for i = 1, GetMerchantNumItems() or 0 do
		local item = GetMerchantItemID and GetMerchantItemID(i)
		if item then v.items[item] = true end
	end
	DB()[id] = v
	if Vd.frame and Vd.frame:IsShown() then Vd.Draw() end
end
CB.On("MERCHANT_SHOW", function() if CB.paused then return end Vd.LearnCity(); Vd.Learn() end)
CB.On("ZONE_CHANGED_NEW_AREA", function() if CB.paused then return end Vd.LearnCity() end)
CB.On("AUCTION_HOUSE_SHOW", function() if CB.paused then return end Vd.LearnCity() end)

local function Place(v, vmap)
	if v.city then return v.city end
	for city in pairs(Vd.CITY_MAPS) do if vmap and Vd.CityMap(city) == vmap then return city end end
	local info = vmap and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(vmap)
	return info and info.name or nil
end

-- every vendor known to sell an item: { id, name, map, x, y, here, dist, place }: this map's nearest first, then the rest
function Vd.Sellers(item)
	local out = {}
	local map, px, py = Vd.Here()
	local function add(id, v)
		if v.items and v.items[item] then
			local d
			local vmap = v.map or Vd.CityMap(v.city)
			if map and vmap == map and v.x and px then d = math.sqrt((v.x - px) ^ 2 + (v.y - py) ^ 2) end
			out[#out + 1] = { id = id, name = v.name, map = vmap, x = v.x, y = v.y, dist = d, here = (map and vmap == map) or false,
				place = Place(v, vmap), city = v.city, seed = v.seed }
		end
	end
	local seen = {}
	for id, v in pairs(CB.db and DB() or {}) do add(id, v); seen[id] = true end
	for id, v in pairs(Vd.KNOWN) do if not seen[id] and not OtherSide(v.city) then add(id, v) end end
	table.sort(out, function(a, b)
		if a.here ~= b.here then return a.here end
		if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
		if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
		return (a.name or "") < (b.name or "")
	end)
	return out
end

-- (0.76.0, Jon: "still showing undercity vendors even though I'm in orgrimmar") the sellers where you are; those of
-- other places only when nobody here is known to sell it
function Vd.Local(sellers)
	local out = {}
	for _, s in ipairs(sellers) do if s.here then out[#out + 1] = s end end
	return #out > 0 and out or sellers
end

-- what the queue still needs from vendors: { id, left, sellers }
function Vd.Needs()
	local O = CB.Order
	if not O then return {} end
	O.Build()
	local out = {}
	for _, l in ipairs(O.lines) do
		if O.FromVendor(l) then
			out[#out + 1] = { id = l.id, left = l.left, sellers = Vd.Local(Vd.Sellers(l.id)) }
		end
	end
	return out
end

-- the vendors to visit, nearest first: each with the needed items it sells
function Vd.Stops(needs)
	local by, list = {}, {}
	for _, n in ipairs(needs) do
		for _, s in ipairs(n.sellers) do
			local st = by[s.id]
			if not st then st = { v = s, items = {} }; by[s.id] = st; list[#list + 1] = st end
			st.items[#st.items + 1] = n.id
		end
	end
	-- (0.44.0, Jon) fewest stops first: the vendor who sells the most of what is still needed (nearest on a tie),
	-- then the next for what is left, and so on. One vendor with everything beats a nearer one with part of it.
	-- (0.76.0) vendors where you are come before any elsewhere, however much those sell
	local function nearer(a, b)
		if (a.v.dist ~= nil) ~= (b.v.dist ~= nil) then return a.v.dist ~= nil end
		if a.v.dist and b.v.dist and a.v.dist ~= b.v.dist then return a.v.dist < b.v.dist end
		return false
	end
	local left, route, used = {}, {}, {}
	for _, n in ipairs(needs) do if #n.sellers > 0 then left[n.id] = true end end
	while next(left) do
		local best, bestItems
		for _, st in ipairs(list) do
			if not used[st] then
				local items = {}
				for _, id in ipairs(st.items) do if left[id] then items[#items + 1] = id end end
				local here, bestHere = st.v.here and true or false, best and best.v.here and true or false
				local wins = not best
				if best and here ~= bestHere then wins = here
				elseif best then wins = #items > #bestItems or (#items == #bestItems and nearer(st, best)) end
				if #items > 0 and wins then
					best, bestItems = st, items
				end
			end
		end
		if not best then break end
		used[best] = true
		for _, id in ipairs(bestItems) do left[id] = nil end
		route[#route + 1] = { v = best.v, items = bestItems, all = best.items }
	end
	-- the others after the route, nearest first, for "Next vendor"
	local rest = {}
	for _, st in ipairs(list) do if not used[st] then rest[#rest + 1] = st end end
	table.sort(rest, function(a, b)
		local ah, bh = a.v.here and true or false, b.v.here and true or false
		if ah ~= bh then return ah end
		if nearer(a, b) then return true end if nearer(b, a) then return false end
		return #a.items > #b.items
	end)
	for _, st in ipairs(rest) do route[#route + 1] = st end
	return route
end

-- the map pin and the game's arrow to a vendor
function Vd.Pin(v)
	-- (its place not known: an earlier pin of ours would point at another vendor)
	if v and not v.x and Vd.pinned and C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint); Vd.pinned = nil end
	if not (v and v.map and v.x and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then return false end
	if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(v.map) then return false end
	local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(v.map, v.x, v.y))
	if ok then Vd.pinned = true end
	if ok and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
	return ok
end

function Vd.Macro(name)
	return table.concat({ "/cleartarget", "/targetexact " .. name, "/ping [@target,exists] 3" }, "\n")
end

-------------------------------------------------------------------------------
-- The box
-------------------------------------------------------------------------------

local VW, ROWS, ROW_H, ROWS_Y = 560, 10, 18, -96
local win = UI.Window("CraftingBuddyVendors", { title = "Vendor finder: what to buy from vendors", width = VW, height = -ROWS_Y + ROWS * ROW_H + 40, x = 300, y = 120, secure = true })
Vd.frame = win
local vui = { rows = {} }

local function Locked() return InCombatLockdown and InCombatLockdown() end

do
	local ping = CreateFrame("Button", "CraftingBuddyVendorPing", win, "SecureActionButtonTemplate,UIPanelButtonTemplate")
	ping:SetSize(150, 24)
	ping:SetPoint("TOPLEFT", 12, -30)
	ping:SetText("Ping")
	ping:RegisterForClicks("LeftButtonUp")
	ping:SetAttribute("type", "macro")
	ping:SetAttribute("useOnKeyDown", false)
	ping:SetScript("PostClick", function()
		local st = vui.stop
		if not st then return end
		local hit = UnitExists("target") and UnitName("target") == st.v.name
		if not hit then Print("%s is not in sight: %s, then Ping again.", st.v.name, st.v.x and "follow the map arrow" or "its spot is not known yet: ask a guard or look around") end
	end)
	UI.Tip(ping, function()
		local st = vui.stop
		return st and ("Targets %s and pings them so you can see where they stand. They must be near enough to be in sight; each ping needs its own click. The map arrow points the way until then."):format(st.v.name)
			or "No vendor known yet for what you need: open a vendor that sells it once and Crafting Buddy remembers."
	end)
	vui.ping = ping
	local nx = UI.Button(win, "CraftingBuddyVendorNext", "Next vendor", 100, function() Vd.Next() end,
		"The next vendor that sells something you need, nearest first: the map arrow and the Ping button go to it.")
	nx:SetPoint("LEFT", ping, "RIGHT", 8, 0)
	local pin = UI.Button(win, "CraftingBuddyVendorPin", "Map pin", 80, function() if vui.stop then Vd.Pin(vui.stop.v) end end,
		"Puts the map pin and the arrow on this vendor again.")
	pin:SetPoint("LEFT", nx, "RIGHT", 8, 0)
	vui.next = UI.Text(win, "GameFontHighlight", "TOPLEFT", 12, -60, "")
	vui.next:SetPoint("RIGHT", win, "RIGHT", -12, 0); vui.next:SetJustifyH("LEFT"); vui.next:SetWordWrap(false)
	local heads, hs = { { "Item", 0, 170 }, { "Need", 175, 40, "RIGHT" }, { "Sold by (nearest first)", 225, 310 } }, {}
	for k, h in ipairs(heads) do
		local t = UI.Text(win, "GameFontNormalSmall", "TOPLEFT", 12 + h[2], ROWS_Y + 14, h[1])
		t:SetWidth(h[3]); t:SetJustifyH(h[4] or "LEFT")
		hs[k] = t
	end
	vui.columns = select(2, ...).Columns.New({ id = "vendors", name = "Vendor finder", win = win, y = ROWS_Y + 13, cols = heads })
	vui.columns:Head(hs)
end

local function Row(i)
	if vui.rows[i] then return vui.rows[i] end
	local row = CreateFrame("Frame", "CraftingBuddyVendorRow" .. i, win)
	row:SetSize(VW - 24, ROW_H)
	row:SetPoint("TOPLEFT", 12, ROWS_Y - (i - 1) * ROW_H)
	row.cells = {}
	for k, c in ipairs({ { 0, 170 }, { 175, 40, "RIGHT" }, { 225, 310 } }) do
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("LEFT", c[1], 0); fs:SetWidth(c[2]); fs:SetJustifyH(c[3] or "LEFT"); fs:SetWordWrap(false)
		row.cells[k] = fs
	end
	vui.columns:Row(row.cells)
	vui.rows[i] = row
	return row
end

local function Dist(v)
	if v.dist then return ("%d yd"):format(math.floor(v.dist * 1000 + 0.5)) end
	return v.here and "here, spot not known" or v.place or "other zone"
end -- (a rough guess: a city map is about 1000 yards across)

function Vd.Draw()
	if not (CB.db and win:IsShown()) then return end
	local needs = Vd.Needs()
	vui.stops = Vd.Stops(needs)
	if Vd.pick > #vui.stops then Vd.pick = 1 end
	vui.stop = vui.stops[Vd.pick]
	for i = 1, ROWS do
		local n = needs[i]
		local row = vui.rows[i] or (n and Row(i))
		if n then
			row.cells[1]:SetText(CB.ItemLabel(n.id))
			row.cells[2]:SetText(tostring(n.left))
			local names = {}
			for k, s in ipairs(n.sellers) do
				if k > 3 then names[#names + 1] = ("+%d more"):format(#n.sellers - 3) break end
				names[#names + 1] = ("%s (%s)"):format(s.name, Dist(s))
			end
			row.cells[3]:SetText(#names > 0 and table.concat(names, ", ") or "|cffff8800no seller known yet: open one vendor that sells it once|r")
			row:Show()
		elseif row then
			row:Hide()
		end
	end
	if #needs == 0 then
		vui.next:SetText("|cff00ff00Nothing left to buy from vendors.|r")
	elseif vui.stop then
		local labels = {}
		for _, id in ipairs(vui.stop.items) do labels[#labels + 1] = CB.ItemLabel(id) end
		vui.next:SetText(("Go to |cffffffff%s|r (%s, %d of %d): %s"):format(vui.stop.v.name, Dist(vui.stop.v), Vd.pick, #vui.stops, table.concat(labels, ", ")))
	else
		vui.next:SetText("|cffff8800No seller known yet.|r Open any vendor that sells these once, and Crafting Buddy remembers who and where.")
	end
	-- (the secure button's macro: not in combat; it is set when combat ends)
	if Locked() then Vd.afterCombat = true
	else
		vui.ping:SetAttribute("macrotext", vui.stop and Vd.Macro(vui.stop.v.name) or nil)
		vui.ping:SetText(vui.stop and ("Ping " .. vui.stop.v.name) or "Ping")
		vui.ping:SetEnabled(vui.stop ~= nil)
	end
end
CB.On("PLAYER_REGEN_ENABLED", function() if CB.paused then return end if Vd.afterCombat then Vd.afterCombat = nil; Vd.Draw() end end)
UI.OnShow(win, function() Vd.Draw() end)
CB.On("BAG_UPDATE_DELAYED", function() if CB.paused then return end if win:IsShown() then Vd.Draw() end end)
CB.On("MERCHANT_CLOSED", function() if CB.paused then return end if win:IsShown() then Vd.Draw() end end)

function Vd.Next()
	if not vui.stops or #vui.stops == 0 then Print("no vendor known yet for what you need.") return end
	Vd.pick = Vd.pick % #vui.stops + 1
	Vd.Draw()
	if vui.stop then Vd.Pin(vui.stop.v) end
end

-- open the box (and pin the nearest seller)
function Vd.Open(quiet, always)
	local needs = Vd.Needs()
	if #needs == 0 and not always then if not quiet then Print("nothing to buy from vendors now.") end return false end
	if Locked() then Vd.afterCombat = true end
	Vd.pick = 1
	win:Show()
	if vui.stop then Vd.Pin(vui.stop.v) end
	return true
end
CB.On("AUCTION_HOUSE_CLOSED", function()
	if CB.paused then return end
	if not (CB.db and CB.S().vendorFind) then return end
	CB.After(0.5, function() Vd.Open(true) end)
end)
-- (0.76.0) another zone while the box is open: its vendors, and the pin on the first of them
CB.On("ZONE_CHANGED_NEW_AREA", function()
	if CB.paused or not win:IsShown() then return end
	CB.After(1, function()
		if CB.paused or not win:IsShown() then return end
		Vd.pick = 1
		Vd.Draw()
		if vui.stop then Vd.Pin(vui.stop.v) end
	end)
end)
-- (0.42.1) opened by hand (shift-click on the minimap button, /cb vendors): always, saying when nothing is needed
function Vd.Toggle() if win:IsShown() then win:Hide() else Vd.Open(false, true) end end
CB.Command("vendors", function() Vd.Toggle() end, "vendors - the vendor finder: what to buy from vendors, who sells it, ping and map pin")
CB.Window.AddButton("CraftingBuddyVendorsButton", "Vendors", 70, function() Vd.Toggle() end, "The vendor finder: what the queue needs from vendors, who sells it, a map pin and a Ping button.")
