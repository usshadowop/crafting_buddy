# Crafting Buddy: the foundation

Crafting Buddy is the crafting side of Item Sniper, spun into an addon of its own. This file is the starting
point: everything Item Sniper does for crafting today, where that code lives, the rules Jon has set, the nine
goals for the new addon, his two decisions on buying and statistics (section 10), and his answers to the plan's
questions (section 13). Written against Item Sniper
**1.164.0** (`main` at commit `7ddad98`, 2026-12-16). Nothing in Crafting Buddy exists yet.

Game: **World of Warcraft: Forever** (interface 16001, the modern `C_AuctionHouse` and `C_TradeSkillUI`). Facts
about the client carry the confidence tags of `usshadowop/wow_addon_notes` ([doc] / [source] / [game] / [sim] /
[unverified]). Read `WOW-ADDON-QUICKSTART.md`, `research/PROFESSIONS.md` and `research/AUCTION-HOUSE-SPEED.md`
there before writing code.

---

## 1. Where crafting lives in Item Sniper today

| File (`ItemSniper/`) | Lines | What of it is crafting |
|---|---|---|
| `Craft.lua` | 1,875 | All of it: reading recipes, the Crafting window, the price ladder, profit, the "make it or buy it" plan, vendor prices, the crafting list export, the slash commands. The header comment is a version-by-version history. |
| `ItemSniper.lua` | ~7,200 | `Catch.apply` (the Catch Price of a crafting item: "enough" check, vendor cap), `Catch.formula` (`catch = "craft"` follows `Craft.priceEquation()`), `ItemSniper.NoWarmup` (no warm-up while Buy lowest listing is on), `ItemSniper.PressLimit` (a press never takes more than is still needed), `RecordPurchase` calls `Craft.bought`, `ItemSniper.IsCraftList`, the Saved lists panel's "Crafting lists" heading, the merge rules for an item on two crafting lists (1.109.1, `needBy`), `/snipe craft` dispatch, `ItemSniper.TSMValue` / `TSMFraction`. |
| `MinListed.lua` | ~400 | `AvgMinListed`: the addon's own live price (average of the lowest listing over the last 5 minutes of scanning, baits left out). `ML.average(id)`, `ML.age(id)`, `ML.span()`. Saved in `ItemSniperMinListed`, per auction house. |
| `Flip.lua` | ~2,000 | `Flip.lowest(id)` (the lowest listing as last read), `Flip.cut()` / `Flip.net(price)` (the house's cut: 5% faction, 15% neutral), `Flip.tracks(e)` (a crafting purchase is not a flip: not posted again). |
| `Bank.lua` | 170 | The bank as last read, per character: `Bank.count(id)` feeds `Craft.have`. |
| `Record.lua` | ~1,700 | "Auction won" mail taken: `Craft.arrived(id, count)` (the units leave `inMail`). |
| `Other.lua` | ~500 | Everything sold that was not bought to flip. A crafted unit is source `"craft"` (from the "You create:" chat line), kept in `O.FREE`: **it has no cost and counts as income, not profit**. This is the gap goal 8 fills. |
| `Sell.lua` | ~2,600 | `Sell.craftWarn`: a chat and screen warning when an item bought for crafting is ticked for auto post. |
| `Equations.lua` | 560 | The "Crafting equation" box (the same `db.craft.buy`, `Craft.setBuy`). |
| `Windows.lua` | ~700 | Windows menu: group Buying, entry "Crafting" (`ItemSniperCraftFrame`). |
| `Compare.lua`, `Merge.lua` | | A list saved from Compare can be of kind crafting; Merge adds up `need` for an item on two crafting lists. |
| `tests/craft_tests.lua` | 270 refs | The headless tests of all of the above (Lua 5.1, `python3 tests/run.py`). Read it for the expected behaviour of every function named here. |

Docs in `usshadowop/item_sniper`: `docs/CODE-OVERVIEW.md` (the `Craft.lua` row is a full history), `CHANGELOG.md`
entries 1.87.0, 1.88.0, 1.93.0, 1.96.0, 1.109.1, 1.150.0, 1.151.0, 1.156.0 to 1.158.0, 1.160.0, 1.163.0, 1.164.0.

---

## 2. What the player sees: the Crafting window (`/snipe craft`, Windows > Buying > Crafting)

**Reading recipes.** The game hands an addon a profession's recipes only while that profession's window is open
[game, 1.60.1]. Item Sniper reads half a second after `TRADE_SKILL_SHOW` / `TRADE_SKILL_LIST_UPDATE` /
`TRADE_SKILL_DATA_SOURCE_CHANGED` (`Craft.read`), only learned recipes of the character's own professions (not
linked, guild or NPC), and keeps them per character. A read adds and updates, never drops (the window's filters hide
some). Each recipe keeps: name, `out` (output item ID), `make` (units per craft), `reagents = { { id, n, alts, opt } }`
(every slot, its first reagent, the alternatives, whether the slot is optional), `diff` (relativeDifficulty 0 to 3)
and `ups` (skill points per craft). `Craft.syncProfs` (login, `SKILL_LINES_CHANGED`, window open) drops a profession
`GetProfessions` no longer lists and refreshes the heading's skill.

