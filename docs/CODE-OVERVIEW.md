# Crafting Buddy: code overview

The map of the addon. `docs/FOUNDATION.md` is the plan; this file says where things are now. Every file starts with
a comment that says what it does in more detail.

## Files (`CraftingBuddy/`, in `.toc` order)

| File | What it does |
|---|---|
| `Core.lua` | The one global table `CraftingBuddy`, saved data and defaults (`CB.InitDB`, `CB.Char`), events with many listeners (`CB.On`, `CB.Fire` for the addon's own `CB_*` events), timers (`CB.After`, `CB.Every`), chat, money, TSM, the options list every file adds to (`CB.AddOption`), the slash command (`/cb`, words added with `CB.Command`), and (0.16.0) Pause: `CB.paused` / `CB.SetPaused`, the first option and `/cb pause`; the event frame and the timers stop on it, every other handler, hook and binding asks it first (`tests/pause_tests.lua` checks), `UI.Window` hides any window but the settings while it is on. (0.49.0, S20) Asleep: `CB.Awake()` (UI.lua) is true while a window of ours other than the settings and Layouts is shown; asleep, `G.Busy`/`G.Send` refuse every auction house request, the AH keys and the wheel do nothing, and `CB.Print` stays out of chat unless the line answers the player's own act (`CB.Ask`: slash, option, key, mail, money, crafting, vendor events). `CB_AWAKE` fires on each change (wheel, own auctions read). (S21) a window made with `secure = true` (the Vendor finder) puts a stand-in, `<name>Escape`, in `UISpecialFrames`. |
| `House.lua` | Which auction house (faction 5% / neutral 15%) from the zone; `CB.House.Net`, `.Cut`, `.PriceHouse`. |
| `UI.lua` | Window frame with X, cog and minimize (`UI.Minimize`: folds to the title bar), tooltips, tick boxes, edit boxes, "?" icons, a throttled redraw. |
| `Bank.lua` | The bank as last read, per character and the account bank (`CB.Bank.Count`). |
| `Recipes.lua` | Reading the open profession (`R.Read`, `R.RecipeFrom`, stations), the game's profession list (`R.SyncProfs`, `R.Unread`), lookups (`R.Each`, `R.Get`, `R.Find`, `R.Makers`, `R.IsCraftedGood`, `R.Craftable`), hidden recipes, the queue (`R.Pick`, `R.Crafts`, `R.Left`, `R.Made`), the one-time copy from Item Sniper, `/cb check`. |
| `Prices.lua` | The price ladder (`P.AhPrice`, `P.VendorPrice`, `P.UnitPrice`, `P.UnitCost`, `P.MakeCost`), `P.Profit`, `P.SaleRate`, `P.Have` (bags + bank + in the mail), `P.Need` (what the queue needs, with the make-first plan), `P.Cost`, `P.ReadAt`, vendor prices from the merchant window. |
| `Gate.lua` | Sharing the auction house's one gate: `G.Busy()` names why not to send (closed, throttle, Item Sniper scanning, another addon sent lately, your hand on the game's window, our purchase in flight); `G.Send(fn)` marks a call as ours. Every sending `C_AuctionHouse` call is watched with `hooksecurefunc`. |
| `History.lua` | Three weeks of hourly history per house and item (`H.Add`, `H.Prune`, `H.Cells`, `H.Usual`, `H.BestHours`) and the heat map window (`H.Show`, `/cb heat`). |
| `Reader.lua` | The price reader: batches of 100 keys with `SearchForItemKeys`, one request at most every 1.5 s when the gate is free, a pass every Read every seconds (or constantly with Auto read); readings into `CraftingBuddyPricesDB` and the history; reads anyone's browse answers for the items it follows. |
| `Window.lua` | The main window: the recipe list, columns, sorting, filters, the materials line. Other windows add buttons at its bottom with `W.AddButton`. |
| `Ledger.lua` | The reagent ledger: lots of units at a price (`L.Add`), used first in, first out (`L.Take`), `L.GetCost`, `CraftingBuddy.GetCost` and `CraftingBuddy.IsCraftedGood` for Item Sniper, vendor purchases of reagents via a hook on `BuyMerchantItem`, `/cb cost`. |
| `Order.lua` | The shopping order: lines from `P.Need` with a cap from the Buy up to equation (`O.Compile`, `O.Cap`; a vendor reagent is capped under the vendor), reading the next line's listings ahead (`O.Read`, `O.Decide`), one purchase per press (`O.Press` from the Buy button or the `CRAFTINGBUDDY_BUY` binding), the quote check, the ledger and in-the-mail counts after a purchase, Auction won mails, buying vendor lines at a merchant (by itself when a vendor opens, an option), the order window. |
| `Crafter.lua` | The crafting window: what to make (`C.Build`: the make-first plan, then the queue), the next craft (`C.Next`), a press (`C.Press` from the Craft button, the `CRAFTINGBUDDY_CRAFT` binding or the scroll wheel's override binding) calls `C_TradeSkillUI.CraftRecipe`; every craft of a known recipe (`UNIT_SPELLCAST_SUCCEEDED`) goes through `C.Crafted`: `Recipes.Made`, reagents out of the ledger, a lot of the output in. (0.50.0) Market profitable: `C.MarketPlan` (recipes the bags can make that pass `Stock.Pays`, best margin first, the queue's materials kept) and `C.MarketQueue` (the window's button, `/cb market`). (0.51.0) A click on a line: `C.CraftLine` crafts all of it, opening its profession first (`C.pendingLine`, crafted when the window has read its list). |
| `Sales.lua` | Recording: sales from seller invoices when their gold is taken (hooks on `TakeInboxMoney` / `AutoLootMailItem`, counted on `PLAYER_MONEY`), posts by anyone (hooks on `PostCommodity` / `PostItem` / the confirms, counted on `AUCTION_HOUSE_AUCTION_CREATED`), returned auctions when taken, crafts (`CB_CRAFTED`); `S.Record`, `S.SeenSold` / `S.SoldByChat` / `S.WaitingUnits` / `S.Waiting` (sales seen on the Auctions tab or announced by the game's buyer-found line in chat, before their mail; 0.37.0), a hook on `CancelAuction`, `S.Profit`, `S.Reprice`, `S.PostedUnits`. |
| `Stats.lua` | The Sales and profit window (`St.Rows` with the In mail column and the pending profit, ranges, sort, export) and `St.MyRate` for the main window's My rate column. |
| `Post.lua` | The Selling window: crafted goods in the bags (`Po.Build`: cost from the ledger, lowest read fresh, the floor over cost after the cut, above-cost and liquidation rules), one post per press (`Po.Press` from the Post button or the `CRAFTINGBUDDY_POST` binding: `PostCommodity` / `PostItem` through the gate). |
| `Log.lua` | The activity log (0.27.0): `CB.Log(kind, fmt, ...)` adds a timed entry (buy, vendor, craft, post, sale, cancel, restock, info; `step` when the next-step key or the wheel ran a moment before) to `CB.db.log` (the newest 3000); the Log window (main window's Log button, `/cb log`) with a kind filter and an export. |
| `AddItem.lua` | "Add an item to sell" (0.45.0): a box to drag an item from the bags into, with its materials cost and a count; `A.Add` files them as ledger lots of source `added`, which the Selling window offers like crafts. |
| `Vendors.lua` | The vendor finder (0.28.0): learns each vendor opened (`Vd.Learn`: NPC id, name, map, position, items) into `CB.db.vendors`; `Vd.Needs` (the order's vendor lines) and `Vd.Stops` (sellers nearest first); a box that opens when the auction house closes (`vendorFind`), with a secure Ping button (`/targetexact`, `/tm`, `/ping`), Next vendor, and a map pin (`C_Map.SetUserWaypoint`, set by itself for the nearest). |
| `Cancel.lua` | Cancelling your auctions that others have undercut (0.25.0): `Cn.own` from the list of your auctions (active, items your recipes make), each item's listings read every 5 minutes (`Cn.Read`, through the gate, while selling is on), `Cn.Judge` (more than `cancelAhead` of others' units cheaper and over an hour left: due), one `CancelAuction` per press (`Cn.Press`: the Cancel button in the Selling window, `/cb cancel`, the `CRAFTINGBUDDY_CANCEL` binding, or the next step with Auto cancel). |
| `Stock.lua` | Stock targets per character (`St.SetTarget`, `St.Count`: bags + bank + mail + own auctions from `QueryOwnedAuctions` and the sales/posts since), restocking to the queue when it pays (`St.Restock`, `St.Pays`; Auto mode: `St.AutoTargets` from the main window's filters, `Window.Passes`), the next step on one key or the wheel (`St.Step`: buy, post or craft), the Stock window. |
| `Minimap.lua` | The minimap button (left-click the main window, right-click settings, drag to move) and its option; `/cb minimap`. |
| `Layouts.lua` | (0.25.0) Window layouts: Save/Load/Delete every window's place, fold and open state by name; a default layout per place (`ah`, `prof`) that loads once when the auction house or a profession window opens; the Layouts window (main-window button) and `/cb layout`. |
| `Bindings.xml` | Key bindings (Key Bindings > AddOns > Crafting Buddy). The game loads it by its name; it is not listed in the `.toc`. |
| `Options.lua` | Loaded last: builds the settings window (the cog) and the Options > AddOns canvas page from `CB.OPTIONS`, so both match. |

## Saved data

`CraftingBuddyDB` (account):

| Field | Meaning |
|---|---|
| `settings` | Every option and list setting (`CB.DEFAULTS` plus what `CB.AddOption` adds); `paused` (0.16.0, the Pause switch, kept over a /reload); `sort`, `sortDesc`, `flat`, the filters `minRate`, `minProfit`, `maxCost`, `station`, `canMake`, `skillUp`, `holdOut`. |
| `chars[Name-Realm]` | `profs[profession] = { skill, max, at, line, recipes = { [recipeID] = { name, out, make, reagents = { { id, n, alts, opt } }, diff, ups, station, stationSrc } } }`, `queue[recipeID] = { crafts, made, at }`, `hidden[recipeID]`, `bank = { items, at }`, `inMail[itemID] = { n, t }`, `stock[itemID] = target`, `autoOff[recipeID]` (unticked by hand: left out of Auto mode, 0.46.1), `autoCount[recipeID]` (its own Auto stock count, typed in its Crafts box in Auto mode, 0.47.0), `onAH[itemID] = { n, sold, t }`, `ownedSeen[auctionID] = { id, n, ends, sold }` (the last Auctions list: one that leaves it unsold has expired and counts in `inMail`); queue entries made by restocking carry `restock = true`. |
| `collapsed[profession]` | folded away in the main window |
| `vendorBuy[itemID]` | `{ unit, t, limited }` as seen at a vendor |
| `craftTime[recipeID]` | seconds one craft takes (a running average from one craft to the next in a batch, else the cast bar), for the crafting window's times |
| `accountBank` | the account bank as last read |
| `imported` | when Item Sniper's recipes were copied |
| `vendors` | `[npcID] = { name, map, x, y, items = { [itemID] = true }, t }`: vendors seen, for the vendor finder (0.28.0) |
| `log` | `{ { t, k, m, ch, step } }`: the activity log, newest 3000 (0.27.0) |
| `setPrices` | `setPrices[itemID] = copper`: the price you set in the "Nothing listed" box, posted at while nobody lists the item (0.36.0) |
| `cityMaps` | `cityMaps[cityName] = uiMapID`, learned when you stand in a capital, for the shipped capital sellers (`Vendors.KNOWN`; 0.33.0) |
| `logHide` | `logHide[kind] = true` for the kinds the Activity log window leaves out (0.32.0; "message" hidden until set) |
| `sales` | `sold = { { t, id, n, gross, cut, cost, unknown, ch, house } }`, `made = { { t, id, n, cost, recipe, ch } }`, `posted = { { t, id, n, unit, deposit, ch } }`, `returned = { { t, id, n, lost, ch, cancel, mail } }` (a cancel is counted when made, by any addon: `mail` until its mail is taken; 0.31.0), `soldWaiting[auctionID or "chat<n>@<time>"] = { id, n, t, price, house, chat }` (sales whose mail is not taken yet, from the Auctions tab's Sold rows or the buyer-found chat line; 0.31.0, 0.37.0), `rates[itemID]` (the sale rate last logged; 0.31.0), `spent = { { t, id, n, g, w, ch } }` (gold spent on mats, w = "ah" or "vendor"; 0.21.0) (kept 400 days); `names[itemName] = itemID` |
| `windows[name]` | `{ x, y, min }`: where each window's top left corner was left, and whether it is minimized (`UI.SaveWindow`, `UI.RestoreWindows` at `CB_LOADED`) |
| `layouts[name]` | (0.25.0) `{ [windowName] = { x, y, min, open } }`: a saved window layout; `layout` is the name last saved or loaded |
| `defaultLayouts[place]` | (0.25.0) the layout name that loads by itself at `ah` (auction house) or `prof` (profession window) |
| `ledger` | `lots[itemID] = { { q, c, s, t, ch } }` (units, unit cost, source, time, character), oldest first; `unknown[itemID]` = units used with no lot |

`CraftingBuddyPricesDB` (account): `[house]` (`faction` / `neutral`) = `{ now = { [itemID] = { low, qty, t } }, hist = { [itemID] = { [localDay] = "h,min,sum,n,qty;..." } } }`; `keyLevel[itemID]` = the item level the house files it under (learned from answers).

## Main flows

- **Recipes:** profession window opens -> `R.Read` half a second later -> `CB_RECIPES` -> windows redraw.
- **A price:** `P.UnitPrice(id)` = min(`P.AhPrice` (the fresher of own reading and Item Sniper's `Lowest` under 30 min, TSM, own reading < 3 days), `P.VendorPrice`).
- **Reading prices:** `AUCTION_HOUSE_SHOW` -> `Reader.Start` -> `Reader.Step` every 0.25 s sends a batch when `Gate.Busy()` is nil -> `AUCTION_HOUSE_BROWSE_RESULTS_UPDATED` -> `Reader.OnBrowse` -> `Reader.Record` (reading + `History.Add`) -> `CB_PRICES`.
- **The queue:** tick -> `chars[c].queue[id]`; `P.Need` turns the crafts left into reagents to buy and intermediates to make first.
- **Buying:** `O.Build` (lines, caps) -> `O.Step` every 0.25 s reads the next line's listings when `Gate.Busy()` is nil -> `O.Decide` keeps `O.prep` (units, expected cost, most it may cost) -> a press: `O.Press` -> `StartCommoditiesPurchase` (or `PlaceBid` for gear) -> `COMMODITY_PRICE_UPDATED`: confirm when the total is within the most, else cancel -> `COMMODITY_PURCHASE_SUCCEEDED` -> `O.Bought` (ledger lot, in the mail, sound).
- **Crafting:** a press -> `C.Next` (first line whose profession window is open and whose reagents are in the bags) -> `CraftRecipe(id, n)` -> per craft `UNIT_SPELLCAST_SUCCEEDED` -> `C.Crafted` -> `Ledger.Take` the reagents, `Ledger.Add` the output at their cost, `Recipes.Made`.
- **A sale:** take the mail's gold -> hook reads the seller invoice -> `PLAYER_MONEY` -> `S.Record` (name -> ID, `Ledger.Take` the units sold for their cost) -> `CB_SALES` -> the stats window and My rate.
