# Item Sniper handoff: what Crafting Buddy must answer before Item Sniper drops its crafting features

Crafting Buddy takes over crafting from Item Sniper, and **Item Sniper drops all of its crafting functionality**
(Jon, 2026-12-17). Jon has the removal done in the Item Sniper project; no Crafting Buddy chat changes
`usshadowop/item_sniper`. Until the removal, both addons have the same features. This file is the list of what
Crafting Buddy must answer so the Item Sniper side knows exactly what to remove and what saved data to leave for
migration.

**Answered (Crafting Buddy 0.5.0, 2026-12-17):** see `docs/ITEM-SNIPER-HANDOFF-SUMMARY.md`, the block Jon
pastes into the Item Sniper project. The questions below stay as the checklist it answers.

**How to use it.** The Crafting Buddy project fills in every "Answer:" line as the feature is built (a fact, an API
name with its signature, or "not replaced, Item Sniper keeps it"). When a feature's answers are complete, mark its
heading `[ready]`. Then run the "copy-paste for the Item Sniper project" step at the end: it produces the short
summary Jon carries back to the Item Sniper project, where a chat removes the feature behind a setting, migrates the
saved data named here, and raises Item Sniper's version. Written against Item Sniper **1.164.0**; check the
version when you fill this in, the feature list grows.

The ground rules that bind both sides are in `docs/FOUNDATION.md` (section 8) and the draft interface in its
section 11. Nothing here changes a rule; it only asks what each one became.

---

## 0. The interface (answer first: everything below depends on it)

Both addons load independently and check for each other at `ADDON_LOADED`. Item Sniper's `.toc` may list
`## OptionalDeps: CraftingBuddy` so that Crafting Buddy loads first when present.

- Q0.1 Global table name and the version field (`CraftingBuddy.VERSION`?). Answer:
- Q0.2 `CraftingBuddy.GetCost(itemID)`: exact return values (copper per unit; nil when unknown; a second return for
  the source or the lot count?). Answer:
- Q0.3 `CraftingBuddy.IsCraftedGood(itemID)`: per character or per account? Answer:
- Q0.4 `CraftingBuddy.Order()`: not needed. Crafting Buddy buys its own mats (Jon, 2026-12-17; FOUNDATION.md
  Choice A), so no order goes to Item Sniper. Answer: dropped.
- Q0.5 What Crafting Buddy needs from Item Sniper, final names and signatures: `IsScanning()`,
  `Lowest(itemID)` (`ImportList`, `OnPurchase` and `OnSale` dropped: Crafting Buddy buys and records sales itself). Any added or dropped? Answer:
- Q0.6 How an older Item Sniper (without those calls) and an older Crafting Buddy behave together: silent, or a
  chat line naming the version needed? Answer:
- Q0.7 Where the agreed interface is written up in `usshadowop/wow_addon_notes` (file and section). Answer:

---

## 1. The Crafting window (`/snipe craft`, Windows > Buying > Crafting; `Craft.lua`, the window part)

Item Sniper's: the list of recipes by profession with tick boxes, difficulty colours, `[N]` craftable, Crafts
column, reagents, Profit and Rate columns, search, fold, hidden recipes, sort, Min rate / Min profit, Materials
cost line, "Prices read" line.

- Q1.1 Crafting Buddy's window covers every column and control above? List what it does not. Answer:
- Q1.2 Does Item Sniper's window go away entirely, or stay behind a setting ("Show the old Crafting window")?
  Jon's call; record it. Answer: it goes away entirely (Jon, 2026-12-16).
- Q1.3 The Windows menu entry "Crafting" under Buying: remove, or make it open Crafting Buddy's window
  (`CraftingBuddy.Toggle()`?). Answer:
- Q1.4 `/snipe craft` with no argument: remove, or forward to Crafting Buddy's command with a one-line notice?
  Crafting Buddy's own slash command(s)? Answer:

## 2. Recipe reading and storage (`Craft.read`, `Craft.recipeFrom`, `Craft.syncProfs`; `db.craft.chars`)

