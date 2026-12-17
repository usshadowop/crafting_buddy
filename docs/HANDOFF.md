# Where the last chat left off

**2026-12-17, Crafting Buddy 0.5.0.** The first build of the whole plan (`docs/FOUNDATION.md`, build order steps 1
to 6) is on `main`: recipes and the main window (0.1.0), its own price reader, history and heat map (0.2.0), the
shopping order with the Buy button and key and the reagent ledger (0.3.0), the crafting window with the Craft
button, key and scroll wheel (0.4.0), sales from the mail and the Sales and profit window (0.5.0). Every piece runs
in the headless tests; **nothing has been tested in game yet.**

The summary for the Item Sniper project is `docs/ITEM-SNIPER-HANDOFF-SUMMARY.md` (Jon carries it over; nobody here
changes `item_sniper`).

## To test in game first (what most likely differs from the stub)

1. Loading: no Lua errors at login; `/cb` opens the main window; the cog and Options > AddOns show the same
   settings, the version at the top of the settings window.
2. Recipes: open each profession once; `/cb check <recipe>` prints its requirements (does the game fill the
   station?). On first login the recipes Item Sniper had read should already be there.
3. Prices: at the auction house the top-right line counts the reader's progress; it waits while you use the
   game's window and while Item Sniper scans. `/cb heat <item>` after a few hours.
4. Buying: queue a recipe, open the auction house: the Shopping window opens. Check the caps, then press Buy (or
   the key): one purchase per press, the quote check, chat line, ledger (`/cb cost` to see nothing odd).
5. Crafting: open the profession with the crafting window open: does the Craft button / key / scroll wheel craft
   (`C_TradeSkillUI.CraftRecipe` from an addon is unverified), is each craft counted once (Left column), does the
   wheel go back to the camera when either window closes?
6. Sales: take the gold of an "Auction successful" mail for a crafted item: chat line "sold ...", the Stats window,
   My rate after a few posts. Expired mails counted once.

## Open threads

- Item Sniper does not yet offer `ItemSniper.IsScanning()` / `Lowest(id)`; Crafting Buddy stands back on hooks
  meanwhile. Once Jon has them added, nothing changes here (both are already read when present).
- Not done: "time to sell" in the Stats window; importing Item Sniper's past crafted-good sales (`flip.other`).
- The interface (FOUNDATION section 11) goes into `wow_addon_notes` once the Item Sniper side has agreed it.
