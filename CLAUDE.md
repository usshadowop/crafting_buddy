# Notes for Claude sessions

**The rules shared by every addon repository are kept once, in `CLAUDE.md` of `usshadowop/wow_addon_notes`, section
"Rules for every addon repository" (S27):** latest code first, start at `ADDON-MAP.md` and read by need (S26), Forever
is not Classic, never the whisper sound, the Pause switch, ask before altering a feature (S22), commit locally and
push rarely with a Drive copy after each addon commit (S24), versions and changelog, tests. They apply here in full.
If that file is not in the chat, read that section first. This file holds only what is particular to Crafting Buddy.

Names for those rules: `<Addon>` is `CraftingBuddy` (`CraftingBuddy/CraftingBuddy.toc`), `<repo>` is `crafting_buddy`, the slash command is
`/cb`, the Drive folder is `G:\My Drive\Wow Add Ons\CraftingBuddy`.

**Notes read up to: S34 (2027-01-01).** S34 (show and hide columns in every list) is built (0.87.0). S33 (no graphics settings) holds. S31 (records go on while paused; the AH mode switch) is built (0.71.0). S29 (Close all) and S30 (a button that opens a window closes it on a second click) are built (0.69.0; `tests/run_tests.lua` clicks every button twice). S23 (red X on the minimap button while paused, 0.64.0), S24 (commit locally, copy to the Drive folder after each commit, push at the end of the session or when the owner asks) and S25 (the log window, 0.27.0) are adopted. S13 (Pause), S14 (layouts, with a default per place), S16 (Minimize all), S17 (scrolling settings), S18 (layouts keep minimized or expanded), S20 (asleep with every window closed; mail and sales still recorded, Jon) and S21 (Escape, with a stand-in for the Vendor finder) are built here (0.49.0). He adopted S20 and S21 on 2026-12-18; S22 holds here as in every repository (the shared rules).

## Particular to this repository

- `docs/CODE-OVERVIEW.md` maps the code; `docs/FOUNDATION.md` is the plan it follows (32 KB: `grep` it for the
  choice in hand). `python3 tests/run.py` fails when `CraftingBuddy/` differs from `origin/main` without a higher
  version; `tests/pause_tests.lua` fails when a handler is not guarded.
- **Options in two places (S5):** a cog (the yellow gear, `media\Gear.tga`) next to the X on the main window opens
  the settings window, and the same settings have a page under Options > AddOns. The two match exactly (same
  options, order and sections) and every option has a "?" help icon with a hover tooltip.
  `research/OPTIONS-MENUS.md` in `wow_addon_notes`.
- **The version is shown in the settings window only (S7)**, at its top, read from the `.toc` with
  `C_AddOns.GetAddOnMetadata`.
- **Prices are live first, TSM after.** **Craft reagents when cheaper** (both prices known). **A vendor-sold reagent
  is never bought at the AH at or over the vendor price**, unless the owner ticks "Buy vendor mats here over the
  vendor price" (off by default: then up to his % over it; Jon, 2026-12-17).
- **Crafting Buddy buys its own mats** with a simple one-press buy button, not a sniper, and does not need Item
  Sniper to buy (`docs/FOUNDATION.md`, Choice A). Sniping never gets slower: anything sent to the auction house
  goes through `Gate.lua`, so Crafting Buddy stands back while Item Sniper scans.
- **Sales and profit statistics live in Crafting Buddy's own window**, and it records crafting sales itself all the
  time (Choice B).
- **Item Sniper drops all crafting** (its `docs/HANDOFF.md`, the 1.165.0 line). A change to `item_sniper` follows
  that repository's `CLAUDE.md`; `ADDON-MAP.md` section 3 lists what the two addons use of each other.
