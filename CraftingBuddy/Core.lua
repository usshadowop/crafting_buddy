--[[
	Crafting Buddy  -  the core: the one global table, saved data and its defaults, events, timers, chat, money,
	TradeSkillMaster figures, the slash command. Every other file hangs off _G.CraftingBuddy (see the .toc for the
	order). docs/CODE-OVERVIEW.md maps the whole addon.

	Saved data (account-wide, one table; the recipe store is per character inside it, the ledger and statistics are
	per account and tagged with the character, as Jon decided on 2026-12-16):
	  CraftingBuddyDB        settings, recipes per character, the queue, vendor prices, the bank memory, the ledger,
	                         the sales
	  CraftingBuddyPricesDB  the price readings and their three weeks of hourly history (big: kept apart so it can be
	                         deleted on its own)
]]

local ADDON_NAME = ...
ADDON_NAME = ADDON_NAME or "CraftingBuddy"

local CB = _G.CraftingBuddy or {}
_G.CraftingBuddy = CB
CB.ADDON = ADDON_NAME
CB.TITLE = "Crafting Buddy"

-- the version, from the .toc (the settings window shows it, and only there)
function CB.Version()
	local v = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")
	return v or "?"
end

-------------------------------------------------------------------------------
-- Saved data and its defaults
-------------------------------------------------------------------------------

