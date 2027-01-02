-- Columns.lua: show and hide the columns of every list (S34). The same file is in each addon; the master copy is
-- templates/Columns.lua in usshadowop/wow_addon_notes, and research/COLUMNS.md there says how to put it in.
--
-- A small button left of the headings, or a right-click on a heading, opens a menu with a tick per column. A hidden
-- column's room goes to the item name, so there is no gap and the buttons on the right stay where they are. Nothing
-- runs when a list repaints: a hidden cell sits on a frame that is never shown, and the list's own code goes on
-- writing to it. With every column shown the list is exactly as its own code laid it out.
local _, ns = ...
local Columns = { tables = {}, list = {} }
ns.Columns = Columns

-- the addon sets this: the saved table the choices are kept in, or nil before the saved settings are loaded
function Columns.store() return nil end

local Park = CreateFrame("Frame")
Park:Hide()
Columns.park = Park

local T = {}
T.__index = T

-- spec: id, name (menu title), win (what holds the headings), x and y (the button; no y: no button), cols (in any of
-- the addons' ways of writing them: key, label/title/text, x, w/width, or { label, x, w }), labels ({ [key] = name }
-- for headings that are blank or change), flex (the column that takes the freed room and always shows; the first when
-- left out), extra (more columns, each with a key; fixed = true: anchored to the right edge, leaves no gap), chain (the
-- cells are anchored to each other: a hidden one shrinks to a pixel where it is; no x needed), layout (a function(t) that lays the list out itself), redraw (a function(t)
-- called after a choice, for a list whose own code sets the widths as it draws: it adds t.grow to the name's), and for
-- one list with several views viewCols ({ [view] = cols }, instead of cols) and view (the one showing first): each view
-- keeps its own choices (and its cols may name a flex of their own), and the list's code calls t:SetView(view) when it draws
function Columns.New(spec)
	local t = setmetatable(spec, T)
	t.regions, t.grow, t.rows, t.mainFlex = {}, 0, 0, t.flex
	t:SetCols(spec.cols or spec.viewCols[spec.view])
	Columns.tables[t.id] = t
	Columns.list[#Columns.list + 1] = t
	if t.y then t:Button() end
	return t
end

function T:SetCols(cols)
	local labels = self.labels or {}
	self.cols, self.byKey = {}, {}
	local function Add(i, c)
		local key = c.key or i
		local label = labels[key] or c.label or c.title or c.text or c[1]
		-- (save: the name the choice is kept under; not the number, which moves when a column is put in)
		local col = { key = key, save = type(key) == "string" and key or label, label = label, x = c.x or c[2], w = c.w or c.width or c[3], fixed = c.fixed }
		self.cols[#self.cols + 1], self.byKey[key] = col, col
	end
	for i, c in ipairs(cols) do Add(i, c) end
	for _, c in ipairs(self.extra or {}) do Add(nil, c) end
	self.flex = cols.flex or self.mainFlex or self.cols[1].key
end

-- the saved choices of the view showing: { [column key] = true } for the hidden ones
function T:Hidden(make)
	local db = Columns.store()
	if not db then return nil end
	local id = self.view and (self.id .. "." .. self.view) or self.id
	if make and not db[id] then db[id] = {} end
	return db[id]
end

function T:IsHidden(key)
	local h = self:Hidden()
	local c = self.byKey[key]
	return h ~= nil and c ~= nil and h[c.save] == true and key ~= self.flex
end

-- how far each column moves and how much room the name gets: a hidden column's room is its own width and the gap to
-- the next column
function T:Plan()
	local shift, freed, hidden = {}, 0, {}
	local order = {}
	for _, c in ipairs(self.cols) do
		if self:IsHidden(c.key) then hidden[c.key] = true end
		if not c.fixed and not self.layout then order[#order + 1] = c end
	end
	if not self.chain then table.sort(order, function(a, b) return a.x < b.x end) end
	local span, last = {}, 0 -- (last: the last column that shows; those after it free their own edge, not the next one's)
	for i, c in ipairs(order) do if not hidden[c.key] then last = i end end
	for i, c in ipairs(order) do
		if hidden[c.key] then
			local nxt, prev = order[i + 1], order[i - 1]
			if self.chain then span[c.key] = c.w - 1
			elseif i < last then span[c.key] = nxt.x - c.x
			else span[c.key] = c.x + c.w - (prev.x + prev.w) end
			freed = freed + span[c.key]
		end
	end
	local gone, past = 0, false
	for _, c in ipairs(order) do
		shift[c.key] = self.chain and 0 or ((past and freed or 0) - gone)
		if c.key == self.flex then past = true end
		gone = gone + (span[c.key] or 0)
	end
	return hidden, shift, freed
end

-- a protected button cannot be moved in combat: it is laid out when the combat ends
local wait
local function Later()
	if not wait then
		wait = CreateFrame("Frame")
		wait:SetScript("OnEvent", function(self) -- pause-exempt: once, at the end of a combat, and only our own frames
			self:UnregisterEvent("PLAYER_REGEN_ENABLED")
			Columns.Load()
		end)
	end
	wait:RegisterEvent("PLAYER_REGEN_ENABLED")
end

local function Place(t, r, hide, dx, dw)
	local g = r.region
	if hide == r.hide and dx == r.dx and dw == r.dw then return end
	if InCombatLockdown() and g.IsProtected and g:IsProtected() then Later() return end
	if hide ~= r.hide then
		if hide then
			r.level = g.GetFrameLevel and g:GetFrameLevel()
			g:SetParent(Park)
		else
			g:SetParent(r.parent)
			if r.level and g.SetFrameLevel then g:SetFrameLevel(r.level) end
		end
		r.hide = hide
	end
	if dx ~= r.dx then
		g:ClearAllPoints()
		for _, p in ipairs(r.points) do
			local own = p[2] == nil or p[2] == r.parent or p[2] == t.win
			g:SetPoint(p[1], p[2] or r.parent, p[3], p[4] + (own and dx or 0), p[5])
		end
		r.dx = dx
	end
	if dw ~= r.dw then
		g:SetWidth(r.w + dw)
		r.dw = dw
	end
end

local function PlaceAll(t, from)
	local hidden, shift, freed = t:Plan()
	t.grow = freed
	for i = from, #t.regions do
		local r = t.regions[i]
		local hide = hidden[r.key] or false
		local dw = 0
		if r.sized then
			if r.key == t.flex then dw = freed elseif t.chain and hide then dw = 1 - r.w end
		end
		Place(t, r, hide, hide and 0 or shift[r.key] or 0, dw)
	end
end

-- lay the list out for what is hidden now. A window collapsed to its title bar has hidden the button: then it waits
-- until the button shows again, so that no heading comes back under a title bar.
function T:Apply()
	if self.button and not self.button:IsShown() then return end
	PlaceAll(self, 1)
	if self.layout then self.layout(self) end
end

-- the cells of one row, or the headings: { [column key] = a region, or a list of regions }
function T:Row(cells)
	local from = #self.regions + 1
	self.rows = self.rows + 1
	local function Add(key, v)
		for _, g in ipairs(type(v[1]) == "table" and v or { v }) do
			local points = {}
			if not self.layout then for i = 1, g:GetNumPoints() do points[i] = { g:GetPoint(i) } end end
			local w = g:GetWidth() or 0
			self.regions[#self.regions + 1] = { key = key, row = self.rows, region = g, parent = g:GetParent(), points = points, w = w,
				sized = not self.layout and w > 1 and #points == 1, hide = false, dx = 0, dw = 0 }
		end
	end
	if self.layout then -- (laid out by its own code, by place: the cells only another view uses are given too)
		for key, v in pairs(cells) do Add(key, v) end
	else
		for _, c in ipairs(self.cols) do local v = cells[c.key]; if v then Add(c.key, v) end end
	end
	if self:Hidden() then PlaceAll(self, from) end
end

-- the headings, by key: a right-click on one opens the menu. A heading that is only text gets a frame over it.
function T:Head(heads)
	local all = {}
	for key, v in pairs(heads) do
		local regions, clicks = {}, false
		for i, g in ipairs(type(v[1]) == "table" and v or { v }) do
			regions[i] = g
			if g:GetObjectType() == "Button" then self:Click(g); clicks = true end
		end
		if not clicks then
			local over = CreateFrame("Frame", nil, regions[1]:GetParent())
			over:SetAllPoints(regions[1])
			over:EnableMouse(true)
			self:Click(over)
			regions[#regions + 1] = over
		end
		all[key] = regions
	end
	self.heads = all
	self:Row(all)
end

function T:Click(frame)
	frame:HookScript("OnMouseUp", function(f, button) if button == "RightButton" then self:Menu(f) end end) -- pause-exempt: a click on a window of ours
end

function T:SetView(view)
	if view == self.view then return end
	self.view = view
	if self.viewCols then self:SetCols(self.viewCols[view]) end
	self:Apply()
end

function T:Set(key, shown)
	local h = self:Hidden(true)
	if not h then return end
	h[self.byKey[key].save] = not shown and true or nil
	self:Apply()
	if self.redraw then self.redraw(self) end
end

function T:ShowAll()
	local h = self:Hidden()
	if h then for k in pairs(h) do h[k] = nil end end
	self:Apply()
	if self.redraw then self.redraw(self) end
end

function T:Menu(owner)
	GameTooltip:Hide()
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle("Columns: " .. self.name)
		for _, c in ipairs(self.cols) do
			if c.key ~= self.flex then
				root:CreateCheckbox(c.label, function() return not self:IsHidden(c.key) end, function() self:Set(c.key, self:IsHidden(c.key)) end)
			end
		end
		root:CreateButton("Show all columns", function() self:ShowAll() end)
	end)
end

function T:Button()
	local b = CreateFrame("Button", nil, self.win)
	b:SetSize(11, 12)
	b:SetPoint("TOPLEFT", self.win, "TOPLEFT", self.x or 1, self.y)
	for i = 0, 2 do
		local bar = b:CreateTexture(nil, "ARTWORK")
		bar:SetColorTexture(1, 0.82, 0, 0.9)
		bar:SetSize(2, 9)
		bar:SetPoint("LEFT", b, "LEFT", 1 + i * 3, 0)
	end
	b:SetScript("OnClick", function(f) self:Menu(f) end)
	b:SetScript("OnEnter", function(f)
		GameTooltip:SetOwner(f, "ANCHOR_TOP")
		GameTooltip:SetText("Columns: choose which columns this list shows. A right-click on a heading opens the same menu.", 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnShow", function() self:Apply() end)
	self.button = b
end

-- the saved settings are there: lay every list out
function Columns.Load()
	for _, t in ipairs(Columns.list) do t:Apply() end
end

-- "/<command> columns": what is hidden where; "columns reset": show everything again. say(text) prints a line.
function Columns.Slash(rest, say)
	local db = Columns.store()
	if not db then return end
	if (rest or ""):lower():match("^%s*reset") then
		for k in pairs(db) do db[k] = nil end
		Columns.Load()
		say("Every column of every list is shown again.")
		return
	end
	local n = 0
	for _, t in ipairs(Columns.list) do
		for id, hidden in pairs(db) do -- (a list with views: each has its own)
			local view = id:match("^" .. t.id .. "%.(.+)$")
			if id == t.id or view then
				local out = {}
				for _, c in ipairs(t.viewCols and t.viewCols[view] or t.cols) do
					local label = t.labels and t.labels[c.key] or c.label or c.title or c.text or c[1]
					if hidden[type(c.key) == "string" and c.key or label] then out[#out + 1] = label end
				end
				if #out > 0 then n = n + 1; say(("%s%s: hidden: %s."):format(t.name, view and (" (" .. view .. ")") or "", table.concat(out, ", "))) end
			end
		end
	end
	if n == 0 then say("No column is hidden.") end
	say("The three bars left of a list's headings, or a right-click on a heading, choose its columns. \"columns reset\" shows them all.")
end
