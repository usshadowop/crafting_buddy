--[[
	Crafting Buddy  -  (0.45.0, Jon) "Add an item to sell": drag an item from the bags into the box, give what its
	materials cost each, and it joins the goods the Selling window posts, as if Crafting Buddy had crafted it. It is
	kept in the ledger as lots of source "added" (first in, first out, like any other).
]]
local CB = _G.CraftingBuddy
local L, UI = CB.Ledger, CB.UI
local Print, Money = CB.Print, CB.Money

local A = {}
CB.AddItem = A

local win = UI.Window("CraftingBuddyAddItem", { title = "Add an item to sell", width = 360, height = 170, x = 260, y = 40 })
win:Hide()
A.frame = win

local slot = CreateFrame("Button", "CraftingBuddyAddItemSlot", win)
slot:SetSize(40, 40)
slot:SetPoint("TOPLEFT", 16, -36)
local icon = slot:CreateTexture(nil, "ARTWORK")
icon:SetAllPoints()
icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
A.icon = icon
local name = UI.Text(win, "GameFontHighlight", "TOPLEFT", 66, -40, "Drag an item from your bags here")
name:SetPoint("RIGHT", win, "RIGHT", -14, 0); name:SetJustifyH("LEFT"); name:SetWordWrap(false)
local inBags = UI.Text(win, "GameFontHighlightSmall", "TOPLEFT", 66, -58, "")

UI.Text(win, "GameFontNormalSmall", "TOPLEFT", 16, -92, "Materials cost each")
local cost = UI.Edit(win, "CraftingBuddyAddItemCost", 90, function() end, nil, "What the materials of one cost you, as 1g 20s 5c (or 1.2g). It is what the Selling window's Profit counts from.")
cost:SetPoint("TOPLEFT", 140, -88)
UI.Text(win, "GameFontNormalSmall", "TOPLEFT", 16, -118, "How many")
local count = UI.Edit(win, "CraftingBuddyAddItemCount", 50, function() end, nil, "How many of it to sell; all in your bags to start with.")
count:SetPoint("TOPLEFT", 140, -114)
A.cost, A.count = cost, count

function A.Set(id)
	A.id = id
	if not id then
		icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot"); name:SetText("Drag an item from your bags here"); inBags:SetText("")
		return
	end
	local tex = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
	icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
	name:SetText(CB.ItemLabel(id))
	local n = CB.InBags(id)
	inBags:SetText(("%d in your bags"):format(n))
	count:SetText(tostring(n))
	local known = L.GetCost(id)
	cost:SetText(known and CB.PlainMoney and CB.PlainMoney(math.floor(known + 0.5)) or "")
end

-- the item on the cursor goes into the box
function A.Drop()
	local kind, id = GetCursorInfo()
	if kind ~= "item" or not id then return false end
	ClearCursor()
	if CB.BoP(id) then Print("%s binds when picked up: it cannot be sold at the auction house.", CB.ItemLabel(id)) return false end
	A.Set(id)
	return true
end
slot:SetScript("OnReceiveDrag", function() A.Drop() end)
slot:SetScript("OnClick", function() A.Drop() end)
UI.Tip(slot, "Drag an item from your bags and drop it here.")

-- add it: lots of "added" at the cost given
function A.Add()
	local id = A.id
	if not id then Print("drag an item from your bags into the box first.") return false end
	local each = CB.ParseMoney(cost:GetText() or "")
	if not each or each < 0 then Print("give what its materials cost each, as 1g 20s 5c.") return false end
	local n = math.floor(tonumber(count:GetText()) or 0)
	local held = CB.InBags(id)
	if n <= 0 then Print("how many? A number over 0.") return false end
	if n > held then Print("your bags hold only %d %s.", held, CB.ItemLabel(id)) return false end
	L.Add(id, n, each, "added")
	if CB.Post then CB.Post.SetRemoved(id, false) end -- (0.70.0) taken off the window before: adding it puts it back
	Print("added %d %s at %s each: the Selling window posts them.", n, CB.ItemLabel(id), Money(each))
	if CB.Log then CB.Log("sell", "added %d %s to sell, materials %s each", n, CB.ItemLabel(id), Money(each)) end
	CB.Fire("CB_LEDGER", id)
	A.Set(nil)
	if CB.Post and CB.Post.Redraw then CB.Post.Redraw() end
	return true
end
local add = UI.Button(win, "CraftingBuddyAddItemButton", "Add", 80, function() A.Add() end, "Adds them to what the Selling window posts.")
add:SetPoint("BOTTOMRIGHT", -14, 12)

function A.Toggle() if win:IsShown() then win:Hide() else win:Show() end end
CB.Command("add", function() if win:IsShown() then win:Hide() else win:Show() end end, "add - a box to drag an item into, to sell it with a cost you give")
