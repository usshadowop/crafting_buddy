--[[
	Crafting Buddy  -  small building blocks every window uses: a window frame with a title, the X and the cog
	(the owner's yellow gear, media\Gear.tga), tooltips, labelled tick boxes and edit boxes, "?" help icons.
]]

local CB = _G.CraftingBuddy
local UI = {}
CB.UI = UI

UI.GEAR = "Interface\\AddOns\\" .. CB.ADDON .. "\\media\\Gear"
UI.HELP = "Interface\\Common\\help-i"

function UI.Tip(widget, text, title)
	widget:SetScript("OnEnter", function(self)
		local t = type(text) == "function" and text(self) or text
		if not t then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		if title then
			GameTooltip:SetText(title, 1, 1, 1, 1, true)
			GameTooltip:AddLine(t, nil, nil, nil, true)
		else
			GameTooltip:SetText(t, 1, 1, 1, 1, true)
		end
		GameTooltip:Show()
	end)
	widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A movable window that Escape closes. opts: { title, width, height, cog = true (the settings cog by the X) }
-- every window, and where each was left: CraftingBuddyDB.windows[name] = { x, y (its top left corner), min }
UI.windows = {}

-- (0.49.0, S20, Jon) awake: a window of ours is open (folded counts; the settings and the Layouts windows do not).
-- Asleep, nothing goes to the auction house (the gate says no), no wheel or AH key of ours, nothing in chat on its
-- own (CB.Print); mail, money and sales are still recorded. The first window opened at the auction house starts what
-- the house opening would have (CB_AWAKE).
UI.NOT_AWAKE = { CraftingBuddySettings = true, CraftingBuddyLayouts = true }
function CB.Awake()
	if CB.testAwake ~= nil then return CB.testAwake end -- (the headless tests: awake unless a test says otherwise)
	for _, w in ipairs(UI.windows) do
		if w:IsShown() and not UI.NOT_AWAKE[w.cbName] then return true end
	end
	return false
end
CB.awake = false
CB.Every(0.25, function()
	local on = CB.Awake()
	if on ~= CB.awake then CB.awake = on; CB.Fire("CB_AWAKE", on) end
end)
local function WinDB(name)
	if not CB.db then return nil end
	CB.db.windows = type(CB.db.windows) == "table" and CB.db.windows or {}
	if name then
		CB.db.windows[name] = type(CB.db.windows[name]) == "table" and CB.db.windows[name] or {}
		return CB.db.windows[name]
	end
	return CB.db.windows
end
local function TopLeft(win)
	local okL, left = pcall(win.GetLeft, win)
	local okT, top = pcall(win.GetTop, win)
	if okL and okT and type(left) == "number" and type(top) == "number" then return left, top end
end
function UI.SaveWindow(win)
	local d = WinDB(win.cbName)
	if not d then return end
	local x, y = TopLeft(win)
	if x then d.x, d.y = x, y end
	d.min = win.minimized and true or nil
end
-- puts each window back where it was left, folded or not (at login)
function UI.RestoreWindows()
	for _, win in ipairs(UI.windows) do
		local d = WinDB(win.cbName)
		if d and type(d.x) == "number" and type(d.y) == "number" then
			win:ClearAllPoints()
			win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", d.x, d.y)
		end
		if d and d.min then UI.Minimize(win, true) end
	end
end
CB.On("CB_LOADED", function() UI.RestoreWindows() end)

function UI.Window(name, opts)
	local win = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	win:SetSize(opts.width, opts.height)
	win:SetPoint("CENTER", UIParent, "CENTER", opts.x or 0, opts.y or 40)
	-- (0.11.1) Windows stack: one strata for all, a level of their own, raised when clicked (SetToplevel) or opened
	-- (OnShow), and an opaque background, so a window's rows never show through another's (seen in game).
	win:SetFrameStrata("HIGH")
	win:SetFrameLevel(10 + #UI.windows * 40)
	win:SetToplevel(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetClampedToScreen(true)
	win:Hide()
	if win.SetBackdrop then
		win:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 14,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		win:SetBackdropColor(0, 0, 0, 1)
	end
	-- (a solid fill under everything: the dialog background texture alone lets what is behind show through)
	local fill = win:CreateTexture(nil, "BACKGROUND", nil, -8)
	fill:SetPoint("TOPLEFT", 3, -3)
	fill:SetPoint("BOTTOMRIGHT", -3, 3)
	fill:SetColorTexture(0.05, 0.05, 0.06, 1)
	win.fill = fill
	win:SetScript("OnShow", function(self)
		-- (0.16.0) paused: no window but the settings opens, whoever asks (a button, a command, an event that slipped by)
		if CB.paused and not self.pauseExempt then self:Hide() return end
		self:Raise(); UI.TopButtons(self); if self.onShow then self.onShow(self) end
	end)
	win:SetScript("OnMouseDown", function(self) self:Raise(); UI.TopButtons(self) end)
	win:SetScript("OnDragStart", function(self) self:Raise(); self:StartMoving() end)
	win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); UI.SaveWindow(self) end)
	win.cbName = name
	UI.windows[#UI.windows + 1] = win
	if opts.secure then
		-- (0.49.0, S21) a window holding a secure button cannot be in UISpecialFrames (the game would hide it in combat
		-- and refuse): a stand-in is, shown and hidden with it; Escape hides the stand-in, which hides the window out of
		-- combat, and in combat shows itself again so the next Escape after the fight still works
		local stand = CreateFrame("Frame", name .. "Escape", UIParent)
		stand:SetSize(1, 1); stand:Hide()
		win:HookScript("OnShow", function() stand:Show() end)
		win:HookScript("OnHide", function() stand:Hide() end)
		stand:SetScript("OnHide", function(self)
			if not win:IsShown() then return end
			if InCombatLockdown and InCombatLockdown() then
				CB.After(0, function() if win:IsShown() then self:Show() end end)
			else
				win:Hide()
			end
		end)
		win.escapeStandIn = stand
		if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, name .. "Escape") end
	elseif type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, name) end
	local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", 12, -10)
	title:SetText(opts.title or "")
	win.title = title
	local close = CreateFrame("Button", name .. "Close", win, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	close:SetScript("OnClick", function() win:Hide() end)
	win.CloseButton = close
	if opts.cog then
		-- the owner's yellow gear, 16x16, 4 px left of the X's frame (research/OPTIONS-MENUS.md)
		local cog = CreateFrame("Button", name .. "Cog", win)
		cog:SetSize(16, 16)
		cog:SetPoint("RIGHT", close, "LEFT", -4, 0)
		cog:SetNormalTexture(UI.GEAR)
		cog:SetHighlightTexture(UI.GEAR, "ADD")
		local hl = cog.GetHighlightTexture and cog:GetHighlightTexture()
		if hl and hl.SetAlpha then hl:SetAlpha(0.4) end
		UI.Tip(cog, "Options")
		cog:SetScript("OnClick", function() if CB.Options then CB.Options.ToggleWindow() end end)
		win.cog = cog
	end
	-- (0.8.0, Jon: every window can be dragged and minimized) the "-" button folds the window to its title bar
	local mini = CreateFrame("Button", name .. "Minimize", win)
	mini:SetSize(16, 16)
	mini:SetPoint("RIGHT", win.cog or close, "LEFT", -4, 0)
	mini:SetNormalFontObject("GameFontNormalLarge")
	mini:SetText("-")
	mini:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	UI.Tip(mini, function() return win.minimized and "Restore the window." or "Minimize: only the title bar stays. Drag the window by its title bar or anywhere on it." end)
	mini:SetScript("OnClick", function() UI.Minimize(win, not win.minimized) end)
	win.MinimizeButton = mini
	UI.TopButtons(win)
	return win
end

-- (0.52.1, Jon: "no close button on the options window") the X, cog and "-" stay above everything else the
-- window holds: seen in game, the settings window's scroll list covered its X
function UI.TopButtons(win)
	local lvl = win.GetFrameLevel and win:GetFrameLevel()
	if not lvl then return end
	for _, k in ipairs({ "CloseButton", "cog", "MinimizeButton", "MinimizeAllButton", "CloseAllButton" }) do
		local b = rawget(win, k) or win[k]
		if type(b) == "table" and b.SetFrameLevel then b:SetFrameLevel(lvl + 30) end
	end
end

-- folds a window to its title bar (on) or back (off). Everything but the title bar (title, X, cog, "-") and the
-- solid fill is hidden while folded, and what the window's own code shows meanwhile (a list repainting its rows) is
-- put away ten times a second; on restore it all comes back and the window redraws (its OnShow work).
-- (0.12.7) No SetClipsChildren: seen in game, as in Item Sniper 1.106.1, clipping turned on and off again could leave
-- the window clipped to a strip where the title bar had been, so a restored window showed only that strip.
UI.TITLE_H = 30
local function Keep(win)
	local keep = { [win.title] = true, [win.CloseButton] = true, [win.MinimizeButton] = true, [win.fill] = true }
	if win.cog then keep[win.cog] = true end
	if win.MinimizeAllButton then keep[win.MinimizeAllButton] = true end
	if win.CloseAllButton then keep[win.CloseAllButton] = true end
	return keep
end
local function NOSHOW() end
local function Sweep(win)
	local keep = Keep(win)
	for _, list in ipairs({ { win:GetChildren() }, { win:GetRegions() } }) do
		for _, obj in ipairs(list) do
			if not keep[obj] and obj.IsShown and obj:IsShown() then
				obj:Hide()
				if not win.foldedSet[obj] then win.foldedSet[obj] = true; win.folded[#win.folded + 1] = obj end
			end
			-- (0.22.1) a redraw while folded (after each craft, every second at the auction house) called Show on its
			-- rows and texts, and they blinked in until the next sweep: while folded, Show does nothing on them
			if not keep[obj] and rawget(obj, "Show") ~= NOSHOW and type(obj) == "table" then
				obj.Show = NOSHOW
				if not win.foldedSet[obj] then win.foldedSet[obj] = true; win.folded[#win.folded + 1] = obj end
			end
		end
	end
end
UI.Sweep = Sweep
function UI.Minimize(win, on)
	if (win.minimized and true or false) == (on and true or false) then return end
	-- (keep the title bar where it is: anchor the top left corner before the height changes)
	local left, top = TopLeft(win)
	if left then
		win:ClearAllPoints()
		win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	end
	if on then
		win.fullHeight = win:GetHeight()
		win.folded, win.foldedSet = {}, {}
		Sweep(win)
		local t = 0
		win:SetScript("OnUpdate", function(self, el) -- (pause-exempt: cosmetic, a folded window's sweep)
			t = t + (el or 0)
			if t >= 0.1 then t = 0; Sweep(self) end
		end)
		win:SetHeight(UI.TITLE_H)
		win.minimized = true
		win.MinimizeButton:SetText("+")
	else
		win:SetScript("OnUpdate", nil)
		if win.SetClipsChildren then win:SetClipsChildren(false) end -- (a window folded by 0.12.6 or older)
		win:SetHeight(win.fullHeight or win:GetHeight())
		for _, obj in ipairs(win.folded or {}) do if rawget(obj, "Show") == NOSHOW then obj.Show = nil end end
		for _, obj in ipairs(win.folded or {}) do obj:Show() end
		win.folded, win.foldedSet = nil, nil
		win.minimized = false
		win.MinimizeButton:SetText("-")
		if win:IsShown() and win.onShow then win.onShow(win) end -- (redraws: rows it does not need are hidden again)
	end
	UI.SaveWindow(win)
	if UI.RefreshMinimizeAll then UI.RefreshMinimizeAll() end
end

-- (0.33.0, S16) Minimize all: every shown window folds to its title bar (they stay open and keep working); when all
-- shown ones are folded, the same button unfolds them all. Closed windows are left alone.
function UI.AllFolded()
	local any = false
	for _, w in ipairs(UI.windows or {}) do
		if w:IsShown() and w.MinimizeButton then
			any = true
			if not w.minimized then return false end
		end
	end
	return any
end
function UI.MinimizeAll(on)
	if on == nil then on = not UI.AllFolded() end
	for _, w in ipairs(UI.windows or {}) do
		if w:IsShown() and w.MinimizeButton then UI.Minimize(w, on) end
	end
	UI.RefreshMinimizeAll()
end
function UI.RefreshMinimizeAll()
	local b = UI.minimizeAllButton
	if b then b:SetText(UI.AllFolded() and "|cffffd100+|r" or "|cffffd100=|r") end
end
-- the button, on a window's title bar left of its own "-"
function UI.AddMinimizeAll(win)
	local b = CreateFrame("Button", win:GetName() .. "MinimizeAll", win)
	b:SetSize(16, 16)
	b:SetPoint("RIGHT", win.MinimizeButton, "LEFT", -4, 0)
	b:SetNormalFontObject("GameFontNormalLarge")
	b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	UI.Tip(b, function() return UI.AllFolded() and "Expand all: every open Crafting Buddy window comes back."
		or "Minimize all: every open Crafting Buddy window folds to its title bar. They stay open and keep working." end)
	b:SetScript("OnClick", function() UI.MinimizeAll() end)
	win.MinimizeAllButton = b
	UI.minimizeAllButton = b
	UI.RefreshMinimizeAll()
	return b
end

-- (0.69.0, S29) Close all: every shown window of the addon closes, the main one too, as one press of Escape does
-- (S21); by S20 the addon then sleeps. A window holding a secure button goes through its stand-in (hidden out of
-- combat, left for after the fight otherwise), the way Escape reaches it. Returns how many were closed.
function UI.CloseAll()
	local n = 0
	for _, w in ipairs(UI.windows or {}) do
		if w:IsShown() then
			n = n + 1
			if w.escapeStandIn then w.escapeStandIn:Hide() else w:Hide() end
		end
	end
	return n
end
-- the button, on a window's title bar 20 px left of Minimize all: the game's X art, tinted gold like Minimize all so it
-- is told from the window's own X
function UI.AddCloseAll(win)
	local b = CreateFrame("Button", win:GetName() .. "CloseAll", win)
	b:SetSize(16, 16)
	b:SetPoint("RIGHT", win.MinimizeAllButton or win.MinimizeButton, "LEFT", -20, 0)
	b:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
	b:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
	b:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
	for _, t in ipairs({ b:GetNormalTexture(), b:GetPushedTexture() }) do
		if t and t.SetVertexColor then t:SetVertexColor(1, 0.82, 0) end
	end
	UI.Tip(b, "Close all: every open Crafting Buddy window closes, this one too (what Escape does). Also /cb windows close.")
	b:SetScript("OnClick", function() UI.CloseAll() end)
	win.CloseAllButton = b
	return b
end

-- (0.33.1, Jon: "options are falling off window") a scrolling area: a long list goes in `content`, the frame
-- around it never grows past the screen. Returns the scroll frame and its content frame.
function UI.Scroll(parent, name, width)
	local sf = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
	local content = CreateFrame("Frame", name and (name .. "Content") or nil, sf)
	content:SetSize(width or 400, 10)
	sf:SetScrollChild(content)
	sf:EnableMouseWheel(true)
	return sf, content
end
-- the tallest a window may be: most of the screen
function UI.MaxHeight()
	local h = (UIParent and UIParent.GetHeight and UIParent:GetHeight()) or (GetScreenHeight and GetScreenHeight()) or 768
	return math.max(300, math.floor(h * 0.85))
end

-- what a window does when it opens (after it comes to the front): use this, not SetScript("OnShow"), which
-- would drop the raise
function UI.OnShow(win, fn) win.onShow = fn end

function UI.Text(parent, template, point, x, y, text)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
	fs:SetPoint(point or "TOPLEFT", x or 0, y or 0)
	if text then fs:SetText(text) end
	return fs
end

function UI.Button(parent, name, text, width, onClick, tip)
	local b = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
	b:SetSize(width or 90, 22)
	b:SetText(text)
	b:SetScript("OnClick", onClick)
	if tip then UI.Tip(b, tip) end
	return b
end

-- a tick box with its label at the right; onClick(checked)
function UI.Check(parent, name, label, onClick, tip)
	local c = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
	c:SetSize(22, 22)
	c:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
	local l = parent:CreateFontString(name and (name .. "Label") or nil, "OVERLAY", "GameFontHighlightSmall")
	l:SetPoint("LEFT", c, "RIGHT", 0, 0)
	l:SetText(label)
	c.label = l
	if tip then UI.Tip(c, tip) end
	return c
end

-- an edit box; onEnter(text) when Enter is pressed; refresh() gives the text to show when it loses focus
function UI.Edit(parent, name, width, onEnter, refresh, tip)
	local e = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
	e:SetSize(width or 60, 20)
	e:SetAutoFocus(false)
	e:SetScript("OnEnterPressed", function(self) onEnter(CB.Trim(self:GetText())); self:ClearFocus() end)
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	if refresh then e:SetScript("OnEditFocusLost", function(self) self:SetText(refresh() or "") end) end
	if tip then UI.Tip(e, tip) end
	return e
end

-- the "?" help icon: a 14x14 button showing the option's name and what it does
function UI.Help(parent, anchor, title, text)
	local q = CreateFrame("Button", nil, parent)
	q:SetSize(14, 14)
	q:SetPoint("LEFT", anchor, "RIGHT", 4, 0)
	q:SetNormalTexture(UI.HELP)
	UI.Tip(q, text, title)
	return q
end

-- a small "dirty" scheduler: fn runs at most every `every` seconds after Mark()
function UI.Throttled(fn, every)
	local dirty, last = false, -10
	local f = CreateFrame("Frame")
	f:SetScript("OnUpdate", function()
		if CB.paused or not dirty or GetTime() - last < (every or 0.2) then return end
		dirty, last = false, GetTime()
		fn()
	end)
	return function() dirty = true end
end
