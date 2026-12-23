# Where the last chat left off

**2026-12-23, Crafting Buddy 0.67.0** (in the AH Add-Ons project since 2026-12-23). `CHANGELOG.md` is the history (the 0.5.0 handoff
that stood here is in its early entries); this file is only what the next chat needs.

## Last done

- 0.67.0: the ledger correction (`Sales.lua`, "Setting the ledger right") now takes lots off only when two reads of
  your auctions a minute apart agree; held crafted goods with no lot get it back from `sales.made`; a sale seen on
  the Auctions tab whose mail never came is booked after 48 h (`S.MAIL_WAIT`). Found from Jon's saved file: the
  game's owned-auction list is short right after the house opens and a second after a post [game, 2026-12-21/23].
  **Not yet seen in game:** whether the restore puts back exactly 2 Shoulders, 3 Cloaks, 2 Robes, 2 Vests, 1 Shirt
  on the first /reload, and whether a "taken off ... on two reads" line is ever wrong again.

## Open

- Posting may move to Item Sniper ("likely", Jon); `CraftingBuddy.Leftovers()` for Item Sniper 1.181.0's window is
  unfinished (project file `addon-notes-pastes/crafting-buddy-leftovers-paste.md`).
- `rowData` Lua error (Blizzard_AuctionHouseUtil.lua:53): cause unknown, 0.62.1 logs the caller.
- Not built: time-to-sell stat; import of Item Sniper `flip.other` crafted sales; vendor seeds for rods, wood,
  spices, vials. Re-read own auctions every minute at the house? (would also make the two-read correction faster).
