# Where the last chat left off

**2027-01-02, Crafting Buddy 0.95.0** (in the AH Add-Ons project since 2026-12-23). `CHANGELOG.md` is the history (the 0.5.0 handoff
that stood here is in its early entries); this file is only what the next chat needs.

## Last done

- 0.95.0 (with Item Sniper 1.199.0): a "vendor" verdict is remembered (`Lo.NoteVendor`, `CraftingBuddyDB.vendorGoods`) and offered to
  Item Sniper's Sell to vendor window (`CraftingBuddy.VendorGoods()`, Leftovers.lua). **Not yet seen in game.**
- 0.94.0 / 0.93.0: every sales figure counts a sale once seen sold, paid or not (Jon): all read `S.EachSale`, never `DB().sold` alone. A
  sale whose mail is taken keeps the time it was seen sold. **Open:** the chat line "A buyer has been found" never shows
  in the owner's log (25 December to 2 January, 130 sale lines); item links are read now, the cause is unproven. **Not yet seen in game.**
- 0.92.0: the queue's materials are taken out of the bank when it opens (`BankPull.lua`, `bankAuto`, on; `/cb bank`), from the list
  of `C.BankPickups`. **Not yet seen in game:** that `SplitContainerItem` puts the units on the cursor at once.
- 0.91.0: "Buy mats if within N % of Craft mats" (`buyNear`, off; `buyNearPct`, 10; `P.Near`, decided per recipe in `P.Profit`, followed
  by `P.Need` and `B.CostAt`) and the Min saved column (`P.SavedSecs`, `C.TimeAbout`). **Not yet seen in game.**