**The list.** A heading per profession (skill/max, recipe count; click folds, shift-click folds all), then its
recipes:

| Column | What it shows |
|---|---|
| tick box | the recipe is on the crafting list |
| skill-up icon + name | name in the game's difficulty colour (orange/yellow/green/grey) with the `Professions-Icon-Skill-*` atlas (a coloured square if the atlas is missing on Forever [unverified]); `[N]` = how many the bags allow now (`Craft.craftable`, recounted on `BAG_UPDATE_DELAYED`); the output's name when it differs; `xN` when a craft makes more than one |
| Crafts | the recipe's own number of crafts (empty = "Crafts of each") |
| Reagents, per craft | "5 Mageweave Cloth, 1 Heavy Silken Thread"; optional slots in grey; "(or other)" for slots with alternatives |
| Profit a craft | `Craft.profit`: green/red/"?" (see section 5) |
| Rate | TSM `DBRegionSaleRate` of the output, two decimals, "-" without TSM |

Right-click a recipe hides it (per character); "Show hidden" lists hidden ones in grey. Click the Recipe, Profit or
Rate heading to sort (within each profession; profit and rate highest first). The row tooltip has the item link,
reagents with alternatives, the make-or-buy note per reagent, the profit math, the sale rate, skill-up, what the
bags allow and what you hold of the output.

**Top of the window.** Title; "Prices read N ago (HH:MM:SS); K of M items live" at the right (`Craft.readAt`:
newest and oldest live reading among every item the recipes name). The Materials cost line: what every reagent of
the ticked recipes costs now, and what the part you do not hold costs; its tooltip prices each reagent with the
source and says what to make first. Refreshed every 5 s while open (`Craft.refreshCost`).

**Controls.** Search box (name, output or reagent); Untick all; Count optional reagents; Craft reagents when
cheaper; Min rate and Min profit filters (a ticked recipe always stays; a recipe without the figure is out while a
filter is set); Show hidden. At the bottom: Crafts of each; the Crafting buy equation; Buy lowest listing; List name;
Save list; Save and load (shift-click merges).

**Saving a list.** `Craft.export` adds up the reagents of the ticked recipes (quantity x crafts, after the
make-or-buy plan and optional-slot rule) and saves them as a crafting list in `ItemSniperDB.lists[name]` with
`craft = true`; each item is `{ itemID, name, link, maxPrice = 0, qty = need, need = need, catch = "craft" }`. Loading
puts it on the watch list; from there the sniper buys it (section 6).

---

## 3. Slash commands (`/snipe craft ...`)

| Command | Does |
|---|---|
| `/snipe craft` | open or close the window |
| `buy <equation>` (`equation`) | the crafting buy equation; alone, prints it |
| `save [name]` (`export`) | save the ticked recipes' reagents as a crafting list |
| `load [name]` / `merge [name]` | save and put it on the watch list in place of / beside what is there |
| `read` | read the open profession window now |
| `forget` | forget this character's recipes |
| `check` | with a profession window open: what the game hands over (debugging) |
| `lowest on|off` | Buy lowest listing |
| `optional on|off` | Count optional reagents |
| `make on|off` | Craft reagents when cheaper |
| `hide <name>` / `unhide <name>` / `hidden` | hide a recipe, bring it back, list the hidden |
| `sort name|profit|rate` | the list's order |
| `rate <n>|off` / `profit <money>|off` | the Min rate and Min profit filters |
| `/snipe max craft` | make any watch list item a crafting item (follows the crafting equation) |
| `/snipe bank [item]` | the bank memory crafting counts against |