- Q2.1 Crafting Buddy reads on the same events (`TRADE_SKILL_SHOW` / `LIST_UPDATE` / `DATA_SOURCE_CHANGED`,
  half a second late, never dropping a recipe) and syncs professions on `SKILL_LINES_CHANGED`? Answer:
- Q2.2 Its saved shape for a recipe, and whether it imports `ItemSniperDB.craft.chars[char].profs` once so Jon
  does not open every profession window again. If yes: the import function and when it runs. Answer:
- Q2.3 After import, does Item Sniper delete `db.craft.chars`, or keep it until Jon says? Answer:
- Q2.4 `/snipe craft check` (the debugging print): Crafting Buddy's equivalent command. Answer:
- Q2.5 `/snipe craft read` and `forget`: equivalents. Answer:

## 3. Ticks, crafts per recipe, hidden recipes, filters, sort (`db.craft.picked`, `make`, `makeEach`, `hidden`,
`collapsed`, `sort`, `minRate`, `minProfit`, `optional`)

- Q3.1 Which of these Crafting Buddy migrates from `ItemSniperDB.craft` on first load, and which start empty.
  Answer:
- Q3.2 Slash equivalents of `/snipe craft hide|unhide|hidden|sort|rate|profit|optional`. Answer:

## 4. The price ladder (`Craft.unitPrice`, `ahPrice`, `unitCost`, `makeCost`, `makers`, `saleRate`, `profit`,
`readAt`)

- Q4.1 Crafting Buddy's ladder is the same order (lowest listing, AvgMinListed, TSM DBMinBuyout / DBMarket /
  DBRegionSaleAvg; vendor when lower)? Where it differs, say so. Answer:
- Q4.2 When Item Sniper is loaded, does Crafting Buddy read `ItemSniper.Lowest` and AvgMinListed from it, or only
  its own reader? Answer:
- Q4.3 Does Item Sniper still need `Craft.unitPrice` anywhere once the crafting list kind is fed by Crafting Buddy
  (the Inventory check's "crafted" rows, the vendor rule's break-even)? If yes, it moves to a small shared helper in
  Item Sniper; name it. Answer:

## 5. Craft reagents when cheaper and the plan (`db.craft.makeSub`, `Craft.need`, `Craft.planText`)

Crafting Buddy buys its own mats, so the make-or-buy plan lives only in Crafting Buddy.

- Q5.1 Does Item Sniper still need `makeSub` / `Craft.need` / `Craft.planText` for anything once its Crafting window
  is gone? (Expected: no.) Answer:

## 6. Vendor-sold reagents (`db.craft.vendorBuy`, `Craft.readMerchant`, `Craft.vendorPrice`, `Craft.vendorCap`;
the cap in `Catch.apply`, Status "buy from vendor")

- Q6.1 Who reads the vendor window: Crafting Buddy only, and the order's `vendorMax` carries the cap? Or does
  Item Sniper keep `readMerchant` because its own buy lists want it too? Answer:
- Q6.2 Migrate `db.craft.vendorBuy` into Crafting Buddy? Answer:

## 7. Crafting lists and the buy path (`Craft.export`, `catch = "craft"`, `need`, `needBy`, `Craft.left`,
`Craft.have`, `inMail`, `Craft.bought`, `Craft.arrived`, `Craft.readInbox`, `ItemSniper.PressLimit`,
`ItemSniper.NoWarmup`, Buy lowest listing, the crafting buy equation `db.craft.buy`)

Jon, 2026-12-17: Crafting Buddy buys its own mats (FOUNDATION.md, Choice A). It ports this arithmetic and keeps its
own copies (need, have, in mail, enough, the press limit); Item Sniper no longer receives crafting lists from it.

- Q7.1 Does Item Sniper keep the crafting list kind for lists Jon makes by hand, or drop it with the Crafting
  window? Answer: dropped; Item Sniper loses all crafting functionality (Jon, 2026-12-17).
- Q7.2 If it is dropped: what happens to crafting lists already saved in `ItemSniperDB.lists` (`craft = true`) and
  watch list items with `catch = "craft"` (turned into plain items, or removed)? Answer:
