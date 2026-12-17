# Crafting Buddy changelog

Newest first. Each entry says what changed, what to watch for, what was not tested in game, and whether saved
settings changed. `Build:` is the zip of that version (copy the `CraftingBuddy` folder from it into
`G:\My Drive\Wow Add Ons`, replacing the old one, then /reload).

## 0.1.0

Build: newest on main, https://github.com/usshadowop/crafting_buddy/archive/refs/heads/main.zip

The first build: your recipes and what they cost and earn, in a window of its own.

- `/cb` (or `/craftingbuddy`) opens the window. Open each profession window once on a character and its recipes are
  read and kept; the top line names any profession not read yet. On first login, recipes Item Sniper already read
  (every character), its hidden recipes and the vendor prices it saw are copied over, so you should not need to
  open them again (`/cb import` repeats it).
- Columns: tick box (puts the recipe on the queue), the name in the skill-up colour with [N] you can make now,
  Crafts, reagents, crafting station, cost a craft, profit a craft, margin, TSM's sale rate, and "My rate" (empty
  until the stats arrive in a later build). Click any heading to sort; click again to turn the order round.
  "All professions in one list" sorts across professions.
- Filters: search, Min rate, Min profit, Max cost, Station (click to step through), Can make now, Skill-ups only,
  I hold the output, Show hidden. A right-click hides a recipe; a ticked recipe always stays in the list.
- The Materials line prices the queue and says what to make first (Craft reagents when cheaper).
- Prices: Item Sniper's fresh lowest listing when it offers one, else TSM, else a vendor's price when lower. Crafting
  Buddy's own auction house reader comes in the next build, so for now most prices are TSM's.
- The cog by the X opens the settings window (version at its top); the same options are under Options > AddOns >
  Crafting Buddy, each with a "?" help icon.
- Crafting stations: from the game when it says (`GetRecipeRequirements`), else a guess (blacksmithing at an anvil,
  smelting at a forge, cooking at a fire, flasks at an alchemy lab, mooncloth at a moonwell), shown in grey.

Not tested in game: all of it. Worth checking first: that recipes come through (`/cb check` with a profession window
open prints what the game hands over, including whether it names crafting stations), that the copy from Item Sniper
found your recipes, the cog and the AddOns page. Saved settings: new (`CraftingBuddyDB`, `CraftingBuddyPricesDB`).
