# Notes for Claude sessions


## First: read the shared notes, and work on the latest code

1. **Start at `ADDON-MAP.md` in `usshadowop/wow_addon_notes`** (S26): one page on what each of the owner's addons
   does, which owns a feature, where two depend on each other, and what to read for the job. Then read
   `WOW-ADDON-QUICKSTART.md` there **by section, as the map's section 5 says**, not whole (whole only for a new
   addon), and `research/AUCTION-HOUSE-SPEED.md` before touching anything that searches or buys at the auction
   house. That repository is attached to this project; if it is not, ask the owner to add it in Project
   settings > Resources.
2. **Commit general findings back to `wow_addon_notes`** in the same chat that learned them, with a confidence tag
   ([doc] / [source] / [game] / [sim] / [unverified]) and the client build. What is true for any addon goes there;
   what is particular to CraftingBuddy stays here. That repository's `CLAUDE.md` says how changes land.
3. Before you read code, run tests or build the zip: `git fetch origin main`, then fast-forward or rebase onto
   `origin/main`, and check that `git log -1 --oneline` and the `## Version:` in `CraftingBuddy/CraftingBuddy.toc`
   match the newest `main`. Do it again before each of those steps: other chats move `main` while you work. When
   you tell the owner what you looked at, name the version.

4. **Check the standards list.** `STANDARDS.md` in `wow_addon_notes` numbers every rule the owner has set. This
   repository has read it up to the marker below. If the list has newer entries, tell the owner what they are in
   one line each and ask which to adopt here; change nothing for them until the owner says so. Then move the
   marker (a documentation-only commit).

   **Notes read up to: S25 (2026-12-18).** S23 (red X on the minimap button while paused, 0.64.0), S24 (commit locally, copy to the Drive folder after each commit, push at the end of the session or when the owner asks) and S25 (the log window, 0.27.0) are adopted. S13 (Pause), S14 (layouts, with a default per place), S16 (Minimize all), S17 (scrolling settings), S18 (layouts keep minimized or expanded), S20 (asleep with every window closed; mail and sales still recorded, Jon) and S21 (Escape, with a stand-in for the Vendor finder) are built here (0.49.0). S19 and S22 (ways of working) were put to the owner on 2026-12-18; he adopted S20 and S21 and has not answered on S19 and S22 yet.

`docs/CODE-OVERVIEW.md` maps the code (files, saved data, main flows). `docs/HANDOFF.md` is where the last chat
left off. A chat that ends a stretch of work brings it up to date.

## Owner's standing rules

- **This game is World of Warcraft: Forever, not WoW Classic.** (Interface 16001, the `_forever_` folder, the
  modern `C_AuctionHouse` API.) Its items are vanilla-era, but it is not Classic, Classic Era, Season of Discovery
  or any other Classic flavour. Do not search for, read, cite or reason from Classic documentation, Classic forum
  posts, Classic addon guides or TradeSkillMaster's Classic data, and never present them as how this game works.
  Go by `wow_addon_notes`, this repo's code and docs, the `forever` branch of `Gethe/wow-ui-source`, and what the
  owner reports from the game. When outside material is the only source, name it as general and unchecked for
  Forever.
- **A Pause switch**, the first option in the settings and the slash command's `pause` word: the whole addon off (no
  events, ticks, keys, hooks or windows) without the AddOns list and without a /reload; the settings stay within
  reach. See `research/OFF-SWITCH.md` in `wow_addon_notes`; `tests/pause_tests.lua` fails when a handler is not guarded.
- **Never use the whisper / "pst" sound (`SOUNDKIT.TELL_MESSAGE`) for any feature of the addon.** It makes the
  owner think a whisper came in. Use another sound (a coin, the alarm clock, the raid warning). The tests fail if
  any addon file plays it.
- **Options in two places:** a cog button (the yellow gear, `assets/Gear.tga` in `wow_addon_notes`, copied to
  `media\Gear.tga`) next to the X on the main window opens the addon's settings window, and the same settings have a
  page under Options > AddOns. The two match exactly (same options, order and sections) and every option has a "?"
  help icon with a hover tooltip. See `research/OPTIONS-MENUS.md` in `wow_addon_notes`.
- **Show the version in the settings window only**, at its top, not on the main window. Read it from the `.toc`
  with `C_AddOns.GetAddOnMetadata` so it always matches the build.
