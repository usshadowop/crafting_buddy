--[[
	Crafting Buddy  -  the item list at the left of the price history window (0.88.0, Jon: "show a list of items and
	let me click on them to see their price history"), and the Price history button on the main window.

	Listed: every item with readings in the history of the auction house whose prices are in use (History.lua) or in the
	AH data feed (WebHistory.lua), by name, with its lowest price as last read by either. Search narrows it by name; the button beside it switches between every item,
	what you make and the materials (this character's recipes). A click shows the item; the wheel scrolls. Nothing here
	sends to the auction house.
]]

local CB = _G.CraftingBuddy
local H, P, R, UI = CB.History, CB.Prices, CB.Recipes, CB.UI
local HL = {}
CB.HistoryList = HL

local win = H.frame
local X, ROWS_Y, ROW_H, ROWS = 12, -60, 17, 19
local WIDTH = H.LIST_W - 2 * X
local ui = { rows = {}, offset = 0, list = {}, filter = "", kind = "all" }
HL.ui = ui

local KINDS = { "all", "made", "mats" }
local KIND_TEXT = { all = "All", made = "Crafted", mats = "Materials" }

-- the items of this character's recipes: what they make, what they use
local function Kinds()
	local made, mats = {}, {}
	R.Each(function(_, rec)
		if rec.out then made[rec.out] = true end
		for _, g in ipairs(rec.reagents or {}) do
			mats[g.id] = true
			for _, alt in ipairs(g.alts or {}) do mats[alt] = true end
		end
	end)
	return { made = made, mats = mats }
end

-- the list: { id, name }, by name. unnamed: the game has yet to send a name
function HL.Build()
	if CB.BestHours and CB.BestHours.on then return CB.BestHours.List(ui.filter) end
	local out, unnamed = {}, false
	local house = H.HouseTable()
	local set = ui.kind ~= "all" and Kinds()[ui.kind]
	local ids = {}
	for id in pairs(house and house.hist or {}) do ids[id] = true end
	for id in pairs(H.WebItems()) do ids[id] = true end
	for id in pairs(ids) do
		if not set or set[id] then
			local name = CB.ItemName(id)
			if not name then unnamed = true; name = CB.ItemLabel(id) end
			if ui.filter == "" or name:lower():find(ui.filter, 1, true) then out[#out + 1] = { id = id, name = name } end
		end
	end
	table.sort(out, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
	return out, unnamed
end

-- the newest reading of an item, its own or the feed's; true when it is the feed's
local function Newest(id)
	local own, web = P.Reading(id), H.WebNow(id)
	if web and not (own and (own.t or 0) >= web.t) then return web, true end
	return own, false
end
HL.Newest = Newest
local function PriceText(id)
	local r = Newest(id)
	if not r then return "|cff888888-|r" end
	return r.low and CB.Money(r.low) or "|cff888888none|r"
end

local function Row(i)
	if ui.rows[i] then return ui.rows[i] end
	local row = CreateFrame("Button", "CraftingBuddyHistoryRow" .. i, win)
	row:SetSize(WIDTH, ROW_H)
	row:SetPoint("TOPLEFT", X, ROWS_Y - (i - 1) * ROW_H)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.picked = row:CreateTexture(nil, "BACKGROUND")
	row.picked:SetAllPoints(row)
	row.picked:SetColorTexture(0.35, 0.28, 0.05, 1)
	row.name = UI.Text(row, "GameFontHighlightSmall", "LEFT", 3, 0)
	row.name:SetWidth(WIDTH - 82)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.price = UI.Text(row, "GameFontHighlightSmall", "RIGHT", -3, 0)
	row.price:SetWidth(76)
	row.price:SetJustifyH("RIGHT")
	row.price:SetWordWrap(false)
	row:SetScript("OnClick", function(self)
		if self.recipeID then CB.BestHours.Select(self.recipeID) elseif self.id then H.Show(self.id) end
	end)
	row:SetScript("OnEnter", function(self)
		if not self.id then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(CB.ItemLabel(self.id))
		if self.recipeID then CB.BestHours.RowTip(self.recipeID) GameTooltip:Show() return end
		local r, web = Newest(self.id)
		if r then GameTooltip:AddLine(("Lowest %s, %d listed, read %s ago%s."):format(r.low and CB.Money(r.low) or "none", r.qty or 0, CB.Ago(r.t), web and " by the AH data feed" or ""), 1, 1, 1, true) end
		GameTooltip:AddLine("A click shows its price history.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ui.rows[i] = row
	return row
end

local search = CreateFrame("EditBox", "CraftingBuddyHistorySearch", win, "InputBoxTemplate")
search:SetSize(WIDTH - 92, 20)
search:SetPoint("TOPLEFT", X + 6, -34)
search:SetAutoFocus(false)
search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
search:SetScript("OnTextChanged", function(self) ui.filter = CB.Trim(self:GetText()):lower(); ui.offset = 0; HL.Draw() end)
UI.Tip(search, "Search: only the items whose name has this in it.")
ui.search = search

local kind = UI.Button(win, "CraftingBuddyHistoryKind", KIND_TEXT.all, 80, function()
	if CB.BestHours.on then CB.BestHours.NextKind(); ui.offset = 0; HL.Draw() return end
	for i, k in ipairs(KINDS) do
		if k == ui.kind then ui.kind = KINDS[i % #KINDS + 1] break end
	end
	ui.offset = 0
	HL.Draw()
end, function()
	if CB.BestHours.on then return CB.BestHours.KIND_TIP end
	return "Which items are listed: All, Crafted (what your recipes make) or Materials (what they use). Click to switch."
end)
kind:SetPoint("TOPLEFT", X + WIDTH - 80, -33)
ui.kindButton = kind

ui.count = UI.Text(win, "GameFontDisableSmall", "BOTTOMLEFT", X, 16, "")
ui.count:SetWidth(WIDTH)
ui.count:SetJustifyH("LEFT")

function HL.Draw()
	if not (CB.prices and win:IsShown()) then return end
	ui.list, ui.unnamed = HL.Build()
	local n = #ui.list
	ui.offset = math.max(0, math.min(n - ROWS, ui.offset))
	for i = 1, ROWS do
		local d = ui.list[ui.offset + i]
		local row = Row(i)
		row.id, row.recipeID = d and d.id, d and d.recipeID
		if d then
			row.name:SetText(d.name)
			row.price:SetText(d.text or PriceText(d.id))
			if (d.recipeID and d.recipeID == CB.BestHours.recipeID) or (not d.recipeID and d.id == H.ui.id) then row.picked:Show() else row.picked:Hide() end
			row:Show()
		else
			row:Hide()
		end
	end
	kind:SetText(CB.BestHours.on and CB.BestHours.KindText() or KIND_TEXT[ui.kind])
	ui.count:SetText(n == 0 and "No item to show." or n <= ROWS and ("%d item(s)"):format(n)
		or ("%d-%d of %d (wheel scrolls)"):format(ui.offset + 1, ui.offset + ROWS, n))
end

-- brings the item shown into sight (opened by a ctrl-click elsewhere)
function HL.Reveal(id)
	for i, d in ipairs(ui.list) do
		if d.id == id then
			if i <= ui.offset or i > ui.offset + ROWS then ui.offset = i - math.ceil(ROWS / 2) end
			break
		end
	end
	HL.Draw()
end

win:EnableMouseWheel(true)
win:SetScript("OnMouseWheel", function(_, delta) ui.offset = ui.offset - delta * 3; HL.Draw() end)

-- opens on the item shown last, else the first of the list; a second click closes (S30)
function HL.Toggle()
	if win:IsShown() then win:Hide() return end
	if CB.BestHours.on then CB.BestHours.Open() return end -- (the view it was closed on)
	local id = H.ui.id
	if not id then local first = HL.Build()[1]; id = first and first.id end
	if id then H.Show(id) else win:Show(); H.Draw(); HL.Draw() end
end

HL.Refresh = UI.Throttled(HL.Draw, 0.5)
CB.On("CB_PRICES", function() if win:IsShown() then HL.Refresh() end end)
CB.Every(1, function() if ui.unnamed and win:IsShown() then HL.Refresh() end end)

CB.Window.AddButton("CraftingBuddyHistoryButton", "Price history", 100, HL.Toggle, "Price history: a list of every item with recorded prices. Click one to see its last three weeks, hour by hour.")
