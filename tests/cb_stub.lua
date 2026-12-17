-- Crafting Buddy's additions to the fake client (wow_stub.lua, copied unchanged from Item Sniper 1.164.0). Loaded
-- right after it. Each addition says where the knowledge comes from; marked (CB).
local W = WOWSTUB

-- (CB) items the crafting tests use. 2996 is Bolt of Linen Cloth in the game.
W.items[2996].name = "Bolt of Linen Cloth"
W.items[2320] = { name = "Coarse Thread", commodity = true, ilvl = 5 }
W.items[4344] = { name = "Brown Linen Shirt", equipment = true, ilvl = 7 }
W.items[4338] = { name = "Mageweave Cloth", commodity = true, ilvl = 40 }
W.items[4339] = { name = "Bolt of Mageweave", commodity = true, ilvl = 45 }
W.items[10024] = { name = "Black Mageweave Gloves", equipment = true, ilvl = 46 }
W.items[2321] = { name = "Fine Thread", commodity = true, ilvl = 15 }

function W.slash(msg) SlashCmdList.CRAFTINGBUDDY(msg) end

-- (CB) the settings panel's canvas page (Blizzard_Settings_Shared, forever branch [source]): a frame of the addon's
-- own shown as the category's page
function Settings.RegisterCanvasLayoutCategory(frame, name)
	local c = { name = name, ID = 2000 + #W.settings.categories, frame = frame, canvas = true }
	function c:GetID() return self.ID end
	function c:GetName() return self.name end
	W.settings.categories[#W.settings.categories + 1] = c
	return c
end

-- (CB) your professions (GetProfessions / GetProfessionInfo [source]): W.profs = { { name, rank, max, line }, ... },
-- the first two primaries, then secondaries; nil where there is none
W.profs = {}
function GetProfessions()
	local out = {}
	for i = 1, 7 do out[i] = W.profs[i] and i or nil end
	return out[1], out[2], out[3], out[4], out[5], out[6], out[7]
end
function GetProfessionInfo(i)
	local p = W.profs[i]
	if not p then return nil end
	return p.name, 1, p.rank or 1, p.max or 75, 0, 0, p.line, 0, 0, 0, p.name
end

-- (CB) the open profession window (C_TradeSkillUI, as Forever's API documentation has it [doc]):
-- W.trade = { name, skill, max, line, recipes = { [id] = { info = GetRecipeInfo, sch = GetRecipeSchematic, reqs } } }
-- or nil while no profession window is open. CraftRecipe logs to W.crafted and, unless W.craftFails, plays the
-- cast: UNIT_SPELLCAST_SUCCEEDED per craft, reagents out of the bags and the output in (W.craftTime apart).
W.crafted = {}
C_TradeSkillUI = {
	GetBaseProfessionInfo = function() local t = W.trade; return t and { professionName = t.name, skillLevel = t.skill, maxSkillLevel = t.max, professionID = t.line } or {} end,
	GetAllRecipeIDs = function()
		local ids = {}
		for id in pairs(W.trade and W.trade.recipes or {}) do ids[#ids + 1] = id end
		table.sort(ids)
		return ids
	end,
	GetRecipeInfo = function(id) local r = W.trade and W.trade.recipes[id]; return r and r.info end,
	GetRecipeSchematic = function(id) local r = W.trade and W.trade.recipes[id]; return r and r.sch end,
	GetRecipeRequirements = function(id) local r = W.trade and W.trade.recipes[id]; return r and r.reqs or {} end,
	IsTradeSkillLinked = function() return false end,
	IsTradeSkillGuild = function() return false end,
	IsNPCCrafting = function() return false end,
	IsTradeSkillReady = function() return W.trade ~= nil end,
	GetCraftableCount = function(id) return W.craftable and W.craftable[id] or 0 end,
	-- (CB) a craft: logged to W.crafted; unless W.craftFails, each cast takes its reagents out of the bags, puts the
	-- output in and fires UNIT_SPELLCAST_SUCCEEDED for the player at once (no cast time in the stub)
	CraftRecipe = function(id, n)
		n = n or 1
		W.crafted[#W.crafted + 1] = { id = id, n = n, hw = W.hw }
		local r = W.trade and W.trade.recipes[id]
		if not r or W.craftFails then return end
		for i = 1, n do
			for _, slot in ipairs(r.sch.reagentSlotSchematics) do
				if slot.required then W.takeFromBags(slot.reagents[1].itemID, slot.quantityRequired) end
			end
			W.giveToBags(r.sch.outputItemID, r.sch.quantityMin or 1)
			W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. id .. "-" .. i, id)
		end
		W.fire("BAG_UPDATE_DELAYED")
	end,
}
-- (CB) helpers that build a recipe as the game hands it over
function W.recipe(id, name, out, make, slots, extra)
	local rs = {}
	for _, s in ipairs(slots) do
		local reagents = {}
		for _, item in ipairs(type(s[1]) == "table" and s[1] or { s[1] }) do reagents[#reagents + 1] = { itemID = item } end
		rs[#rs + 1] = { reagents = reagents, quantityRequired = s[2], required = not s.optional }
	end
	local info = { name = name, learned = true, recipeID = id, relativeDifficulty = extra and extra.diff or 1, numSkillUps = 1, canSkillUp = true }
	if extra and extra.learned == false then info.learned = false end
	return { info = info, sch = { outputItemID = out, quantityMin = make or 1, reagentSlotSchematics = rs }, reqs = extra and extra.reqs }
end
function W.openTrade(t) W.trade = t; W.fire("TRADE_SKILL_SHOW"); W.run(3) end
function W.closeTrade() W.trade = nil; W.fire("TRADE_SKILL_CLOSE") end

-- (CB) put units in the bags as one stack, without the event (a test fires it when it wants)
function W.setBag(itemID, qty)
	W.takeFromBags(itemID, W.bagCount(itemID))
	for _, slots in pairs(W.bags) do for i = #slots, 1, -1 do if slots[i] == itemID then table.remove(slots, i) end end end
	if qty and qty > 0 then
		W.bags[1] = W.bags[1] or {}
		W.bagCounts = W.bagCounts or {}
		W.bagCounts[1] = W.bagCounts[1] or {}
		W.bags[1][#W.bags[1] + 1] = itemID
		W.bagCounts[1][#W.bags[1]] = qty
	end
end

-- (0.28.0) the vendor finder: the NPC you talk to, the map and where you stand, map pins
W.npc = nil -- { name, id }
W.where = { map = 1453, x = 0.5, y = 0.5 }
local unitName = UnitName
function UnitName(unit)
	if unit == "npc" then return W.npc and W.npc.name end
	if unit == "target" then return W.target end
	return unitName(unit)
end
function UnitExists(unit) if unit == "target" then return W.target ~= nil end return unit == "player" end
function UnitGUID(unit) if unit == "npc" and W.npc then return ("Creature-0-1-0-1-%d-0000"):format(W.npc.id) end end
if not strsplit then
	function strsplit(sep, s)
		local out = {}
		for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%-", "%%-")) do out[#out + 1] = part end
		return unpack(out)
	end
end
UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { uiMapID = map, x = x, y = y } end }
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() return W.where.map end
C_Map.GetPlayerMapPosition = function() local w = W.where; return { GetXY = function() return w.x, w.y end } end
C_Map.CanSetUserWaypointOnMap = function() return true end
C_Map.SetUserWaypoint = function(p) W.waypoint = p end
C_SuperTrack = { SetSuperTrackedUserWaypoint = function(on) W.tracked = on end }
