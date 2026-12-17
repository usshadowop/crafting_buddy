# Crafting Buddy: code overview

The map of the addon. `docs/FOUNDATION.md` is the plan; this file says where things are now. Every file starts with
a comment that says what it does in more detail.

## Files (`CraftingBuddy/`, in `.toc` order)

| File | What it does |
|---|---|
| `Core.lua` | The one global table `CraftingBuddy`, saved data and defaults (`CB.InitDB`, `CB.Char`), events with many listeners (`CB.On`, `CB.Fire` for the addon's own `CB_*` events), timers (`CB.After`, `CB.Every`), chat, money, TSM, the options list every file adds to (`CB.AddOption`), the slash command (`/cb`, words added with `CB.Command`). |
| `House.lua` | Which auction house (faction 5% / neutral 15%) from the zone; `CB.House.Net`, `.Cut`, `.PriceHouse`. |
| `UI.lua` | Window frame with X and cog, tooltips, tick boxes, edit boxes, "?" icons, a throttled redraw. |
| `Bank.lua` | The bank as last read, per character and the account bank (`CB.Bank.Count`). |
| `Recipes.lua` | Reading the open profession (`R.Read`, `R.RecipeFrom`, stations), the game's profession list (`R.SyncProfs`, `R.Unread`), lookups (`R.Each`, `R.Get`, `R.Find`, `R.Makers`, `R.IsCraftedGood`, `R.Craftable`), hidden recipes, the queue (`R.Pick`, `R.Crafts`, `R.Left`, `R.Made`), the one-time copy from Item Sniper, `/cb check`. |
| `Prices.lua` | The price ladder (`P.AhPrice`, `P.VendorPrice`, `P.UnitPrice`, `P.UnitCost`, `P.MakeCost`), `P.Profit`, `P.SaleRate`, `P.Have` (bags + bank + in the mail), `P.Need` (what the queue needs, with the make-first plan), `P.Cost`, `P.ReadAt`, vendor prices from the merchant window. |
| `Window.lua` | The main window: the recipe list, columns, sorting, filters, the materials line. Other windows add buttons at its bottom with `W.AddButton`. |
| `Options.lua` | Loaded last: builds the settings window (the cog) and the Options > AddOns canvas page from `CB.OPTIONS`, so both match. |

## Saved data

`CraftingBuddyDB` (account):

| Field | Meaning |
|---|---|
| `settings` | Every option and list setting (`CB.DEFAULTS` plus what `CB.AddOption` adds); `sort`, `sortDesc`, `flat`, the filters `minRate`, `minProfit`, `maxCost`, `station`, `canMake`, `skillUp`, `holdOut`. |
| `chars[Name-Realm]` | `profs[profession] = { skill, max, at, line, recipes = { [recipeID] = { name, out, make, reagents = { { id, n, alts, opt } }, diff, ups, station, stationSrc } } }`, `queue[recipeID] = { crafts, made, at }`, `hidden[recipeID]`, `bank = { items, at }`, `inMail[itemID] = { n, t }`. |
| `collapsed[profession]` | folded away in the main window |
| `vendorBuy[itemID]` | `{ unit, t, limited }` as seen at a vendor |
| `accountBank` | the account bank as last read |
| `imported` | when Item Sniper's recipes were copied |

`CraftingBuddyPricesDB` (account): `[house]` (`faction` / `neutral`) = `{ now = { [itemID] = { low, qty, t } } }`.

## Main flows

- **Recipes:** profession window opens -> `R.Read` half a second later -> `CB_RECIPES` -> windows redraw.
- **A price:** `P.UnitPrice(id)` = min(`P.AhPrice` (own reading < 30 min, Item Sniper's `Lowest`, TSM, own reading < 3 days), `P.VendorPrice`).
- **The queue:** tick -> `chars[c].queue[id]`; `P.Need` turns the crafts left into reagents to buy and intermediates to make first.
