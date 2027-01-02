--[[
	Crafting Buddy  -  the activity log (Jon, 2026-12-17, 0.27.0): a timed line for everything the addon does,
	purchases (auction house and vendor), crafts, posts, sales, cancels, restocks queued or dropped, so that it can
	be looked through in game (the Log button on the main window, /cb log) and read later from the saved variables
	(WTF\Account\<account>\SavedVariables\CraftingBuddy.lua, CraftingBuddyDB.log) to answer questions.

	An entry: { t = time(), k = kind, m = text, ch = "Name-Realm", step = true when it came from the next-step key or
	the scroll wheel (the automation) }. The newest Log.KEEP entries are kept.
]]

local CB = _G.CraftingBuddy
local UI = CB.UI

local Log = { KEEP = 3000 }
CB.ActivityLog = Log

-- (0.32.0, Jon) every kind of entry, each with its own tick box in the window
Log.KINDS = { buy = "|cff00ff00buy|r", vendor = "|cff00ff00vendor|r", craft = "|cffffd100craft|r", held = "|cffff9040held|r",
	post = "|cff66ccffpost|r", sale = "|cff00ff00sale|r", expired = "|cffff8800expired|r", cancel = "|cffff8800cancel|r",
	restock = "|cffffd100restock|r", rate = "|cff66ccffrate|r", setting = "|cffccccccsetting|r", pause = "|cffccccccpause|r",
	ah = "|cffccccccAH|r", error = "|cffff4040error|r", message = "|cff888888message|r", info = "|cff888888note|r" }
Log.ORDER = { "buy", "vendor", "craft", "held", "post", "sale", "expired", "cancel",
	"restock", "rate", "setting", "pause", "ah", "error", "message", "info" }
Log.LABEL = { buy = "Bought (AH)", vendor = "Bought (vendor)", craft = "Crafted", held = "Held crafts", post = "Posted",
	sale = "Sold", expired = "Expired", cancel = "Cancelled", restock = "Restocks", rate = "Sale rates", setting = "Settings",
	pause = "Pause", ah = "Auction house", error = "Errors", message = "Chat messages", info = "Notes" }
Log.HELP = { buy = "Purchases at the auction house.", vendor = "Purchases from vendors.", craft = "Crafts made.",
	held = "Queued crafts held because they no longer pay, and back when they pay again.", post = "Auctions posted.",
	sale = "Sales, when their gold is taken from the mail.", expired = "Auctions that came back unsold.",
	cancel = "Auctions cancelled, by any addon or by hand.", restock = "Restocks queued or held back.",
	rate = "Changes to an item's sale rate (My rate) and what changed it.", setting = "A setting changed, and to what.",
	pause = "The addon paused or resumed.", ah = "The auction house opened or closed.",
	error = "Anything that went wrong: a refused or failed purchase, a refused post, a warning.",
	message = "Every line Crafting Buddy writes in the chat (off to start with: most repeat the other entries).",
	info = "Other notes." }
Log.HIDDEN_AT_START = { message = true }

local function DB()
	CB.db.log = type(CB.db.log) == "table" and CB.db.log or {}
	return CB.db.log
end

-- the step key or the wheel ran a step a moment ago: what follows comes from the automation
function Log.FromStep() return CB.stepAt and GetTime() - CB.stepAt < 8 or false end