---

## 4. Settings and saved data

Everything is under `ItemSniperDB.craft` (`Craft.db()` fills defaults):

| Field | Meaning | Default |
|---|---|---|
| `chars[name-realm].profs[profession]` | `{ skill, max, at, line, recipes = { [recipeID] = rec } }` | |
| `picked[char][recipeID]` | ticked | |
| `make[char][recipeID]` | a recipe's own number of crafts | |
| `hidden[char][recipeID]` | hidden recipes (1.164.0) | |
| `makeEach` | Crafts of each | 1 |
| `buy` | the crafting buy equation (any Catch Price words) | `AvgMinListed*0.9` |
| `lowest` | Buy lowest listing on | off |
| `optional` | Count optional reagents | off |
| `makeSub` | Craft reagents when cheaper | **on** |
| `collapsed[profession]` | folded in the window | |
| `list` | the last list name | "Crafting" |
| `inMail[itemID] = { n, t }` | crafting units bought and still in the mail (dropped after 31 days) | |
| `boughtFor[itemID] = time` | last bought as a crafting item (the Sell window's warning) | |
| `vendorBuy[itemID] = { unit, t, limited }` | what a vendor charged, as seen at a vendor window (1.160.0) | |
| `sort` | `name` / `profit` / `rate` | name |
| `minRate`, `minProfit` | the filters (fraction; copper) | off |

Elsewhere: `ItemSniperDB.lists[name]` with `craft = true` (the crafting lists); watch list items with
`catch = "craft"`, `need`, `needBy` (1.109.1: per-list shares when an item is on two crafting lists);
`ItemSniperMinListed` (the 5-minute price readings per house); `ItemSniperDB.bank` (the bank memory);
`ItemSniperDB.flip.cut` / `cutNeutral` (the house's cut).

No crafting setting lives in the Options page or the cog menu; they are all in the window and the slash commands.

---

## 5. The price ladder (Jon's rule: live first, TSM after)

Every price the crafting side shows or buys at comes from one of these, in this order:

```
Craft.unitPrice(id)   -> the lower of Craft.ahPrice(id) and Craft.vendorPrice(id)
Craft.ahPrice(id)     -> Flip.lowest(id)          "low"    the lowest listing as last read by the sniper's scan
                      -> MinListed.average(id)    "avg"    AvgMinListed: 5-minute average of the lowest listing, baits out
                      -> TSM DBMinBuyout, DBMarket, DBRegionSaleAvg   "tsm"   first with a value
Craft.vendorPrice(id) -> db.craft.vendorBuy (seen at a vendor)   "seen"
                      -> TSM VendorBuy                            "tsm"
Craft.unitCost(id)    -> the cheaper of Craft.unitPrice(id) and Craft.makeCost(maker recipe), three recipes deep,
                         only while makeSub is on and only when BOTH prices are known ("a thin reading never
                         switches the list by itself")
Craft.makeCost(rec)   -> sum of reagents at Craft.unitCost / rec.make
Craft.saleRate(id)    -> TSM DBRegionSaleRate as a fraction (TSMFraction asks "source*1000" because TSM rounds [game])
Craft.profit(rec)     -> value = Flip.net(unitPrice(out) * make); cost = sum of reagents at unitCost; profit only
                         when every reagent and the output have a price
```

The buying price of a crafting item on the watch list is separate from the window's prices:
`Craft.priceEquation()` is `AvgMinListed` while Buy lowest listing is on, else the crafting buy equation
(`AvgMinListed*0.9` by default). `Catch.apply` then applies two caps (section 6).

What a live reading is: the sniper's scan asks the server for its watch list (batched, up to 100 item keys a
request) and every answer carries each item's lowest price. **There is no reading for an item that is not on the
watch list** (or seen by a market scan or neutral discovery), and a reading is dropped after 5 minutes
(`ML.span`). That is why the window's "Prices read" line exists, and why the Materials cost often falls back to TSM
until the list is loaded and the sniper runs.

---

## 6. How a crafting list is bought today

1. `Craft.need()` works out units per reagent (after the make-or-buy plan); `Craft.export` saves the list; Load puts
   it on the watch list.
2. `Catch.apply(e)` prices each item: the equation above, then
   - **Enough** (1.88.0): `Craft.left(e) = need - Craft.have(id)` where `have` = bags + bank memory + `inMail`. At 0
     the item has no Catch Price: not scanned, not bought, armed again when some is used.
   - **Vendor cap** (1.160.0): with a known vendor price, the Catch Price is one copper under it (`e.vendorCapped`);
     the main window's Status says "buy from vendor"; a listing under the vendor is still bought.
3. `ItemSniper.PressLimit` keeps a press to what is still needed. `ItemSniper.NoWarmup` skips the warm-up while Buy
   lowest listing is on (bought from the first reading).
4. `RecordPurchase` -> `Craft.bought(e, qty)`: units go to `inMail`, `boughtFor` is stamped, `Craft.recheck()` reprices.
   The purchase is **not** a flip (`Flip.tracks` is false for `catch = "craft"`): it never goes to the To post list.
5. Mail taken -> `Craft.arrived`; mailbox open -> `Craft.readInbox` sets `inMail` from the "Auction won" mails.
6. Buy lowest listing turns itself off when every crafting item on the watch list has what it needs.

Speed: a crafting list rides the same scan as every other list. It adds items (requests) to the scan, nothing
else; the owner's standing rule is that sniping never gets slower, and `tests/speed.py` benches every release.

---

## 7. What Item Sniper does not do (the gaps the nine goals fill)

- **No cost basis for crafted goods.** A crafted unit is "free" in `Other.lua`: its sale counts as income, never as
  profit, and nothing links a crafted item to the reagents it was made from.
- **No sale rate of your own.** Rate is TSM's region figure only.
- **No price history beyond 5 minutes** (`MinListed`), plus neutral discovery's last half hour per house. No
  heat map, no trends.
- **No crafting window.** The addon never crafts; it builds the shopping list and buys it. No hotkey, no "next
  craft", no queue (`plan.crafts` is only text: "Make first: 66 Bolt of Mageweave").
- **No filter for crafting stations** (anvil, spinning wheel, forge, …) or for "I can craft it now from bags" or
  "I hold the output already"; only search, Min rate, Min profit and hidden.
- **Recipes come one profession at a time**, each window opened once; there is no way to see a profession not yet
  opened on this character.
- **No scan of its own for crafting prices.** It relies on the sniper's scan of the loaded list, so the window prices
  the other recipes from TSM until their reagents are on the watch list.
- **Component vs material** exists only as make-or-buy (bolt vs cloth, `makeSub`); it does not search both and pick
  per listing at buy time.

---

## 8. Jon's rules that carry over (decided, not open)

From project memory and the Item Sniper code; keep them in Crafting Buddy as they are:

1. **Prices are live first, TSM after:** lowest listing, else AvgMinListed, else TSM (`DBMinBuyout` / `DBMarket` /
   `DBRegionSaleAvg`). Show the source beside a price, and show when the prices were read.
2. **Craft reagents when cheaper** (on by default): a reagent one of your own recipes makes is made, not bought,
   whenever making is cheaper **and both prices are known**. His case: Dreamweave wanted 66 Bolt of Mageweave at
   25g while 5 Mageweave Cloth at 3g make one.
3. **A vendor-sold reagent is never bought at the AH at or over the vendor's price**; it stays on the list with
   "buy from vendor" so a listing under the vendor is still bought. Vendor prices: seen at a vendor, else TSM VendorBuy.
4. **"Count optional reagents" means the game's optional slots**, not intermediates.
5. **Sniping never gets slower.** Crafting Buddy buys its own mats (section 10), but anything it sends to the
   auction house shares the one gate [game] with Item Sniper's scan, so it stands back while Item Sniper scans.
6. **Never the whisper sound.** Options in two places (cog by the X and Options > AddOns, matching exactly, "?" help
   on every option), version shown in the settings window only (`research/OPTIONS-MENUS.md`).
7. **Forever, not Classic.** No Classic sources.
8. **Update posts:** "X.Y.Z is installed" plus /reload or restart, one bullet per change, end with whether it was
   tested in game.

---

## 9. The nine goals, one by one

Each: what Item Sniper already has to carry over, what is new, and the client facts that bear on it.

### Goal 1. Show all my crafts for all my professions

- **Have:** `Craft.read` / `Craft.recipeFrom` / `Craft.syncProfs`, the per-character recipe store, the window's
  list with difficulty colours, `[N]` craftable, fold per profession. Port as is.
- **New:** nothing the client allows beyond this [game, 1.60.1]: recipes come only with the window open, so the
  addon keeps asking the player to open each profession once (and again after learning recipes). A
  "professions not read yet" banner from `GetProfessions` (seven returns on Forever [source]) tells which are missing.
- Keep `/craft check` (the debugging print) from day one; it found every Forever quirk so far.

### Goal 2. Scan the AH for material prices and sale prices of everything I can craft

- **Have:** the ladder (`unitPrice`, `ahPrice`), `readAt`, `TSMValue` / `TSMFraction`.
- **New: a price reader of its own.** Item Sniper's readings only cover the loaded watch list. Crafting Buddy wants
  every reagent and every output of every recipe (hundreds of items). The one lever is batching: `SearchForItemKeys`
  takes up to 100 keys per request [doc, game]; Forever's commodity keys carry the item level [game], so build keys
  with `MakeItemKey` from a real item key or the stored one. Pace at about one request a second and **stand back
  whenever Item Sniper is sniping** (ask it; see section 11). A full read of 500 items is 5 requests: cheap.
- Store one reading per item per read: lowest, quantity at the lowest, total quantity (goal 5 needs them).
- When Item Sniper is running, prefer its readings (fresher, every second) and skip the items it covers.

### Goal 3. Filter and sort: TSM sale rate, my own sale rate, profit, cost, crafting station, more

- **Have:** Min rate, Min profit, sort by heading, hidden recipes, search.
- **New filters:** my sale rate (goal 9's stat); cost per craft; profit margin (%); "can make now from bags";
  "I hold N of the output"; skill-up only (`diff < 3`); skill range; **crafting station.** The client has a call
  for it: `C_TradeSkillUI.GetRecipeRequirements(recipeID)` returns a list of `{ name, met, type }` with
  `Enum.RecipeRequirementType` SpellFocus (0: an anvil, forge, spinning wheel, …), Totem (1) or Area (2)
  [doc, forever branch]. Read it with the recipes (window open) and keep `station = name` on the recipe; filter on
  it. Whether Forever's server fills it for vanilla recipes is [unverified] until seen in game; a shipped table by
  recipe name is the fallback (Jon agreed, 2026-12-16). `/craft check` should print it.
- **Sort:** every column, ascending and descending (click toggles), the order saved. Item Sniper sorts within each
  profession; add a flat "all professions" view for cross-profession sorting.

### Goal 4. Queue a purchase order for the AH, mats and component items both

- **Have:** `Craft.need` with the make-or-buy plan, `Craft.export`, the `need` / `inMail` / bank arithmetic,
  the vendor cap.
- **New:** a queue of its own (what to craft, how many, what to buy for it) that persists between sessions and
  shows progress (bought / in mail / in bags / crafted). Component vs material at **buy time**: for a reagent with
  a maker recipe, put both the reagent and its own reagents on the order, each with a cap, and let the buyer take
  whichever listing is cheaper per finished unit; retire the other side once enough is in hand. This generalises
  `makeSub` from a plan-time decision to a live one.
- **Where the buying happens:** in Crafting Buddy itself (Choice A, section 10). The queue window is also the
  buying window.

### Goal 5. Track prices over time: a heat map of availability and price

- **Have:** nothing beyond 5 minutes. Neutral discovery's `hist` (30 minutes per house, compact strings) is the
  pattern for compact storage.
- **New:** per item, per hour: lowest, median of the lowest, quantity listed, number of reads. One string per
  item per day ("hour:low:qty,…") keeps SavedVariables small: 500 items x 21 days x ~200 bytes is about 2 MB.
  **Keep 3 weeks** (Jon, 2026-12-16): prune readings older than 21 days. Per auction house (faction and neutral), as `MinListed` already does.
- **Heat map:** a grid of coloured textures (`SetColorTexture`), hours across, days down, colour by price (or
  quantity), with a tooltip per cell. Plain frames, no library needed. Also a "best hour to buy / to sell" line
  under each recipe from the same data.
- Readings come from goal 2's reader (and from Item Sniper's scan when it runs).

### Goal 6. Purchase the items

- **Have:** Item Sniper's buy path to learn from (not to call): the commodity quote and confirm
  (`ConfirmCommoditiesPurchase` on the quote frame [game]), the both-limits guard on the quote (the unit price is
  most likely an average [source, unverified]), the hardware-event rules, partial gold, `PressLimit` (a press never
  takes more than is still needed).
- **New: Crafting Buddy's own buy button** (Choice A, section 10). Simple and one press at a time; no sniping
  scan, no warm-up, no baits.

### Goal 7. A crafting window with "next craft" on a hotkey or the scroll wheel

- **New, all of it.** Pieces:
  - Crafting a recipe: `C_TradeSkillUI.CraftRecipe(recipeSpellID, numCasts, craftingReagents, recipeLevel,
    orderID, applyConcentration)` [doc, forever branch]; it is not marked protected in the documentation, so an
    addon may call it, but whether it needs the profession window open or a hardware event on Forever is
    **[unverified]**. Blizzard's own window calls it from a button click. Plan for "needs the profession window open
    and a key press", and test for less. `GetCraftableCount(recipeSpellID)` [doc] says how many times it can be made.
  - Hotkey: `Bindings.xml` with `category="ADDONS"` [doc]; if it does not show under Options > Keybindings, bind
    with `SetBinding` from code [game]. Key press and release are separate events (`runOnUp`) [doc].
  - Scroll wheel: a frame's `OnMouseWheel` only fires with the mouse over it; a global wheel binding is
    `MOUSEWHEELUP` / `MOUSEWHEELDOWN` through `SetBinding` [unverified on Forever]. Offer both: wheel over the
    crafting window, and a bound key.
  - The window: the queue (goal 4) as a list, the current craft highlighted, what the bags hold of its reagents,
    how many crafts are left; "next" advances to the first queued recipe whose reagents are in the bags.
  - After each craft, `BAG_UPDATE_DELAYED` recounts; `TRADE_SKILL_*` events say when a craft finishes
    (`UNIT_SPELLCAST_SUCCEEDED` on "player" with the recipe's spell ID is the reliable sign [unverified on Forever]).

### Goal 8. Register the cost of goods made from the mats' purchase price

- **Have:** the purchase records (price per unit, Item Sniper's `RecordPurchase`, the Record's lots), the vendor
  prices, the "You create: X" chat line (`LOOT_ITEM_CREATED_SELF`) that `Other.lua` already parses.
- **New: a reagent ledger and a cost basis.** Per reagent, lots in: `{ qty, unitCost, source (ah / vendor / crafted
  / typed / unknown), time }`. Per craft: the recipe, the output units, and the lots consumed, **first in, first
  out** (Jon chose FIFO, 2026-12-16: it matches what he reads as "what I paid"). A crafted intermediate (the bolt) becomes a lot of its own at its computed cost, so Dreamweave
  carries the cloth's price through. A reagent with no lot (farmed, mailed, from before) gets cost "unknown" and a
  prompt to type one, as Item Sniper's Other window does today.
- Expose it: `CraftingBuddy.GetCost(itemID)` returns the unit cost basis of crafted goods in hand (and of reagent
  stock), so Item Sniper can stop treating crafted units as free.

### Goal 9. Sell them and record profit and statistics

- **Have:** Item Sniper's selling side (post, auto post, auto cancel, the vendor rule, the Record's sales, the
  Other window) and its sales records in `ItemSniperDB.flip.sales` / `other`.
- **New:** per recipe and per item: units made, units sold, average sale price, time listed to sold, my own sale
  rate (sold per day per unit listed, the TSM definition applied to my listings), profit = sale after the cut minus
  cost basis minus deposits lost. See Choice B for where it lives.

---

## 10. The two choices on buying and statistics (decided by Jon, 2026-12-17)

### Choice A: Crafting Buddy buys the mats itself (decided)

**Jon, 2026-12-17: Crafting Buddy buys its own mats.** Speed is not this project's aim, so Item Sniper's sniping
machinery is more than the job needs. Crafting Buddy does not hand its order to Item Sniper and does not need Item
Sniper installed to buy. (The earlier recommendation, one buy path through Item Sniper, is withdrawn.)

What that means:

- **A buy button, not a sniper.** The order window (goal 4) has a Buy button and a key binding. Each press buys
  the next line that is still short: search the item, read its listings, buy up to what is still needed at or under
  the line's cap. `StartCommoditiesPurchase` and `PlaceBid` run only inside a hardware event [doc], so one press is
  one purchase (a commodity quote, or one gear listing); `ConfirmCommoditiesPurchase` is not restricted and runs
  from the quote event [doc]. No background buying, no warm-up, no baits.
- **Port the logic, not the calls.** Read Item Sniper's buy path and `tests/craft_tests.lua` for the parts that
  bit it: confirm on the same quote, refuse a quote whose total is over need x cap (the quoted unit price is most
  likely an average [source, unverified]), wait out the short `DatabaseError` window after a failed purchase,
  partial gold. `WOW-ADDON-QUICKSTART.md` in the notes has the commodity and gear purchase steps.
- **The cap per line:** a crafting buy equation like Item Sniper's (`db.craft.buy`, priced from Crafting Buddy's
  own ladder), and never at or over a known vendor price (rule 3); the line then reads "buy from vendor".