- Q7.3 Crafting Buddy migrates `db.craft.inMail` (units bought and still in the mail) on first load? Answer:
- Q7.4 Does Crafting Buddy read Item Sniper's bank memory (`ItemSniperDB.bank`) when present, or only its own?
  Answer:
- Q7.5 `/snipe craft buy|save|load|merge`: Answer: removed with everything else (Jon, 2026-12-17).

## 8. Purchases bought for crafting (`db.craft.boughtFor`, `Craft.isCraftBuy`, `Sell.craftWarn`, `Flip.tracks`)

- Q8.1 Item Sniper keeps "a crafting purchase is not a flip" and the Sell window's warning; does it ask Crafting
  Buddy (`IsCraftedGood` or a reagent-stock call) instead of `boughtFor`? Name the call. Answer:

## 9. Crafted goods in the Record (`Other.lua`: source `craft` is free, counts as income)

- Q9.1 With `CraftingBuddy.GetCost(itemID)` present, Item Sniper prices a unit of source `craft` at that cost and
  counts it for profit. Confirm the call is per unit in hand at the time of sale, and what Item Sniper should do when
  it returns nil (income as today). Answer:
- Q9.2 Does Crafting Buddy want Item Sniper's "You create: X" parse (`LOOT_ITEM_CREATED_SELF`) removed, or do both
  keep it? Answer:
- Q9.3 The Inventory check, auto post's vendor rule and break-even: use `GetCost` for crafted goods. Anything else in
  Item Sniper that should? Answer:

## 10. Sales of crafted goods

Jon, 2026-12-17: Crafting Buddy records crafting sales all the time, itself, from the mailbox's seller invoices and
the player's own auctions (FOUNDATION.md, Choice B). `ItemSniper.OnSale` is not needed.

- Q10.1 Does Crafting Buddy import past crafted-good sales from `ItemSniperDB.flip.other` (source `craft`) once, on
  first load, so the statistics start with history? Answer:
- Q10.2 Once Item Sniper drops crafting, does its Record still list crafted goods as source `craft` in the Other
  window, or treat them as any other item? (An Item Sniper-side choice; say what Crafting Buddy needs: nothing.)
  Answer:

## 11. Tests and docs on the Item Sniper side

- Q11.1 Which of `tests/craft_tests.lua`'s cases keep a meaning in Item Sniper (the list kind, enough, in mail,
  vendor cap, `PressLimit`) and which go with the window. Answer:
- Q11.2 `docs/CODE-OVERVIEW.md`, `README.md`, `CHANGELOG.md` entry, `docs/SPEED.md` row: the removal is a MINOR
  version (behaviour changes), with the row showing no slowdown. Note the planned version. Answer:

---

## The copy-paste for the Item Sniper project

When every section above is `[ready]`, a Crafting Buddy chat writes `docs/ITEM-SNIPER-HANDOFF-SUMMARY.md` and
Jon pastes it into the Item Sniper project. Keep it under 60 lines, in this shape:

```
Crafting Buddy X.Y.Z is built. Item Sniper can drop these crafting features:

Interface (loaded at ADDON_LOADED, all optional):
  CraftingBuddy.GetCost(itemID) -> copper | nil          ...
  Item Sniper must provide: IsScanning(), Lowest(id)

Remove from Item Sniper:
  - Crafting window (Craft.lua window part), Windows menu entry -> CraftingBuddy.Toggle()
  - /snipe craft <sub> -> forward to /cb <sub> (or remove: list)
  - ...

Keep in Item Sniper:
  - nothing of crafting: Item Sniper drops all of it (Jon, 2026-12-17)
  - ...

Saved data:
  - migrated by Crafting Buddy on first load: ItemSniperDB.craft.chars, picked, make, hidden, vendorBuy (list)
  - Item Sniper may delete after: ...
  - Item Sniper keeps: ItemSniperDB.craft.buy, lowest, inMail, boughtFor, ...

Tested in game: yes / no (what was not)
```

The Item Sniper chat that receives it: read it against this file, remove each feature behind a setting first
(one release), delete the code in the next release once Jon confirms in game, keep every rule in FOUNDATION.md
section 8, and never let sniping get slower (`tests/speed.py`).