- 0.90.0: the Best hours view (`BestHours.lua`, `/cb hours`). On 2 January, with 9 days of the feed, hour of day did not predict
  (odd days' best hours against the even days: 50% up). Look again after 7 January (14 days). **Not yet seen in game.**
- 0.89.0: the heat map's unread hours come from the AH data feed (`WebHistory.lua`; `AHWebHistory`, AH Feed 0.5.0). Display and best
  hours only; using it for `H.Usual` (costs, baits, posting) would be a change to ask Jon about. **Not yet seen in game.**
- 0.88.0: the Price history button and the item list at the left of the heat map (`HistoryList.lua`). The history is this addon's
  own readings (and the feed's since 0.89.0). **Not yet seen in game.**
- 0.87.0: show and hide columns in every list (`Columns.lua`, S34; `/cb columns`). **Not yet seen in game.**
- 0.85.0: Revenue and Profit by name for sales and mail (`St.SoldText`, `St.MailText`; `St.ShortText` at the bottom of the crafting
  window); the profit total leaves out units of unknown cost, not whole items. **Not yet seen in game.**
- 0.84.0: units sold at a profit / at a loss, the share, the average profit, sell-through and net profit a craft
  (`Share` in Stats.lua, per row of `St.Rows`; `St.Record` keeps the 30-day rows for the main window until CB_SALES); columns
  `won`, `avgProfit`, `sellThrough`, `perCraft`. 0.79.0's repair ran in the owner's file. **Not yet seen in game.**
- 0.83.0: "Craft all materials first" (`craftParts`, off; `Or.Materials` in CraftOrder.lua, asked before `Or.Next`; the tick box at the
  bottom left of the crafting window). **Not yet seen in game.**
- 0.81.0 (with Item Sniper 1.197.0): Aggressive mode (`cancelAggressive`, the tick box at the top of the Selling window; `Cn.Limit`,
  `AggressiveDue`, `Cn.InWindow` in Cancel.lua; the repost must bring more than
  the ledger's cost plus the expected deposits: any profit, Jon, 0.82.0; the Selling minimum before). `a.keep` says why one is left up. **Not yet seen in game.**
- 0.80.1: a Selling row not read yet says "AH closed" while the house is closed. The owner's log of 1 January, 22:14 UTC, shows the
  0.79.2 repair worked: the three lots came back at the first good read [game].
- 0.79.3: the box "Pause buying" (`buyPaused`) is now called "Pause new crafts (the queue is still bought)". Jon was offered "buy
  nothing at all" on 1 January and chose to keep what it does. **Not yet seen in game.**
- 0.79.2 / 0.79.1: the auction house stopped answering on 1 January (21:20 UTC on): the game's own Auctions tab hung too, the
  first request after each opening (TSM's `QueryOwnedAuctions`) got no answer, nor did ten tries of ours. Selling names the
  wait; `G.Answering` (Gate.lua) holds the owned list back (`St.OnOwned`) until a first answer; `S.Restore(true)` puts back
  lots of items that are up. **Open: what blocks it; whether the three lots came back.** **Not yet seen in game.**
- 0.79.0: the one-time repair of the returned rows (`S.FIX_RETURNS`, SalesRepair.lua; it ran in the owner's file). Its "Count cancels"
  tick box was taken out again in 0.86.0 (Jon).
- 0.78.0: a Selling row with none in the bags shows, in grey, what your auctions of it bring (`Po.UpPotential`, Post.lua); the
  totals stay with the bags (Jon's choice). **Not yet seen in game.**
- 0.77.0: items with none for sale are crafted before more of one that is up and the lowest (`CraftOrder.lua`, asked first by
  `C.Next`; option `craftMissing`, on). Gear one at a time while another item waits. **Not yet seen in game.**
- 0.76.0: the Vendor finder lists the vendors where you are (`Vd.Local`, `Vd.HereMap`, `here` first in `Vd.Stops`), redraws
  on a zone change, and ships 94 capital sellers. **Open:** 70 of them have no x, y (Wowhead asked for a human check
  before the NPC pages were read); a visit fills each in. **Not yet seen in game.**
- 0.75.0: a recipe ticked by hand is never held for its profit (`R.Held`, `R.Warn`, Recipes.lua); a queue entry with
  `restock` or `market` still is. `q.own` keeps the ticked number while a stock target raises it. **Not yet seen in game.**
- 0.74.0: "Show all" tick box on the main window's filter row (`S().showAll`, `W.Listed`, Window.lua): the list ignores
  the filters; Auto mode still asks `W.Passes`. **Not yet seen in game.**
- 0.73.4: armour was refused at once by the auction house (`AUCTION_HOUSE_SHOW_ERROR` inside the press, owner's log of
  30 December); `Unsellable` asks `IsSellItemValid` first and names damage, `Po.Fail` / `Po.Expire` put a failed post back
  and give the next item its turn. **Open:** that the reason is damage. **Not yet seen in game.**
- 0.73.3: the Selling window's rows for what is only up on the auction house, or cancelled and in the mail, are for crafted
  goods and items added by hand (`OnWindow`, Post.lua); before, every auction of yours got one. **Not yet seen in game.**
- 0.73.2: blank rows in the game's listings no longer raise the `rowData` error (`G.GuardLists`, Gate.lua). **Open:** what
  empties the list. Read the log line "list went blank" in the owner's saved file (`CraftingBuddyDB.log`) after it
  happens again: it names the last six requests. **Not yet seen in game.**
- 0.73.0: a sale is matched to the sales already booked or waiting by price as well as count (`Sales.lua`, `TakeBooked`,
  `TakeWaiting`); before, crafted sales at different prices were taken for one another and not booked. `SalesRepair.lua`
  corrects the owner's old rows once (`S.FIX`, from TSM's sale rows; `sales.repairs`). **Not yet seen in game.**
- 0.72.0 (with Item Sniper 1.191.0): Item Sniper's auto cancel covers crafted goods by this addon's rule; `Cancel.lua`
  stands down meanwhile (`Cn.Covered`) and answers its questions (`CB.CancelInfo`, `CraftPays`, `JudgeListings`,
  `IsNewFloor`). Tests: Item Sniper's `tests/ahmode_run_tests.lua`. **Not yet seen in game.**
- 0.71.0 (with Item Sniper 1.188.0): records go on while paused (`CB.On` / `CB.After` with record = true; `Core.lua`,
  "Pause"), and `CB.SetIdle`, called by Item Sniper's `AHMode.lua` (the AH mode switch; the choice is saved there).
  Item Sniper's `tests/ahmode_run_tests.lua` runs both real addons together. **Not yet seen in game.**
- 0.70.0: an X on each Selling row takes the item off the window (`Po.SetRemoved`, `CraftingBuddyDB.sellRemoved`): not
  read, posted or cancelled; the "Removed (n)" button lists them with a + to put back. `CraftingBuddy.Leftovers()`
  still gives them to Item Sniper. **Not yet seen in game.**
- 0.80.0: the rows also say what is up (`onAH`) and in the mail (`mail`), for Item Sniper 1.196.0. Not yet seen in game.
- 0.68.0: `CraftingBuddy.Leftovers()` and the "Sell in Item Sniper" buttons (`Leftovers.lua`), for Item Sniper
  1.183.0's leftovers window. **Not yet seen in game.** Jon's word needed (S22) for: a Selling row whose item Item
  Sniper has taken (`ItemSniperDB.flip.autoItems[id].buddy`) left out of Post and Cancel here; and "Liquidate
  everything" skipping bolts and other parts your own recipes make (`Po.Build` marks them seen before the materials
  are looked at), although its tooltip names bolts.
- 0.67.0: the ledger correction (`Sales.lua`, "Setting the ledger right") now takes lots off only when two reads of
  your auctions a minute apart agree; held crafted goods with no lot get it back from `sales.made`; a sale seen on
  the Auctions tab whose mail never came is booked after 48 h (`S.MAIL_WAIT`). Found from Jon's saved file: the
  game's owned-auction list is short right after the house opens and a second after a post [game, 2026-12-21/23].
  **Not yet seen in game:** whether the restore puts back exactly 2 Shoulders, 3 Cloaks, 2 Robes, 2 Vests, 1 Shirt
  on the first /reload, and whether a "taken off ... on two reads" line is ever wrong again.

## Open

- Posting may move to Item Sniper ("likely", Jon).
- `rowData` Lua error (Blizzard_AuctionHouseUtil.lua:53): cause unknown, 0.62.1 logs the caller.
- Not built: time-to-sell stat; import of Item Sniper `flip.other` crafted sales; vendor seeds for rods, wood,
  spices, vials. Re-read own auctions every minute at the house? (would also make the two-read correction faster).
