--[[
	Crafting Buddy  -  the crafting window and the next-craft key (FOUNDATION.md goals 7 and 8).

	* What to make, in order: first what the make-first plan says (intermediates such as bolts, made from cheaper
	  parts or from materials you hold), then the queued recipes. Each line: crafts still to make, how many the bags
	  allow now, and whether its profession window is open.
	* The next craft is the first line whose profession window is open and whose reagents are in the bags. A press
	  (the Craft button, the key under Key Bindings > AddOns, or the scroll wheel while both windows are open) makes
	  as many of it as are still to make and the bags allow, with one C_TradeSkillUI.CraftRecipe call [doc; whether it
	  needs the profession window open or a key press on Forever is unverified, so it is only ever called from a
	  press with the window open].
	* Every craft of a known recipe is counted when UNIT_SPELLCAST_SUCCEEDED names the recipe's spell for the player
	  [unverified on Forever], whether it was started here or in the game's window: a queued recipe counts towards
	  its crafts (Recipes.Made), and the ledger takes its reagents out first in, first out and records a lot of the
	  output at what they cost (reagents with no lot are valued at today's price, and the lot says so).
]]

local CB = _G.CraftingBuddy
local P, R, L, UI = CB.Prices, CB.Recipes, CB.Ledger, CB.UI
local Print, Money = CB.Print, CB.Money

local C = { tasks = {} }
CB.Crafter = C

CB.AddOption({ header = "Crafting" })
CB.AddOption({ key = "craftWheel", kind = "check", label = "Scroll wheel crafts", default = true,
	help = "While the crafting window and a profession window are both open, a turn of the scroll wheel (over the world, not over a list) makes the next craft, like the Craft button. The wheel goes back to the camera when either window closes." })
CB.AddOption({ key = "craftAuto", kind = "check", label = "Open with the profession window", default = true,
	help = "Opens the crafting window when you open a profession that has something to make for the queue." })
CB.AddOption({ key = "craftDing", kind = "check", label = "Ding when the next craft is ready", default = true,
	help = "A bell (the ready check sound) when a batch Crafting Buddy started has finished and the next craft can be made: your cue to scroll or press again. Never the whisper sound." })
CB.AddOption({ key = "holdLoss", kind = "check", label = "Hold crafts that no longer pay", default = true,
	help = "A craft queued by Auto mode, a stock target or Market profitable whose item now sells at a loss (or under your Selling minimum) is not made, and its materials are freed for the other crafts or for Selling. It is made again by itself once it pays. A recipe you tick yourself is never held: its line says when it is under the minimum." })
CB.AddOption({ key = "openProf", kind = "check", label = "Open the profession a craft needs", default = true,
	help = "When the next craft belongs to a profession whose window is not open (Tailoring, say), a press of Craft, the step key or the scroll wheel opens that profession's window first; the next press crafts. Off: it only tells you which one to open." })

-- the profession whose window is open now (its name as the recipes are filed under), or nil
function C.OpenProf()
	if not R.open or not C_TradeSkillUI then return nil end
	local info = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
	return info and info.professionName or nil
end

-- (0.12.9, Jon) open a profession's window from the addon: C_TradeSkillUI.OpenTradeSkill(skillLineID) [doc, forever
-- branch: no restriction listed; not yet seen in game]. The skill line is what the profession was read with.
function C.OpenProfession(prof)
	if not (CB.db and CB.S().openProf and prof) then return false end
	if InCombatLockdown and InCombatLockdown() then return false end
	if not (C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill) then return false end
	local p = CB.Char().profs[prof]
	local line = p and tonumber(p.line)
	if not line then return false end
	if C.opening and C.opening.prof == prof and GetTime() - C.opening.at < 3 then return true end -- (on its way)
	local was = C.opening
	C.opening = { prof = prof, at = GetTime() } -- (set first: a refusal inside the game's window code comes during the call)
	local ok, opened = pcall(C_TradeSkillUI.OpenTradeSkill, line)
	if not (ok and opened ~= false) then C.opening = was end
	if ok and opened ~= false then
		Print("opening %s; the next press crafts.", prof)
		return true
	end
	return false
end

-- the lines of the window: { id, rec, prof, left, can, first (make-first plan), open }
function C.Build()
	local tasks, seen = {}, {}
	if not CB.db then C.tasks = tasks return tasks end
	local _, _, plan = P.Need()
	local open = C.OpenProf()
	local function add(id, left, first)
		if left <= 0 then return end
		local rec, prof = R.Get(id)
		if not rec then return end
		local t = seen[id]
		if t then t.left = t.left + left return end
		local can, short, need = R.Craftable(rec)
		t = { id = id, rec = rec, prof = prof, left = left, can = can or 0, short = short, shortN = need, first = first, open = (open == prof) }
		seen[id] = t
		tasks[#tasks + 1] = t
	end
	for _, rid in ipairs(plan.order) do add(rid, plan.crafts[rid] or 0, true) end
	R.Each(function(id)
		if R.Queued(id) then
			add(id, R.Left(id), false)
			local t = seen[id]
			if t then
				t.held = R.Held(id)
				t.warn = R.Warn(id)
				C.heldSeen = C.heldSeen or {}
				if (t.held and true or false) ~= (C.heldSeen[id] or false) then
					C.heldSeen[id] = t.held and true or false
					if CB.Log then
						CB.Log("held", t.held and "%s held: %s; its materials are free for other crafts" or "%s pays again: back in the queue",
							t.rec.name, t.held or "")
					end
				end
			end
		end
	end)
	CB.CraftOrder.Sort(tasks) -- (0.77.0) the queue's lines: what is not on the auction house first
	C.tasks = tasks
	return tasks
end

-- (0.45.0, Jon) Crafts that need a station (a Spinning Wheel, an Anvil) come last, by station. A station's crafts are
-- offered only once the bags hold every reagent for all of them together (shared reagents counted once); then a
-- pop-up says where to go and lists them. At the station they are made; away from it they are passed over.
function C.StationGroups(tasks)
	local groups, order = {}, {}
	for _, t in ipairs(tasks) do
		local st = t.rec.station
		if st and not t.held then
			local g = groups[st]
			if not g then g = { station = st, tasks = {}, need = {} }; groups[st] = g; order[#order + 1] = g end
			g.tasks[#g.tasks + 1] = t
			for _, r in ipairs(t.rec.reagents or {}) do
				if not r.opt and (r.n or 0) > 0 then g.need[r.id] = (g.need[r.id] or 0) + r.n * t.left end
			end
		end
	end
	for _, g in ipairs(order) do
		g.ready, g.short = true, {}
		for id, n in pairs(g.need) do
			local have = CB.InBags(id)
			if have < n then g.ready = false; g.short[id] = n - have end
		end
		-- at the station: the game says so for any of its crafts (nil: it cannot tell)
		for _, t in ipairs(g.tasks) do
			local met = R.StationMet(t.id)
			if met ~= nil then g.met = met break end
		end
	end
	return order
end

-- a station's craft that failed for want of the station is passed over for a minute
C.NO_STATION_WAIT = 60
local function Skipped(t)
	return C.noStation and C.noStation[t.id] and GetTime() - C.noStation[t.id] < C.NO_STATION_WAIT
end

-- (0.45.0, Jon) a make-first part is made only as far as the next queued craft that waits on it needs, so a bag or a
-- robe is made as soon as its bolts are there; then the bolts go on
local function PartLimit(t, tasks)
	local out = t.rec.out
	if not out then return nil end
	for _, q in ipairs(tasks) do
		if not q.first and not q.held and not q.rec.station and q.left > 0 and q.can <= 0 then
			for _, r in ipairs(q.rec.reagents or {}) do
				if r.id == out and (r.n or 0) > 0 then
					local short = r.n - CB.InBags(out)
					if short > 0 then return math.ceil(short / math.max(1, t.rec.make or 1)) end
				end
			end
		end
	end
	return nil
end

-- the next craft: the task and how many; or nil and why not
function C.Next()
	local tasks = C.Build()
	if #tasks == 0 then return nil, "nothing queued: tick recipes in the main window" end
	-- (0.77.0, Jon) an item with none for sale goes before more of one that is up; its parts are made for it
	-- (0.83.0, Jon) with "Craft all materials first" ticked every part comes before that
	local m, mn = CB.CraftOrder.Materials(tasks)
	if not m then m, mn = CB.CraftOrder.Next(tasks) end
	if m and m.open then return m, mn end
	if m then return nil, ("open %s to make %s"):format(m.prof, m.rec.name), m end
	-- (0.20.0, Jon) what is sold first: a queued recipe that can be made now goes before the make-first parts
	-- (bolts) for the others; then the parts, then the crafts they allow. Crafts at a station come last.
	local closed
	for pass = 1, 2 do
		for _, t in ipairs(tasks) do
			if t.can > 0 and not t.held and not t.rec.station and ((pass == 1) == not t.first) then
				local n = math.min(t.left, t.can)
				if t.first then local lim = PartLimit(t, tasks); if lim then n = math.min(n, lim) end end
				if t.open then return t, n end
				closed = closed or t
			end
		end
	end
	-- the stations
	local groups = C.StationGroups(tasks)
	local away
	for _, g in ipairs(groups) do
		if g.ready then
			if g.met ~= false then
				for _, t in ipairs(g.tasks) do
					if t.can > 0 and not Skipped(t) then
						if t.open then return t, math.min(t.left, t.can) end
						closed = closed or t
					end
				end
			end
			away = away or g
		end
	end
	if closed then return nil, ("open %s to make %s"):format(closed.prof, closed.rec.name), closed end
	if away then
		C.ShowStation(away)
		return nil, ("head to a %s to make %s"):format(away.station, #away.tasks == 1 and away.tasks[1].rec.name or (#away.tasks .. " crafts"))
	end
	-- (0.60.0, Jon) what is missing and sits in the bank (a reagent, or the station itself): a pop-up says to fetch it
	local pick = C.BankPickups(tasks, groups)
	if #pick > 0 then C.ShowBank(pick) end
	local t
	for _, x in ipairs(tasks) do if not x.held and not x.rec.station then t = x break end end
	if not t then
		for _, g in ipairs(groups) do
			local id, n = next(g.short)
			if id then return nil, ("before the %s: %d more %s in the bags%s"):format(g.station, n, CB.ItemLabel(id), C.BankNote(id)) end
		end
		for _, x in ipairs(tasks) do if not x.held then t = x break end end
	end
	if not t then return nil, "every queued craft is held: it does not pay now" end
	return nil, ("the bags lack reagents: %s needs %d more %s%s"):format(t.rec.name, t.shortN or 0, t.short and CB.ItemLabel(t.short) or "?", t.short and C.BankNote(t.short) or "")
end

-- (0.60.0) "; 12 in your bank" after a reagent the bags lack
function C.BankNote(id)
	local b = CB.Bank and CB.Bank.Count(id) or 0
	if b > 0 then return (" (%d in your bank: pick them up)"):format(b) end
	return ""
end
-- an item in the bank named like a station (a Spinning Wheel to carry along), or nil
function C.BankStationItem(station)
	local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not (CB.db and station and info) then return nil end
	local want = station:lower()
	for _, bank in ipairs({ CB.Char().bank, CB.db.accountBank }) do
		for id, n in pairs(bank and bank.items or {}) do
			local name = info(id)
			if n > 0 and type(name) == "string" and name:lower() == want then return id end
		end
	end
	return nil
end
-- what the queue still needs that the bank holds: { { id, n, bank } } and { { station, id } }, the reagents of
-- crafts not held summed over the queue. optional = true: the optional reagents too (BankPull.lua, when they count)
function C.BankPickups(tasks, groups, optional)
	local need = {}
	for _, x in ipairs(tasks or {}) do
		if not x.held and (x.left or 0) > 0 then
			for _, r in ipairs(x.rec.reagents or {}) do
				if (optional or not r.opt) and (r.n or 0) > 0 then need[r.id] = (need[r.id] or 0) + r.n * x.left end
			end
		end
	end
	local out = {}
	for id, n in pairs(need) do
		local short = n - CB.InBags(id)
		local b = CB.Bank and CB.Bank.Count(id) or 0
		if short > 0 and b > 0 then out[#out + 1] = { id = id, n = math.min(short, b), bank = b } end
	end
	table.sort(out, function(a, b) return CB.ItemLabel(a.id) < CB.ItemLabel(b.id) end)
	for _, g in ipairs(groups or {}) do
		if g.met ~= true then
			local item = C.BankStationItem(g.station)
			if item and CB.InBags(item) == 0 then out[#out + 1] = { id = item, n = 1, station = g.station } end
		end
	end
	return out
end

-- a craft refused for want of its station ("Requires Spinning Wheel"): pass it over and go on with the next
CB.On("UI_ERROR_MESSAGE", function(_, msg)
	if CB.paused then return end
	local b = C.last
	if not (b and b.done == 0 and GetTime() - b.at < 2) then return end
	local rec = R.Get(b.id)
	if not (rec and rec.station and type(msg) == "string") then return end
	if msg:lower():find(rec.station:lower(), 1, true) or msg:find("^Requires") then
		C.noStation = C.noStation or {}
		C.noStation[b.id] = GetTime()
		C.last = nil
		Print("%s needs a %s; going on with the next craft.", rec.name, rec.station)
		if CB.Log then CB.Log("craft", "%s skipped: no %s here", rec.name, rec.station) end
		C.Redraw()
	end
end)

-------------------------------------------------------------------------------
-- (0.45.0, Jon) The station pop-up: where to go, and the crafts waiting there with their reagents checked
-------------------------------------------------------------------------------
local sw = UI.Window("CraftingBuddyStationPopup", { title = "Head to a station", width = 420, height = 220, x = 0, y = 160 })
local swText = UI.Text(sw, "GameFontHighlight", "TOPLEFT", 14, -34, "")
swText:SetPoint("RIGHT", sw, "RIGHT", -14, 0)
swText:SetJustifyH("LEFT")
swText:SetJustifyV("TOP")
C.stationFrame = sw
sw:Hide()
function C.StationText(g)
	local lines = { ("|cffffd100Head to a %s|r to craft:"):format(g.station), " " }
	for _, t in ipairs(g.tasks) do
		local ok = true
		for _, r in ipairs(t.rec.reagents or {}) do if not r.opt and g.short[r.id] then ok = false end end
		lines[#lines + 1] = ("%d x %s  %s"):format(t.left, t.rec.name, ok and "|cff00ff00all reagents in your bags|r" or "|cffff4040reagents missing|r")
	end
	lines[#lines + 1] = " "
	lines[#lines + 1] = g.ready and "|cff00ff00Every reagent for these is in your bags.|r" or "|cffff8800Some reagents are not in your bags yet.|r"
	return table.concat(lines, "\n")
end
function C.ShowStation(g)
	local sig = g.station
	for _, t in ipairs(g.tasks) do sig = sig .. ":" .. t.id .. "x" .. t.left end
	swText:SetText(C.StationText(g))
	if sw.title then sw.title:SetText("Head to a " .. g.station) end
	if C.stationSig == sig then return end
	C.stationSig = sig
	sw:Show()
	if CB.Log then CB.Log("craft", "ready for the %s: %d craft(s)", g.station, #g.tasks) end
end
-- at the station the pop-up goes away by itself
CB.Every(1, function()
	if CB.paused or not sw:IsShown() then return end
	for _, g in ipairs(C.StationGroups(C.tasks or {})) do
		if g.met == true then sw:Hide() return end
	end
end)

-------------------------------------------------------------------------------
-- (0.60.0, Jon: "if the reagent I need or something like the spinning wheel is in my bank, make sure the pop-up
-- tells me to go pick it up from the bank")
-------------------------------------------------------------------------------
local bw = UI.Window("CraftingBuddyBankPopup", { title = "Pick up from your bank", width = 420, height = 200, x = 0, y = 120 })
local bwText = UI.Text(bw, "GameFontHighlight", "TOPLEFT", 14, -34, "")
bwText:SetPoint("RIGHT", bw, "RIGHT", -14, 0)
bwText:SetJustifyH("LEFT")
bwText:SetJustifyV("TOP")
C.bankFrame = bw
bw:Hide()
function C.BankText(pick)
	local lines = { "|cffffd100Go to your bank|r and take out what the queue needs:", " " }
	for _, p in ipairs(pick) do
		if p.station then lines[#lines + 1] = ("%s  |cffaaaaaa(the %s its crafts need)|r"):format(CB.ItemLabel(p.id), p.station)
		else lines[#lines + 1] = ("%d x %s  |cffaaaaaa(%d in the bank)|r"):format(p.n, CB.ItemLabel(p.id), p.bank) end
	end
	if CB.S().bankAuto then lines[#lines + 1] = " "; lines[#lines + 1] = "|cff00ff00They are taken out for you when you open it.|r" end
	return table.concat(lines, "\n")
end
function C.ShowBank(pick)
	local sig = ""
	for _, p in ipairs(pick) do sig = sig .. p.id .. "x" .. p.n .. ";" end
	bwText:SetText(C.BankText(pick))
	if C.bankSig == sig then return end
	C.bankSig = sig
	if CB.Bank and CB.Bank.open then return end -- (at the bank already)
	bw:Show()
	if CB.Log then CB.Log("craft", "pick up from the bank: %d item(s)", #pick) end
end
-- once nothing is left to fetch, the pop-up goes away by itself
CB.Every(1, function()
	if CB.paused or not bw:IsShown() then return end
	if #C.BankPickups(C.tasks or {}, C.StationGroups(C.tasks or {})) == 0 then bw:Hide(); C.bankSig = nil end
end)

-- casting now, or a batch of ours still going: no new craft (one at a time: the wheel ticks fast)
function C.Busy()
	if UnitCastingInfo and UnitCastingInfo("player") then return true end
	local b = C.last
	return (b and b.done < b.n and GetTime() - (b.lastCast or b.at) < C.BATCH_IDLE) and true or false
end

-- a press: make the next craft (from a key, the button or the wheel)
function C.Press()
	if InCombatLockdown and InCombatLockdown() then Print("not in combat.") return false end
	if C.Busy() then return false end
	-- (0.12.8) a batch of ours still going: no new CraftRecipe between its casts. Seen in game: scrolling on made
	-- one Bolt of Woolen Cloth per tick, most likely because a call in the gap between two casts of a batch stopped
	-- the game's repeat. The batch is over when all its casts are counted, or nothing was cast for a while.
	local t, n, closed = C.Next()
	if not t and closed and C.OpenProfession(closed.prof) then return true end
	if not t then Print("nothing to craft now: %s.", n) return false end
	if not (C_TradeSkillUI and C_TradeSkillUI.CraftRecipe) then Print("this client cannot craft from an addon.") return false end
	if C_TradeSkillUI.GetRecipeInfo and not C_TradeSkillUI.GetRecipeInfo(t.id) then
		Print("%s is not in the open profession window.", t.rec.name) return false
	end
	C.last = { id = t.id, n = n, at = GetTime(), done = 0 }
	C_TradeSkillUI.CraftRecipe(t.id, n)
	Print("crafting %d x %s.", n, t.rec.name)
	return true
end
-- (0.51.0, Jon: "clicking on a line in crafting should open up and craft everything in that line") a click on a
-- line makes all of it the bags allow. Its profession closed: it is opened, and the line is crafted as soon as the
-- window has read its list (CraftRecipe is documented without a protected flag; whether it needs a click on Forever
-- is unverified, so when nothing starts the chat says to click the line again).
function C.CraftLine(t)
	if not (t and t.id) then return false end
	if InCombatLockdown and InCombatLockdown() then Print("not in combat.") return false end
	if C.Busy() then Print("a batch is still being made; click again when it is done.") return false end
	t = (function() for _, x in ipairs(C.Build()) do if x.id == t.id then return x end end end)() or t
	-- (0.63.0, Jon: "let me click a craft in the crafting list to start the crafting window") a line that cannot be
	-- made now still opens its profession at that recipe, and chat says why it is not made
	if t.held then C.ShowRecipe(t); Print("%s is held: %s.", t.rec.name, t.held) return false end
	if (t.can or 0) <= 0 then
		C.ShowRecipe(t)
		Print("%s: the bags lack %d more %s%s.", t.rec.name, t.shortN or 0, t.short and CB.ItemLabel(t.short) or "reagents", t.short and C.BankNote(t.short) or "") return false
	end
	if not t.open then
		C.pendingLine = nil
		if C.OpenProfession(t.prof) then
			C.pendingLine = { id = t.id, at = GetTime() }
			-- (and a look now and then, in case the window's events came before this)
			for _, d in ipairs({ 1, 2.5, 5 }) do CB.After(d, function() C.PendingLine() end) end
			return true
		end
		Print("open %s to make %s.", t.prof, t.rec.name)
		return false
	end
	if not (C_TradeSkillUI and C_TradeSkillUI.CraftRecipe) then Print("this client cannot craft from an addon.") return false end
	if C_TradeSkillUI.GetRecipeInfo and not C_TradeSkillUI.GetRecipeInfo(t.id) then
		Print("%s is not in the open profession window.", t.rec.name) return false
	end
	local n = math.min(t.left, t.can)
	C.pendingLine = nil
	C.last = { id = t.id, n = n, at = GetTime(), done = 0 }
	C_TradeSkillUI.CraftRecipe(t.id, n)
	Print("crafting %d x %s.", n, t.rec.name)
	C.Redraw()
	return true
end
-- (0.63.0) open the profession window at a recipe: C_TradeSkillUI.OpenRecipe where the client has it (it opens the
-- profession on that recipe [doc, retail API; unverified on Forever]), else the profession itself
function C.ShowRecipe(t)
	if not (t and t.id) or (InCombatLockdown and InCombatLockdown()) then return false end
	if C_TradeSkillUI and C_TradeSkillUI.OpenRecipe then
		local was = C.opening
		C.opening = { prof = t.prof, at = GetTime() }
		local ok = pcall(C_TradeSkillUI.OpenRecipe, t.id)
		if ok then return true end
		C.opening = was
	end
	if not t.open then return C.OpenProfession(t.prof) end
	return false
end
-- the profession opened for a clicked line: craft it once the list is read
function C.PendingLine()
	local pl = C.pendingLine
	if not pl or CB.paused then return end
	if GetTime() - pl.at > 8 then C.pendingLine = nil return end
	for _, t in ipairs(C.Build()) do
		if t.id == pl.id then
			if not t.open then return end
			C.pendingLine = nil
			if C.CraftLine(t) then
				CB.After(2, function()
					local b = C.last
					if b and b.id == t.id and b.done == 0 and not (UnitCastingInfo and UnitCastingInfo("player")) then
						C.last = nil
						Print("%s is open: click %s again to craft it.", t.prof, t.rec.name)
					end
				end)
			end
			return
		end
	end
	C.pendingLine = nil
end

function CraftingBuddy_CraftPressed(keystate)
	if keystate == "up" then return end
	if CB.paused then return end -- (0.16.0) paused: see Core.lua, "Pause"
	CB.Ask() -- (crafting is not the auction house: the key works asleep too, S20)
	C.Press()
end
BINDING_NAME_CRAFTINGBUDDY_CRAFT = "Crafting Buddy: make the next craft"
BINDING_NAME_CRAFTINGBUDDY_TOGGLE = "Crafting Buddy: open or close the main window"
function CraftingBuddy_TogglePressed(keystate)
	if keystate == "up" then return end
	if CB.paused then return end -- (0.16.0) paused: see Core.lua, "Pause"
	CB.Window.Toggle()
end

-------------------------------------------------------------------------------
-- Counting crafts and their cost
-------------------------------------------------------------------------------

-- one craft of a recipe was made: the queue, the ledger. Returns the output's unit cost.
function C.Crafted(id, rec)
	local total, guessed = 0, 0
	for _, r in ipairs(rec.reagents or {}) do
		if not r.opt and (r.n or 0) > 0 then
			local cost, _, unknown = L.Take(r.id, r.n)
			total = total + (cost or 0)
			if unknown and unknown > 0 then
				local price = P.UnitPrice(r.id)
				total = total + (price or 0) * unknown
				guessed = guessed + unknown
			end
		end
	end
	local make = math.max(1, rec.make or 1)
	local unit = total / make
	-- (0.15.2) "craft": made for a ticked recipe of the queue, the items you sell (the Selling window offers only
	-- these); "made": anything else crafted (a make-first part, a bandage by hand), costed the same but not offered
	local queued = R.Queued(id) and true or false
	if rec.out then L.Add(rec.out, make, unit, queued and (guessed > 0 and "craft?" or "craft") or (guessed > 0 and "made?" or "made")) end
	R.Made(id, 1)
	if CB.Log then CB.Log("craft", "crafted %s%s (cost %s each)", make > 1 and (make .. " ") or "", rec.out and CB.ItemLabel(rec.out) or (rec.name or "?"), CB.Money(unit)) end
	CB.Fire("CB_LEDGER")
	CB.Fire("CB_CRAFTED", id, rec, unit, make)
	return unit
end

-------------------------------------------------------------------------------
-- (0.19.0, Jon) How long a craft takes: timed once and kept (account-wide), per recipe, as the time from one craft
-- to the next in a batch (the cast and the moment between casts), else the cast bar's length.
-------------------------------------------------------------------------------

local function Times()
	if type(CB.db.craftTime) ~= "table" then CB.db.craftTime = {} end
	return CB.db.craftTime
end
-- seconds one craft of a recipe takes, or nil when never timed
function C.Time(id) return CB.db and Times()[id] or nil end
-- (0.91.0) the same, else the cast's length as the game gives it: for an estimate before the first craft
function C.TimeAbout(id)
	local secs = C.Time(id)
	if secs or not (C_Spell and C_Spell.GetSpellInfo) then return secs end
	local ok, info = pcall(C_Spell.GetSpellInfo, id)
	local ms = ok and type(info) == "table" and info.castTime
	return ms and not CB.Secret(ms) and ms > 0 and ms / 1000 or nil
end
local function Keep(id, secs)
	if not (secs and secs > 0.2 and secs < 120) then return end
	local t = Times()
	t[id] = t[id] and (t[id] * 0.7 + secs * 0.3) or secs -- (a running average: one odd craft moves it little)
end
C.KeepTime = Keep
-- "1 min 20 s", "45 s"
function C.Duration(secs)
	if not secs then return nil end
	secs = math.floor(secs + 0.5)
	if secs < 60 then return secs .. " s" end
	local m, s = math.floor(secs / 60), secs % 60
	if m < 60 then return s > 0 and ("%d min %d s"):format(m, s) or (m .. " min") end
	return ("%d h %d min"):format(math.floor(m / 60), m % 60)
end
local timer = CreateFrame("Frame")
pcall(timer.RegisterUnitEvent, timer, "UNIT_SPELLCAST_START", "player")
timer:SetScript("OnEvent", function(_, _, unit, _, spellID) -- (pause-exempt: a record, Core.lua "Pause")
	if not CB.db or CB.Secret(spellID) or not R.Get(spellID) or Times()[spellID] then return end
	-- (the first time: the cast bar's own length, until a batch gives the real pace)
	local _, _, _, startMs, endMs = UnitCastingInfo("player")
	if startMs and endMs and endMs > startMs then Keep(spellID, (endMs - startMs) / 1000) end
end)

local cast = CreateFrame("Frame")
cast:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
cast:SetScript("OnEvent", function(_, _, unit, guid, spellID) -- (pause-exempt: a record, Core.lua "Pause")
	if CB.Secret(unit) or CB.Secret(spellID) or unit ~= "player" or not CB.db then return end
	local rec = R.Get(spellID)
	if rec then
		local b = C.last
		if b and b.id == spellID then
			if b.lastCast and b.done > 0 then Keep(spellID, GetTime() - b.lastCast) end
			b.done, b.lastCast = b.done + 1, GetTime()
		end
		C.Crafted(spellID, rec)
		if b and b.id == spellID and b.done >= b.n and not b.dinged then
			b.dinged = true
			-- (a moment later, once the bags have the output: is there a next craft to make?)
			if not CB.paused then CB.After(0.3, function()
				local t, _, closed = C.Next()
				if t or closed then C.Ding() end
			end) end
		end
	end
end)
-- (0.13.1, Jon) the cue that the next craft is ready: the map ping, never the whisper sound
C.DING = 8960 -- (0.19.0, Jon: another sound than the map ping) the ready check bell, SOUNDKIT.READY_CHECK
function C.Ding()
	if not (CB.db and CB.S().craftDing and PlaySound) then return end
	pcall(PlaySound, (SOUNDKIT and SOUNDKIT.READY_CHECK) or C.DING, "Master")
	C.dingAt = GetTime()
end

-- a batch with no cast for this long is over (interrupted, out of reagents): the next press starts a new one
C.BATCH_IDLE = 4
-- (a cast that fails or is interrupted ends the batch at once)
local stop = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED" }) do pcall(stop.RegisterUnitEvent, stop, e, "player") end
stop:SetScript("OnEvent", function(_, _, unit, _, spellID) -- (pause-exempt: a record, Core.lua "Pause")
	local b = C.last
	if b and (spellID == nil or CB.Secret(spellID) or spellID == b.id) then b.n = b.done end
end)

-------------------------------------------------------------------------------
-- The scroll wheel (override bindings while both windows are open; never in combat)
-------------------------------------------------------------------------------

local wheelBtn = CreateFrame("Button", "CraftingBuddyWheelButton", UIParent)
wheelBtn:SetSize(1, 1)
wheelBtn:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -50, 50)
wheelBtn:RegisterForClicks("AnyDown")
wheelBtn:SetScript("OnClick", function()
	if CB.paused then return end
	-- (the wheel does the next step: buy or post at the auction house, craft at a profession; Stock.lua)
	if CB.Stock and CB.Stock.WheelWanted() then CB.Stock.Step() else C.Press() end
end)
local owner = CreateFrame("Frame")

-------------------------------------------------------------------------------
-- Market profitable (0.50.0, Jon: "shows me all the crafts I can make that are profitable from items in my
-- inventory based on current market prices and queues them up", e.g. a bag of runecloth into bolts)
-------------------------------------------------------------------------------

-- Every recipe of this character the bags can make now that pays at today's prices (the same test as "Hold crafts
-- that no longer pay": the item after the cut against its materials at today's price, with your Selling minimum).
-- The main window's Min profit filter does not apply: that is what hid the bolts. Recipes take the bags' materials
-- best margin first; what the queue already needs is kept for it. Returns a list of { id, rec, n, profit } and
-- how many recipes the bags could make but had no price.
function C.MarketPlan()
	local hidden = CB.Char().hidden
	local left = {}
	local function free(id)
		if left[id] == nil then left[id] = CB.InBags(id) end
		return left[id]
	end
	-- what the queue already takes from the bags stays with it
	for id in pairs(CB.Char().queue) do
		local rec = R.Get(id)
		if rec and not R.Held(id) then
			local n = R.Left(id)
			for _, r in ipairs(rec.reagents or {}) do
				if not r.opt and (r.n or 0) > 0 then left[r.id] = free(r.id) - n * r.n end
			end
		end
	end
	local cands, noPrice = {}, 0
	R.Each(function(id, rec)
		if rec.out and not hidden[id] and not CB.BoP(rec.out) and #(rec.reagents or {}) > 0 and (R.Craftable(rec) or 0) > 0 then
			local ok, why = CB.Stock.Pays(rec)
			local p = P.Profit(rec)
			if ok and p and p.profit and p.profit > 0 then
				cands[#cands + 1] = { id = id, rec = rec, profit = p.profit, margin = p.margin or 0 }
			elseif why == "no price" then
				noPrice = noPrice + 1
			end
		end
	end)
	table.sort(cands, function(a, b)
		if a.margin ~= b.margin then return a.margin > b.margin end
		return a.id < b.id
	end)
	local out = {}
	for _, c in ipairs(cands) do
		local n
		for _, r in ipairs(c.rec.reagents) do
			if not r.opt and (r.n or 0) > 0 then
				local have = math.max(0, free(r.id))
				for _, a in ipairs(r.alts or {}) do have = have + math.max(0, free(a)) end
				local can = math.floor(have / r.n)
				if not n or can < n then n = can end
			end
		end
		if n and n > 0 then
			for _, r in ipairs(c.rec.reagents) do
				if not r.opt and (r.n or 0) > 0 then
					local take = n * r.n
					local own = math.min(take, math.max(0, free(r.id)))
					left[r.id] = free(r.id) - own
					take = take - own
					for _, a in ipairs(r.alts or {}) do
						if take <= 0 then break end
						local u = math.min(take, math.max(0, free(a)))
						left[a] = free(a) - u
						take = take - u
					end
				end
			end
			c.n = n
			out[#out + 1] = c
		end
	end
	return out, noPrice
end

-- the button: queues the plan (on top of crafts already queued) and says what it queued
function C.MarketQueue()
	if CB.paused or not CB.db then return end
	CB.Ask()
	local plan, noPrice = C.MarketPlan()
	if #plan == 0 then
		Print("Market profitable: nothing your bags can make pays at today's prices%s.",
			noPrice > 0 and (" (%d recipe(s) had no price: visit the auction house so prices are read)"):format(noPrice) or "")
		return plan
	end
	local ch = CB.Char()
	local total, parts = 0, {}
	for _, c in ipairs(plan) do
		local q = ch.queue[c.id]
		if q then
			q.crafts = R.Crafts(c.id) + c.n
		else
			ch.queue[c.id] = { made = 0, at = time(), crafts = c.n, market = true } -- (held again if it stops paying)
		end
		if ch.autoOff then ch.autoOff[c.id] = nil end
		total = total + c.profit * c.n
		parts[#parts + 1] = ("%d x %s (%s each)"):format(c.n, c.rec.name or "?", Money(c.profit))
	end
	R.Changed()
	Print("Market profitable queued %s: about %s profit at today's prices.", table.concat(parts, ", "), Money(total))
	if CB.Log then CB.Log("info", "Market profitable queued %s", table.concat(parts, ", ")) end
	return plan
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------

local CW, ROWS, ROW_H, ROWS_Y = 700, 12, 18, -92
local win = UI.Window("CraftingBuddyCrafter", { title = "Crafting: what the queue makes", width = CW, height = -ROWS_Y + ROWS * ROW_H + 58, x = 200, y = 60 })
win:EnableMouseWheel(true)
C.frame = win
local cui = { rows = {}, offset = 0 }
C.ui = cui

function C.ApplyWheel()
	if not (SetOverrideBindingClick and ClearOverrideBindings) then return end
	if InCombatLockdown and InCombatLockdown() then return end
	ClearOverrideBindings(owner)
	if CB.db and not CB.paused and ((CB.S().craftWheel and win:IsShown() and R.open) or (CB.Stock and CB.Stock.WheelWanted())) then
		SetOverrideBindingClick(owner, true, "MOUSEWHEELUP", "CraftingBuddyWheelButton")
		SetOverrideBindingClick(owner, true, "MOUSEWHEELDOWN", "CraftingBuddyWheelButton")
		-- (0.47.1, Jon: "scrolling to sell" did nothing) Item Sniper override-binds the plain wheel at the auction house
		-- too, and the binding set last wins: Ctrl+scroll is always Crafting Buddy's (Item Sniper uses Shift+scroll)
		SetOverrideBindingClick(owner, true, "CTRL-MOUSEWHEELUP", "CraftingBuddyWheelButton")
		SetOverrideBindingClick(owner, true, "CTRL-MOUSEWHEELDOWN", "CraftingBuddyWheelButton")
	end
end

do
	local b = UI.Button(win, "CraftingBuddyCraftButton", "Craft", 120, function() C.Press() end)
	b:SetPoint("TOPLEFT", 12, -30)
	b:SetHeight(30)
	UI.Tip(b, function()
		local key = GetBindingKey and GetBindingKey("CRAFTINGBUDDY_CRAFT")
		return "Makes the next craft: as many as are still to make and the bags allow. "
			.. (key and ("Bound to " .. key .. ".") or "Bind a key under Options > Key Bindings > AddOns > Crafting Buddy, or /cb craftkey <key>.")
			.. (CB.S().craftWheel and " The scroll wheel does it too while a profession window is open." or "")
	end)
	cui.craft = b
	-- (0.50.0, Jon) Market profitable: queue every craft the bags can make that pays at today's prices
	local m = UI.Button(win, "CraftingBuddyMarketButton", "Market profitable", 130, function() C.MarketQueue() end,
		"Queues every craft your bags can make now that pays at today's market prices (the item after the auction house cut against its materials at today's price, and your Selling minimum), as many as the bags allow; best margin first when two recipes want the same materials. The main window's Min profit filter does not apply here. Materials the queue already needs stay with it.")
	-- (0.51.0, Jon: the stack's time was cut off) at the bottom, so the two lines at the top have the whole width
	m:SetPoint("BOTTOMRIGHT", -12, 10)
	cui.market = m
	-- (0.83.0, Jon) the other way to work: all the bolts, then the items
	local parts = UI.Check(win, "CraftingBuddyCraftParts", "Craft all materials first", function(on) CB.Options.Set("craftParts", on) end,
		"Ticked: every bolt and other material the queue needs is crafted first, for all its items, and the items after that. Unticked: only as much is made as the next item needs, then that item.")
	parts:SetPoint("BOTTOMLEFT", 10, 10)
	cui.parts = parts
	cui.hint = UI.Text(win, "GameFontDisableSmall", "BOTTOMLEFT", 190, 16, "Click a line to craft all of it.")
	-- (0.85.0, Jon) the revenue and profit of Sales and profit, in short (Stats.lua)
	cui.money = UI.Text(win, "GameFontHighlightSmall", "BOTTOMLEFT", 12, 36, "")
	cui.money:SetPoint("RIGHT", win, "RIGHT", -12, 0)
	cui.money:SetJustifyH("LEFT"); cui.money:SetWordWrap(false)
	cui.next = UI.Text(win, "GameFontHighlight", "TOPLEFT", 142, -30, "")
	cui.sub = UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", 142, -48, "")
	for _, fs in ipairs({ cui.next, cui.sub }) do
		fs:SetPoint("RIGHT", win, "RIGHT", -12, 0); fs:SetJustifyH("LEFT")
	end
	cui.next:SetWordWrap(false)
	cui.sub:SetWordWrap(true)
	cui.sub:SetJustifyV("TOP")
	local heads = { { "Recipe", 0, 230 }, { "Left", 240, 50, "RIGHT" }, { "Bags allow", 295, 70, "RIGHT" }, { "", 380, 210 }, { "Time", 596, 80, "RIGHT" } }
	C.COLS = heads
	local hs = {}
	for k, h in ipairs(heads) do
		local l = UI.Text(win, "GameFontNormalSmall", "TOPLEFT", 12 + h[2], ROWS_Y + 14, h[1])
		l:SetWidth(h[3]); l:SetJustifyH(h[4] or "LEFT")
		hs[k] = l
	end
	cui.columns = select(2, ...).Columns.New({ id = "crafting", name = "Crafting", win = win, y = ROWS_Y + 13, cols = heads, labels = { [4] = "Status" } })
	cui.columns:Head(hs)
end

local function Row(i)
	if cui.rows[i] then return cui.rows[i] end
	local row = CreateFrame("Button", "CraftingBuddyCrafterRow" .. i, win)
	row:SetSize(CW - 24, ROW_H)
	row:SetPoint("TOPLEFT", 12, ROWS_Y - (i - 1) * ROW_H)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.cells = {}
	if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp") end
	row:SetScript("OnClick", function(self)
		if CB.paused or not self.task then return end
		CB.Ask()
		C.CraftLine(self.task)
	end)
	for k, h in ipairs(C.COLS) do
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("LEFT", h[2], 0)
		fs:SetWidth(h[3]); fs:SetJustifyH(h[4] or "LEFT"); fs:SetWordWrap(false)
		row.cells[k] = fs
	end
	row:SetScript("OnEnter", function(self)
		local t = self.task
		if not t then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(t.rec.name)
		GameTooltip:AddLine("Click: craft all of it" .. (t.open and "" or (" (opens " .. t.prof .. " first)")) .. ".", 0.4, 1, 0.4)
		GameTooltip:AddLine(t.first and "Made first: the queue's recipes use it, and making it is cheaper than buying it (or its materials are held)."
			or "On the queue.", 0.8, 0.8, 0.8, true)
		if t.rank and not t.held then GameTooltip:AddLine(CB.CraftOrder.WHY[t.rank], 0.8, 0.8, 0.8, true) end
		if t.held then GameTooltip:AddLine("Held: " .. t.held .. "." .. (t.held ~= R.BOP_WHY and " Settings > Selling: Minimum profit." or ""), 1, 0.55, 0.1, true)
		elseif t.warn then GameTooltip:AddLine("You ticked it, so it is made all the same: " .. t.warn .. ".", 1, 0.55, 0.1, true) end
		for _, r in ipairs(t.rec.reagents or {}) do
			if not r.opt then
				local have = CB.InBags(r.id)
				GameTooltip:AddDoubleLine(("%d x %s"):format(r.n, CB.ItemLabel(r.id)), ("%d in bags"):format(have), 1, 1, 1, have >= r.n and 0.5 or 1, have >= r.n and 1 or 0.4, 0.4)
			end
		end
		local cost = t.rec.out and L.GetCost(t.rec.out)
		if cost then GameTooltip:AddLine(("Made ones cost %s each (first in, first out)."):format(Money(cost)), 0.8, 0.8, 0.8, true) end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	cui.columns:Row(row.cells)
	cui.rows[i] = row
	return row
end

function C.Draw()
	if not (CB.db and win:IsShown()) then return end
	cui.parts:SetChecked(CB.S().craftParts and true or false)
	cui.money:SetText(CB.Stats and CB.Stats.ShortText and CB.Stats.ShortText() or "")
	local t0, why, closed = C.Next()
	local tasks = C.tasks
	cui.offset = math.max(0, math.min(cui.offset, #tasks - ROWS))
	for i = 1, ROWS do
		local t = tasks[cui.offset + i]
		local row = cui.rows[i] or (t and Row(i))
		if t then
			row.task = t
			local c = row.cells
			local b = C.last
			local going = b and b.id == t.id and b.done < b.n and C.Busy()
			c[1]:SetText((going and "|cff66ccff>> |r" or (t == t0 and "|cff00ff00> |r" or "")) .. (t.warn and "|cffff9040! |r" or "") .. t.rec.name .. (t.first and " |cffffd100(first)|r" or "")
				.. (going and (" |cff66ccff%d of %d made|r"):format(b.done, b.n) or ""))
			c[2]:SetText(tostring(t.left))
			c[3]:SetText(t.can > 0 and tostring(math.min(t.can, t.left)) or "|cffff60600|r")
			if t.held then
				c[4]:SetText(("|cffff9040held: %s|r"):format(t.held))
			elseif t.can <= 0 then
				c[4]:SetText(("|cffff6060needs %d more %s|r"):format(t.shortN or 0, t.short and CB.ItemLabel(t.short) or "?"))
			elseif not t.open then
				c[4]:SetText(("|cffffd100open %s|r"):format(t.prof))
			else
				c[4]:SetText("|cff00ff00ready|r")
			end
			if t.rank and not t.held and t.can > 0 then c[4]:SetText(c[4]:GetText() .. CB.CraftOrder.TEXT[t.rank]) end
			if t.warn then c[4]:SetText((c[4]:GetText() or "") .. " |cffff9040(under minimum)|r") end
			local secs = C.Time(t.id)
			c[5]:SetText(secs and C.Duration(secs * t.left) or "|cff888888not timed|r")
			row:Show()
		elseif row then
			row.task = nil
			row:Hide()
		end
	end
	local b = C.last
	if b and b.done < b.n and C.Busy() then
		-- (0.18.0, Jon) the batch counts down with each craft made
		local rec = R.Get(b.id)
		local secs = C.Time(b.id)
		local nextIn = secs and math.max(0, secs * (b.n - b.done) - (GetTime() - (b.lastCast or b.at)))
		cui.next:SetText(("Crafting |cffffffff%s|r: |cff66ccff%d of %d made, %d left|r%s"):format(rec and rec.name or "?", b.done, b.n, b.n - b.done,
			nextIn and (" |cffffd100(next scroll in about %s)|r"):format(C.Duration(nextIn)) or ""))
	elseif t0 then
		cui.next:SetText(("Next: |cffffffff%d x %s|r"):format(why, t0.rec.name))
	else
		cui.next:SetText("Nothing to craft now: " .. why .. ".")
	end
	local key = GetBindingKey and GetBindingKey("CRAFTINGBUDDY_CRAFT")
	-- total crafting time of everything left, from the crafts timed so far
	local total, untimed = 0, 0
	for _, t in ipairs(tasks) do
		local secs = not t.held and C.Time(t.id)
		if t.held then
		elseif secs then total = total + secs * t.left else untimed = untimed + 1 end
	end
	local totalText = #tasks > 0 and (("Total crafting time: about |cffffffff%s|r%s. "):format(C.Duration(total),
		untimed > 0 and (" (+ %d recipe(s) not timed yet)"):format(untimed) or "")) or ""
	cui.sub:SetText(totalText .. (key and ("Craft key: " .. key .. ".") or "No craft key bound (/cb craftkey <key>)."))
	cui.craft:SetEnabled(t0 ~= nil or (closed ~= nil and CB.S().openProf and true or false)) -- (a press opens the profession)
end
C.Redraw = UI.Throttled(function() C.Draw() end, 0.15)
CB.Every(1, function() if C.frame:IsShown() and C.last and C.last.done < C.last.n then C.Redraw() end end) -- (the time left ticks down)
CB.On("CB_RECIPES", function() C.Redraw() end)
CB.On("CB_PRICES", function() C.Redraw() end)
CB.On("CB_SALES", function() C.Redraw() end)
CB.On("CB_OPTIONS", function() C.ApplyWheel() end)
CB.On("BAG_UPDATE_DELAYED", function() C.Redraw() end)
CB.On("CB_CRAFTED", function() C.Redraw(); CB.After(0.4, function() C.Redraw() end) end) -- (each craft: the Left column counts down)
CB.On("PLAYER_REGEN_ENABLED", function() C.ApplyWheel() end, true) -- (paused in a fight: the wheel is given back after it)
CB.On("CB_PAUSED", function() C.ApplyWheel() end)
CB.On("TRADE_SKILL_SHOW", function()
	-- (Recipes.lua sets R.open on the same event; a moment later, so the list is read)
	CB.After(0.6, function()
		if CB.S().craftAuto and not win:IsShown() then
			local prof = C.OpenProf()
			for _, t in ipairs(C.Build()) do if t.prof == prof then win:Show() break end end
		end
		C.ApplyWheel(); C.Redraw()
	end)
end)
CB.On("TRADE_SKILL_CLOSE", function() CB.After(0, function() C.ApplyWheel(); C.Redraw() end) end)
CB.On("CB_RECIPES", function() if C.pendingLine then CB.After(0.2, C.PendingLine) end end)
CB.On("TRADE_SKILL_SHOW", function() if C.pendingLine then CB.After(0.8, C.PendingLine) end end)
UI.OnShow(win, function() C.ApplyWheel(); C.Draw() end)
win:SetScript("OnHide", function() C.ApplyWheel() end)
win:SetScript("OnMouseWheel", function(_, delta) cui.offset = math.max(0, cui.offset - delta * 3); C.Draw() end)

function C.Toggle() if win:IsShown() then win:Hide() else win:Show() end end
CB.Window.AddButton("CraftingBuddyCraftingButton", "Crafting", 90, function() C.Toggle() end, "The crafting window: make what the queue needs, one key press at a time.")

CB.Command("craft", function() C.Toggle() end, "craft - the crafting window")
CB.Command("market", function() C.MarketQueue() end, "market - queue every craft your bags can make that pays at today's prices")
CB.Command("craftkey", function(rest)
	local key = CB.Trim(rest):upper()
	if key == "" then Print("/cb craftkey <key>: binds the next-craft key (e.g. /cb craftkey F10).") return end
	if InCombatLockdown and InCombatLockdown() then Print("not in combat.") return end
	SetBinding(key, "CRAFTINGBUDDY_CRAFT")
	if SaveBindings then SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1) end
	Print("%s makes the next craft.", key)
end, "craftkey <key> - the key that makes the next craft")