- **The arithmetic moves with it:** need, have (bags + bank memory + in mail), the "Auction won" mail counting,
  "enough" stops the line, the component-vs-material pair at buy time (goal 4). In Item Sniper these were
  `Craft.left`, `Craft.have`, `inMail`, `Craft.bought`, `Craft.arrived`, `Craft.readInbox`; Crafting Buddy keeps its
  own copies and reads the bank itself.
- **A purchase goes straight into the reagent ledger** (goal 8) at the price paid.
- **Sharing the gate with Item Sniper.** Both may be loaded. Every auction house message goes through one
  throttle [game], and sniping never gets slower (rule 5). So the reader and the Buy button stand back while
  `ItemSniper.IsScanning()` is true (when Item Sniper is present), and a press that finds the gate busy says so
  rather than queueing.
- **Item Sniper's crafting list kind** (`catch = "craft"`, `need`, `PressLimit`'s craft clause, `NoWarmup`, Buy
  lowest listing, the crafting buy equation) is no longer fed by Crafting Buddy. Whether Item Sniper keeps it for
  hand-made lists or drops it with its Crafting window is asked in `docs/ITEM-SNIPER-HANDOFF.md`, section 7.

### Choice B: Crafting Buddy's own statistics window, and it records sales itself (decided)

**Jon, 2026-12-17: Crafting Buddy shows sales and profit statistics in its own window, and records crafting sales
all the time, whatever else is installed.** It owns the crafting ledger and reads sales itself; it does not wait on
Item Sniper to report them.

