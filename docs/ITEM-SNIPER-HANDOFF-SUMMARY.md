# For the Item Sniper project: what Crafting Buddy took over

Answers `docs/ITEM-SNIPER-HANDOFF.md` (written against Item Sniper 1.164.0). Paste the block below into the Item
Sniper project.

```
Crafting Buddy 0.5.0 is built (none of it tested in game yet). Item Sniper can drop ALL of its crafting features
(Jon, 2026-12-17). Crafting Buddy works with or without Item Sniper.

Interface (all optional; check at ADDON_LOADED / PLAYER_LOGIN, a missing function means the other is absent or older,
and nobody prints anything about it):
  CraftingBuddy.VERSION                  -> "0.5.0" (the .toc's version)
  CraftingBuddy.GetCost(itemID)          -> copper per unit of the next units out of its ledger (first in, first
                                            out, weighted over the lots in hand with a known cost), or nil.
                                            Account-wide. Covers crafted goods and reagent stock.
  CraftingBuddy.IsCraftedGood(itemID)    -> true when the item is an output of a known recipe of ANY character
                                            on the account.
  CraftingBuddy.Window.Toggle()          -> opens or closes Crafting Buddy's main window (for a menu entry).
  Item Sniper should provide (Crafting Buddy calls them when present, works without them):
    ItemSniper.IsScanning()  -> true while the sniper's scan or a market scan owns the gate
    ItemSniper.Lowest(itemID) -> price (copper), ageSeconds  of the lowest listing as last read; nil if never
  Until IsScanning exists, Crafting Buddy stands back whenever any addon sent an auction house call in the last
  3 s (it hooks every C_AuctionHouse sender), so it never slows the sniper either way.

Remove from Item Sniper (Crafting Buddy has its own of each):
  - The Crafting window (Craft.lua window part). Windows > Buying > Crafting: remove, or call
    CraftingBuddy.Window.Toggle() when CraftingBuddy is loaded.
  - /snipe craft and all its words (check, read, forget, hide, unhide, hidden, sort, rate, profit, optional, buy,
    save, load, merge). Crafting Buddy's are /cb (window), /cb check, read, forget, hide, unhide, queue, sort,
    buy, bind, craft, craftkey, cost, stats, heat, options.
  - Recipe reading (Craft.read, recipeFrom, syncProfs), the price ladder for crafting (unitPrice, ahPrice,
    unitCost, makeCost, makers, saleRate, profit, readAt), make-or-buy (makeSub, need, planText).
  - Vendor price reading for reagents (readMerchant, vendorPrice, vendorCap) and the vendor cap in Catch.apply,
    if nothing else of Item Sniper uses them.
  - The crafting list kind (catch = "craft", need/needBy, Craft.left/have/bought/arrived/readInbox, the crafting
    buy equation), "Buy lowest listing" for crafting, PressLimit/NoWarmup if only crafting used them.
  - Crafting lists already saved (lists with craft = true, items with catch = "craft"): Item Sniper's call; Crafting
    Buddy needs none of them. Turning them into plain lists loses nothing on this side.

Keep in Item Sniper (Item Sniper's own choices; Crafting Buddy needs nothing from them):
  - "A crafting purchase is not a flip" and the Sell window's warning: ask CraftingBuddy.IsCraftedGood(id) or
    GetCost(id) ~= nil instead of boughtFor.
  - The Record's source "craft": price a unit at CraftingBuddy.GetCost(id) at the time of sale; nil = income as today.
    The Inventory check, auto post's vendor rule and break-even can use GetCost the same way.
  - "You create: X" (LOOT_ITEM_CREATED_SELF): keep it if the Record wants it; Crafting Buddy counts crafts itself
    (UNIT_SPELLCAST_SUCCEEDED with the recipe's spell).

Saved data:
  - Copied by Crafting Buddy once, on its first login: ItemSniperDB.craft.chars (all recipes of all characters),
    craft.hidden, craft.vendorBuy. (/cb import copies again, adding only what is missing.)
  - Not copied (start empty in Crafting Buddy): picked, make, makeEach, collapsed, sort, minRate, minProfit,
    optional, inMail, the crafting buy equation, boughtFor, past crafted-good sales in flip.other.
  - Item Sniper may delete ItemSniperDB.craft once Jon has run Crafting Buddy once on each crafting character (or
    keep it a release, to be safe). Crafting Buddy does not read ItemSniperDB.bank; it keeps its own bank memory.

Tested in game: no. The Item Sniper removal: behind a setting first (one release), delete in the next once Jon
confirms; a MINOR version with its docs/SPEED.md row showing no slowdown.
```
