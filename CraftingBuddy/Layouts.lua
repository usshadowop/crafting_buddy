--[[
	Crafting Buddy  -  window layouts (0.22.0; the owner's standard for every addon with several windows:
	research/WINDOW-LAYOUTS.md in wow_addon_notes, S14)

	Save layout keeps every window as it is now (open or not, where, folded or not) under a name; Load layout puts
	them back; Delete forgets one. A layout can be the default at a place: at the auction house or at a profession
	window. When that place opens, its default layout loads by itself, once per opening, never while the addon is
	paused. The windows the addon opens by itself there (the Shopping window at the auction house when the queue
	needs something, the Crafting window with a profession) open first; the layout then has the last word.

	Saved: CraftingBuddyDB.layouts[name] = { [windowName] = { x, y, min, open } }, CraftingBuddyDB.layout (the name
	last saved or loaded), CraftingBuddyDB.defaultLayouts[place] = name (places: "ah", "prof").
	The settings window, this window and the export box are not part of a layout.

	The Layouts window: a name box and Save at the top, then a row per saved layout: its name (a click loads it),
	AH and Prof buttons (the default at that place: gold when it is), and an x to delete it. The main window's
	Layouts button and /cb layout open it; /cb layout save|load|delete <name>, default <name> [ah|prof], default off
	[place], list do the same by hand.
]]

local CB = _G.CraftingBuddy
local UI = CB.UI
local L = {}
CB.Layouts = L

L.PLACES = {
	{ key = "ah", text = "AH", what = "the auction house", show = "AUCTION_HOUSE_SHOW", hide = "AUCTION_HOUSE_CLOSED" },
	{ key = "prof", text = "Prof", what = "a profession window", show = "TRADE_SKILL_SHOW", hide = "TRADE_SKILL_CLOSE" },
}
function L.PlaceInfo(key) for _, p in ipairs(L.PLACES) do if p.key == key then return p end end end

local SKIP = { CraftingBuddySettings = true, CraftingBuddyLayouts = true, CraftingBuddyExport = true,
	CraftingBuddyNoListing = true, CraftingBuddyLogExportWin = true, CraftingBuddyPriceCheck = true } -- (pop-ups are not part of a layout)

local function Store() return CB.db and CB.Table(CB.db, "layouts") end
function L.Defaults() return CB.db and CB.Table(CB.db, "defaultLayouts") or {} end
local function Clean(name) return type(name) == "string" and CB.Trim(name) or "" end