What that means:

- **Sales come from the mailbox.** A sale arrives as an "Auction successful" mail with an invoice:
  `GetInboxInvoiceInfo(i)` gives `invoiceType` `"seller"`, the item name, the buyout, the deposit, the consignment
  (the house's cut) and the count [doc] (`WOW-ADDON-QUICKSTART.md`, mail). Crafting Buddy reads every seller invoice
  when the mailbox opens, keeps the ones for items it knows as crafted goods (or reagent stock), and records each
  once (key the record so a mail read twice is not counted twice). Returned auctions have no invoice; know them by
  subject, as the quick start says.
- **Profit per sale** = buyout minus the cut minus deposits lost, minus the FIFO cost basis of the units sold
  (goal 8). A sale with no cost basis counts as income with cost "unknown" until one is typed.
- **My sale rate** needs listings too: Crafting Buddy watches the player's own auctions (`OWNED_AUCTIONS_UPDATED`,
  the posting and cancel events) for its crafted goods to count days listed. Reading owned auctions shares the
  gate, so it stands back for Item Sniper like everything else.
- **Who posts is not decided here.** Crafting Buddy records sales however the item was posted: by Item Sniper, by
  hand, or by anything else.
- **The window:** a table per recipe and per item (made, sold, average price, time to sell, my sale rate, profit)
  with a time range, an export (one line per sale, copyable from an edit box) and the heat map (goal 5).