function CB.Log(kind, fmt, ...)
	if not CB.db then return end
	local ok, text = pcall(string.format, fmt, ...)
	if not ok then text = tostring(fmt) end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local list = DB()
	list[#list + 1] = { t = time(), k = kind, m = text, ch = CB.CharKey(), step = Log.FromStep() or nil }
	local over = #list - Log.KEEP
	if over > 0 then for _ = 1, over do table.remove(list, 1) end end
	if Log.frame and Log.frame:IsShown() then Log.Redraw() end
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------

local LW, ROWS, ROW_H, ROWS_Y = 880, 20, 16, -110
local win = UI.Window("CraftingBuddyLog", { title = "Activity log", width = LW, height = -ROWS_Y + ROWS * ROW_H + 44, x = 0, y = 0 })
win:EnableMouseWheel(true)
Log.frame = win
local lui = { rows = {}, offset = 0 }

function Log.HideDB()
	CB.db.logHide = type(CB.db.logHide) == "table" and CB.db.logHide or {}
	return CB.db.logHide
end
function Log.Hidden(k)
	local h = CB.db and Log.HideDB()[k]
	if h == nil then return Log.HIDDEN_AT_START[k] or false end
	return h
end

do
	-- one tick box per kind, two rows of 8; All / None
	lui.boxes = {}
	for i, k in ipairs(Log.ORDER) do
		local c = UI.Check(win, "CraftingBuddyLogShow_" .. k, Log.LABEL[k], function(on)
			Log.HideDB()[k] = not on
			lui.offset = 0
			Log.Draw()
		end, "Show " .. Log.LABEL[k]:lower() .. ": " .. Log.HELP[k])
		local col, line = (i - 1) % 8, math.floor((i - 1) / 8)
		c:SetPoint("TOPLEFT", 12 + col * 100, -28 - line * 20)
		lui.boxes[k] = c
	end
	local all = UI.Button(win, "CraftingBuddyLogAll", "All", 44, function()
		for _, k in ipairs(Log.ORDER) do Log.HideDB()[k] = false end
		lui.offset = 0; Log.Draw()
	end, "Tick every kind.")
	all:SetPoint("TOPLEFT", 815, -30)
	local none = UI.Button(win, "CraftingBuddyLogNone", "None", 44, function()
		for _, k in ipairs(Log.ORDER) do Log.HideDB()[k] = true end
		lui.offset = 0; Log.Draw()
	end, "Untick every kind (then tick the ones to see).")
	none:SetPoint("TOPLEFT", 815, -52)
end

do
	lui.note = UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", 12, -78, "")
	lui.note:SetPoint("RIGHT", win, "RIGHT", -110, 0); lui.note:SetJustifyH("LEFT")
	local ex = UI.Button(win, "CraftingBuddyLogExport", "Export", 90, function() Log.ToggleExport() end,
		"The entries shown, one per line, to copy (ctrl-A, ctrl-C).")
	ex:SetPoint("TOPRIGHT", -12, -74)
	local heads, hs = { { "When", 0, 120 }, { "What", 125, 60 }, { "", 190, 640 } }, {}
	for k, h in ipairs(heads) do
		local t = UI.Text(win, "GameFontNormalSmall", "TOPLEFT", 12 + h[2], ROWS_Y + 14, h[1])
		t:SetWidth(h[3]); t:SetJustifyH("LEFT")
		hs[k] = t
	end
	lui.columns = select(2, ...).Columns.New({ id = "log", name = "Activity log", win = win, y = ROWS_Y + 13, cols = heads, labels = { [3] = "Entry" }, flex = 3 })
	lui.columns:Head(hs)
end

local function Shown()
	local out = {}
	local list = CB.db and DB() or {}
	for i = #list, 1, -1 do
		local e = list[i]
		if not Log.Hidden(e.k) then out[#out + 1] = e end
	end
	return out
end

local function When(t) return date("%m-%d %H:%M:%S", t) end

local function Row(i)
	if lui.rows[i] then return lui.rows[i] end
	local row = CreateFrame("Frame", "CraftingBuddyLogRow" .. i, win)
	row:SetSize(LW - 24, ROW_H)
	row:SetPoint("TOPLEFT", 12, ROWS_Y - (i - 1) * ROW_H)
	row.cells = {}
	for k, c in ipairs({ { 0, 120 }, { 125, 60 }, { 190, 640 } }) do
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("LEFT", c[1], 0); fs:SetWidth(c[2]); fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
		row.cells[k] = fs
	end
	lui.columns:Row(row.cells)
	lui.rows[i] = row
	return row
end

function Log.Draw()
	if not (CB.db and win:IsShown()) then return end
	for k, c in pairs(lui.boxes or {}) do c:SetChecked(not Log.Hidden(k)) end
	local list = Shown()
	lui.offset = math.max(0, math.min(lui.offset, #list - ROWS))
	for i = 1, ROWS do
		local e = list[lui.offset + i]
		local row = lui.rows[i] or (e and Row(i))
		if e then
			row.cells[1]:SetText(When(e.t))
			row.cells[2]:SetText(Log.KINDS[e.k] or e.k)
			row.cells[3]:SetText((e.step and "|cff888888[step]|r " or "") .. e.m)
			row:Show()
		elseif row then
			row:Hide()
		end
	end
	lui.note:SetText(#list == 0 and "Nothing to show: tick the kinds to see above." or ("%d entr%s, newest first; the wheel scrolls. [step]: done by the next-step key or the scroll wheel."):format(#list, #list == 1 and "y" or "ies"))
end
Log.Redraw = UI.Throttled(function() Log.Draw() end, 0.2)
UI.OnShow(win, function() Log.Draw() end)
win:SetScript("OnMouseWheel", function(_, delta) lui.offset = math.max(0, lui.offset - delta * 5); Log.Draw() end)

function Log.Export()
	local out = { "When\tWhat\tCharacter\tStep\tText" }
	local list = Shown()
	for i = #list, 1, -1 do
		local e = list[i]
		out[#out + 1] = table.concat({ date("%Y-%m-%d %H:%M:%S", e.t), e.k, e.ch or "", e.step and "step" or "", e.m }, "\t")
	end
	return table.concat(out, "\n")
end

local exportWin
-- (0.69.0, S30) the Export button: a second click closes the text window
function Log.ToggleExport() if exportWin and exportWin:IsShown() then exportWin:Hide() else Log.ShowExport() end end
function Log.ShowExport()
	if not exportWin then
		exportWin = UI.Window("CraftingBuddyLogExportWin", { title = "Activity log: ctrl-A, ctrl-C to copy", width = 700, height = 380 })
		local sf = CreateFrame("ScrollFrame", "CraftingBuddyLogExportScroll", exportWin, "UIPanelScrollFrameTemplate")
		sf:SetPoint("TOPLEFT", 12, -30); sf:SetPoint("BOTTOMRIGHT", -32, 12)
		local e = CreateFrame("EditBox", "CraftingBuddyLogExportBox", sf)
		e:SetMultiLine(true); e:SetFontObject(ChatFontNormal); e:SetWidth(640); e:SetAutoFocus(false)
		e:SetScript("OnEscapePressed", function(self) self:ClearFocus(); exportWin:Hide() end)
		sf:SetScrollChild(e)
		exportWin.box = e
	end
	exportWin.box:SetText(Log.Export())
	exportWin:Show()
	exportWin.box:SetFocus()
	exportWin.box:HighlightText()
end

function Log.Toggle() if win:IsShown() then win:Hide() else win:Show() end end
CB.Window.AddButton("CraftingBuddyLogButton", "Log", 60, function() Log.Toggle() end, "The activity log: every purchase, craft, post, sale, cancel and restock, with its time.")
CB.Command("log", function() Log.Toggle() end, "log - the activity log")

-- (0.32.0) entries for the game's events Crafting Buddy follows
CB.On("AUCTION_HOUSE_SHOW", function() if not CB.paused then CB.Log("ah", "auction house opened") end end)
CB.On("AUCTION_HOUSE_CLOSED", function() if not CB.paused then CB.Log("ah", "auction house closed") end end)
CB.On("AUCTION_HOUSE_SHOW_ERROR", function() if not CB.paused then CB.Log("error", "the auction house refused an action") end end)
CB.On("AUCTION_HOUSE_POST_ERROR", function() if not CB.paused then CB.Log("error", "the auction house refused a post") end end)
CB.On("COMMODITY_PURCHASE_FAILED", function() if not CB.paused then CB.Log("error", "a purchase failed (someone bought those units first)") end end)
CB.On("CB_OPTIONS", function(key, value)
	if CB.paused or key == "paused" then return end
	local label = key
	for _, o in ipairs(CB.OPTIONS or {}) do if o.key == key then label = o.label or key end end
	local v = value
	if type(v) == "boolean" then v = v and "on" or "off" elseif v == nil then v = "empty" end
	CB.Log("setting", "%s set to %s", label, tostring(v))
end)
