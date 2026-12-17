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

Log.KINDS = { buy = "|cff00ff00buy|r", vendor = "|cff00ff00vendor|r", craft = "|cffffd100craft|r", post = "|cff66ccffpost|r",
	sale = "|cff00ff00sale|r", cancel = "|cffff8800cancel|r", restock = "|cffffd100restock|r", rate = "|cff66ccffrate|r", info = "|cff888888note|r" }
Log.ORDER = { "all", "buy", "vendor", "craft", "post", "sale", "cancel", "restock", "rate", "info" }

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

local LW, ROWS, ROW_H, ROWS_Y = 860, 20, 16, -62
local win = UI.Window("CraftingBuddyLog", { title = "Activity log", width = LW, height = -ROWS_Y + ROWS * ROW_H + 44, x = 0, y = 0 })
win:EnableMouseWheel(true)
Log.frame = win
local lui = { rows = {}, offset = 0, kind = "all" }

local function KindText() return lui.kind == "all" and "Show: everything" or ("Show: " .. lui.kind) end

do
	local kb = UI.Button(win, "CraftingBuddyLogKind", KindText(), 140, function(self)
		local k = 1
		for i, v in ipairs(Log.ORDER) do if v == lui.kind then k = i end end
		lui.kind = Log.ORDER[k % #Log.ORDER + 1]
		self:SetText(KindText())
		lui.offset = 0
		Log.Draw()
	end, "Which kind of entry to show: a click goes to the next.")
	kb:SetPoint("TOPLEFT", 12, -30)
	lui.note = UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", 162, -35, "")
	lui.note:SetPoint("RIGHT", win, "RIGHT", -110, 0); lui.note:SetJustifyH("LEFT")
	local ex = UI.Button(win, "CraftingBuddyLogExport", "Export", 90, function() Log.ShowExport() end,
		"The entries shown, one per line, to copy (ctrl-A, ctrl-C).")
	ex:SetPoint("TOPRIGHT", -12, -30)
	for _, h in ipairs({ { "When", 0, 120 }, { "What", 125, 60 }, { "", 190, 640 } }) do
		local t = UI.Text(win, "GameFontNormalSmall", "TOPLEFT", 12 + h[2], ROWS_Y + 14, h[1])
		t:SetWidth(h[3]); t:SetJustifyH("LEFT")
	end
end

local function Shown()
	local out = {}
	local list = CB.db and DB() or {}
	for i = #list, 1, -1 do
		local e = list[i]
		if lui.kind == "all" or e.k == lui.kind then out[#out + 1] = e end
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
	lui.rows[i] = row
	return row
end

function Log.Draw()
	if not (CB.db and win:IsShown()) then return end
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
	lui.note:SetText(#list == 0 and "Nothing yet." or ("%d entr%s, newest first; the wheel scrolls. [step]: done by the next-step key or the scroll wheel."):format(#list, #list == 1 and "y" or "ies"))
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