---

## 11. The interface between the two addons (draft, to be agreed and then kept in `wow_addon_notes`)

Both addons check for the other at `ADDON_LOADED` and work alone without it. Plain global tables, no library.

```
-- Crafting Buddy exposes (read-only):
CraftingBuddy.GetCost(itemID)            -> unit cost basis in copper of crafted goods / reagent stock in hand, or nil
CraftingBuddy.IsCraftedGood(itemID)      -> true when the item is an output of a known recipe of this character

-- Item Sniper exposes:
ItemSniper.IsScanning()                  -> true while the sniper's scan or a market scan owns the gate
ItemSniper.Lowest(itemID)                -> the lowest listing as last read, and its age in seconds (nil without)
```

Crafting Buddy's reader (goal 2) and its Buy button (Choice A) never send while `ItemSniper.IsScanning()` is true, and takes `ItemSniper.Lowest`
over its own reading when the age is under its own read interval. Every call is optional: a missing function means
the other addon is absent or older, and the caller carries on.

---

## 12. Suggested build order

1. **Skeleton and recipe store** (goal 1): the `.toc`, `CLAUDE.md` from the template, options in two places, the
   recipe reader ported from `Craft.lua`, the window with the list, search, fold, hidden, sort. Tests under
   `tests/` on the fake client from the notes.
