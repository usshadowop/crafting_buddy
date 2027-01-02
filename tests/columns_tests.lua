-- columns_tests.lua: the tests of Columns.lua (S34), the same in each addon (master: templates/ in wow_addon_notes).
-- Run it after the addon's other tests, when every list has drawn rows:
--   assert(loadfile(HARNESS .. "/columns_tests.lua"))({ W = WOWSTUB, check = check, columns = ns.Columns, norows = { id = true } })
-- For every list: each column hidden alone, then all of them, then all shown again. The cells must go and stay gone, the
-- others must close the gap without running into each other or off the right edge, and come back to the pixel.
local T = ...
local check, Columns = T.check, T.columns
local norows = T.norows or {}
local loose = T.loose or {} -- (lists whose last heading is wider than the column says: hidden, it may leave room at the right edge)

local function State(t)
	local out = {}
	for i, r in ipairs(t.regions) do
		local g = r.region
		local pts = {}
		if not t.layout then for k = 1, g:GetNumPoints() do local a, b, c, x, y = g:GetPoint(k); pts[k] = { a, b, c, x, y } end end
		out[i] = { parent = g:GetParent(), w = g:GetWidth() or 0, pts = pts }
	end
	return out
end
local function Same(a, b)
	for i, s in ipairs(a) do
		local o = b[i]
		if s.parent ~= o.parent or s.w ~= o.w or #s.pts ~= #o.pts then return false, i end
		for k, p in ipairs(s.pts) do for n = 1, 5 do if p[n] ~= o.pts[k][n] then return false, i end end end
	end
	return true
