--[[
	Crafting Buddy  -  the minimap button (Jon, 2026-12-17: an option to show it). Ported from Item Sniper's
	Minimap.lua (the layout every minimap button uses: quick start, section 11).

	* Left-click: opens or closes the main window. Right-click: the settings window. Drag it along the edge of the
	  minimap to move it; where it sits is kept.
	* Shown to start with. The option "Show the minimap button" (settings window and Options > AddOns), or
	  /cb minimap [on|off], hides or shows it.
	* Paused (0.64.0, S23 in wow_addon_notes): a red X lies over the icon until Pause is unticked.
	* Idle by the AH mode switch (0.71.0): the icon is grey, and a left click takes the auction house (Core.lua, "Pause").
	* The icon is the .toc's IconTexture (the one the AddOns list shows).

	Saved: settings.minimap (shown or not), settings.minimapAngle (degrees around the minimap, 0 = east, 90 = north).
]]

local CB = _G.CraftingBuddy
local Print = CB.Print

local MM = {}
CB.Minimap = MM

MM.ICON = "Interface\\Icons\\Trade_BlackSmithing"
MM.ANGLE = 225 -- (Item Sniper's sits at 200 to start with: not on top of it)

CB.AddOption({ header = "Minimap" })
CB.AddOption({ key = "minimap", kind = "check", label = "Show the minimap button", default = true,
	help = "A Crafting Buddy button on the edge of the minimap: left-click opens or closes the main window, right-click the settings. Drag it to move it along the edge.",
	onChange = function() MM.Refresh() end })

if not Minimap then return end

local btn = CreateFrame("Button", "CraftingBuddyMinimapButton", Minimap)
btn:SetSize(31, 31)
btn:SetFrameStrata("MEDIUM")
btn:SetFrameLevel(8)
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
btn:RegisterForDrag("LeftButton")
btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
do
	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetSize(24, 24)
	bg:SetPoint("CENTER", btn, "CENTER")
	local icon = btn:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(MM.ICON)
	icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
	icon:SetSize(18, 18)
	icon:SetPoint("CENTER", btn, "CENTER")
	btn.icon = icon
	local border = btn:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(50, 50)
	border:SetPoint("TOPLEFT", btn, "TOPLEFT")
	-- (0.64.0) the red X of a paused addon: two bars over the icon, under the ring; shown by MM.Refresh
	btn.cross = {}
	for i, deg in ipairs({ 45, -45 }) do
		local bar = btn:CreateTexture(nil, "OVERLAY", nil, -1)
		bar:SetColorTexture(1, 0.1, 0.1, 0.95)
		bar:SetSize(24, 4)
		bar:SetPoint("CENTER", btn, "CENTER")
		bar:SetRotation(math.rad(deg))
		bar:Hide()
		btn.cross[i] = bar
	end
end
btn:Hide()
MM.button = btn

local function Angle()
	local a = CB.db and tonumber(CB.S().minimapAngle)
	return a or MM.ANGLE
end

function MM.Place()
	local a = math.rad(Angle())
	local r = ((Minimap.GetWidth and Minimap:GetWidth()) or 140) / 2 + 10
	btn:ClearAllPoints()
	btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

function MM.Refresh()
	if not CB.db then return end
	MM.Place()
	btn:SetShown(CB.S().minimap and true or false)
	for _, bar in ipairs(btn.cross) do bar:SetShown(CB.UserPaused()) end
	local idle = CB.IdleOnly()
	if btn.icon.SetDesaturated then btn.icon:SetDesaturated(idle and true or false) end
	btn.icon:SetAlpha(idle and 0.6 or 1)
end
CB.On("CB_LOGIN", function() MM.Refresh() end)
CB.On("CB_OPTIONS", function() MM.Refresh() end)
CB.On("CB_PAUSED", function() MM.Refresh() end)

btn:SetScript("OnClick", function(_, button)
	-- (0.16.0) paused: either click opens the settings, where the Pause box is
	if button ~= "RightButton" and CB.IdleOnly() then CB.AHMode().set("crafting") -- (0.71.0) idle: this addon takes the auction house
	elseif button == "RightButton" or CB.paused then CB.Options.ToggleWindow()
	elseif IsShiftKeyDown and IsShiftKeyDown() and CB.Vendors then CB.Vendors.Toggle() -- (0.42.1, Jon) the Vendor finder
	else CB.Window.Toggle() end
end)
btn:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText("Crafting Buddy", 1, 1, 1)
	GameTooltip:AddLine(CB.IdleOnly() and "Idle: Item Sniper has this auction house (AH mode). Left-click: switch to Crafting Buddy." or CB.paused and "Paused. Click: the settings (untick Pause to resume)." or "Left-click: the main window.", 0.9, 0.9, 0.9)
	if not CB.paused then GameTooltip:AddLine("Shift-click: the Vendor finder.", 0.9, 0.9, 0.9) end
	local mode = CB.AHMode()
	if mode and mode.available() then GameTooltip:AddLine("AH mode: " .. mode.TEXT[mode.get()] .. " (/cb mode).", 0.6, 0.8, 1, true) end
	GameTooltip:AddLine("Right-click: settings.", 0.9, 0.9, 0.9)
	GameTooltip:AddLine("Drag: move it along the edge of the minimap.", 0.6, 0.6, 0.6)
	GameTooltip:Show()
end)
btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
btn:SetScript("OnDragStart", function(self)
	self:SetScript("OnUpdate", function() -- (pause-exempt: dragging the button)
		local mx, my = Minimap:GetCenter()
		local cx, cy = GetCursorPosition()
		if not (CB.db and mx and my and cx and cy) then return end
		local s = (Minimap.GetEffectiveScale and Minimap:GetEffectiveScale()) or 1
		CB.S().minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx)) % 360
		MM.Place()
	end)
end)
btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

CB.Command("minimap", function(rest)
	local a = CB.Trim(rest):lower()
	local on
	if a == "" then on = not CB.S().minimap
	elseif a == "on" or a == "show" then on = true
	elseif a == "off" or a == "hide" then on = false
	else Print("/cb minimap [on | off] (now %s)", CB.S().minimap and "shown" or "hidden") return end
	CB.Options.Set("minimap", on)
	Print(on and "the minimap button is shown." or "the minimap button is hidden: /cb minimap on (or the settings) shows it again.")
end, "minimap [on|off] - show or hide the minimap button")