2. **Prices and the reader** (goals 2 and 5): the ladder ported, the batched reader with the stand-back rule, the
   hourly history, the "Prices read" line.
3. **Filters and columns** (goal 3), including the crafting-station lookup.
4. **The order and buying** (goals 4 and 6): the queue window with its Buy button and key binding, the
   need / have / in-mail arithmetic, the reagent ledger (goal 8) recording each purchase.
5. **The crafting window and hotkey** (goal 7): craft from the queue, cost basis per craft.
6. **Statistics** (goal 9): the sale reader from mail invoices, owned auctions for my sale rate, the stats window,
   the export.
7. **The summary for Item Sniper.** Item Sniper drops **all** of its crafting functionality (Jon, 2026-12-17). Jon
   has that done in the Item Sniper project, not here: no Crafting Buddy chat changes `usshadowop/item_sniper`. At the
   end of the build, write `docs/ITEM-SNIPER-HANDOFF-SUMMARY.md` (shape in `docs/ITEM-SNIPER-HANDOFF.md`) listing
   everything Crafting Buddy took over, so that chat knows what to remove.

Each step is a version with a changelog entry, and each is tested in game before the next starts: 1.156.0 to
1.164.0 of Item Sniper's crafting side are still not confirmed in game, and Crafting Buddy should not inherit a
backlog of unverified behaviour.

---

## 13. Jon's answers (2026-12-16)

1. **Cost rule for crafted goods:** FIFO.
2. **Item Sniper's Crafting window goes away** once Crafting Buddy covers it; it does not stay as a second view.
3. **Characters:** Crafting Buddy must work on any character. His crafter is Lochael (his spelling was unsure).
   The recipe store stays per character; the ledger and statistics are per account (one saved table,
   character-tagged).
4. **Price history:** keep 3 weeks, hourly.
5. **Crafting stations:** a shipped table by recipe name is fine as the fallback if the game's read fails.

Choices A and B (section 10), 2026-12-17: Crafting Buddy buys its own mats, and shows sales and profit in its own
window. Also 2026-12-17: Item Sniper drops all crafting functionality (Jon does that in the Item Sniper project), and
Crafting Buddy records crafting sales all the time, with or without Item Sniper.