end
-- each row's cells as { key, left, right }, from left to right (a cell anchored by its left edge to its row)
local function Rows(t, state)
	local rows, order = {}, {}
	for i, r in ipairs(t.regions) do
		local s = state[i]
		local p = s.pts[1]
		if t.byKey[r.key] and s.parent ~= Columns.park and #s.pts == 1 and s.w > 1 and (p[2] == r.parent or p[2] == t.win) and p[1]:find("LEFT") then
			local id = r.row
			if not rows[id] then rows[id] = {}; order[#order + 1] = rows[id] end
			table.insert(rows[id], { key = r.key, l = p[4], r = p[4] + s.w })
		end
	end
	for _, row in ipairs(order) do table.sort(row, function(a, b) return a.l < b.l end) end
	return order, rows
end
local function Edge(t, row) local e = 0; for _, c in ipairs(row) do if not t.byKey[c.key].fixed then e = math.max(e, c.r) end end; return e end

local function Fits(t, before, after)
	if t.chain then -- what the hidden ones gave up, the name got (where its width is set and not left to its anchors)
		local was, now, wide = {}, {}, {}
		for i, r in ipairs(t.regions) do
			if r.sized then
				was[r.row], now[r.row] = (was[r.row] or 0) + before[i].w, (now[r.row] or 0) + after[i].w
				if r.key == t.flex then wide[r.row] = true end
			end
		end
		for id in pairs(wide) do if math.abs(was[id] - now[id]) > 0.01 then return false, ("the row is %d wide, was %d"):format(now[id], was[id]) end end
		return true
	end
	local _, was = Rows(t, before)
	local open = {} -- (rows with a cell held by two anchors: its right edge is not known here)
	for _, r in ipairs(t.regions) do if not r.sized and #r.points == 2 and r.points[1][2] == r.parent and t.byKey[r.key] and not t.byKey[r.key].fixed then open[r.row] = true end end
	local _, now = Rows(t, after)
	for id, row in pairs(now) do
		local old, at = was[id], {}
		for _, c in ipairs(old) do at[c.key] = c end
		for i = 2, #row do
			local a, b = row[i - 1], row[i]
			local overlap = math.max(0, at[a.key].r - at[b.key].l)
			if a.key ~= b.key and a.r - b.l > overlap + 0.01 then return false, ("%s runs into %s"):format(tostring(a.key), tostring(b.key)) end
		end
		local moved = Edge(t, row) - Edge(t, old)
		if not open[id] and (moved > 10 or moved < -10 and not loose[t.id]) then return false, ("the right edge moved from %d to %d"):format(Edge(t, old), Edge(t, row)) end
	end
	return true
end

print("== columns: every list, every column hidden and shown (S34)")
check(#Columns.list > 0, "the addon has lists with a column menu: " .. #Columns.list)
check(type(Columns.store()) == "table", "the choices have a place in the saved settings")
for _, t in ipairs(Columns.list) do
	local views = { t.view or false }
	if t.viewCols then views = {}; for v in pairs(t.viewCols) do views[#views + 1] = v end; table.sort(views) end
	for _, view in ipairs(views) do
		if view then if T.view then T.view(t, view) end; t:SetView(view) end
		local name = t.name .. (view and (" (" .. view .. ")") or "")
		t:ShowAll()
		local before = State(t)
		if t.button and not t.button:IsShown() then t.button:Show() end
		local bad = {}
		for _, c in ipairs(t.cols) do
			if c.key ~= t.flex then
				t:Set(c.key, false)
				if not t:IsHidden(c.key) then bad[#bad + 1] = c.label .. " is not hidden" end
				local mine = 0
				for _, r in ipairs(t.regions) do
					local parked = r.region:GetParent() == Columns.park
					if r.key == c.key then mine = mine + 1 end
					if parked ~= (r.key == c.key) then bad[#bad + 1] = ("%s: a cell of %s is %s"):format(c.label, tostring(r.key), parked and "gone" or "still there") break end
				end
				if mine == 0 then bad[#bad + 1] = c.label .. " has no cell" end
				if not t.layout then local ok, why = Fits(t, before, State(t)); if not ok then bad[#bad + 1] = c.label .. ": " .. why end end
				t:Set(c.key, true)
				if not t.layout and not Same(before, State(t)) then bad[#bad + 1] = c.label .. ": not back where it was" end
			end
			if type(c.label) ~= "string" or c.label == "" then bad[#bad + 1] = "column " .. tostring(c.key) .. " has no name for the menu" end
		end
		for _, c in ipairs(t.cols) do if c.key ~= t.flex then t:Set(c.key, false) end end
		if not t.layout then local ok, why = Fits(t, before, State(t)); if not ok then bad[#bad + 1] = "all hidden: " .. why end end
		t:ShowAll()
		if not t.layout and not Same(before, State(t)) then bad[#bad + 1] = "Show all: not back where it was" end
		t:Set(t.flex, false)
		if t:IsHidden(t.flex) then bad[#bad + 1] = "the name column can be hidden" end
		t:ShowAll()
		check(#bad == 0, ("%s: %d columns, %d rows of cells%s"):format(name, #t.cols, t.rows, #bad > 0 and (": " .. table.concat(bad, "; ", 1, math.min(4, #bad))) or ""))
		if not norows[t.id] and not t.layout then check(t.rows >= 2, name .. ": its rows take part, not only the headings") end
	end
end

do -- the menu
	local t = Columns.list[1]
	local n = #t.cols
	local made
	local was = MenuUtil
	MenuUtil = { CreateContextMenu = function(owner, fn)
		made = { title = nil, boxes = {}, buttons = {} }
		fn(owner, { CreateTitle = function(_, text) made.title = text end,
			CreateCheckbox = function(_, text, get, set) made.boxes[#made.boxes + 1] = { text = text, get = get, set = set } end,
			CreateButton = function(_, text, press) made.buttons[#made.buttons + 1] = { text = text, press = press } end })
	end }
	t.button:GetScript("OnClick")(t.button, "LeftButton")
	check(made and #made.boxes == n - 1 and #made.buttons == 1, "the button opens a menu with a tick for every column but the name")
	check(made.boxes[1].get() == true, "a column that shows is ticked")
	made.boxes[1].set()
	check(made.boxes[1].get() == false, "a click unticks it, and it is hidden")
	local said = {}
	Columns.Slash("", function(s) said[#said + 1] = s end)
	check(said[1] and said[1]:find(made.boxes[1].text, 1, true) ~= nil, "the slash command names it")
	made.buttons[1].press()
	check(made.boxes[1].get() == true, "Show all columns brings it back")
	local opened = 0
	for _, l in ipairs(Columns.list) do
		for _, regions in pairs(l.heads or {}) do
			for _, g in ipairs(regions) do
				local up = g.GetScript and g:GetScript("OnMouseUp")
				if up then made = nil; up(g, "LeftButton"); local left = made; up(g, "RightButton"); if made and not left then opened = opened + 1 end break end
			end
		end
	end
	local heads = 0
	for _, l in ipairs(Columns.list) do for _ in pairs(l.heads or {}) do heads = heads + 1 end end
	check(opened == heads, ("a right-click on a heading opens it too (%d of %d headings)"):format(opened, heads))
	MenuUtil = was
	-- hidden in the saved settings, as after a /reload
	local c = t.cols[2].key == t.flex and t.cols[1] or t.cols[2]
	t:Set(c.key, false)
	for _, l in ipairs(Columns.list) do for _, r in ipairs(l.regions) do if l ~= t and r.region:GetParent() == Columns.park then check(false, "another list lost a cell") end end end
	Columns.Slash("reset", function() end)
	check(not t:IsHidden(c.key), "\"columns reset\" shows everything")
end