function L.Names()
	local out = {}
	for name in pairs(Store() or {}) do out[#out + 1] = name end
	table.sort(out, function(a, b) return a:lower() < b:lower() end)
	return out
end

local function TopLeft(win)
	local okL, left = pcall(win.GetLeft, win)
	local okT, top = pcall(win.GetTop, win)
	if okL and okT and type(left) == "number" and type(top) == "number" then return left, top end
	local d = CB.db and CB.db.windows and CB.db.windows[win.cbName]
	if d and type(d.x) == "number" then return d.x, d.y end
end

-- false with no name or before the saved data is there
function L.Save(name)
	name = Clean(name)
	local store = Store()
	if name == "" or not store then return false end
	local lay = {}
	for _, win in ipairs(UI.windows) do
		if not SKIP[win.cbName] then
			local x, y = TopLeft(win)
			lay[win.cbName] = { x = x, y = y, min = win.minimized and true or nil, open = win:IsShown() and true or nil }
		end
	end
	store[name] = lay
	CB.db.layout = name
	L.Refresh()
	return true
end

-- every window to its place, folded as it was, open or closed as it was. False for a name not saved.
function L.Load(name)
	name = Clean(name)
	local store = Store()
	local lay = store and store[name]
	if type(lay) ~= "table" then return false end
	for _, win in ipairs(UI.windows) do
		local e = not SKIP[win.cbName] and lay[win.cbName]
		if type(e) == "table" then
			if type(e.x) == "number" and type(e.y) == "number" then
				win:ClearAllPoints()
				win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", e.x, e.y)
			end
			UI.Minimize(win, e.min and true or false)
			UI.SaveWindow(win)
			if e.open then win:Show() else win:Hide() end
		end
	end
	CB.db.layout = name
	L.Refresh()
	return true
end

-- (0.35.0, Jon) what a layout holds for each window: open or closed, folded (minimized) or expanded
function L.States(name)
	local store = Store()
	local lay = store and store[Clean(name)]
	local out, open, folded = {}, 0, 0
	if type(lay) ~= "table" then return out, 0, 0 end
	for _, win in ipairs(UI.windows) do
		local e = not SKIP[win.cbName] and lay[win.cbName]
		if type(e) == "table" then
			local title = win.title and win.title.GetText and win.title:GetText() or win.cbName
			out[#out + 1] = { title = title, open = e.open and true or false, min = e.min and true or false }
			if e.open then open = open + 1; if e.min then folded = folded + 1 end end
		end
	end
	return out, open, folded
end

function L.Delete(name)
	name = Clean(name)
	local store = Store()
	if not (store and store[name]) then return false end
	store[name] = nil
	if CB.db.layout == name then CB.db.layout = nil end
	for place, n in pairs(L.Defaults()) do if n == name then L.Defaults()[place] = nil end end
	L.Refresh()
	return true
end

-- the default at a place: a saved layout's name, or nil to clear. False for a name not saved or a place unknown.
function L.SetDefault(place, name)
	if not L.PlaceInfo(place) or not CB.db then return false end
	if name ~= nil then
		name = Clean(name)
		if not (Store() and Store()[name]) then return false end
	end
	L.Defaults()[place] = name
	L.Refresh()
	return true
end

local applied = {} -- [place] = true while the place is open and its default has loaded this opening
function L.Apply(place)
	if CB.paused or applied[place] then return false end
	applied[place] = true
	local name = L.Defaults()[place]
	if not name then return false end
	if not L.Load(name) then L.Defaults()[place] = nil return false end
	local p = L.PlaceInfo(place)
	CB.Print("window layout \"%s\" loaded for %s (its default; the Layouts window changes it).", name, p and p.what or place)
	return true
end
for _, p in ipairs(L.PLACES) do
	CB.On(p.show, function() L.Apply(p.key) end)
	CB.On(p.hide, function() applied[p.key] = nil end)
end

-------------------------------------------------------------------------------
-- The Layouts window
-------------------------------------------------------------------------------

local LW, ROW_H, PAD, PLACE_W = 360, 22, 12, 44
local win = UI.Window("CraftingBuddyLayouts", { title = "Window layouts", width = LW, height = 120, x = 0, y = 120 })
L.window = win
UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", PAD, -34, "Save the windows as they are now as:")
local nameBox = UI.Edit(win, "CraftingBuddyLayoutName", 150, function(text)
	if text == "" then return end
	if L.Save(text) then CB.Print("window layout \"%s\" saved. A click on its name here, or /cb layout load %s, brings it back.", text, text) end
end, nil, "The name to save the layout under. Enter or Save saves what is typed. The box offers the layout in use when it opens.")
nameBox:SetPoint("TOPLEFT", PAD + 6, -52)
local saveBtn = UI.Button(win, "CraftingBuddyLayoutSave", "Save", 70, function()
	local text = CB.Trim(nameBox:GetText())
	if text == "" then CB.Print("type a name for the layout first.") return end
	if L.Save(text) then CB.Print("window layout \"%s\" saved. A click on its name here, or /cb layout load %s, brings it back.", text, text) end
	nameBox:ClearFocus()
end, "Save every window as it is now (open or not, where, folded or not) under the name in the box.")
saveBtn:SetPoint("LEFT", nameBox, "RIGHT", 8, 0)
local hint = UI.Text(win, "GameFontDisableSmall", "TOPRIGHT", -PAD - 22, -84, "default at:")
local none = UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", PAD, -100, "None saved yet.")
local ROWS_Y = -100
local rows = {}
L.rows = rows
local function Row(i)
	if rows[i] then return rows[i] end
	local r = CreateFrame("Button", "CraftingBuddyLayoutRow" .. i, win)
	r:SetSize(LW - 2 * PAD - 22 - #L.PLACES * PLACE_W, ROW_H)
	r:SetPoint("TOPLEFT", PAD, ROWS_Y - (i - 1) * ROW_H)
	r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	r.label = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.label:SetPoint("LEFT", 4, 0)
	r.label:SetJustifyH("LEFT")
	r:SetScript("OnClick", function(self) if L.Load(self.layout) then CB.Print("window layout \"%s\" loaded.", self.layout) end end)
	UI.Tip(r, function()
		local lines = { "A click puts every window where this layout has it, opens the ones it had open and closes the others, each folded or expanded as it was saved." }
		for _, w in ipairs(L.States(r.layout)) do
			if w.open then lines[#lines + 1] = ("%s: open, %s"):format(w.title, w.min and "minimized" or "expanded") end
		end
		return table.concat(lines, "\n")
	end)
	r.place = {}
	local prev
	for _, p in ipairs(L.PLACES) do
		local b = CreateFrame("Button", "CraftingBuddyLayoutRow" .. i .. p.text, r, "UIPanelButtonTemplate")
		b:SetSize(PLACE_W - 2, 18)
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 2, 0) else b:SetPoint("LEFT", r, "RIGHT", 2, 0) end
		b:SetText(p.text)
		b:SetScript("OnClick", function()
			if L.Defaults()[p.key] == r.layout then L.SetDefault(p.key, nil); CB.Print("no window layout loads by itself at %s now.", p.what)
			else L.SetDefault(p.key, r.layout); CB.Print("window layout \"%s\" loads by itself whenever %s opens.", r.layout, p.what) end
		end)
		UI.Tip(b, ("Make this layout the default at %s: it loads by itself whenever %s opens (one default per place). A second click clears it. /cb layout default <name> %s"):format(p.what, p.what, p.key))
		r.place[p.key] = b
		prev = b
	end
	r.del = CreateFrame("Button", "CraftingBuddyLayoutRow" .. i .. "Delete", r, "UIPanelCloseButton")
	r.del:SetSize(22, 22)
	r.del:SetPoint("LEFT", prev, "RIGHT", 0, 0)
	r.del:SetScript("OnClick", function() if L.Delete(r.layout) then CB.Print("window layout \"%s\" deleted.", r.layout) end end)
	UI.Tip(r.del, "Delete this layout.")
	rows[i] = r
	return r
end
function L.Refresh()
	if not win:IsShown() then return end
	local names = L.Names()
	for i, name in ipairs(names) do
		local r = Row(i)
		r.layout = name
		local _, open, folded = L.States(name)
		local text = name == (CB.db and CB.db.layout) and ("|cff80c0ff%s|r"):format(name) or name
		r.label:SetText(text .. ("  |cff888888%d open, %d minimized|r"):format(open, folded))
		for key, b in pairs(r.place) do
			local on = L.Defaults()[key] == name
			local fs = b:GetFontString()
			if fs then fs:SetTextColor(on and 1 or 0.6, on and 0.82 or 0.6, on and 0 or 0.6) end
			b.isDefault = on
		end
		r:Show()
	end
	for i = #names + 1, #rows do rows[i]:Hide() end
	none:SetShown(#names == 0)
	hint:SetShown(#names > 0)
	-- (0.66.1) the box offers the layout in use, but never over a new name the player typed: clicking Save takes the
	-- focus from the box before OnClick runs, and refilling it then made Save keep the old name (seen in game)
	local typed = Clean(nameBox:GetText())
	if not nameBox:HasFocus() and (typed == "" or (Store() or {})[typed]) then nameBox:SetText(CB.db and CB.db.layout or "") end
	if not win.minimized then win:SetHeight(-ROWS_Y + math.max(#names, 1) * ROW_H + 16) end
end
UI.OnShow(win, function() L.Refresh() end)
function L.Toggle() if win:IsShown() then win:Hide() else win:Show() end end

CB.Window.AddButton("CraftingBuddyLayoutsButton", "Layouts", 70, function() L.Toggle() end,
	"Window layouts: save the windows as they are now under a name, bring one back, and pick the one that loads by itself at the auction house or at a profession window.")

-- (0.87.0, S34) the columns of every list: Columns.lua; the choices are kept with the settings
local Columns = select(2, ...).Columns
CB.Columns = Columns
function Columns.store() local db = CB.db; if db and not db.columns then db.columns = {} end; return db and db.columns end
CB.On("CB_LOADED", function() Columns.Load() end)
CB.Command("columns", function(rest) Columns.Slash(rest, function(text) CB.Print("%s", text) end) end, "columns - which columns are hidden; \"columns reset\" shows them all")

CB.Command("layout", function(rest)
	local sub, name = CB.Trim(rest):match("^(%S*)%s*(.-)$")
	sub = (sub or ""):lower()
	if sub == "" then L.Toggle()
	elseif sub == "save" and name ~= "" then
		if L.Save(name) then CB.Print("window layout \"%s\" saved. /cb layout load %s brings it back.", name, name) end
	elseif sub == "load" and name ~= "" then
		if L.Load(name) then CB.Print("window layout \"%s\" loaded.", name) else CB.Print("no window layout \"%s\". /cb layout list shows the saved ones.", name) end
	elseif sub == "delete" and name ~= "" then
		if L.Delete(name) then CB.Print("window layout \"%s\" deleted.", name) else CB.Print("no window layout \"%s\".", name) end
	elseif sub == "default" then
		local place = "ah"
		for _, p in ipairs(L.PLACES) do
			local lead = name:match("^(.-)%s+(%S+)$")
			local last = name:match("(%S+)$")
			if last and last:lower() == p.key and (lead or name:lower() == p.key) then place = p.key; name = lead or "" break end
		end
		local what = L.PlaceInfo(place).what
		if name == "" then
			local cur = L.Defaults()[place]
			if cur then CB.Print("window layout \"%s\" loads by itself whenever %s opens. /cb layout default off %s stops it.", cur, what, place)
			else CB.Print("no window layout loads by itself at %s. /cb layout default <name> %s sets one.", what, place) end
		elseif name:lower() == "off" then L.SetDefault(place, nil); CB.Print("no window layout loads by itself at %s now.", what)
		elseif L.SetDefault(place, name) then CB.Print("window layout \"%s\" loads by itself whenever %s opens.", name, what)
		else CB.Print("no window layout \"%s\". /cb layout list shows the saved ones.", name) end
	else
		local names = L.Names()
		if #names == 0 then CB.Print("no window layouts saved yet. /cb layout save <name> keeps the windows as they are now; so does the Layouts window.")
		else
			CB.Print("window layouts (%d): %s. /cb layout load <name>, delete <name>, default <name> [ah|prof].", #names, table.concat(names, ", "))
			for _, p in ipairs(L.PLACES) do
				local cur = L.Defaults()[p.key]
				if cur then CB.Print("  default at %s: \"%s\"", p.what, cur) end
			end
		end
	end
end, "layout [save|load|delete <name> | default <name> [ah|prof] | list] - window layouts; alone: the Layouts window")
