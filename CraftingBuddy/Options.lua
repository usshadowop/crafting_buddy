--[[
	Crafting Buddy  -  the options, in two places that always match (the owner's rule; research/OPTIONS-MENUS.md in
	wow_addon_notes): the settings window the cog by the X opens, and a page under Options > AddOns. Both are built by
	one function from one list (CB.OPTIONS, filled by every file as it loads: this file is the last in the .toc), with
	the same sections, the same order and a "?" help icon by every option. The settings window's top line shows the
	version, read from the .toc; the version is shown nowhere else.
]]

local CB = _G.CraftingBuddy
local UI = CB.UI
local O = {}
CB.Options = O

local refreshers = {}

-- write an option, tell whoever depends on it, and show it in both places
function O.Set(key, value)
	CB.Ask()
	local s = CB.S()
	if s[key] == value then return end
	s[key] = value
	for _, o in ipairs(CB.OPTIONS) do if o.key == key and o.onChange then o.onChange(value) end end
	CB.Fire("CB_OPTIONS", key, value)
	CB.Fire("CB_RECIPES")
	O.RefreshAll()
end
function O.RefreshAll() for _, fn in ipairs(refreshers) do fn() end end

local function Shown(o)
	if o.kind == "money" then local v = CB.S()[o.key]; return v and CB.PlainMoney(v) or "" end
	local v = CB.S()[o.key]
	return v ~= nil and tostring(v) or ""
end

-- Lays out every section and option on parent from (x, y) down. Returns a function that reads the saved values
-- into the controls, and the height used.
function O.Build(parent, x, y, prefix)
	local controls = {}
	local top = y
	for i, o in ipairs(CB.OPTIONS) do
		if o.header then
			if y ~= top then y = y - 6 end
			local h = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
			h:SetPoint("TOPLEFT", x, y)
			h:SetText(o.header)
			y = y - 22
		elseif o.kind == "check" then
			local cb = CreateFrame("CheckButton", prefix and (prefix .. i) or nil, parent, "UICheckButtonTemplate")
			cb:SetSize(22, 22)
			cb:SetPoint("TOPLEFT", x, y)
			local l = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			l:SetPoint("LEFT", cb, "RIGHT", 2, 0)
			l:SetText(o.label)
			cb:SetScript("OnClick", function(self) O.Set(o.key, self:GetChecked() and true or false) end)
			UI.Help(parent, l, o.label, o.help)
			controls[#controls + 1] = function() cb:SetChecked(CB.S()[o.key] and true or false) end
			cb.option = o
			y = y - 26
		else
			local l = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			l:SetPoint("TOPLEFT", x + 4, y - 4)
			l:SetText(o.label)
			local e = CreateFrame("EditBox", prefix and (prefix .. i) or nil, parent, "InputBoxTemplate")
			e:SetSize(o.width or 60, 20)
			e:SetPoint("LEFT", l, "RIGHT", 10, 0)
			e:SetAutoFocus(false)
			local function apply(self)
				local t = CB.Trim(self:GetText())
				local v
				if o.kind == "number" then
					v = tonumber(t)
					if v and o.min then v = math.max(o.min, v) end
					if v and o.max then v = math.min(o.max, v) end
					if v == nil and t == "" and o.default ~= nil then v = o.default end
				elseif o.kind == "money" then
					v = t ~= "" and CB.ParseMoney(t) or nil
					if t ~= "" and not v then CB.Print("'%s' is not an amount of money (5g, 2g50s, 50s).", t) end
				else
					v = t ~= "" and t or o.default
					if o.check then
						local ok, why = o.check(v)
						if not ok then CB.Print("%s: %s", o.label, tostring(why)); v = nil end
					end
				end
				if v ~= nil or o.kind == "money" then O.Set(o.key, v) end
				self:SetText(Shown(o))
				self:ClearFocus()
			end
			e:SetScript("OnEnterPressed", apply)
			e:SetScript("OnEscapePressed", function(self) self:SetText(Shown(o)); self:ClearFocus() end)
			e:SetScript("OnEditFocusLost", function(self) self:SetText(Shown(o)) end)
			UI.Help(parent, e, o.label, o.help .. " Press Enter to keep what you typed.")
			controls[#controls + 1] = function() if not e:HasFocus() then e:SetText(Shown(o)) end end
			e.option = o
			y = y - 28
		end
	end
	local function refresh() for _, fn in ipairs(controls) do fn() end end
	refreshers[#refreshers + 1] = refresh
	return refresh, top - y
end

-------------------------------------------------------------------------------
-- The settings window (the cog by the X on the main window)
-------------------------------------------------------------------------------

local sw = UI.Window("CraftingBuddySettings", { title = CB.TITLE .. " v" .. CB.Version(), width = 440, height = 200, x = 300 })
O.window = sw
sw.pauseExempt = true -- (0.16.0) the one window that opens while the addon is paused: it holds the switch
-- (0.33.1) the options scroll: the window is as tall as they are, but never taller than most of the screen
local swScroll, swContent = UI.Scroll(sw, "CraftingBuddySettingsScroll", 390)
swScroll:SetPoint("TOPLEFT", 0, -34)
swScroll:SetPoint("BOTTOMRIGHT", -28, 10)
local swRefresh, swHeight = O.Build(swContent, 16, -4, "CraftingBuddySettingsOption")
swContent:SetHeight(swHeight + 8)
O.contentHeight, O.windowContent = swHeight, swContent
local function FitHeight() sw:SetHeight(math.min(swHeight + 56, UI.MaxHeight())) end
FitHeight()
UI.OnShow(sw, function(self)
	self.title:SetText(CB.TITLE .. " v" .. CB.Version())
	if not self.minimized then FitHeight() end
	swRefresh()
end)
function O.ToggleWindow() if sw:IsShown() then sw:Hide() else sw:Show() end end

-------------------------------------------------------------------------------
-- The page under Options > AddOns (a canvas page, so that each option can have its "?" icon)
-------------------------------------------------------------------------------

function O.RegisterPage()
	if O.category or not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
	local page = CreateFrame("Frame", "CraftingBuddyOptionsPage")
	local title = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText(CB.TITLE)
	local open = UI.Button(page, "CraftingBuddyOptionsOpen", "Open Crafting Buddy", 160, function() if CB.Window then CB.Window.Toggle() end end) -- (0.69.0, S30: a second click closes it)
	open:SetPoint("TOPRIGHT", -16, -12)
	-- (0.33.1) the same list scrolls on the page too
	local ps, pc = UI.Scroll(page, "CraftingBuddyOptionsPageScroll", 560)
	ps:SetPoint("TOPLEFT", 0, -44)
	ps:SetPoint("BOTTOMRIGHT", -28, 8)
	local refresh, ph = O.Build(pc, 16, -4, "CraftingBuddyPageOption")
	pc:SetHeight(ph + 8)
	O.pageContent = pc
	page.OnRefresh = refresh
	page.OnDefault = function()
		for _, o in ipairs(CB.OPTIONS) do if o.key then O.Set(o.key, CB.DEFAULTS[o.key]) end end
	end
	page:SetScript("OnShow", refresh)
	local category = Settings.RegisterCanvasLayoutCategory(page, CB.TITLE)
	Settings.RegisterAddOnCategory(category)
	O.category, O.page = category, page
end
CB.On("CB_LOADED", function() O.RegisterPage() end)

function O.OpenPage()
	if O.category and Settings and Settings.OpenToCategory then Settings.OpenToCategory(O.category:GetID()) end
end

CB.Command("options", function() O.ToggleWindow() end, "options - the settings window (also the cog by the X)")