- **This GitHub repository is the source of truth.** Work here, push to `main`, then deploy (copy) `CraftingBuddy/`
  to the PC's live AddOns folder or the owner's Drive folder as needed. Never edit the live folder and back-port.
- **Save tokens: hand routine work to cheaper models.** Mechanical sub-work (bulk fetching, scraping, data
  extraction, sweeps over many files, simple edits, format conversion) goes to Haiku or Sonnet subagents with a
  clear, narrow brief; the main model keeps planning, design and hard debugging. Run a long browser lookup as one
  script inside the page and check on it rarely, not every few minutes.
- **Prices are live first, TSM after**; **craft reagents when cheaper** (both prices known); **a vendor-sold reagent is never bought at the AH at or over the vendor price (unless the owner ticks "Buy vendor mats here over the vendor price", off by default: then up to his % over it, Jon 2026-12-17)**; **Crafting Buddy buys its own mats** with a simple one-press buy button, not a sniper, and does not need Item Sniper to buy (see `docs/FOUNDATION.md`, Choice A). Sniping never gets slower: anything sent to the auction house shares the one gate with Item Sniper, so Crafting Buddy stands back while Item Sniper scans. **Sales and profit statistics live in Crafting Buddy's own window**, and it records crafting sales itself all the time (Choice B). **Item Sniper drops all crafting**: Jon has that done in the Item Sniper project; never change `item_sniper` from here.

## Keep `main` in sync

Several chats work on this repo at the same time, each on its own `claude/...` branch. `main` is the shared line
every chat starts from, so it must always hold every finished commit. The owner has approved fast-forwarding
`main` this way.

Before starting work: `git fetch origin main`, base your branch on `origin/main` (rebase if behind), read
`docs/CODE-OVERVIEW.md`.

After every commit you push to your branch: `git fetch origin main`; if `origin/main` moved, `git rebase
origin/main`, run the tests again, push your branch (`--force-with-lease` is fine on your own branch); then
fast-forward `main`: `git push origin HEAD:main`. Never force-push `main` and never merge over someone else's
commits. If the push to `main` is rejected, start again from the fetch.

## Versions and changelog

The owner rolls back by version number, so every change to the addon gets one.

A commit that changes anything under `CraftingBuddy/`:

1. Raises `## Version:` in `CraftingBuddy/CraftingBuddy.toc` (`MAJOR.MINOR.PATCH`): PATCH for a fix that adds
   nothing, MINOR for a new feature, option or changed behaviour, MAJOR only when saved settings stop working
   with older builds.
2. Adds an entry for that version to `CHANGELOG.md`, above the previous one, written for the owner in plain
   words: what changed, what to watch for, what was not tested in game, whether saved settings changed. Each
   entry has a `Build:` line with the zip link for its commit
   (`https://github.com/usshadowop/crafting_buddy/archive/<hash>.zip`); the newest reads `Build: newest on main` with the
   `archive/refs/heads/main.zip` link, and whoever adds the next entry fixes the one below. Tags are not used:
   these sessions may not push them.
3. Starts its commit subject with the version: `v1.2.0: ...`.

If a rebase conflicts in the `.toc` or `CHANGELOG.md`, another chat took the number: keep its entry, give yours
the next one. A change that adds or removes a file or a saved table, or changes a main flow, updates
`docs/CODE-OVERVIEW.md` in the same commit. Commits that touch only tests or documentation keep the version.

The zip for the owner: `git archive --format=zip -o CraftingBuddy.zip HEAD CraftingBuddy CHANGELOG.md`.
Owner's install step: copy the unzipped `CraftingBuddy` folder into `G:\My Drive\Wow Add Ons` (replace the old one), then /reload.

## Tests

`python3 tests/run.py` runs the headless suite under Lua 5.1 (needs `lua5.1` on PATH or `pip install lupa`),
against the fake client copied from Item Sniper (`tests/wow_stub.lua`; quick start section 15 says how). Run it
before every push. When the game disagrees with the stub, the game wins: fix the stub, and mark facts that only the
stub has shown [sim] in `wow_addon_notes`.

## This repository now

The addon is in `CraftingBuddy/`; `docs/CODE-OVERVIEW.md` maps it and `docs/FOUNDATION.md` is the plan it follows.
