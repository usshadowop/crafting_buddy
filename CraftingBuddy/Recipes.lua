--[[
	Crafting Buddy  -  your recipes: read from the open profession window, kept per character, and the queue of
	what you want to make (ported from Item Sniper's Craft.lua, 1.164.0: Craft.read, Craft.recipeFrom,
	Craft.syncProfs, Craft.craftable, Craft.makers, hidden recipes).

	* The game hands an addon a profession's recipes only while that profession's window is open [game, 1.60.1]. So
	  each profession is read half a second after TRADE_SKILL_SHOW / TRADE_SKILL_LIST_UPDATE /
	  TRADE_SKILL_DATA_SOURCE_CHANGED and kept in CraftingBuddyDB.chars[Name-Realm].profs[profession]. Only learned
	  recipes of your own professions (not linked, guild or NPC). A read adds and updates, never drops (the window's
	  filters hide some).
	* A recipe kept: { name, out, make, reagents = { { id, n, alts, opt } }, diff, ups, station, stationSrc }.
	  station: the crafting station it needs (anvil, forge, ...), from C_TradeSkillUI.GetRecipeRequirements [doc,
	  forever branch; unverified that Forever's server fills it], else from a shipped guess by profession and name
	  (Jon agreed to a table as the fallback, 2026-12-16), stationSrc "game" or "table".
	* Professions are checked against the game's list (GetProfessions, seven returns [source]) at login, on
	  SKILL_LINES_CHANGED and when the window opens: one you no longer have is dropped with its queue.
	* Once, at the first login with Item Sniper's saved data present, its recipes, hidden recipes and vendor prices
	  are copied over (ItemSniperDB.craft), so you need not open every profession again (/cb import repeats it).
	* The queue: a ticked recipe is on it, with how many crafts (its own number, else Crafts of each) and how many
	  are made already. When all are made it leaves the queue by itself (Crafter.lua counts the crafts).
]]

local CB = _G.CraftingBuddy
local R = {}
CB.Recipes = R
local Print = CB.Print

-------------------------------------------------------------------------------
-- Reading the open profession
-------------------------------------------------------------------------------

-- What the game says a recipe needs to stand at: the first requirement of type SpellFocus (0) [doc]. nil when the
-- call is missing or says nothing.
function R.StationFromGame(id)
	local T = C_TradeSkillUI
	if not (T and T.GetRecipeRequirements) then return nil end
	local ok, reqs = pcall(T.GetRecipeRequirements, id)
	if not ok or type(reqs) ~= "table" then return nil end
	for _, r in ipairs(reqs) do
		if type(r) == "table" and (r.type == 0 or r.type == nil) and type(r.name) == "string" and r.name ~= "" then return r.name end
	end
	return nil
end

-- (0.45.0) Is the player at the recipe's station now? The requirement's "met" [doc]: true or false; nil when the
-- game says nothing (no profession window open, or the call is missing).
function R.StationMet(id)
	local T = C_TradeSkillUI
	if not (T and T.GetRecipeRequirements) then return nil end
	local ok, reqs = pcall(T.GetRecipeRequirements, id)
	if not ok or type(reqs) ~= "table" then return nil end
	for _, r in ipairs(reqs) do
		if type(r) == "table" and (r.type == 0 or r.type == nil) and type(r.name) == "string" and r.name ~= "" and r.met ~= nil then return r.met and true or false end
	end
	return nil
end

-- The shipped fallback: a guess by profession and recipe name [unverified: built from what the vanilla-era
-- professions are generally known to need, not read from Forever; the game's own answer wins when it has one].
R.STATION_RULES = {
	{ prof = "blacksmithing", except = { "sharpening stone", "weightstone", "grinding stone" }, station = "Anvil" },
	{ prof = "mining", name = "^smelt", station = "Forge" },
	{ prof = "cooking", station = "Cooking Fire" },
	{ prof = "alchemy", name = "^flask of", station = "Alchemy Lab" },
	{ prof = "tailoring", name = "mooncloth", station = "Moonwell" },
}
function R.StationGuess(profName, recipeName)
	local p, n = (profName or ""):lower(), (recipeName or ""):lower()
	for _, rule in ipairs(R.STATION_RULES) do
		if p == rule.prof and (not rule.name or n:find(rule.name)) then
			local skip = false
			for _, e in ipairs(rule.except or {}) do if n:find(e, 1, true) then skip = true end end
			if not skip then return rule.station end
		end
	end
	return nil
end

-- A recipe as kept, from the game's recipe info and schematic. Every reagent slot: its first reagent, how many,
-- the other reagents that can fill it (alts), and whether it is optional (the schematic's "required" is false).
function R.RecipeFrom(info, sch, id, profName)
	local reagents = {}
	for _, slot in ipairs(type(sch) == "table" and sch.reagentSlotSchematics or {}) do
		local n = tonumber(slot.quantityRequired) or 0
		local ids = {}
		for _, r in ipairs(slot.reagents or {}) do if r.itemID then ids[#ids + 1] = r.itemID end end
		if n > 0 and #ids > 0 then
			local alts
			if #ids > 1 then alts = {}; for i = 2, #ids do alts[#alts + 1] = ids[i] end end
			reagents[#reagents + 1] = { id = ids[1], n = n, alts = alts, opt = (slot.required == false) or nil }
		end
	end
	-- relativeDifficulty: 0 optimal, 1 medium, 2 easy, 3 trivial [doc]; canSkillUp false is trivial
	local diff = tonumber(info.relativeDifficulty)
	if info.canSkillUp == false then diff = 3 end
	local rec = { name = info.name, out = type(sch) == "table" and sch.outputItemID or nil,
		make = type(sch) == "table" and tonumber(sch.quantityMin) or 1, reagents = reagents,
		diff = diff, ups = tonumber(info.numSkillUps) }
	if rec.make and rec.make < 1 then rec.make = 1 end
	local st = id and R.StationFromGame(id)
	if st then rec.station, rec.stationSrc = st, "game"
	else
		st = R.StationGuess(profName, info.name)
		if st then rec.station, rec.stationSrc = st, "table" end
	end
	return rec
end

-- Reads the profession whose window is open. Returns its name, how many recipes it has now, how many are new, how
-- many IDs the game listed and how many were learned; nil when no profession of your own can be read.
function R.Read()
	local T = C_TradeSkillUI
	if not (CB.db and T and T.GetBaseProfessionInfo and T.GetRecipeInfo and T.GetRecipeSchematic) then return nil end
	if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild()) or (T.IsNPCCrafting and T.IsNPCCrafting()) then return nil end
	if T.IsTradeSkillReady and not T.IsTradeSkillReady() then return nil end
	local prof = T.GetBaseProfessionInfo()
	local pname = prof and prof.professionName
	if type(pname) ~= "string" or pname == "" then return nil end
	local skill, max = prof.skillLevel, prof.maxSkillLevel
	if not (tonumber(skill) and skill > 0) and T.GetChildProfessionInfo then
		local child = T.GetChildProfessionInfo()
		if type(child) == "table" and tonumber(child.skillLevel) and child.skillLevel > 0 then skill, max = child.skillLevel, child.maxSkillLevel end
	end
	local ids = T.GetAllRecipeIDs and T.GetAllRecipeIDs() or nil
	local from = "GetAllRecipeIDs"
	if type(ids) ~= "table" or #ids == 0 then ids, from = T.GetFilteredRecipeIDs and T.GetFilteredRecipeIDs() or {}, "GetFilteredRecipeIDs" end
	local ch = CB.Char()
	local p = ch.profs[pname]
	if type(p) ~= "table" then p = { recipes = {} }; ch.profs[pname] = p end
	if type(p.recipes) ~= "table" then p.recipes = {} end
	p.skill, p.max, p.at = skill, max, time()
	p.line = tonumber(prof.professionID) or p.line
	local new, learned = 0, 0
	for _, id in ipairs(ids) do
		local info = T.GetRecipeInfo(id)
		if type(info) == "table" and info.learned and not info.isDummyRecipe then
			learned = learned + 1
			if not p.recipes[id] then new = new + 1 end
			p.recipes[id] = R.RecipeFrom(info, T.GetRecipeSchematic(id, false), id, pname)
		end
	end
	local n = 0
	for _ in pairs(p.recipes) do n = n + 1 end
	R.lastRead = { prof = pname, ids = #ids, learned = learned, from = from, at = time() }
	R.Changed()
	return pname, n, new, #ids, learned
end

do -- read a moment after the profession window opens or changes (its list arrives in pieces)
	local due, last, warned = nil, -10, {}
	local f = CreateFrame("Frame")
	for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRADE_SKILL_CLOSE" }) do pcall(f.RegisterEvent, f, e) end
	f:SetScript("OnEvent", function(_, event)
		if CB.paused and event ~= "TRADE_SKILL_CLOSE" then return end -- (0.16.0: paused, only the close is noted)
		if event == "TRADE_SKILL_CLOSE" then due = nil; R.open = nil else due = GetTime() + 0.5; R.open = true end
	end)
	f:SetScript("OnUpdate", function()
		if CB.paused or not due or GetTime() < due or GetTime() - last < 2 then return end
		due, last = nil, GetTime()
		R.SyncProfs()
		local pname, n, new, nIDs, learned = R.Read()
		if pname and new > 0 then
			Print("%s read, %d recipe(s) known (%d new). /cb opens the list.", pname, n, new)
		elseif pname and learned == 0 and n == 0 and not warned[pname] then
			warned[pname] = true
			Print("|cffff8800%s is open but no learned recipe came back (the game listed %d). With the window still open, type /cb check and send what it prints.|r", pname, nIDs or 0)
		end
	end)
end

-- Your professions as the game lists them now: a saved one the game no longer lists is dropped with its queue; a
-- listed one's skill is brought up to date. Nothing is dropped when the game lists none (not loaded yet).
function R.SyncProfs()
	if not (CB.db and type(GetProfessions) == "function" and type(GetProfessionInfo) == "function") then return {} end
	local idx = { GetProfessions() }
	local names, lines, n = {}, {}, 0
	for i = 1, 7 do
		local index = idx[i]
		if index then
			local name, _, rank, maxRank, _, _, line, _, _, _, lineName = GetProfessionInfo(index)
			if type(name) == "string" and name ~= "" then
				n = n + 1
				names[name] = { skill = tonumber(rank), max = tonumber(maxRank), line = tonumber(line) }
				if type(lineName) == "string" and lineName ~= "" then names[lineName] = names[name] end
				if tonumber(line) then lines[tonumber(line)] = names[name] end
			end
		end
	end
	if n == 0 then return {} end
	local ch = CB.Char()
	local dropped = {}
	for pname, p in pairs(ch.profs) do
		local now = names[pname] or (p.line and lines[p.line])
		if now then
			if now.skill and now.skill > 0 then p.skill, p.max = now.skill, now.max or p.max end
			if now.line then p.line = now.line end
		else
			dropped[#dropped + 1] = pname
			for id in pairs(p.recipes or {}) do ch.queue[id] = nil end
			ch.profs[pname] = nil
		end
	end
	if #dropped > 0 then
		table.sort(dropped)
		Print("%s no longer has %s: its recipes are off the list (open its window again if you learn it back).", CB.CharKey(), table.concat(dropped, ", "))
	end
	R.Changed()
	return dropped
end
CB.On("SKILL_LINES_CHANGED", function() R.SyncProfs() end)
CB.On("CB_LOGIN", function() R.SyncProfs() end)

-- professions the game lists that have never been read on this character (the "open these once" banner)
function R.Unread()
	if not (CB.db and type(GetProfessions) == "function" and type(GetProfessionInfo) == "function") then return {} end
	local ch = CB.Char()
	local out = {}
	local idx = { GetProfessions() }
	for i = 1, 7 do
		if idx[i] then
			local name = GetProfessionInfo(idx[i])
			-- (fishing has no recipes; first aid, cooking and the primaries do)
			if type(name) == "string" and name ~= "" and not ch.profs[name] and name:lower() ~= "fishing" then out[#out + 1] = name end
		end
	end
	table.sort(out)
	return out
end

-- something about the recipes or the queue changed: the windows draw again (once per frame at most)
function R.Changed()
	CB.Fire("CB_RECIPES")
end

-------------------------------------------------------------------------------
-- Looking recipes up
-------------------------------------------------------------------------------

-- every recipe of a character: calls fn(recipeID, rec, profName) in profession, then name order
function R.Each(fn, charKey)
	if not CB.db then return end
	local ch = CB.Char(charKey)
	local names = {}
	for pname in pairs(ch.profs) do names[#names + 1] = pname end
	table.sort(names)
	for _, pname in ipairs(names) do
		local ids = {}
		for id in pairs(ch.profs[pname].recipes or {}) do ids[#ids + 1] = id end
		table.sort(ids)
		for _, id in ipairs(ids) do fn(id, ch.profs[pname].recipes[id], pname) end
	end
end

-- a recipe of this character by ID: rec, profession
function R.Get(id)
	if not CB.db then return nil end
	for pname, p in pairs(CB.Char().profs) do
		local rec = p.recipes and p.recipes[id]
		if rec then return rec, pname end
	end
	return nil
end

-- a recipe by its name (no case; the start of a name will do when it is the only one): { id, rec, prof }
function R.Find(name)
	name = CB.Trim(name):lower()
	if name == "" then return nil end
	local exact, starts, nStarts = nil, nil, 0
	R.Each(function(id, rec, pname)
		local n = (rec.name or ""):lower()
		if n == name then exact = exact or { id = id, rec = rec, prof = pname }
		elseif n:find(name, 1, true) == 1 then starts = { id = id, rec = rec, prof = pname }; nStarts = nStarts + 1 end
	end)
	if exact then return exact end
	if nStarts == 1 then return starts end
	return nil, nStarts
end

-- The recipes of this character that make an item: [itemID] = { recipeID, rec, prof }. When two make the same item,
-- the one that makes it cheapest (Prices.MakeCost) is kept, else the first met.
function R.Makers()
	local makers = {}
	R.Each(function(id, rec, pname)
		if rec.out and (rec.make or 1) > 0 then
			local was = makers[rec.out]
			if not was then
				makers[rec.out] = { recipeID = id, rec = rec, prof = pname }
			elseif CB.Prices then
				local a, b = CB.Prices.MakeCost(was.rec, 1, makers), CB.Prices.MakeCost(rec, 1, makers)
				if b and (not a or b < a) then makers[rec.out] = { recipeID = id, rec = rec, prof = pname } end
			end
		end
	end)
	return makers
end

-- Is the item what a recipe of any of your characters makes? (account-wide: the sales and the ledger are too)
function R.IsCraftedGood(itemID)
	if not (CB.db and itemID) then return false end
	if not R.outputs or R.outputsAt ~= R.version then
		R.outputs = {}
		for key in pairs(CB.db.chars) do
			for _, p in pairs(CB.Char(key).profs) do
				for _, rec in pairs(p.recipes or {}) do if rec.out then R.outputs[rec.out] = true end end
			end
		end
		R.outputsAt = R.version
	end
	return R.outputs[itemID] and true or false
end
R.version = 0
CB.On("CB_RECIPES", function() R.version = R.version + 1 end)

-- the game's difficulty colours and skill-up icons, by relativeDifficulty
R.DIFF = {
	[0] = { key = "optimal", hex = "ff8040", atlas = "Professions-Icon-Skill-High", text = "orange: a skill point every craft" },
	[1] = { key = "medium", hex = "ffff00", atlas = "Professions-Icon-Skill-Medium", text = "yellow: a skill point most crafts" },
	[2] = { key = "easy", hex = "40c040", atlas = "Professions-Icon-Skill-Low", text = "green: a skill point now and then" },
	[3] = { key = "trivial", hex = "808080", text = "grey: no skill point any more" },
}
function R.Difficulty(rec) return rec and R.DIFF[rec.diff] or nil end

-- How many times a recipe can be made from the bags: the reagent that runs out first decides. A slot other reagents
-- can fill counts them all; an optional slot does not count. Returns the number, the limiting reagent and how many
-- it is short of one more craft; nil for a recipe with no reagents.
function R.Craftable(rec)
	local n, limit, short
	for _, r in ipairs(rec and rec.reagents or {}) do
		if not r.opt and (r.n or 0) > 0 then
			local have = CB.InBags(r.id)
			for _, a in ipairs(r.alts or {}) do have = have + CB.InBags(a) end
			local can = math.floor(have / r.n)
			if not n or can < n then n, limit, short = can, r.id, r.n * (can + 1) - have end
		end
	end
	return n, limit, short
end

-------------------------------------------------------------------------------
-- Hidden recipes and the queue
-------------------------------------------------------------------------------

function R.IsHidden(id) return CB.Char().hidden[id] and true or false end
function R.Hide(id, on)
	local ch = CB.Char()
	if on == nil then on = not ch.hidden[id] end
	ch.hidden[id] = on and true or nil
	if on then ch.queue[id] = nil end
	R.Changed()
	return on
end
function R.HiddenCount()
	local ch = CB.Char()
	local n = 0
	for id in pairs(ch.hidden) do if R.Get(id) then n = n + 1 else ch.hidden[id] = nil end end
	return n
end

-- the queue entry of a recipe, or nil
function R.Queued(id) return CB.Char().queue[id] end
-- (0.30.0, Jon) a queued recipe whose output no longer pays (a loss, or under the Selling minimum) is held: not
-- crafted, and its reagents are not kept for it, so other crafts use them or Selling sells them. It comes back by
-- itself when it pays again. Returns why, or nil. Only for recipes whose output is sold (not a make-first part).
-- (0.40.0, Jon) a recipe whose item binds when picked up: never crafted for sale, stocked or queued
function R.BoP(id)
	local rec = R.Get(id)
	return rec and rec.out and CB.BoP(rec.out) or false
end
R.BOP_WHY = "binds when picked up: Crafting Buddy never crafts it"
-- (0.75.0, Jon: "my tick wins") only what the addon queued by itself is held: a restock (Auto mode, stock targets) or
-- Market profitable. A recipe ticked by hand is bought for and made whatever it earns; R.Warn says when it is under.
local function Unpaid(id)
	local rec = R.Get(id)
	if not (rec and rec.out and CB.Stock and CB.Stock.Pays) then return nil end
	local ok, why = CB.Stock.Pays(rec)
	if ok or why == "no price" then return nil end
	return why or "does not pay"
end
local function ByHand(q) return not (q.restock or q.market) end
function R.Held(id)
	if CB.db and CB.Char().queue[id] and R.BoP(id) then return R.BOP_WHY end
	if not (CB.db and CB.S().holdLoss) then return nil end
	local q = CB.Char().queue[id]
	if not q or ByHand(q) then return nil end
	return Unpaid(id)
end
-- why a recipe ticked by hand would be held if it were not (under the minimum, a loss), or nil
function R.Warn(id)
	local q = CB.db and CB.Char().queue[id]
	if not q or not ByHand(q) or R.BoP(id) then return nil end
	return Unpaid(id)
end
-- how many crafts a queued recipe is for: its own number, else Crafts of each; and whether it has its own
function R.Crafts(id)
	local ch = CB.Char()
	local q = ch.queue[id]
	local own = q and tonumber(q.crafts)
	-- (0.47.0, Jon) the number typed in the Crafts box stays with the recipe, ticked or not
	if not own and not q and ch.autoCount and CB.S().autoOn then own = tonumber(ch.autoCount[id]) end
	if own and own >= 1 then return math.floor(own), true end
	return math.max(1, math.floor(tonumber(CB.S().makeEach) or 1)), false
end
-- crafts still to make of a queued recipe (0 when not queued)
function R.Left(id)
	local q = CB.Char().queue[id]
	if not q then return 0 end
	return math.max(0, R.Crafts(id) - (q.made or 0))
end
-- tick or untick a recipe (on nil: the other way round)
function R.Pick(id, on)
	local ch = CB.Char()
	if on == nil then on = not ch.queue[id] end
	if on and R.BoP(id) then Print("%s %s.", CB.ItemLabel(R.Get(id).out), R.BOP_WHY); on = false end
	if on then ch.queue[id] = ch.queue[id] or { made = 0, at = time() } else ch.queue[id] = nil end
	R.Changed()
	return on
end
-- (0.46.1, Jon: "when auto is enabled I can't untick stuff, it just gets re-ticked") a tick or untick by hand in the
-- main window. Unticked by hand, a recipe is left out of Auto mode until it is ticked by hand again.
function R.UserPick(id)
	local ch = CB.Char()
	ch.autoOff = type(ch.autoOff) == "table" and ch.autoOff or {}
	local on = R.Pick(id)
	if on then ch.autoOff[id] = nil
	elseif CB.S().autoOn then
		ch.autoOff[id] = true
		local rec = R.Get(id)
		Print("%s unticked: Auto mode leaves it out until you tick it again.", rec and rec.name or "?")
	end
	return on
end
function R.AutoOff(id) local t = CB.Char().autoOff; return type(t) == "table" and t[id] or false end
-- Untick all by hand: with Auto mode on, every recipe it unticks is left out of Auto mode too
function R.UserClearQueue()
	local ch = CB.Char()
	if CB.S().autoOn then
		ch.autoOff = type(ch.autoOff) == "table" and ch.autoOff or {}
		for id in pairs(ch.queue) do ch.autoOff[id] = true end
		Print("every recipe unticked: Auto mode leaves them out until you tick them again.")
	end
	R.ClearQueue()
end

-- a recipe's own number of crafts (ticks it); empty or 0 goes back to Crafts of each
function R.SetCrafts(id, text)
	local ch = CB.Char()
	local n = math.floor(tonumber(CB.Trim(text)) or 0)
	ch.autoCount = ch.autoCount or {}
	if n >= 1 and R.BoP(id) then
		Print("%s %s.", CB.ItemLabel(R.Get(id).out), R.BOP_WHY)
	elseif n >= 1 and CB.S().autoOn and not ch.queue[id] then
		-- (0.47.0, Jon) Auto mode: the number is this recipe's own stock count, in place of "Auto keeps"; nothing is ticked
		ch.autoCount[id] = n
		if ch.autoOff then ch.autoOff[id] = nil end
		Print("Auto mode keeps %d of %s.", n, CB.ItemLabel(R.Get(id).out))
	elseif n >= 1 then
		ch.queue[id] = ch.queue[id] or { made = 0, at = time() }
		ch.queue[id].crafts = n
		ch.queue[id].own = nil
	else
		ch.autoCount[id] = nil
		if ch.queue[id] then ch.queue[id].crafts, ch.queue[id].own = nil, nil end
	end
	R.Changed()
end
-- how many recipes are queued, and the crafts left in all
function R.QueueCount()
	local n, crafts = 0, 0
	for id in pairs(CB.Char().queue) do n = n + 1; crafts = crafts + R.Left(id) end
	return n, crafts
end
-- one craft of a queued recipe was made: counted, and the entry leaves the queue when all are made
function R.Made(id, count)
	local q = CB.Char().queue[id]
	if not q then return false end
	q.made = (q.made or 0) + (count or 1)
	if q.made >= R.Crafts(id) then
		CB.Char().queue[id] = nil
		local rec = R.Get(id)
		Print("all %d crafts of %s are made: it is off the queue.", q.made, rec and rec.name or "?")
	end
	R.Changed()
	return true
end
function R.ClearQueue() CB.Char().queue = {}; R.Changed() end

-------------------------------------------------------------------------------
-- Import from Item Sniper (its crafting side is being retired, Jon 2026-12-17)
-------------------------------------------------------------------------------

-- Copies Item Sniper's recipes (every character), hidden recipes and vendor prices. Never drops anything of ours;
-- a recipe we have already is kept as ours (ours may be newer). Returns characters and recipes copied.
function R.ImportItemSniper()
	local isdb = _G.ItemSniperDB
	local craft = type(isdb) == "table" and type(isdb.craft) == "table" and isdb.craft or nil
	if not (CB.db and craft and type(craft.chars) == "table") then return 0, 0 end
	local nChars, nRecs = 0, 0
	for key, src in pairs(craft.chars) do
		if type(src) == "table" and type(src.profs) == "table" then
			local ch = CB.Char(key)
			local any = false
			for pname, p in pairs(src.profs) do
				if type(p) == "table" and type(p.recipes) == "table" then
					local mine = ch.profs[pname]
					if type(mine) ~= "table" then mine = { recipes = {}, skill = p.skill, max = p.max, at = p.at, line = p.line }; ch.profs[pname] = mine end
					mine.recipes = mine.recipes or {}
					for id, rec in pairs(p.recipes) do
						if type(rec) == "table" and not mine.recipes[id] then
							local copy = {}
							for k, v in pairs(rec) do copy[k] = v end
							if not copy.station then
								local st = R.StationGuess(pname, copy.name)
								if st then copy.station, copy.stationSrc = st, "table" end
							end
							mine.recipes[id] = copy
							nRecs, any = nRecs + 1, true
						end
					end
				end
			end
			if type(craft.hidden) == "table" and type(craft.hidden[key]) == "table" then
				for id, on in pairs(craft.hidden[key]) do if on then ch.hidden[id] = true end end
			end
			if any then nChars = nChars + 1 end
		end
	end
	if type(craft.vendorBuy) == "table" then
		for id, v in pairs(craft.vendorBuy) do
			if type(v) == "table" and not CB.db.vendorBuy[id] then CB.db.vendorBuy[id] = v end
		end
	end
	CB.db.imported = time()
	R.Changed()
	return nChars, nRecs
end
CB.On("CB_LOGIN", function()
	if CB.db.imported then return end
	local nChars, nRecs = R.ImportItemSniper()
	if nRecs > 0 then Print("copied %d recipe(s) of %d character(s) from Item Sniper, so you need not open those profession windows again.", nRecs, nChars) end
end)

-------------------------------------------------------------------------------
-- /cb check: what the game hands over for the open profession (it found every Forever quirk so far)
-------------------------------------------------------------------------------

function R.Check()
	local T = C_TradeSkillUI
	if not T then Print("check: this client has no C_TradeSkillUI.") return end
	local function has(name) return T[name] and "yes" or "no" end
	Print("check: GetBaseProfessionInfo %s, GetAllRecipeIDs %s, GetFilteredRecipeIDs %s, GetRecipeInfo %s, GetRecipeSchematic %s, GetRecipeRequirements %s, CraftRecipe %s.",
		has("GetBaseProfessionInfo"), has("GetAllRecipeIDs"), has("GetFilteredRecipeIDs"), has("GetRecipeInfo"), has("GetRecipeSchematic"), has("GetRecipeRequirements"), has("CraftRecipe"))
	local prof = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
	Print("  Profession: %s, skill %s/%s (line %s). Ready: %s. Linked: %s. Guild: %s. NPC: %s.", tostring(prof and prof.professionName), tostring(prof and prof.skillLevel), tostring(prof and prof.maxSkillLevel), tostring(prof and prof.professionID),
		tostring(T.IsTradeSkillReady and T.IsTradeSkillReady()), tostring(T.IsTradeSkillLinked and T.IsTradeSkillLinked()), tostring(T.IsTradeSkillGuild and T.IsTradeSkillGuild()), tostring(T.IsNPCCrafting and T.IsNPCCrafting()))
	local all = T.GetAllRecipeIDs and T.GetAllRecipeIDs() or nil
	local filtered = T.GetFilteredRecipeIDs and T.GetFilteredRecipeIDs() or nil
	Print("  Recipe IDs: %s from GetAllRecipeIDs, %s from GetFilteredRecipeIDs.", type(all) == "table" and #all or "none", type(filtered) == "table" and #filtered or "none")
	local ids = (type(all) == "table" and #all > 0) and all or filtered or {}
	local learned, first, stations = 0, nil, 0
	for _, id in ipairs(ids) do
		local info = T.GetRecipeInfo and T.GetRecipeInfo(id)
		if type(info) == "table" and info.learned then
			learned = learned + 1; first = first or id
			if R.StationFromGame(id) then stations = stations + 1 end
		end
	end
	Print("  Learned: %d of %d. The game names a crafting station for %d of them.", learned, #ids, stations)
	if first then
		local info, sch = T.GetRecipeInfo(first), T.GetRecipeSchematic and T.GetRecipeSchematic(first, false)
		local slots = type(sch) == "table" and sch.reagentSlotSchematics or {}
		local bits = {}
		for i, slot in ipairs(slots) do
			local r = slot.reagents and slot.reagents[1]
			bits[#bits + 1] = ("%d: %s x%s%s"):format(i, tostring(r and r.itemID), tostring(slot.quantityRequired), slot.required == false and " optional" or "")
		end
		Print("  First learned: %s (%d), makes %s x%s; difficulty %s, skill-ups %s; %d reagent slot(s): %s", tostring(info and info.name), first, tostring(type(sch) == "table" and sch.outputItemID), tostring(type(sch) == "table" and sch.quantityMin),
			tostring(info and info.relativeDifficulty), tostring(info and info.numSkillUps), #slots, table.concat(bits, "; "))
		if T.GetRecipeRequirements then
			local ok, reqs = pcall(T.GetRecipeRequirements, first)
			local rb = {}
			if ok and type(reqs) == "table" then for _, q in ipairs(reqs) do rb[#rb + 1] = ("%s (type %s, met %s)"):format(tostring(q.name), tostring(q.type), tostring(q.met)) end end
			Print("  Its requirements: %s", ok and (#rb > 0 and table.concat(rb, ", ") or "none listed") or ("error: " .. tostring(reqs)))
		end
		if T.GetCraftableCount then
			local ok, n = pcall(T.GetCraftableCount, first)
			Print("  GetCraftableCount: %s", ok and tostring(n) or ("error: " .. tostring(n)))
		end
	end
	local r = R.lastRead
	if r then Print("  Last read: %s, %d ID(s) from %s, %d learned, %d s ago.", r.prof, r.ids, r.from, r.learned, time() - r.at) end
	if type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
		local bits = {}
		local idx = { GetProfessions() }
		for i = 1, 7 do
			if idx[i] then
				local name, _, rank, maxRank, _, _, line = GetProfessionInfo(idx[i])
				bits[#bits + 1] = ("%s %s/%s (line %s)"):format(tostring(name), tostring(rank), tostring(maxRank), tostring(line))
			end
		end
		Print("  Your professions as the game lists them: %s.", #bits > 0 and table.concat(bits, ", ") or "none (the list is empty)")
	end
end

CB.Command("check", function() R.Check() end, "check - with a profession window open: what the game hands over (send it when recipes do not come through)")
CB.Command("read", function()
	local pname, n, new = R.Read()
	if pname then Print("%s read, %d recipe(s) (%d new).", pname, n, new) else Print("open one of your profession windows first.") end
end, "read - read the open profession window now")
CB.Command("forget", function()
	local ch = CB.Char()
	ch.profs, ch.queue = {}, {}
	Print("the recipes read for %s are forgotten. Open your profession windows to read them again.", CB.CharKey())
	R.Changed()
end, "forget - forget this character's recipes (and its queue)")
CB.Command("import", function()
	local nChars, nRecs = R.ImportItemSniper()
	if nChars == 0 and nRecs == 0 then Print("nothing new to copy from Item Sniper (it is not loaded, has no recipes, or we have them all).")
	else Print("copied %d recipe(s) of %d character(s) from Item Sniper.", nRecs, nChars) end
end, "import - copy Item Sniper's recipes again (adds, never drops)")
CB.Command("hide", function(rest)
	local r, n = R.Find(rest)
	if not r then Print("%s. /cb hide <recipe name>.", (n or 0) > 1 and ("%d recipes start with '%s'"):format(n, rest) or ("no recipe called '%s'"):format(rest)) return end
	R.Hide(r.id, true)
	Print("%s (%s) is hidden. /cb unhide brings it back.", r.rec.name or "?", r.prof)
end, "hide|unhide <recipe> - take a recipe off the list / bring it back")
CB.Command("unhide", function(rest)
	local r, n = R.Find(rest)
	if not r then Print("%s.", (n or 0) > 1 and ("%d recipes start with '%s'"):format(n, rest) or ("no recipe called '%s'"):format(rest)) return end
	R.Hide(r.id, false)
	Print("%s (%s) is back on the list.", r.rec.name or "?", r.prof)
end)
CB.Command("queue", function(rest)
	local a = CB.Trim(rest):lower()
	if a == "clear" then R.ClearQueue(); Print("the queue is empty.") return end
	local n, crafts = R.QueueCount()
	Print("%d recipe(s) queued, %d craft(s) still to make. /cb queue clear empties it.", n, crafts)
	R.Each(function(id, rec)
		local q = CB.Char().queue[id]
		if q then Print("  %s: %d of %d made", rec.name or "?", q.made or 0, (R.Crafts(id))) end
	end)
end, "queue [clear] - what is queued (ticked) / empty the queue")