-- Settings. A newer build fills in what an older one did not save; nothing here is ever renamed without a migration.
CB.DEFAULTS = {
	makeEach = 1,           -- Crafts of each: how many times a recipe is queued when ticked
	optional = false,       -- Count optional reagents (the game's optional slots)
	makeSub = true,         -- Craft reagents when cheaper (both prices known)
	sort = "name",          -- the main list's order (Window.lua: name, cost, profit, margin, rate, myRate, station)
	sortDesc = false,       -- highest first
	flat = false,           -- one list over every profession instead of a heading per profession
	paused = false,         -- (0.16.0) Pause: the addon does nothing until unticked; kept over a /reload
}

CB.db = nil      -- CraftingBuddyDB once ADDON_LOADED has run
CB.prices = nil  -- CraftingBuddyPricesDB

local function Table(t, k) if type(t[k]) ~= "table" then t[k] = {} end return t[k] end
CB.Table = Table

function CB.InitDB()
	CraftingBuddyDB = type(CraftingBuddyDB) == "table" and CraftingBuddyDB or {}
	CraftingBuddyPricesDB = type(CraftingBuddyPricesDB) == "table" and CraftingBuddyPricesDB or {}
	local db = CraftingBuddyDB
	local s = Table(db, "settings")
	for k, v in pairs(CB.DEFAULTS) do if s[k] == nil then s[k] = v end end
	Table(db, "chars")      -- [Name-Realm] = { profs, queue, hidden, bank, inMail }
	Table(db, "collapsed")  -- [profession] = true: folded away in the main window
	Table(db, "vendorBuy")  -- [itemID] = { unit, t, limited }: what a vendor charged, as seen
	db.settingsVersion = db.settingsVersion or 1
	CB.CheckSettings(s)
	CB.pausedByUser = s.paused and true or false
	CB.paused = CB.pausedByUser or CB.idle
	-- (2, 0.15.2) crafts were all filed as "craft"; now only the queue's outputs are. Older lots of anything that
	-- is not the output of a ticked recipe or a stock target become "made" (still costed, not offered for sale);
	-- this runs at CB_LOADED, once the recipes and the queue can be read
	if db.settingsVersion < 2 then CB.migrateLots = true end
	-- (3, 0.29.0, Jon: liquidate "at whatever the lowest price is") the liquidation cut was 10% to start with; left
	-- at that, it becomes 0: a copper under the lowest
	if db.settingsVersion < 3 and s.postLiqPct == 10 then s.postLiqPct = 0 end
	-- (0.31.0, Jon) auctions run 2 hours to start with: a length left at the old 24-hour default moves to 2
	if db.settingsVersion < 4 and (tonumber(s.postHours) or 24) == 24 then s.postHours = 2 end
	s.rateCancels = nil -- (0.86.0: the tick box of 0.79.0 is gone)
	db.settingsVersion = math.max(db.settingsVersion, 4)
	CB.db = db
	CB.prices = CraftingBuddyPricesDB
	return db
end

-- every saved setting is checked on load against what this build expects, so a value saved by an older build (a
-- string where a number is wanted, minutes where seconds are, out of range) is mended or put back to its default
-- instead of quietly doing the wrong thing. Returns the keys it mended (tests use it).
local FILTER_NUM = { minRate = true, minProfit = true, maxCost = true }
function CB.CheckSettings(s)
	local fixed = {}
	local function reset(k, v) s[k] = v; fixed[#fixed + 1] = k end
	for _, o in ipairs(CB.OPTIONS) do
		local k, v = o.key, o.key and s[o.key]
		if k and v ~= nil then
			if o.kind == "check" then
				if type(v) ~= "boolean" then reset(k, CB.DEFAULTS[k]) end
			elseif o.kind == "number" or o.kind == "money" then
				local n = tonumber(v)
				if o.kind == "money" and not n and type(v) == "string" and CB.ParseMoney then n = CB.ParseMoney(v) end
				if not n or n ~= n then reset(k, CB.DEFAULTS[k])
				else
					if o.min and n < o.min then n = o.min end
					if o.max and n > o.max then n = o.max end
					if n ~= v then reset(k, n) end
				end
			elseif o.kind == "text" then
				if type(v) ~= "string" then reset(k, CB.DEFAULTS[k]) end
			end
		end
	end
	-- the main window's filter boxes: a number or nothing
	for k in pairs(FILTER_NUM) do
		local v = s[k]
		if v ~= nil then
			local n = tonumber(v)
			if not n and type(v) == "string" and CB.ParseMoney then n = CB.ParseMoney(v) end
			if not n or n ~= n or n <= 0 then reset(k, nil) elseif n ~= v then reset(k, n) end
		end
	end
	return fixed
end

function CB.S() return CB.db and CB.db.settings or CB.DEFAULTS end

-- this character: "Name-Realm"
function CB.CharKey()
	local name = type(UnitName) == "function" and UnitName("player") or "?"
	local realm = type(GetRealmName) == "function" and GetRealmName() or ""
	return tostring(name) .. (realm ~= "" and ("-" .. realm) or "")
end

-- this character's part of the saved data (made on first use)
function CB.Char(key)
	local chars = Table(CB.db, "chars")
	key = key or CB.CharKey()
	local ch = Table(chars, key)
	Table(ch, "profs")   -- [profession] = { skill, max, at, line, recipes = { [recipeID] = rec } }
	Table(ch, "queue")   -- [recipeID] = { crafts, made, at }: ticked (on the queue)
	Table(ch, "hidden")  -- [recipeID] = true
	return ch
end

-------------------------------------------------------------------------------
-- Events, with any number of listeners, and timers (no C_Timer needed)
-------------------------------------------------------------------------------

local listeners = {}
local records = {} -- [listener] = true: it keeps the books, so it runs while paused too (0.71.0, "Pause" below)
local ev = CreateFrame("Frame")
-- (0.71.0) the AH mode switch lives in Item Sniper (its AHMode.lua); nil without a build that has it
function CB.AHMode()
	local IS = CB.ItemSniper()
	return IS and type(IS.AHMode) == "table" and IS.AHMode or nil
end
ev:SetScript("OnEvent", function(_, event, ...)
	local mode = CB.AHMode()
	if event == "AUCTION_HOUSE_SHOW" then
		if mode then mode.house(true) end -- (whose auction house is it? Before anything starts)
		CB.missedHouse = CB.paused
	end
	local all = not CB.paused or CB.PAUSE_OK[event] -- (0.16.0) paused: nothing but loading, "closed" events and the records
	if not CB.paused and CB.ASK_EVENT(event) then CB.Ask() end -- (0.49.0, S20) the player's own act: its lines show even asleep
	for _, fn in ipairs(listeners[event] or {}) do if all or records[fn] then fn(...) end end
	if event == "AUCTION_HOUSE_CLOSED" then
		CB.missedHouse = false
		if mode then mode.house(false) end
	end
end)
-- (0.49.0, S20) events that follow the player's own act: mail, money, crafting, a vendor, the profession window
function CB.ASK_EVENT(event)
	return event:find("^MAIL_") or event:find("^MERCHANT_") or event:find("^TRADE_SKILL") or event:find("^UNIT_SPELLCAST")
		or event == "PLAYER_MONEY" or event == "CLOSE_INBOX_ITEM" or event == "UI_ERROR_MESSAGE"
end
-- record = true: fn only writes down what happened, and runs while paused as well
function CB.On(event, fn, record)
	if record then records[fn] = true end
	if not listeners[event] then
		listeners[event] = {}
		pcall(ev.RegisterEvent, ev, event) -- (an event this client does not have is left out)
	end
	table.insert(listeners[event], fn)
end
-- call the listeners of one of the addon's own events ("CB_PRICES" and the like): never registered with the game
-- (0.38.0) The game's "CraftingBuddy has been blocked from an action only available to the Blizzard UI" box never
-- says which action. These two events do (ADDON_ACTION_FORBIDDEN is the box; ADDON_ACTION_BLOCKED is silent):
-- say it in chat so the owner can report it. Not paused-guarded: a report is never an action.
local function Blocked(kind) return function(addon, fn)
	if addon ~= CB.ADDON then return end
	-- (0.53.1, Jon: "strange error", a silent UNKNOWN() just before a craft in another profession) opening a
	-- profession's window from the addon (OpenTradeSkill: the next-step key, the wheel or a click on a Crafting line)
	-- runs Blizzard's window code from our call, and a protected call inside it is refused silently. The window opens
	-- and the craft goes on, so within a few seconds of our own open it goes to the log as a note, not a red line.
	-- [unverified: inferred from the timing; the taint log would show it]
	local op = CB.Crafter and CB.Crafter.opening
	if kind == "silently blocked" and (fn == nil or tostring(fn):find("^UNKNOWN")) and op and GetTime() - op.at < 5 then
		if CB.Log then CB.Log("info", "opening %s: the game silently refused a protected call inside its own window code (harmless)", tostring(op.prof)) end
		return
	end
	CB.Print("|cffff4040the game %s this addon's call of %s.|r Please report it (and /console taintLog 1, then /reload, writes the stack to Logs\\taint.log).", kind, tostring(fn))
end end
CB.On("ADDON_ACTION_FORBIDDEN", Blocked("blocked"))
CB.On("ADDON_ACTION_BLOCKED", Blocked("silently blocked"))

function CB.Fire(event, ...)
	for _, fn in ipairs(listeners[event] or {}) do fn(...) end
end

local timers = {}
local tf = CreateFrame("Frame")
tf:SetScript("OnUpdate", function()
	-- (0.16.0) a paused addon's timers wait, the records' excepted; they run once it resumes
	if #timers == 0 then return end
	local now = GetTime()
	local due = {}
	local i = 1
	while i <= #timers do
		if timers[i].at <= now and (timers[i].record or not CB.paused) then due[#due + 1] = table.remove(timers, i) else i = i + 1 end
	end
	for _, t in ipairs(due) do t.fn() end
end)
function CB.After(seconds, fn, record) timers[#timers + 1] = { at = GetTime() + (seconds or 0), fn = fn, record = record } end

-- a function run every `seconds` (from the first frame on), for as long as the game runs
function CB.Every(seconds, fn)
	local f = CreateFrame("Frame")
	local due = 0
	f:SetScript("OnUpdate", function()
		if CB.paused then return end
		local now = GetTime()
		if now < due then return end
		due = now + seconds
		fn()
	end)
	return f
end

-------------------------------------------------------------------------------
-- Chat, money, small helpers
-------------------------------------------------------------------------------

-- (0.49.0, S20, Jon) asleep (no window of ours open): nothing in chat on its own. A line still shows when it answers
-- the player's own act in this frame: a slash command, an option, a key, mail taken, a craft, a vendor (CB.Ask).
function CB.Ask() CB.askAt = GetTime() end
CB.REPEAT_QUIET = 5
function CB.Asking() return CB.askAt == GetTime() end
function CB.Print(fmt, ...)
	local msg = select("#", ...) > 0 and fmt:format(...) or tostring(fmt)
	-- (0.54.0, Jon: two thirds of the log was "the auction house is busy" and "a purchase is still on its way", up to
	-- 28 a second from the wheel) the same line again within CB.REPEAT_QUIET seconds is said once: not in chat, not
	-- in the log. Sales and the other log kinds are written by their own code and are never held back.
	local now = GetTime()
	CB.said = CB.said or {}
	if CB.said[msg] and now - CB.said[msg] < CB.REPEAT_QUIET then return end
	CB.said[msg] = now
	CB.saidN = (CB.saidN or 0) + 1
	if CB.saidN > 200 then
		CB.saidN = 0
		for k, t in pairs(CB.said) do if now - t >= CB.REPEAT_QUIET then CB.said[k] = nil end end
	end
	local quiet = (CB.paused or CB.Awake and not CB.Awake()) and not CB.Asking()
	if DEFAULT_CHAT_FRAME and not quiet then DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffCrafting Buddy:|r " .. msg) end
	-- (0.32.0, Jon) every chat line goes into the log too (the "Chat messages" kind; a warning in orange or red: "Errors")
	if CB.Log and not CB.logging then
		CB.logging = true
		pcall(CB.Log, msg:find("|cffff[0-8]") and "error" or "message", "%s", msg)
		CB.logging = nil
	end
end

function CB.Trim(t) return (tostring(t or "")):match("^%s*(.-)%s*$") end

-- copper as the game's coin text
function CB.Money(copper)
	copper = math.floor((tonumber(copper) or 0) + 0.5)
	if copper < 0 then return "-" .. CB.Money(-copper) end
	if GetMoneyString then return GetMoneyString(copper, true) end
	return ("%dg %ds %dc"):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

-- copper as plain text for an edit box: "5g30s", "50s", "12c", "-2g"
function CB.PlainMoney(copper)
	copper = math.floor((tonumber(copper) or 0) + 0.5)
	local sign = copper < 0 and "-" or ""
	copper = math.abs(copper)
	local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
	local t = ""
	if g > 0 then t = t .. g .. "g" end
	if s > 0 then t = t .. s .. "s" end
	if c > 0 or t == "" then t = t .. c .. "c" end
	return sign .. t
end

-- "5g", "2g50s", "50s", "12c", "1.5" (gold), "-2g" -> copper; nil when it is not an amount
function CB.ParseMoney(text)
	local t = CB.Trim(text):lower():gsub("%s", "")
	if t == "" then return nil end
	local sign = 1
	if t:sub(1, 1) == "-" then sign, t = -1, t:sub(2) end
	local plain = tonumber(t)
	if plain then return math.floor(plain * 10000 + 0.5) * sign end
	local total, rest, any = 0, t, false
	for _, unit in ipairs({ { "g", 10000 }, { "s", 100 }, { "c", 1 } }) do
		local n, after = rest:match("^(%d+%.?%d*)" .. unit[1] .. "(.*)$")
		if n then total, rest, any = total + tonumber(n) * unit[2], after, true end
	end
	if rest ~= "" or not any then return nil end
	return math.floor(total + 0.5) * sign
end

-- seconds as "12 s", "3 min" or "1 h 05 min"
function CB.Ago(s)
	s = math.max(0, math.floor(s or 0))
	if s < 60 then return ("%d s"):format(s) end
	if s < 3600 then return ("%d min"):format(math.floor(s / 60)) end
	if s < 86400 * 2 then return ("%d h %02d min"):format(math.floor(s / 3600), math.floor(s % 3600 / 60)) end
	return ("%d days"):format(math.floor(s / 86400))
end

-- an item's name and link as far as the client has it now (asks for it when it does not, at most every 10 s)
local asked = {}
-- (0.40.0, Jon) does the item bind when picked up? The 14th value of the item's info: 1 = on pickup. Unknown until
-- the game has the item loaded (then nil: not treated as binding).
function CB.BoP(id)
	if not id then return nil end
	local bind
	if C_Item and C_Item.GetItemInfo then bind = select(14, C_Item.GetItemInfo(id))
	elseif GetItemInfo then bind = select(14, GetItemInfo(id)) end
	if bind == nil and CB.ItemName then CB.ItemName(id) end -- (asks the game to load it)
	return bind == 1
end

function CB.ItemName(id)
	if not id then return nil end
	local name, link
	if C_Item and C_Item.GetItemInfo then name, link = C_Item.GetItemInfo(id) end
	if not name and C_Item and C_Item.GetItemNameByID then name = C_Item.GetItemNameByID(id) end
	if not name and C_Item and C_Item.RequestLoadItemDataByID then
		local now = GetTime()
		if not asked[id] or now - asked[id] > 10 then asked[id] = now; C_Item.RequestLoadItemDataByID(id) end
	end
	return name, link
end
function CB.ItemLabel(id) return CB.ItemName(id) or ("item " .. tostring(id)) end

-- what the bags hold of an item (bags only: what you can craft or post with right now)
-- a vendor's item: price (of one purchase), stack (units per purchase), numAvailable (-1: no limit), extended cost.
-- This client's call is C_MerchantFrame.GetItemInfo(index), a table [doc, forever branch]; the old global
-- GetMerchantItemInfo failed in game ("attempt to call a nil value", 0.12.4), so it is only a guarded fallback.
function CB.MerchantItem(index)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local ok, info = pcall(C_MerchantFrame.GetItemInfo, index)
		if ok and type(info) == "table" then
			return tonumber(info.price), tonumber(info.stackCount), tonumber(info.numAvailable), info.hasExtendedCost and true or false
		end
	end
	if GetMerchantItemInfo then
		local ok, _, _, price, stack, avail, _, _, extended = pcall(GetMerchantItemInfo, index)
		if ok then return tonumber(price), tonumber(stack), tonumber(avail), extended and true or false end
	end
	return nil
end

-- how many of an item are worn or sit in the bag slots (a bag in use is not stock: Jon, 2026-12-17)
function CB.Equipped(id)
	if not (id and GetInventoryItemID) then return 0 end
	local n = 0
	for slot = 0, 19 do
		if GetInventoryItemID("player", slot) == id then n = n + 1 end
	end
	for bag = 1, NUM_BAG_SLOTS or 4 do
		local slot = C_Container and C_Container.ContainerIDToInventoryID and C_Container.ContainerIDToInventoryID(bag) or (19 + bag)
		if GetInventoryItemID("player", slot) == id then n = n + 1 end
	end
	return n
end

-- how many are in the bags, not counting any that are worn or used as a bag (the game's count includes those)
function CB.InBags(id)
	local n = 0
	if C_Item and C_Item.GetItemCount then n = C_Item.GetItemCount(id, false) or 0
	elseif GetItemCount then n = GetItemCount(id, false) or 0 end
	if n > 0 then n = math.max(0, n - CB.Equipped(id)) end
	return n
end

-- a value the client may hand over as a secret (quick start, section 10): treat it as missing
function CB.Secret(v) return issecretvalue and issecretvalue(v) or false end

-------------------------------------------------------------------------------
-- TradeSkillMaster (optional): TSM_API.GetCustomPriceValue(source, "i:<id>"), contained in a pcall
-------------------------------------------------------------------------------

function CB.TSM(source, itemID)
	local api = _G.TSM_API
	if not (api and api.GetCustomPriceValue and itemID) then return nil end
	local ok, v = pcall(api.GetCustomPriceValue, source, "i:" .. itemID)
	if ok and type(v) == "number" then return v end
	return nil
end
-- a TSM fraction (the region sale rate): TSM rounds to whole numbers [game], so ask for a thousand times it
function CB.TSMFraction(source, itemID)
	local v = CB.TSM(source .. "*1000", itemID)
	if v then return v / 1000 end
	return CB.TSM(source, itemID)
end

-------------------------------------------------------------------------------
-- Item Sniper, when it is loaded (FOUNDATION.md section 11). Every call is optional.
-------------------------------------------------------------------------------

function CB.ItemSniper() return type(_G.ItemSniper) == "table" and _G.ItemSniper or nil end

-------------------------------------------------------------------------------
-- The options list. Every file adds its options here as it loads (CB.AddOption); Options.lua, loaded last, builds
-- the settings window and the Options > AddOns page from this one list, so the two always match.
--   { header = "Section" }
--   { key, label, help, kind = "check" | "number" | "money" | "text", default, min, max, width, onChange }
-------------------------------------------------------------------------------

CB.OPTIONS = {}
function CB.AddOption(o)
	CB.OPTIONS[#CB.OPTIONS + 1] = o
	if o.key and o.default ~= nil and CB.DEFAULTS[o.key] == nil then CB.DEFAULTS[o.key] = o.default end
end

-------------------------------------------------------------------------------
-- Pause (0.16.0; the owner's standard for every addon: research/OFF-SWITCH.md in wow_addon_notes). Ticked, the
-- addon does nothing: no event reaches a listener (CB.PAUSE_OK and the records excepted), no timer runs, no key
-- binding, every window hides and none opens, until it is unticked. No /reload either way. The setting is
-- saved, so a paused addon stays paused over a /reload. The switch stays within reach while paused: the settings
-- window (the minimap button's right click), the page under Options > AddOns, and /cb pause.
-- (0.71.0, Jon, 2026-12-24: he does not want to pause and lose the records) Paused, the books are still kept, quietly:
-- purchases already confirmed, sales and returns from the mail, posts and cancels by whoever makes them, crafts, vendor
-- buys, the bank, your auctions when anyone reads them. Those listeners are given to CB.On / CB.After with record =
-- true. None of them sends anything (G.Send refuses while paused).
-- (0.71.0) The addon is off for one of two reasons: the player's own Pause (settings.paused, saved), or idle, the AH
-- mode switch having given this auction house to Item Sniper (CB.idle, never saved; Item Sniper's AHMode.lua decides
-- and calls CB.SetIdle). CB.paused is true for either: every handler reads it, so it costs one table read.
-------------------------------------------------------------------------------

CB.paused = false
-- events a paused addon still takes: loading, logging out (saving), and the game telling us a window closed, so
-- that nothing believes the auction house, mailbox, vendor or bank is still open when it resumes
CB.PAUSE_OK = { ADDON_LOADED = true, PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true, PLAYER_LOGOUT = true,
	AUCTION_HOUSE_CLOSED = true, MERCHANT_CLOSED = true, MAIL_CLOSED = true, BANKFRAME_CLOSED = true, TRADE_SKILL_CLOSE = true,
	ADDON_ACTION_FORBIDDEN = true, ADDON_ACTION_BLOCKED = true }

function CB.Paused() return CB.paused end

CB.idle = false
function CB.UserPaused() return CB.S().paused and true or false end
function CB.IdleOnly() return CB.idle and not CB.UserPaused() end

local pausedWindows = {} -- the windows that were open when the addon went off, opened again when it comes back on
local hidByHouse -- they were closed by the auction house opening (not by a click)

-- brings CB.paused in line with the two reasons. house: the auction house opening or closing is the cause
local function Sync(house)
	local on = CB.UserPaused() or CB.idle
	if CB.paused == on then return end
	CB.paused = on
	local UI, O = CB.UI, CB.Options
	local settings = O and O.window
	if on then
		pausedWindows, hidByHouse = {}, house
		for _, win in ipairs(UI and UI.windows or {}) do
			if win ~= settings and win:IsShown() then pausedWindows[#pausedWindows + 1] = win; win:Hide() end
		end
		-- (a purchase not yet confirmed is let go: nothing is bought from here on)
		local Or = CB.Order
		if Or then
			Or.prep = nil
			local f = Or.inflight
			if f and f.commodity and not f.quoted then Or.inflight, CB.Gate.hold = nil, nil end
		end
	else
		-- (leaving the auction house after a switch by hand opens nothing: only what its opening had closed comes back)
		if not house or hidByHouse then for _, win in ipairs(pausedWindows) do win:Show() end end
		pausedWindows = {}
		if CB.missedHouse then -- the auction house opened meanwhile: what its opening starts, starts now
			CB.missedHouse = false
			for _, fn in ipairs(listeners.AUCTION_HOUSE_SHOW or {}) do if not records[fn] then fn() end end
		end
	end
	if O and O.RefreshAll then O.RefreshAll() end
	CB.Fire("CB_PAUSED", on)
	if not on then CB.Fire("CB_RECIPES") end -- (what was recorded meanwhile is drawn)
end

-- the AH mode switch (called by Item Sniper's AHMode.lua)
function CB.SetIdle(on, house)
	on = on and true or false
	if CB.idle == on then return end
	CB.idle = on
	if CB.Log and not CB.UserPaused() then CB.Log("pause", on and "idle: Item Sniper has the auction house (AH mode)" or "no longer idle") end
	Sync(house)
	if CB.Minimap and CB.Minimap.Refresh then CB.Minimap.Refresh() end
end

-- the player's own switch
function CB.SetPaused(on, quiet)
	on = on and true or false
	local was = CB.pausedByUser or false
	CB.S().paused = on
	CB.pausedByUser = on
	if was == on then return end
	if CB.Log then CB.Log("pause", on and "paused" or "resumed") end
	if on then Sync() end
	local mode = CB.AHMode()
	if mode then mode.apply() end -- (who is idle follows from who is paused)
	Sync()
	if CB.Minimap and CB.Minimap.Refresh then CB.Minimap.Refresh() end
	if quiet then return end
	CB.Ask()
	if on then CB.Print("paused: nothing runs and no window opens until Pause is unticked (the settings, or /cb pause off). Purchases, sales, posts, crafts and mail are still recorded.")
	elseif CB.paused then CB.Print("resumed, but idle at this auction house: Item Sniper has it (AH mode). /cb mode crafting switches.")
	else CB.Print("resumed.") end
end

CB.AddOption({ header = "Pause" })
CB.AddOption({ key = "paused", kind = "check", label = "Pause Crafting Buddy", default = false,
	help = "Switches the whole addon off without disabling it in the AddOns list and without a /reload: nothing is read, bought, crafted or posted, no key does anything, and no window opens, until this is unticked. The records go on: purchases, sales, posts, cancels, crafts and mail are still counted. Settings stay within reach: this window, Options > AddOns > Crafting Buddy, and /cb pause.",
	onChange = function(v) CB.SetPaused(v) end })

-------------------------------------------------------------------------------
-- Loading
-------------------------------------------------------------------------------

CB.On("ADDON_LOADED", function(name)
	if name ~= ADDON_NAME then return end
	CB.InitDB()
	CB.Fire("CB_LOADED")
end)
CB.On("PLAYER_LOGIN", function()
	if not CB.db then CB.InitDB() end
	CB.Fire("CB_LOGIN")
end)

-------------------------------------------------------------------------------
-- The slash command: /cb or /craftingbuddy. Each file adds its words with CB.Command.
-------------------------------------------------------------------------------

CB.commands, CB.commandOrder = {}, {}
-- word: what is typed after /cb; fn(rest); help: one line for the list (nil: not listed)
function CB.Command(word, fn, help)
	if not CB.commands[word] then CB.commandOrder[#CB.commandOrder + 1] = word end
	CB.commands[word] = { fn = fn, help = help }
end

local PAUSED_OK_WORDS = { pause = true, mode = true, options = true, version = true, help = true }
function CB.Slash(msg)
	CB.Ask()
	local word, rest = CB.Trim(msg):match("^(%S*)%s*(.-)$")
	word = (word or ""):lower()
	if CB.paused and not PAUSED_OK_WORDS[word] then
		if CB.IdleOnly() then -- (0.71.0) idle: asking for the window is asking for the auction house
			if word == "" then CB.AHMode().set("crafting")
			else CB.Print("idle at this auction house: Item Sniper has it (AH mode). /cb mode crafting switches.") end
			return
		end
		-- (0.16.0) paused: no command works but the ones that reach the switch; a bare /cb opens the settings
		CB.Print("paused. /cb pause off (or untick Pause in the settings) resumes it.")
		if word == "" and CB.Options then CB.Options.ToggleWindow() end
		return
	end
	if word == "" then
		if CB.Window then CB.Window.Toggle() end
		return
	end
	local c = CB.commands[word]
	if c then c.fn(rest or "") return end
	CB.Print("commands (/cb or /craftingbuddy):")
	for _, w in ipairs(CB.commandOrder) do
		local h = CB.commands[w].help
		if h then CB.Print("  /cb %s", h) end
	end
end
SLASH_CRAFTINGBUDDY1 = "/cb"
SLASH_CRAFTINGBUDDY2 = "/craftingbuddy"
-- (0.49.1) Never assign the global SlashCmdList itself (it was "SlashCmdList = SlashCmdList or {}"): that taints it,
-- and every macro the game runs looks its commands up there, so any secure macro button (Ench Seller Helper's Find,
-- our own Vendor finder) was blocked by the game "because of CraftingBuddy". Only add our key to the game's table.
SlashCmdList.CRAFTINGBUDDY = function(msg) CB.Slash(msg) end

CB.Command("version", function() CB.Print("version %s.", CB.Version()) end, "version - the version installed")
CB.Command("pause", function(rest)
	local a = CB.Trim(rest):lower()
	if a == "on" then CB.SetPaused(true)
	elseif a == "off" then CB.SetPaused(false)
	elseif a == "" then CB.SetPaused(not CB.UserPaused())
	else CB.Print("/cb pause [on | off] (now %s)", CB.UserPaused() and "paused" or CB.idle and "idle: AH mode" or "running") end
end, "pause [on|off] - switch the whole addon off or on without a /reload (also Pause in the settings)")
CB.Command("mode", function(rest)
	local mode = CB.AHMode()
	if mode then mode.slash(rest) else CB.Print("the AH mode switch needs Item Sniper 1.188.0 or newer enabled beside Crafting Buddy.") end
end, "mode [sniper|crafting|both] - which addon works at the auction house, Item Sniper or this; the idle one goes on recording")
-- the switch on the windows used at the auction house
CB.On("CB_LOGIN", function()
	local mode = CB.AHMode()
	if not mode then return end
	mode.attach(CB.Window.frame)
	mode.attach(CB.Order.frame)
end)
