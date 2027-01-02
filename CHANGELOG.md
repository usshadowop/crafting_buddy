# Crafting Buddy changelog

Newest first. Each entry says what changed, what to watch for, what was not tested in game, and whether saved
settings changed. `Build:` is the zip of that version (copy the `CraftingBuddy` folder from it into
`G:\My Drive\Wow Add Ons`, replacing the old one, then /reload).

## 0.95.0

Build: newest on main, https://github.com/usshadowop/crafting_buddy/archive/refs/heads/main.zip

**What the Selling window marks "vendor" can be sold from Item Sniper's vendor list** (you asked, 2 January; needs Item Sniper
1.199.0).

- **Remembered:** an item the Selling window says "vendor" for (after the cut it brings no more than a vendor pays) is kept in mind,
  so it is on Item Sniper's Sell to vendor window at any vendor. Open it with the new Sniper Vendor button on the vendor's window.
- **Your queue keeps its share:** only crafted or added units the queue does not need are offered.
- **Forgotten** as soon as the Selling window gives the item another verdict.

**What to watch for:** nothing changes in Crafting Buddy's own windows, and nothing is sold without your press. Tested in the fake
client, not in the game. Saved settings: one new table (`vendorGoods`); nothing else changed.

## 0.94.0

Build: 8e98c23, https://github.com/usshadowop/crafting_buddy/archive/8e98c23097294f418204671a4317ef0887dcdc67.zip

**Every sales figure counts an auction as sold once it has sold, paid out or not** (you asked, 2 January).

- **Stats window:** Sold, Avg price, Revenue, Cost, Profit, At profit, At loss, % profit, Avg profit, Sell-thru, Per craft, My rate
  and the totals line. In mail now says how many of the Sold are not paid out yet, and the second line gives their gold.
- **Main window:** Profit/loss, Avg profit, Sell-thru, Per craft and My rate (the first four were mostly done in 0.93.0).
- **Crafting window:** the 30 day Revenue and Profit. "Of that, not paid out yet" is part of it, not on top of it.
- **Shopping window:** Profit this session, today and the last 7 days.
- **Export:** unpaid sales are in the list, with a new last column, paid: yes or not yet.
- **A sale stays in the day it was seen sold.** Taking the gold a day later no longer moves it to that day.

**What to watch for:** Revenue and Profit are higher than the gold you have taken while sales wait in the mail. A sale is seen when
the Auctions tab is read (each time you open the auction house). Tested in the fake client, not in the game. Saved settings
unchanged.

## 0.93.0

Build: 05ee580, https://github.com/usshadowop/crafting_buddy/archive/05ee5805c4316eece889b6b1033e66af3c351b15.zip

**Sold auctions that are not paid out yet count in the profit figures** (you asked, 2 January).

- **Main window:** Profit/loss, Avg profit and Per craft count a sale as soon as the Auctions tab shows it Sold, at the price it was
  up at, less the cut and what it cost to make. Sell-thru and My rate did so already; now all five agree. Before, Woolen Boots
  could read 75% sold with no profit and 0 per craft.
- **Stats window:** At profit, At loss, % profit, Avg profit, Per craft and its My rate count them too. Sold, Revenue, Cost and
  Profit still mean gold you have taken; the mail keeps its own column and its own Revenue and Profit line.
- **No double counting:** taking the mail turns the waiting sale into a paid one. A sale first seen in chat and then on the
  Auctions tab under another number of the same item was counted twice; now once.
- **The "buyer has been found" line in chat** is also read when it names the item by a link. Your log never showed one being
  picked up, so for now expect the figures to move when the Auctions tab is read (each time you open the auction house).

**What to watch for:** a tooltip on the row says how many of its sales are not paid out yet. A sale with no known price or cost
counts in Sell-thru, not in Profit/loss. Tested in the fake client, not in the game. Saved settings unchanged.

## 0.92.0

Build: b1493e4, https://github.com/usshadowop/crafting_buddy/archive/b1493e45e4f846d5bca83133f755a64dbdfe14c9.zip

**Takes the mats out of your bank when you open it** (you asked, 2 January), the way it buys from a vendor.

- **What it takes:** the materials your queued crafts still need and your bags lack, only as many as are missing. Your own bank
  first, then the account bank. Crafts on hold take nothing. A Spinning Wheel (or other station) a craft waits for comes too.
  Optional reagents come only while "Count optional reagents" is ticked.
- **Chat says what it took,** and what is still in the bank if your bags were full.
- **Switch:** "Take out mats when the bank opens", a new Bank section in the settings. On by default.
- **By hand:** `/cb bank` while the bank is open, for crafts you queue after opening it.
- The "Pick up from your bank" pop-up now adds that they are taken out for you.

**What to watch for:** it moves one stack at a time. If you close the bank before it is done, chat says what is left.
Tested in the fake client, not in the game. Saved settings: one new one, nothing else changed.

## 0.91.0

Build: 1ee126e, https://github.com/usshadowop/crafting_buddy/archive/1ee126e6e376804e85ebac9d0fd445485bd1d75c.zip

**Buy the crafted mats when they cost about the same** (you asked, 2 January).

- **Buy mats if within [10] % of Craft mats:** a tick box and a percentage on the main window, right of "All professions in one
  list". Off until you tick it. Type a number and press Enter. Ticked, a recipe whose Buy mats is at most that much over its
  cheapest way has its reagents bought (the bolts) instead of made (the cloth). The same two are in the settings, under Recipes
  and costs.
- **Per recipe, on the whole craft.** The white figure of Buy mats and Craft mats is the way it will go. Hover the row for the
  exact percentage.
- **Min saved,** a new column right of Craft mats: the minutes of crafting one craft saves when its reagents are bought. It uses
  your own timed crafts, or the game's cast time for one you never made. Green when the box makes it buy. Hover for the total of
  the number you queue.

**What to watch for:** cloth you already hold is still made into bolts first; only the rest is bought. Cost and Profit count the
dearer mats, so a recipe just over your Min profit can drop under it. The box does nothing (grey) while the Reagents button says
"buy them" or "craft them". Reagents and Station are narrower to make room for the column; the window is as wide as before.

Best hours follows the same rule. Tested in the fake client, not in the game. Saved settings: two new ones, nothing else changed.

## 0.90.0

Build: a0da91e, https://github.com/usshadowop/crafting_buddy/archive/a0da91e62e2cc84c8e11ed46ae034ce6263e06ff.zip

**Best hours: when to buy the reagents and when to sell** (you asked, 2 January).

- **Where:** the Best hours button at the top of the Price history window, or `/cb hours [recipe]`. The same button goes back.
- **The list on the left** has your recipes, the most profit first. The button over it switches between Sold (in the last 30
  days), Queued and All.
- **By hour:** the profit a craft, what it sells for, what the reagents cost and each reagent, for every hour of the day in your
  local time. Green is good for you. Click a reagent for its three weeks.
- **By weekday:** the profit a craft for each hour of Monday to Sunday.
- **Under the grid:** the three hours to buy in, the three hours to sell in, and the profit at those times against any hour.
- **Your own readings come first,** the AH data feed fills the other hours. The house is the one you last opened.

**What to watch for:** nine days of prices are not enough to trust a best hour. Tested on your data, the best hours of half the
days were no better than any other hour on the other half. The window says "Not proven yet" until a time has held on 80% of at
least 14 days. Weekdays have been seen once or twice each.

Costs, posting and buying do not use this. Tested in the fake client and on your saved prices, not in the game. Saved settings:
no change.

## 0.89.0

Build: 0f59737, https://github.com/usshadowop/crafting_buddy/archive/0f5973792177b292dd2d33c2d091628391d8ee62.zip

**The price history fills its grey hours from the AH data feed** (you asked, 1 January).

- **Your own readings come first.** An hour Crafting Buddy read itself shows that; an hour it did not read shows the feed's hourly
  price. The feed starts on 24 December; both auction houses are in it.
- **Hover a cell** to see which it is. A line under the grid counts the hours from each and says how new the feed is.
- **The cheapest and dearest hour** now count the feed's hours too, in the window and in the recipe and shopping tooltips.
- **The item list** shows the newer of the two prices, and lists the feed's items as well.
- **Not changed:** costs, bait checks and posting still go by your own readings only.

The feed's file is loaded at login and /reload, so its newest hour is as old as your last /reload. A new recipe's items join the
feed within 15 minutes after a /reload or logout. Needs AH Feed 0.5.0 on the PC; without it the window is as before.

Tested in the fake client, not in the game. Saved settings: no change.

## 0.88.0

Build: 821a841, https://github.com/usshadowop/crafting_buddy/archive/821a841ba08795075db94ffe5945922e0ca7332e.zip

**A Price history button with a list of items to click** (you asked, 1 January).

- **Price history**, a new button in the row at the bottom of the main window, opens the price history window you know from
  ctrl-click. `/cb heat` with nothing after it opens it too. A second click closes it.
- **The list on its left** has every item with recorded prices, with its lowest price as last read. Click one to see its three
  weeks; the wheel scrolls.
- **Search** narrows it by name. The button beside it switches between All, Crafted (what your recipes make) and Materials.
- The window is wider for the list. Ctrl-click on a recipe, a shopping line or a sale opens it on that item, as before.
- The history is still Crafting Buddy's own readings, so hours when you were not at the auction house stay grey.

Tested in the fake client, not in the game. Saved settings: no change.

## 0.87.0

Build: 8d53c1a, https://github.com/usshadowop/crafting_buddy/archive/8d53c1af659690c315b13a066eba37ed6ca908fa.zip

**Show and hide the columns of every list** (you asked, 1 January; the standard is S34).

- **How:** click the three small yellow bars left of a list's headings, or right-click any heading. A menu opens with a tick per
  column; "Show all columns" brings everything back.
- **Where:** the main window, Crafting, Shopping order, Selling, Stock targets, Sales and profit, Activity log, Vendor finder.
- A hidden column's room goes to the item name, so there is no gap. The name itself always shows.
- Hiding a column only hides it: sorting, prices, buying and posting work as before, and a hidden Liquidate box keeps its tick.
- `/cb columns` says what is hidden; `/cb columns reset` shows everything. Kept per account, over a /reload.

Nothing is hidden to start with. Tested in the fake client, not in the game. Saved settings: one new table (`columns`).

## 0.86.0

Build: a47949c, https://github.com/usshadowop/crafting_buddy/archive/a47949cb237c49300b81409d35b0790e5af413e9.zip

**The Count cancels tick box is gone** (you asked, 1 January), from the main window and the settings: Sell-thru and the profit
columns already leave cancellations out of the count.

- **My rate** counts cancellations as auctions that did not sell, as it did with the box ticked. Hover a recipe to see it both
  ways, as before.

Tested in the fake client, not in the game. Saved settings: the tick box's own is removed.

## 0.85.0

Build: 82772fe, https://github.com/usshadowop/crafting_buddy/archive/82772fe1bcf8d8ece8109ff6111dd12fb10ec819.zip

**Revenue and Profit by name, for what sold and for what waits in the mail** (you asked, 1 January).

- **Sales and profit (Stats button), two lines at the top.** The first: units sold, Revenue and Profit over the range you pick.
  The second, "In the mail": units sold whose gold you have not taken yet, with their Revenue and Profit.
- **The Crafting window has both in short** at its bottom: the last 30 days, and the mail.
- Revenue is what comes in after the auction house's cut. Profit is that less what the items cost and the deposits lost. The
  "After cut" column is now called Revenue.
- **Altered: the Profit total is fuller.** One sale of unknown cost used to leave the whole item out of it. Now only that unit
  is left out, or taken at what crafting the item cost on average, as 0.84.0 does for the averages.

What to watch for: Revenue also has the goods that were never crafted (Runecloth, say); their cost is not known here, so they
are in the Revenue and not in the Profit. The mail's figures are "about": they come from the prices you listed at. Tested in
the fake client and on a copy of your saved file, not in the game. Saved settings did not change.

## 0.84.0

Build: 0211d16, https://github.com/usshadowop/crafting_buddy/archive/0211d16ed64beab90996c67ca8c0da771f717987.zip

**Sold at a profit or at a loss, average profit, sell-through and net profit a craft** (you asked, 1 January), so an item that
sells well after many cancellations stands out from one that does not sell.

- **Main window, four new columns, last 30 days.** "Profit/loss": units sold at a profit, at a loss, and the share at a profit
  ("19/0 100%"). "Avg profit": what a unit sold left on average. "Sell-thru": units sold for each unit crafted,
  cancellations left out. "Per craft": net profit for each unit crafted. A click on a heading sorts by it; hover a recipe for
  the same in words.
- **Sales and profit (Stats button), the same figures** over the range you pick: At profit, At loss, % profit, Avg profit,
  Sell-thru, Per craft. The line at the top gives the totals.
- **How it is counted:** a sale is at a profit when what came in after the cut covers what the item cost. Avg profit also takes
  off the deposits lost on that item's cancelled and expired auctions, so many cancellations show there. Per
  craft spreads that same profit over every unit crafted, sold or not, so unsold stock pulls it down.
- **Filled in from the start of your record, 17 December:** the figures are worked out from the saved crafts, sales and returns, so
  they are there at once. Sales whose cost was missing are taken at what crafting the item had cost on average until then.
- **"-" for bolts and other parts** your recipes use up: most of them never go up for sale.
- **Altered: the main window** is 172 wider, and Recipe and Reagents are narrower; hover a recipe for all its reagents.

What to watch for: profit counts once the gold is taken from the mail (sell-through counts the sale at once). An item sold
before it was ever seen crafted is in neither count. Auto mode and the filters do not use the new figures. Tested in the fake client and on a copy of your saved file, not in the game.
Saved settings did not change.

## 0.83.0

Build: 18025dd, https://github.com/usshadowop/crafting_buddy/archive/18025dd359123cae8d3452063efb3f483ccb8ee4.zip

**"Craft all materials first", a tick box at the bottom left of the Crafting window** (you asked, 1 January).

- **Ticked:** every bolt and other material the whole queue needs is crafted first, in full batches, then the items.
- **Unticked (the default):** as before, only the bolts the next item needs, then that item.
- The items still go in the order of 0.77.0: none for sale first.
- Materials whose own cloth or reagents are not in your bags are passed over, and items that can be made go on meanwhile.
- The same option is in Settings > Crafting.

Tested in the fake client, not in the game. Saved settings: one new option, off.

## 0.82.0

Build: 15c19c5, https://github.com/usshadowop/crafting_buddy/archive/15c19c56ddcf354699ead313baee93a2cade1f12.zip

**Aggressive mode cancels while there is any profit left**, not only your minimum of 20% (you asked, 1 January).

- An auction that is not the lowest is cancelled as long as a copper under the lowest still brings more after the cut than the
  item cost (the Cost column, lost deposits included) and more than a vendor pays. At a loss it stays up; hover the row for why.
- The minimum profit settings still decide what gets crafted, as before.

What to watch for: with thin margins a deposit per cancel can eat the profit of a cheap item.
Tested in the fake client, not in the game. Saved settings did not change.

## 0.81.2

Build: 6dc29bc, https://github.com/usshadowop/crafting_buddy/archive/6dc29bc4aec53271b1fb64ba5a0dfec8b2cca943.zip

**"Crafted goods unsold" no longer counts goods that have sold** (you asked, 1 January: it said 30 with 9 of them sold). Until you
took the gold from the mail, a sold item still counted as unsold, in the number, the worth and the cost.

- The line in the Shopping window now leaves them out and says "(9 more sold, gold in the mail)" after it.
- It still counts everything else you crafted and hold: bags, bank, mail and up for sale.
- "Max stock value" is unchanged: it still counts sold goods until the gold is taken.

Tested in the fake client and against a copy of your saved file, not in the game. Saved settings did not change.

## 0.81.1

Build: 1ce1e58, https://github.com/usshadowop/crafting_buddy/archive/1ce1e58271c6c5d7162419e5e047dfa57e702790.zip

**Aggressive mode is a tick box at the top of the Selling window**, left of "Liquidate everything" (your screenshot, 1 January: the
button of 0.81.0 sat on top of "Sell in Item Sniper").

- **"yours lowest" also says "(1 to cancel)"** when another, dearer auction of yours of the same item is due to cancel; hover
  the row for its price and how many are ahead. Before, the row and the line at the bottom seemed to disagree.

Tested in the fake client, not in the game. Saved settings did not change.

## 0.81.0

Build: c640361, https://github.com/usshadowop/crafting_buddy/archive/c640361a0bad2b22b071b6a0f56ce87bdd8ca072.zip

**Aggressive mode: an "Aggressive: off / ON" button at the bottom of the Selling window** (you asked, 1 January), also a tick box
under Selling in the settings. Off to start with.

- **On:** an auction of yours is due to cancel as soon as somebody else lists the item for the same or less, as long as the
  lowest price still leaves your minimum profit over what it cost (Minimum profit % and gold, or Craft at anything above
  cost) and beats a vendor. It takes the place of "Cancel when more than N are ahead" while it is on, and auctions with
  under an hour left count too.
- **Left up:** when the lowest price is outside that window, or another auction of yours is the lowest. Hover the row for why.
- Likely baits are ignored. An item ticked for Liquidate has no minimum, so it is cancelled at any price.
- Each cancel still takes one press: the Cancel button or key, or the next-step key and the scroll wheel when Cancel is ticked
  under Automation.
- Item Sniper 1.197.0 follows the button too, when its auto cancel looks after the crafted auctions. Its two checks a few
  minutes apart still apply there.

What to watch for: every cancel loses that auction's deposit, and this mode cancels far more often.
Tested in the fake client, not in the game. Saved settings: one new one (`cancelAggressive`).

## 0.80.1

Build: 082a6cc, https://github.com/usshadowop/crafting_buddy/archive/082a6cc0c1a169e3565187f20589c03d83808cb6.zip

**Selling says "AH closed" instead of "checking..." when the auction house is closed** (1 January: the window stayed up at the
mailbox and read as stuck; nothing can be checked until the auction house is open).

- **The status column** says "AH closed" on those rows; hover one for the same in words. With the auction house open it says
  "checking..." or "waiting", as before.

Tested in the fake client, not in the game. Saved settings did not change.

## 0.80.0

Build: 7aa040b, https://github.com/usshadowop/crafting_buddy/archive/7aa040bca9624be833e3e2d95890ea71509755cd.zip

**The leftovers handed to Item Sniper include what is on the auction house** (you said yes, 1 January). Needs Item Sniper
1.196.0 for the "On AH" column; an older one shows the bags only, as before.

- `CraftingBuddy.Leftovers()` also lists the crafted and bought goods of this character that are up for sale or on their way
  back by mail, with how many. Nothing extra is asked of the auction house: it is the list Crafting Buddy reads anyway.

What to watch for: the count is as of the last time your auctions were read.
Tested in the fake client, not in the game. Saved settings did not change.

## 0.79.3

Build: 6a8364c, https://github.com/usshadowop/crafting_buddy/archive/6a8364c59bcb34fecbe05279a02fc36af18f9326.zip

**The "Pause buying" box is renamed "Pause new crafts (the queue is still bought)"**, in the Shopping window and the settings. What it
does has not changed: no restocking and no Auto mode crafts, while the materials of crafts already queued, and of recipes
you tick yourself, are still bought. The old name read as "buys nothing".

What to watch for: to stop the next-step key and the scroll wheel from buying, untick Buy under Automation in the settings; to stop
purchases at vendors, untick "Buy vendor mats when a vendor opens".
Tested in the fake client, not in the game. Saved settings did not change (the tick is kept).

## 0.79.2

Build: 4c08802, https://github.com/usshadowop/crafting_buddy/archive/4c08802d1a1dbe03520544ca491f484a91f144ba.zip

**The ledger no longer loses items while the auction house is not answering** (1 January: a Tuxedo Jacket, a Crimson Silk Robe
and a Cindercloth Robe were taken off the ledger although the game's Auctions tab still listed them).

- **The list of your auctions waits for a first answer.** After the auction house opens, nothing is counted from that list
  until the auction house has answered something. Before, a short list was believed.
- **Items taken off by mistake come back.** A crafted item that is up, or sold with its gold still in the mail, and has no
  cost in the ledger gets it back from the craft record at the next good read. This should restore those three.
- **The retry of 0.79.1 is taken out.** Ten tries in 3.5 minutes got no answer.
- **Fewer chat lines.** 0.79.1 wrote a new "taken no request for N s" line every second while you scrolled; now one line in
  5 seconds. The seconds are on the Selling window.

What to watch for: this does not cure the auction house not answering; the game's own window hangs as well.
Tested in the fake client, not in the game. Saved settings did not change.

## 0.79.1

Build: 26e5856, https://github.com/usshadowop/crafting_buddy/archive/26e585662743425c3681821702602ef53abf3199.zip

**Selling says what it is waiting for, instead of "checking..." for minutes** (1 January: five items sat on "checking...";
your log shows the auction house refused every request from about 21:20 to 21:29 UTC, through a close and reopen).

- **The reason on the window.** The line next to Post says how many prices are not read yet and why (the auction house takes
  no request, another addon and which one, the mouse over Blizzard's window, the shopping order). The rows say "waiting";
  hover one for the same in words.
- **A try of its own.** When the auction house has been shut for 20 seconds and no addon has sent anything in that time, one
  price request goes out anyway, every 20 seconds. Whether that sets it going again is not known yet. Never a buy or a post.
- **The log** (`/cb log`) gets a line with the last calls and who made them, when it is shut for 20 seconds.

What to watch for: why the auction house stopped answering is not known. This shows it and records it; it may not cure it.
Tested in the fake client, not in the game. Saved settings did not change.

## 0.79.0

Build: e26c98a, https://github.com/usshadowop/crafting_buddy/archive/e26c98a99008adf89382175c6999849a81de06c1.zip

**My rate: cancellations counted or not, and December's wrong counts put right** (your two asks, 1 January).

- **New tick box: Count cancels.** On the main window's filter row, and in Settings > "Crafting" as "Count
  cancellations in My rate". Ticked (as it was until now), an auction you cancel counts as one that did not sell. Unticked, My
  rate is sold against expired auctions only.
- **Both rates side by side.** Hover a recipe, or a line in Sales and profit: "0.25 counting cancellations, 0.50 without".
- **Put right once, at login:** 54 "expired" rows of 16 to 21 December, most of them cancellations counted a second time, are
  taken out; 32 rows from TradeSkillMaster's record go in (expired auctions and a few cancellations that were missed).
  Deposits lost and Profit in Sales and profit change with them. One line in the chat says so.
- **Altered: a cancellation known only from its mail** is now kept as a cancellation, not as expired.

What to watch for: unticked, an item that has only been cancelled has no rate ("-"), and Min rate set to My rate then leaves it
out. The posting cost in a craft's profit always counts cancellations: their deposits are lost either way. Tested in the fake
client and on a copy of your saved file, not in the game. Saved settings: one new one; the returned auctions are corrected.

## 0.78.0

Build: 1c0714c, https://github.com/usshadowop/crafting_buddy/archive/1c0714cd466573135c1294367a3a58cf73dad3dc.zip

**Selling shows what your auctions bring when there are none in your bags** (1 January: Cindercloth Robe, one up and none in
the bags, showed 0 revenue and 0 profit; you chose to show it and keep the totals as they are).

- **Altered: Revenue, Profit each and Profit, all on a row with 0 in bags.** In grey: the units you have up, at your own
  price, after the 5% cut, less their cost. A loss is in brackets. Hover the row for the same in words.
- **The Total and "If liquidated now" lines** still count only what is in your bags.
- **"-" instead of a figure** until the auction house has told the addon your price (after a /reload away from it), or when
  the cost is not known.

What to watch for: several auctions of one item at different prices are all counted at your lowest. A row with units in the
bags still shows only those. Tested in the fake client, not in the game. Saved settings did not change.

## 0.77.0

Build: ca66a14, https://github.com/usshadowop/crafting_buddy/archive/ca66a14eee8a8ae27344d09011456f23a00809fb.zip

**Items you have none of for sale are crafted first** (your ask, 1 January: one Crimson Silk Robe was up and the lowest, and
the next craft was another one while Cindercloth Robe, Ghostweave Vest and Soul Pouch had none up).

- **Altered: the order of the crafts.** First an item with none for sale and none in your bags or mail. Then one of yours that
  was undercut. Then more of what is already up as the lowest. Within each, the item finished soonest goes first.
- **Its bolts come first too.** Only as many as one of that item needs, then the item, then the next item's bolts.
- **Gear is made one at a time while another item waits,** so it is one more press per item. Stackables are made as before.
- **An item whose materials are not in your bags (mail, bank) is passed over** until they are; other crafts go on meanwhile.
- **Each line says where it stands:** "none for sale", "undercut" or "has one" (up, or waiting to be posted).
- **The Craft button and the bell** now also work when the next step is to open another profession.
- **To switch it off:** Settings > Crafting > Items not on the auction house first.

What to watch for: a click on a line still makes all of that line. What is up is known from the last visit to the auction
house. Items in the bank do not count as on their way to the market. Tested in the fake client, not in the game. Saved
settings: one new option, on.

## 0.76.0

Build: 6413ee5, https://github.com/usshadowop/crafting_buddy/archive/6413ee567d474f9530f099a8131065fc555586ba.zip

**The Vendor finder lists the vendors of the city you are in** ("still showing undercity vendors even though I'm in
orgrimmar", 31 December). It put the vendor who sells the most of your list first, wherever that vendor was. You had opened
Daniel Bartlett in the Undercity, so all he sells was known, while little was known of Orgrimmar's vendors.

- **Your city first.** When anyone here sells an item, only vendors here are listed for it. When nobody here is known to,
  the others are listed with their city's name. Fewest stops still decides within the city.
- **It follows you.** Change zones with the box open and the list, the Ping button and the pin change too.
- **94 vendors known before a visit, up from 24,** in all six capitals: who sells thread, dyes, vials, flux, coal, spices,
  wood, rods, stocks and enchanting seeds (Stranglethorn Seed: Horthus, Hagrus and Magenius in Orgrimmar).
- **The other faction's capitals are left out.**

What to watch for: 70 of the new vendors say "here, spot not known": no pin until you open that vendor once. Ping works when
you are near. The vendor list comes from Wowhead's WoW Forever pages. Tested in the fake client, not in the game. Saved
settings unchanged.

## 0.75.0

Build: 1ae89bc, https://github.com/usshadowop/crafting_buddy/archive/1ae89bc392035d6b67d863aac3b46f053e2a45e1.zip

**A recipe you tick yourself is made, whatever it earns** (your choice, 30 December: "my tick wins"). Lesser Wizard Oil,
ticked by hand, was held because it earned 11% and Minimum profit is 20%.

- **Altered: the hold.** A recipe ticked by hand is never held for its profit. Shopping lists its materials and Craft makes it.
- **A warning instead:** its line in the Crafting window has an orange "!" and "(under minimum)"; the tooltip gives the figures.
- **Still held under the minimum:** what Auto mode, a stock target or Market profitable queued.
- **A stock target does not add to it:** if a target had raised the number you ticked and the item stops paying, the
  number goes back to yours.

What to watch for: recipes you ticked before this build count as ticked by hand, so any that were held are now bought for
and made. Untick what you do not want. Tested in the fake client, not in the game. Saved settings unchanged.

## 0.74.0

Build: 4b48106, https://github.com/usshadowop/crafting_buddy/archive/4b481064b7b276788ddf584e2e679efa717f90db.zip

**Show all: a tick box that lists every recipe, the losing ones too** ("a tickbox that shows all recipes ... even those
that are negative profit", 30 December). It is on the main window, at the right end of the filter row.

- **Ticked,** the filters (Min rate, Min profit, Max cost, Station, Can make now, Skill-ups only, I hold the output) are
  set aside. Your numbers stay in their boxes and count again when you untick it. The tick is remembered.
- **The search and Show hidden still work.** Items that bind when picked up stay out: they cannot be sold.
- **Auto mode is not affected:** it goes by the filters, so it never queues a recipe only Show all lists.

What to watch for: a losing recipe you tick is still held in the Crafting window ("under your minimum") while the setting
that holds crafts that do not pay is on. Tested in the fake client, not in the game. Saved settings: one new, unticked.

## 0.73.4

Build: ef8bcfc, https://github.com/usshadowop/crafting_buddy/archive/ef8bcfce880a91d50b0ecc3bc9602af113d1dfa9.zip

**A post the auction house refuses says so, and no longer blocks the rest** ("doesn't appear to actually post anything",
30 December). Your log showed the auction house refusing every piece of armour the moment it was posted. The window said
"yours lowest" for a moment, then "due", and tried again without a word.

- **The row says why:** "damaged: repair it", "soulbound" or "AH does not take it", asked of the game before posting. The
  top of the window says when something needs a repair.
- **A refused post gives the game's reason** in chat, in the log and in the row's tooltip, and the next item gets its
  turn. The refused one is tried again after a minute.
- **"yours lowest" is taken back** when the post did not go up.
- "Waiting: a purchase is on its way" now reads "a purchase or a post is on its way".

What to watch for: damage is the likely reason for the refusals, not yet seen. If a row says something else, tell me
what. Tested in the fake client, not in the game. Saved settings unchanged.

## 0.73.3

Build: 850b056, https://github.com/usshadowop/crafting_buddy/archive/850b056e82e4638f1aef40d74acd0eef54c40490.zip

**The Selling window lists crafted items only** ("only crafted items should show up in this menu", 30 December). Since
0.55.0 it gave a row to every auction of yours, so loot and materials you had put up yourself (Big Bear Meat, Silk
Cloth, Jade, Liferoot) stood between the crafts.

- **A row needs a recipe.** What is up on the auction house, or cancelled and waiting in the mail, gets a row only when
  a recipe of one of your characters makes it. The totals count only those rows.
- **Add item still works:** what you add by hand keeps its row.
- **Liquidate everything** still lists the leftover materials in your bags while it is ticked. Once they are up on the
  auction house they no longer have a row.

What to watch for: a craft of a character whose profession window was never opened with Crafting Buddy on is not known
as crafted. Posting and cancelling work as before. Tested in the fake client, not in the game. Saved settings unchanged.

## 0.73.2

Build: 009e1b1, https://github.com/usshadowop/crafting_buddy/archive/009e1b1ca1f9aa4467c55d2901acbfda6f82bfdf.zip

**No more Lua error when you scroll an item's listings at the auction house** ("when scrolling on this listing this
happened", Robes of Arcana, 29 December). The game's list had lost its listings but kept its blank rows, and the game's own
tooltip code errors on a blank row (`Blizzard_AuctionHouseUtil.lua:53`, `rowData`).

- **Blank rows are skipped** on the Buy tab's item page and in the Auctions tab. This also holds while Crafting Buddy is
  paused or idle.
- **The activity log says what came before it** (Log button, or `/cb log`, the auction house lines): the last six auction
  house requests, who sent each and how long before.

What to watch for: this stops the error, not the blank list itself. If a list goes blank, press the refresh arrow at its
top right. What empties it is not known yet; the log line is there to find out. Tested in the fake client, not in the
game. Saved settings unchanged.

## 0.73.1

Build: ae28db6, https://github.com/usshadowop/crafting_buddy/archive/ae28db64446ff7b96102873cbe052beea02d3e10.zip

**No error when 0.73.0 is loaded with a /reload instead of a restart.** The old sales are then put right at the first
full start of the game. Tested in the fake client only. Saved settings unchanged.

## 0.73.0

Build: 39c4ec1, https://github.com/usshadowop/crafting_buddy/archive/39c4ec1ecbe3e903371d58869772218fda4e84b7.zip

**Each sale is counted once** ("fix any ah add on counts that you find are in err").

- **A sale's mail is matched by its price.** A mail could be taken for another sale of the same item that had been booked
  from the Auctions tab days before, so it was not counted when you took it (three crafted sales on 24 December). A mail
  for several stacks took one of them off the "In mail" list, and the rest were booked as sales again two days later
  (128 Silk Cloth).
- **The sales from 17 to 24 December are put right, once, at login.** 41 that were in the record twice are taken out
  (212 units, 33g32s) and 52 crafted sales that were missing are put in (55g74s, at what those items cost on average to
  make). Every crafted item now has as many sales as TradeSkillMaster lists. The Sales window's profit for the whole
  record goes from 115g93s to 111g85s.
- "In mail" no longer lists sales whose mail you took by 24 December.

What to watch for: a line in chat at the first login says what was put right. Tested in the fake client and against a copy
of your saved file, not in the game. Saved settings: the sales list is corrected in place; `sales.repairs` is new. The new
file `SalesRepair.lua` needs a full restart of the game, not only a /reload.

## 0.72.0

**Item Sniper's auto cancel can look after your crafted auctions (your ask of 2026-12-24).** Needs Item Sniper 1.191.0.

- **While Item Sniper's auto cancel is live, Crafting Buddy cancels nothing itself**, so the two never cancel the same
  auction: the Cancel button, key and next step stand down, and the Selling window says who does it. With Item Sniper's
  auto cancel off, in Debug, paused or idle (AH mode Crafting), or its Crafted box unticked, everything here works as
  before.
- **Your rules go with it:** Item Sniper uses "Cancel when more than N are ahead", the X on the Selling rows, the cost of
  each item, the bait check, and the rule that goods go up under cost only while crafting them pays.

Not tested in game (the fake client only, with both real addons loaded together). Saved settings: nothing new.

Build: https://github.com/usshadowop/crafting_buddy/archive/4ea12a341b3cb30b05b3d1aa9fddbfb9e8529a85.zip

## 0.71.0

**Choose Item Sniper or Crafting Buddy at the auction house, and keep the records either way (your ask of 2026-12-24).**
The switch needs Item Sniper 1.188.0 beside it.

- **New: the AH mode switch.** Three small buttons on the top edge of the main window, the Shopping window and Item
  Sniper's window: Sniper, Crafting, Both. The addon you pick works at the auction house; the other one is idle there:
  it sends nothing, its windows close, its keys and scroll do nothing. Away from the auction house both work. Also
  `/cb mode sniper | crafting | both`, and a left click on the grey minimap icon of the idle addon, or a bare `/cb`,
  switches to it. It starts on Both, which is how it was before.
- **Changed: Pause no longer stops the records.** Before, a paused Crafting Buddy recorded nothing. Now, paused or idle,
  it still counts purchases already confirmed, sales and returns from the mail, posts and cancels (whoever makes them),
  crafts, reagents bought from a vendor, the bank, and your auctions whenever they are read; the ledger correction runs
  too. It does so without chat lines; the log has them. Pause still stops reading prices, buying, crafting, posting,
  keys and windows.
- **Changed: "Sell in Item Sniper" while Item Sniper is idle** switches the auction house to Item Sniper.
- **Fixed: the scroll wheel stayed taken while paused** when a profession window was open.

Watch for: whether the three buttons cover anything you need above a window. Not tested in game (the fake client only,
with both real addons loaded together). Saved settings: nothing new (the choice is saved by Item Sniper).

Build: https://github.com/usshadowop/crafting_buddy/archive/9832db15b5f7d33aa2268236a8730a8a41bc438a.zip

## 0.70.0

**An X on every row of the Selling window (your ask of 2026-12-24).**

- **Remove an item**: the red X at the left of a row takes that item off the Selling window. It is not posted (by the
  Post button, the key or the wheel, or by "Liquidate everything"), and auctions of it already up are not cancelled.
  It stays off, on every character, until you put it back.
- **Put it back**: the new "Removed (n)" button at the bottom of the window lists what you removed, below the others,
  each with a green + that puts it back. A second click on the button hides them. Adding the item with "Add item" puts
  it back too.

Watch for: removing an item only stops the selling. Crafting and stock targets go on as before, and the units you hold
still count as stock. "Sell in Item Sniper" still lists it.

Not tested in game (the fake client only). Saved settings: a new table, `sellRemoved`; nothing else changed.

Build: https://github.com/usshadowop/crafting_buddy/archive/2cf5f9e7ddf1f700b5c060ece231ccc47a755e6b.zip

## 0.69.0

**Close all windows, and buttons that close what they opened (your two asks of 2026-12-23; shared standards S29 and S30).**

- **Close all**: a gold X on the main window's title bar, left of the gold Minimize all button. One click closes every
  open Crafting Buddy window, the main one too, exactly as Escape does, so the addon then sleeps. Also `/cb windows
  close`. The Vendor finder cannot close in combat: click again after the fight.
- **Altered: a second click closes.** Export (activity log), Export (sales) and Open Crafting Buddy (on the Options >
  AddOns page) now close the window they opened; before, the second click opened it again. Every other button that
  opens a window already closed it.

Not tested in game (the fake client only; a new test clicks every button twice). Saved settings unchanged.

Build: https://github.com/usshadowop/crafting_buddy/archive/2ede6e86b42e45268b4befc832b634bed5b10931.zip

## 0.68.0

Crafting Buddy's half of selling leftovers from Item Sniper (Item Sniper 1.183.0 has the other half). A new file, so
it needs a full game restart, not a /reload.

- **New: Item Sniper's "Crafting Buddy leftovers" window gets the whole list from here**: crafted goods, items added by
  hand and, new, the leftover materials (cloth, bolts) bought at the auction house or made for the queue. Each comes
  with its cost, expected deposits, usual price, your "Nothing listed" price, and the hold, Liquidate and
  days-under-cost marks. Vendor goods (thread, dye), what binds when picked up, and units the ledger does not know
  (farmed, mailed in) are left out.
- **What the queue still needs is kept**: the reagents of every craft still to make, and of the parts to make first for
  them. A recipe held because it no longer pays keeps nothing, as in the rest of the addon.
- **New: "Sell in Item Sniper"** button at the bottom of the Crafting window and of the Selling window, and
  `/cb leftovers`. It opens Item Sniper's leftovers window; a second click closes that window. Nothing is posted by the
  click. Without Item Sniper 1.183.0 or newer the buttons are not there.

Watch for: with the Selling window on here and the same item taken in Item Sniper, either addon may post or cancel it.
"Liquidate everything" is unchanged. Not tested in game; checked with the automated tests and against Jon's saved
recipes and ledger. Saved settings unchanged.

Build: f6bc73a, https://github.com/usshadowop/crafting_buddy/archive/f6bc73a881ce567ccb9967c9e6ad9ac600c35141.zip

## 0.67.0

The ledger correction (0.54.0) failed both ways, from Jon's saved file of 2026-12-23. Three repairs, all from
Crafting Buddy's own records; no item or price is written in the code.

- **Changed: crafted goods are taken off the ledger only when two reads of your auctions, at least a minute apart,
  both show them missing** (bags + bank + mail + auctions + sold-and-waiting), with no post, cancel, craft, sale or
  return of the item in between. The list the game hands over right after the auction house opens, or a second
  after a post, can be short: on 2026-12-21 one such read "took off" 5 Heavy Woolen Cloaks and 3 Dreamweave Vests
  that were up for sale, and on 2026-12-23 the Black Mageweave Shoulders and Blue Linen Robes just posted. Those
  removals are the Selling rows that went missing. The log line now says "on two reads".
- **New: lots put back from the craft record.** A crafted good in your bags or bank with no lot in the ledger gets
  its lot back from the craft record (the Sales window's Made count), newest crafts first, at what they cost; only
  units this character crafted, so farmed or bought items get nothing. Runs at login and at each correction. On
  Jon's file this restores Black Mageweave Shoulders (2 at 96s30c), Heavy Woolen Cloak (3), Blue Linen Robe (2),
  Dreamweave Vest (2 more) and Dark Silk Shirt (1) on the first /reload. The log says what came back.
- **New: a sale seen on the Auctions tab whose mail never came is booked after two days**, at the price the tab
  showed, with the house cut and the ledger's cost, and its lot comes off. Such entries used to sit "in the mail"
  for 31 days and counted as held, so goods long sold kept their lots: 16 Red Mageweave Bags, 8 Linen Reagent Bags.
  Jon's file has 51 such entries (54 units) that will be booked at once; the Sales window's Sold figures rise by
  that much. If the mail does come later, it is not counted a second time.

Watch for: a "taken off" line now comes only on the second read a minute on, so a short auction house visit may
leave a gone item in the ledger until the next visit. Not tested in game. Saved settings unchanged; the saved
data gains `booked` marks on sales and waiting entries, readable by older builds.

Build: 85887d1, https://github.com/usshadowop/crafting_buddy/archive/85887d1e6cf43272efa31f75048490e78e5ed035.zip

## 0.66.1

- Fixed: in the Window layouts window, Save now saves under the name typed in the box even when Enter was not
  pressed. Before, clicking Save took the focus from the box, the box fell back to the layout in use, and Save
  overwrote that layout (Standard) instead of making the new one (None). The box still offers the layout in use when
  the window opens, and after a layout is loaded; a new name typed there stays until it is saved or the window closes.
  Saved settings unchanged. Not tested in game.

Build: 387c832, https://github.com/usshadowop/crafting_buddy/archive/387c83227c5d1af31b9aa075d927fd5e0a16adcc.zip

## 0.66.0

- Changed: with Auto mode on and Pause buying ticked, a recipe you tick by hand is now queued up to Auto keeps less
  what you hold (bags, bank, mail, your auctions), as Auto mode would. Before, Pause buying stopped Auto mode from
  counting, so the tick fell back to Crafts of each (1): that is why 1 Dreamweave Gloves was queued instead of 3.
  Pause buying still queues nothing by itself and still buys nothing; a restock already under way is not raised.
- Not tried in game yet. Saved settings unchanged.
Build: 1f3d80f, https://github.com/usshadowop/crafting_buddy/archive/1f3d80f963fc0f191bf3e8cc49f6e8290f03a9bf.zip

## 0.65.1

- Fixed the Lua error "integer overflow attempting to store 9.22e+18" while reading prices. The game sometimes sends
  an impossibly large number as an item's lowest price; it is now ignored, and the last good price stays. The error
  also stopped the read partway, so other prices could stay old; that is fixed with it.
- An impossible price already saved is removed at login. Not tried in game yet. Saved settings unchanged.
Build: e75137c, https://github.com/usshadowop/crafting_buddy/archive/e75137c5c879520dbb0a687ea49fd11287600bfd.zip

## 0.65.0

- A price that drops far under the usual one is no longer called a bait just for that. Crafting Buddy now reads that
  item's listings and counts other sellers' units: one or two pieces of gear, or up to 100 of something that stacks,
  is a bait; more is the new floor, and your goods are posted a copper under it. For something that stacks but has a
  small market, a fifth of what is listed is enough. Listings within 20% of the usual price are never called a bait.
- Changed: with a real bait, your goods now go up under the next real listing, not under the usual price. When only
  one or two pieces are listed in all, nothing can be told, and the usual price is used as before.
- Changed: crafting profit goes by the same floor, so crafts that no longer pay at the new price are held, and goods
  under cost wait ("waiting for the market") when crafting them no longer pays.
- Changed: likely baits no longer count as ahead of your auctions, so Cancel does not take yours down for them.
- New: goods that have been under what they cost you for 2 days are marked red in the Selling window ("under cost
  2d"), with a count at the top, for you to check and tick Liquidate. Nothing is sold at a loss by the mark. The days
  start counting with this version. Setting: "Flag goods under cost after (days)" under Selling; 0 turns it off.
- Watch for: a suspect item says "checking..." a little longer, as its listings are one more request to the auction
  house. If they cannot be read after two tries, the usual price is used for five minutes.
- Not tried in game yet. Saved settings unchanged (the floors and the days are saved beside them).
Build: 94c88b0, https://github.com/usshadowop/crafting_buddy/archive/94c88b04547f084fdf236886300f1735665b16bb.zip

## 0.64.0

- The minimap button wears a red X over its icon while Crafting Buddy is paused, and loses it when you untick Pause.
  It is still there after a /reload if the addon is still paused. Clicks and the tooltip work as before.
- Not tried in game yet. Saved settings unchanged.
Build: 0558b28, https://github.com/usshadowop/crafting_buddy/archive/0558b2847dac50b19b7829d13a47150d9d391eb0.zip

## 0.63.0

- Clicking a line in the Crafting window now always opens that recipe's profession window, on that recipe where the
  game allows it. If the line can be made, all of it is crafted as before; if not (held because it does not pay, or
  reagents missing), chat says why, with how many of the missing reagent are in your bank.
- Not tried in game yet (opening on the recipe itself uses the game's OpenRecipe call, not yet seen working on
  Forever; without it the profession window opens). Saved settings unchanged.
Build: 5227184, https://github.com/usshadowop/crafting_buddy/archive/522718421ce8a67d07acb876495600796c76240a.zip

## 0.62.1

- To find the "rowData" Lua error: every auction house call made while your mouse is on Blizzard's auction house
  window now goes in the activity log with who made it (Crafting Buddy, another addon by name, or the game). Nothing
  else changed.
- Saved settings unchanged.
Build: 8ea78d6, https://github.com/usshadowop/crafting_buddy/archive/8ea78d64f103c30ca65a7f59a34b58307b844d97.zip

## 0.62.0

- Min rate can check your own sale rate: the "Min rate" label on the main window is now a button, **TSM rate** or
  **My rate**; click it to switch. TSM rate is TradeSkillMaster's region sale rate (as before), My rate is the My
  rate column (your own sales against your posts). A recipe with no rate of the chosen kind is left out while Min
  rate is set.
- Not tried in game yet. Saved settings: one new setting (which rate), TSM rate to start with.
Build: 255376a, https://github.com/usshadowop/crafting_buddy/archive/255376a27a63723b151b7714315cf0fc4acdd7f1.zip

## 0.61.0

- Cancel counts your own auctions too (Jon: "include my own in the undercut"): an auction of yours is cancelled
  when more than 2 units are ahead of it, counting other sellers' at or under its price **and your own priced under
  it**. Your own at the same price do not count, so two of yours at one price do not cancel each other.
- Fixed a Lua error from the game's auction house window (Blizzard_AuctionHouseUtil.lua:53, "rowData" nil) when you
  scrolled with the mouse over its list: a press of Crafting Buddy's (the wheel) sent a search that emptied that list
  under the mouse. Now nothing is sent to the auction house while the mouse is over Blizzard's window; move it off
  (onto Crafting Buddy's windows or the game world) to go on, and chat says so.
- Not tried in game yet. Saved settings unchanged.
Build: eddce67, https://github.com/usshadowop/crafting_buddy/archive/eddce676823e382c024a81e171cbb09eec3ad6f3.zip

## 0.60.0

- New "Pick up from your bank" pop-up: when the queue needs reagents your bags lack and your bank has them, or a
  station's crafts wait and an item named like the station (a Spinning Wheel) is in your bank, a pop-up lists what
  to take out (how many, and how many the bank holds). It goes away once they are in your bags, and does not show
  while you are at the bank. The Crafting window's "needs N more ..." line also says "(N in your bank)".
- The bank is known from the last time you opened it.
- Not tried in game yet. Saved settings unchanged.
Build: e9eadad, https://github.com/usshadowop/crafting_buddy/archive/e9eadad8d0fee9020cf0506c396a39e37b73581e.zip

## 0.59.0

- Posting no longer undercuts bait listings. When the lowest listing is more than 20% under the item's usual
  lowest (the middle of 3 days of hourly lowest), Selling posts a copper under the usual price instead, and the row
  says "(bait ignored)"; hovering it shows the bait's price. Example: Heavy Woolen Gloves went up at 15s82c under a
  bait; now they would go up at about 69s.
- With a bait below, one of yours at or under the usual price counts as "yours lowest", so no more go up.
- Liquidating an item still sells under whatever is lowest, bait or not.
- Not tried in game yet. Saved settings unchanged.
Build: a57f635, https://github.com/usshadowop/crafting_buddy/archive/a57f6356a9b5e392fee96d244ab99dc25f3f4005.zip

## 0.58.1

- Fixed: at the auction house the wheel only collected mail and never posted. The mailbox next to the auctioneer
  stays open to the game after you turn to the auctioneer, and since 0.56.0 an open mailbox made every press
  collect mail. Now the auction house always comes first; mail is collected only away from it, and once no
  auction house mail is left a press goes on to the other steps.
- A press while the last mail is still coming now says so instead of doing nothing.
- Not tried in game yet. Saved settings unchanged.
Build: 79c0ad9, https://github.com/usshadowop/crafting_buddy/archive/79c0ad9a3b9ad91379debb4a15d2a57d7211c5e4.zip

## 0.58.0

- Recipes should stop blinking in and out of the main window's list (the Mageweave ones near your 30s Min profit):
  - **Steadier prices.** Costs and profit now use the middle of the last few price readings (up to 5 in the last
    10 minutes, Crafting Buddy's and Item Sniper's), not only the newest one.
  - **Bait listings ignored for profit,** as Item Sniper's auto post does: a lowest listing more than 20% under
    the item's usual lowest (the middle of 3 days of hourly lowest) is taken for a bait, and the usual price is used
    instead. Hovering shows "the usual price (the lowest listing looks like a bait)".
  - **A buffer on Min profit.** A recipe on the list stays on it until its profit falls more than 15% (at least
    5s) under Min profit; to come back on, it has to reach Min profit again. With 30s that is 25s50c.
- Buying is unchanged: the shopping order still buys the cheapest listings, baits included, when the queue needs
  the mats, and the "Lowest" word in Buy at most is still the lowest listing now.
- Not tried in game yet. Saved settings unchanged.
Build: e085ddb, https://github.com/usshadowop/crafting_buddy/archive/e085ddb66c57870a50b129e2d901090dc6984785.zip

## 0.57.0

- Auto mode waits 30 seconds before buying the mats for a recipe that has just come onto the profit list. If the
  craft still pays after 30 seconds (on the list the whole time), it is queued as before; if it drops off, nothing
  is bought. This keeps a seller who cancels and relists from tricking it. The Stock window shows such a line as
  "new: waiting 30s".
- Recipes already queued, stock targets you set by hand, and the Market profitable button are not delayed.
- Not tried in game yet. Saved settings unchanged.
Build: d15c1f1, https://github.com/usshadowop/crafting_buddy/archive/d15c1f12d297676251eee1d4e8df7f644e2a7380.zip

## 0.56.0

- At the mailbox, the scroll wheel (and the next-step key) now collects your auction house mail, one mail per
  press, so you don't have to close Crafting Buddy's windows to reach the mailbox: a sale's gold, an expired or
  cancelled auction, something you won. Mail from players and mail with a charge (COD) is left alone. When nothing
  is left, chat says so. `/cb collect` does the same.
- While the mailbox is open the wheel only collects mail; buying, crafting and posting go back to it when you
  close the mailbox.
- Not tried in game yet. Saved settings unchanged.
Build: f77eafc, https://github.com/usshadowop/crafting_buddy/archive/f77eafce20b7ac24b71c88bddca2f151f6f954eb.zip

## 0.55.0

- The Selling window now shows everything active, as you asked:
  - Items of yours that are up on the auction house with none in your bags get a row (In bags 0): "yours lowest",
    "tied: cancel", "up, undercut" (someone lists it for less), or "up" (no fresh price yet). Nothing is posted from
    these rows.
  - Auctions you or Auto cancel took down whose mail you have not taken yet show as **cancelled (N in mail)**, so you
    know to visit the mailbox. If you have some of that item in your bags too, its row says "+N cancelled, in mail".
    The mark goes away when you take the mail.
- Not tried in game yet. Saved settings unchanged.
Build: 194180a, https://github.com/usshadowop/crafting_buddy/archive/194180a2bc567cbf7d1db8146da4114b69bc8553.zip

## 0.54.0

Fixes from the review of your log and TSM's records (your go-ahead on 21 Dec):

- **Every sale is caught.** Crafting Buddy used to count a sale only when it saw the game's "take gold" call and the
  gold arriving right after. Mail opened by another add-on, or several mails taken quickly, slipped past: TSM shows
  about 388g of your crafted goods sold since the 17th, and Crafting Buddy had only 75.7g. Now it watches the inbox
  itself: whenever an "Auction successful" mail with gold leaves the inbox, that is a sale, whoever took it.
  Sales that happened before this build are not added back (only TSM has them).
- **Stock set right.** Crafted goods the ledger still listed but you no longer have (16 Red Mageweave Bags and 7
  Tuxedo Jackets that sold unseen) are taken off it after each read of your auctions: bags, bank (as last opened),
  mail and the auction house are counted. Each correction goes into the log as a note. Nothing is done until you have
  opened the bank once. The "crafted goods unsold" worth, and the Max stock value limit, then go by real stock.
- **Sale prices.** Some commodity sales were saved with the unit count as their price (81 Runecloth "sold for 81
  copper"). The price now comes from the gold in the mail when that happens, and old sales saved that way are
  corrected from their cut when you log in.
- **Returns counted once.** A cancelled auction's mail could be counted again when taken (Black Mageweave Boots
  showed 7 returns for 6 posts), which made deposit losses look bigger. Each returned mail is now counted once.
  Returns already doubled in the past stay as they are.
- **Log spam.** The same chat line within 5 seconds (the wheel saying "the auction house is busy" or "a purchase is
  still on its way" many times a second) is now said once, in chat and in the log.
- The "game blocked SetRaidTarget / TogglePVP" lines in the log were all from 17 to 20 Dec, before 0.49.1, which
  removed the cause (Crafting Buddy touched the game's slash command list at load). None since; nothing changed here.
- Not tried in game yet. Saved data: old sales' prices are corrected, and the ledger trims crafted goods you no
  longer hold.
Build: d7c611d, https://github.com/usshadowop/crafting_buddy/archive/d7c611d2d3d804fbb3d65f376e0fd211cfecaab2.zip

## 0.53.2

- Fix: the scroll wheel at the auction house did nothing, and chat repeated "Bolt of Runecloth is not in the bags".
  The bolts were in your **reagent bag**. The game counts that as your bags, but the auction house will not post from
  it, so Selling kept offering a post it could never make, and the wheel never got past it to crafting and buying.
- Now Selling only offers what is in your normal bags (0 to 4). Crafted goods sitting in the reagent bag get one chat
  line saying to move them to a normal bag if you want them posted. A post that cannot be made also no longer holds
  up the wheel: it goes on to crafting and buying. The "not in the bags" line is said once a minute at most.
- Not tried in game yet. Saved settings unchanged.
Build: a21f3c9, https://github.com/usshadowop/crafting_buddy/archive/a21f3c97c27bdd416df325d7bc31b554b06fc740.zip

## 0.53.1

- Fix: the red "the game silently blocked this addon's call of UNKNOWN()" line in the log and chat. It came the
  moment the next-step key (or the wheel) opened another profession's window for the next craft (Enchanting for the
  Enchanted Mageweave Pouch, after Tailoring). Opening the game's profession window from an add-on runs the game's
  own window code from our call, and the game quietly refuses one protected thing inside it. Nothing breaks: the
  window opens and the craft is made, as your log shows. Within five seconds of such an open it is now a grey note
  in the log ("opening Enchanting: ... harmless") instead of a red error. At any other time it is still reported.
- That this is the cause is a guess from the timing; it has not been traced in game.
- Saved settings unchanged.
Build: 41f9413, https://github.com/usshadowop/crafting_buddy/archive/41f941372a2e32ea5f6b2bcb50a58ac6461cecb3.zip

## 0.53.0

- Changed (your call): a listing far **under** TSM's region sale average no longer stops a buy with the "check this
  price" pop-up, and its row has no yellow "!". It is bought like any other when the queue needs it. A listing more
  than 30% **over** the average still asks first.
- Not tried in game yet. Saved settings unchanged.
Build: f5f70ce, https://github.com/usshadowop/crafting_buddy/archive/f5f70ce784c246f91876bbd498161b44f2efd309.zip

## 0.52.1

- Fix: the settings window (the cog) had no X to close it. Its scrolling list of options was drawn over the X. The
  X, the cog and the "-" button of every Crafting Buddy window are now kept above everything else in the window.
- Not tried in game yet. Saved settings unchanged.
Build: ce14dd9, https://github.com/usshadowop/crafting_buddy/archive/ce14dd98a0ac32d4e34128d197416724ecc88a89.zip

## 0.52.0

- New: an **Auto mode** tick box at the bottom left of the main window, next to Auto keeps. It is the same switch
  as the setting in the cog's Stock section; ticking either one ticks both.
- The Stock window now says why Auto mode is waiting when Pause buying (Shopping window) is ticked: nothing new is
  queued then, even for recipes that pay.
- Not tried in game yet. Saved settings unchanged.
Build: 352a141, https://github.com/usshadowop/crafting_buddy/archive/352a1412b468c2256a9bc667d24dd54e48e96359.zip

## 0.51.1

- Fix: the 0.51.0 build had an empty CraftingBuddy.toc, so the game would not load the add-on. This build is 0.51.0
  with the .toc restored; nothing else changed. Use this one.
- Saved settings unchanged.
Build: 5bc6bab, https://github.com/usshadowop/crafting_buddy/archive/5bc6babb2d963e65a1b4fb06aad8969808e3fdc7.zip

## 0.51.0

- New: click a line in the Crafting window to craft all of it that your bags allow (for example, every Bolt of
  Runecloth at once). If that line's profession window is closed, the click opens it and the craft starts as soon as
  the window has loaded. If nothing starts within a couple of seconds, chat asks you to click the line again (the
  game may only let an add-on craft straight from a click; that is not known yet on Forever). The line's tooltip
  says "Click: craft all of it".
- Fix: the two lines at the top of the Crafting window (the batch's time left and the total crafting time) were cut
  off. The Market profitable button moved to the bottom right, so those lines get the whole width, and the second
  line wraps onto two rows if it needs to. The "no key bound" hint is shorter.
- Not tried in game yet. Saved settings unchanged.
Build: 18969d3 (broken: its .toc is empty, use 0.51.1), https://github.com/usshadowop/crafting_buddy/archive/18969d3430f4a290e825ef0083537f65c1739b80.zip

## 0.50.0

- New: a **Market profitable** button at the top right of the Crafting window (and `/cb market`). It looks at every
  recipe your bags can make right now, keeps the ones that pay at today's prices (the item after the auction house
  cut against its materials at today's price, by the same test as "Hold crafts that no longer pay", so your Selling
  minimum or "Craft at anything above cost" applies), and queues as many crafts as the bags allow. Chat says what it
  queued and about how much profit. Example: 103 Runecloth queues 20 Bolts of Runecloth.
- Why the bolts did not show before: your main window's Min profit filter is 20s, and a bolt earns about 2s over
  its five Runecloth at the prices last read (Runecloth 4s98c, bolt 28s30c). That filter hides the recipe and keeps
  Auto mode from queueing it. Market profitable does not use that filter.
- When two recipes want the same materials, the one with the better margin gets them first. Materials the queue
  already needs stay with it, so a second press adds nothing new. Pressing adds to crafts already queued.
- Bind-on-pickup items and hidden recipes are left out. Only materials in the bags count (not the bank or mail).
- Not tried in game yet. Saved settings unchanged.
Build: a227523, https://github.com/usshadowop/crafting_buddy/archive/a227523c84bb06e3c848b34b6a1da825c282ea53.zip

## 0.49.1

- Fix: other add-ons' buttons that run a macro (Ench Seller Helper's Find button, for one) were blocked with
  "CraftingBuddy has been blocked from an action only available to the Blizzard UI". Crafting Buddy re-set the game's
  list of slash commands when it loaded, which made the game distrust every macro run afterwards. It now only adds
  its own /cb to that list.
- The same fault is likely why the raid star on a vendor was blocked in the Vendor finder (0.41.0). The star stays
  off for now; say if you want it back.
- Not tried in game yet. Saved settings unchanged.
Build: c3794d8, https://github.com/usshadowop/crafting_buddy/archive/c3794d86b50a97722625016348096378ada2ce08.zip

## 0.49.0

- Asleep (the shared rule S20): with every Crafting Buddy window closed (a folded window counts as open; the
  settings window does not), it sends nothing to the auction house (no price reading, no check of your auctions, no
  cancel check), the scroll wheel is the game's again, and the Buy, Post, Cancel and next-step keys do nothing at the
  auction house. It says nothing in chat on its own then.
- Still working while asleep: sales and returns are recorded when you take the mail (chat still says "sold ..."),
  slash commands and settings answer, the Craft key still crafts.
- Opening any Crafting Buddy window at the auction house wakes it: the wheel is bound again and it reads your
  auctions, as when the house opens. Escape (closing every window) puts it to sleep.
- This changes behaviour: price readings and the "Sold" rows of your auctions are only taken while a window is open.
- Escape (S21): the Vendor finder now closes with Escape too, through a stand-in frame (its button is a protected
  one); in combat it waits for the fight to end.
- Not tried in game yet. Saved settings unchanged.

Build: https://github.com/usshadowop/crafting_buddy/archive/b7e2c5dd100d00d7c24d8c435342e003081edaee.zip

## 0.48.0

- Shopping: a yellow "!" in front of a reagent whose lowest listing now is more than 30% over or under TSM's
  region sale average (DBRegionSaleAvg). Its tooltip gives both prices.
- Buying such a reagent (Buy key, scroll or next step) now opens a pop-up, "check this price", and buys only when
  you press Accept. One Accept covers that item for ten minutes. Cancel buys nothing.
- No TSM value for an item: no warning. Not tried in game yet. Saved settings unchanged.

Build: https://github.com/usshadowop/crafting_buddy/archive/95f48f2422eb664366b9c4bbdb63326dbccfa5cc.zip

## 0.47.1

- Ctrl+scroll at the auction house (and with a profession window open) is now always Crafting Buddy's next step.
  Item Sniper also takes the plain scroll wheel while its windows are open, and whichever addon set it last has it,
  so plain scroll could go to Item Sniper. Item Sniper's Shift+scroll is left alone.
- Not tried in game yet. Saved settings unchanged.

Build: https://github.com/usshadowop/crafting_buddy/archive/535d951a3a55edf0e0f16b85e064f738557aaf93.zip

## 0.47.0

- Auto mode: a number typed in a recipe's Crafts box is now that recipe's own stock count, in place of the default.
  It does not tick the recipe. Empty the box and press Enter to go back to the default.
- The default ("Auto keeps", 3 to start with) is now on the main window, bottom left, next to Crafts of each. It is
  the same setting as "Auto mode: keep this many of each" in the settings.
- Outside Auto mode the Crafts box works as before (how many times to make a ticked recipe).
- Saved settings: a new per-character table `autoCount`; nothing old changes. Not tried in game yet.

Build: https://github.com/usshadowop/crafting_buddy/archive/b17221dd5767a1f4d4480754bfbd05e32f8a3777.zip

## 0.46.1

- **Auto mode no longer ticks again what you untick.** A recipe you untick in the main window (or with Untick all)
  is left out of Auto mode until you tick it again yourself. Chat says so when you untick, and its tooltip too.
- Not tested in game. Saved settings: a new per-character list (`autoOff`) of the recipes left out.
Build: https://github.com/usshadowop/crafting_buddy/archive/2b09a340b938c0ada6392f757c76da5b65b3deef.zip

## 0.46.0

- **Two new cost columns in the main window: Buy mats and Craft mats.** Buy mats is a craft's cost with its reagents
  bought as they are (the bolts); Craft mats is the cost with the reagents you can make crafted from their own (the
  cloth). The cheaper one is white, the dearer grey; "-" when none of its reagents is one you can make. Cost stays
  what Crafting Buddy will actually do. Both sort.
- **The "Craft reagents when cheaper" box is now a Reagents button with three settings:** craft if cheaper (as
  before), buy them (always buy the bolts), craft them (always buy the cloth and make the bolts, even when dearer).
  The shopping list, the cost and the crafting follow it. The settings window has the same as two boxes ("Craft
  reagents when cheaper" and the new "Always craft reagents").
- The main window is wider for the two columns.
- Not tested in game. Saved settings: one new setting (`makeAlways`, off).
Build: https://github.com/usshadowop/crafting_buddy/archive/c1e34aaf88bae882edd1ad8b7aa7e0ab02bef358.zip

## 0.45.5

- **No more emptied Circlet list and Lua error at the auction house.** While the game's own window showed an item's
  listings (the Auctions tab, or the Buy tab on one item), Cancel searched the same item itself; the first answer
  of a gear search is empty, so the game's list went blank under your mouse and its tooltip raised the error in
  Blizzard_AuctionHouseUtil.lua. Now, while the game's window shows listings it already holds, Cancel reads those
  as they are and sends no search of its own.
- Not tested in game. Saved settings unchanged.
Build: https://github.com/usshadowop/crafting_buddy/archive/448c83d83c780291e5d2bc25e56cd7d4a9cf3712.zip

## 0.45.4

- **Cancel now sees the listings of gear** (the Dreamweave Circlet). For an item that does not stack, the auction
  house first answers with no rows and sends them a moment later. Cancel judged that empty first answer, so it
  counted nobody ahead of your gear auctions, ever. It now waits for the rows, and reads with the key your own
  auction is filed under.
- A refresh of your auctions list no longer forgets what was last counted ahead of each one.
- Each item is checked every minute (was every 5 minutes). The Selling footer says how many of your auctions have
  been checked, and what holds up the rest; the activity log has a "checked ... N at or under it" line per check.
- Not tested in game. Saved settings unchanged.
Build: https://github.com/usshadowop/crafting_buddy/archive/e35235c1836fb64fdf40db57805fbfd9d2e13c30.zip

## 0.45.3

- **Selling: "tied: cancel" instead of "yours lowest"** when more than your Cancel limit of other sellers' units are
  listed at your price. The Cancel button takes yours down, and it is posted again a copper under.
- Not tested in game. Saved settings unchanged.
Build: https://github.com/usshadowop/crafting_buddy/archive/fb7c290a18fda777c4e0cb9fe8b5c1541b0c98df.zip

## 0.45.2

- **Cancel: other sellers at your price count as ahead.** Until now only cheaper units counted, so an auction tied
  with a dozen others at the same price (Phoenix Pants at 87s98) was never due. Now more than 2 of others' units at
  or under your price make it due; it is cancelled, and Selling posts it again a copper under the lowest.
- Not tested in game. Saved settings unchanged.
Build: https://github.com/usshadowop/crafting_buddy/archive/a029e18b05939b39186066810f68883f95d7ef2b.zip

## 0.45.1

- **The Station filter is back in the main window.** 0.45.0's "Head to a station" pop-up took the same frame name as
  the Station button, so pressing Escape hid the button instead of the pop-up. The pop-up has its own name now, and
  the tests fail if two frames ever share a name again.
- Saved settings unchanged.
Build: https://github.com/usshadowop/crafting_buddy/archive/d140ee4fa9679a86ba9d99a521e7e5fdf06a8be3.zip

## 0.45.0

- **A Buy button on every Shopping row.** It buys that item now, even over its cap or the vendor's price: the first
  click reads its listings, the next click buys the cheapest of them (the total may move 5% before it is refused).
  The row shows "buy (over the cap)" until it is bought, or for 5 minutes.
- **A big craft as soon as it can be made.** Make-first parts (bolts) are made only as far as the next queued craft
  needs, so a bag or a robe is crafted the moment its bolts are there; then the bolts go on. More presses than
  before, one batch per craft.
- **Crafts at a station come last.** Everything else is made first. A station's crafts (a Spinning Wheel, an Anvil)
  are offered only once your bags hold every reagent for all of them together; then a pop-up says "Head to a
  Spinning Wheel" and lists them with their reagents checked. It closes by itself at the station.
- **No station there: the next craft.** When the game refuses a craft for want of its station, Crafting Buddy says
  so and goes on with the next one (that craft is passed over for a minute).
- **Add an item to sell.** The Selling window's "Add item" button (or /cb add) opens a box: drag an item from your
  bags in, give what its materials cost each and how many, and Selling posts it like a craft.
- Not tested in game: the station pop-up relies on the game saying whether you stand at the station, and the
  "Requires ..." error when you don't. Saved settings: the ledger has a new kind of lot ("added").
Build: https://github.com/usshadowop/crafting_buddy/archive/952570dc215792f0e8a8be709633739b8db325ce.zip

## 0.44.0

- **"This session" is the time between logouts.** A /reload no longer starts a new session in the Shopping
  window's spent and profit lines; only logging in does.
- **Selling: under what you paid only while the craft pays.** A made item whose market price is under what you paid
  is posted only when making it pays at today's prices. Otherwise it shows "waiting for the market" and stays in
  your bags until prices move. Its Liquidate box still sells it anyway.
- **Vendor finder: fewest stops.** The first stop is the vendor who sells the most of what you need (nearest on a
  tie), so one vendor with everything beats a nearer one with part of it; then the next for what is left. The other
  sellers follow for "Next vendor".
- Not tested in game. Saved settings: one new value per character (`sessionAt`, when the session began).
Build: https://github.com/usshadowop/crafting_buddy/archive/8268d3367d471ebf8e25f1b977869715eb381ace.zip

## 0.43.0

- **Shift-click on the minimap button opens the Vendor finder** (again to close it); its tooltip says so. Opened by
  hand (this or /cb vendors), it always shows, saying "Nothing left to buy from vendors" when that is so.
- The Vendor finder also opens after the auction house while Pause buying is ticked, since the queue is still
  finished in that mode (0.42.0). Not tested in game. Saved settings: unchanged.
Build: https://github.com/usshadowop/crafting_buddy/archive/4f5537e2f059b6949fe71d2bde85c91f467f4943.zip

## 0.42.0

- **"Pause buying" is now a sell-down mode.** Ticked, Crafting Buddy finishes what is already on the queue (buys its
  materials at the auction house and vendors, and makes it) but puts nothing new on it: no restocking after sales
  and no Auto mode crafts. A restock already under way finishes at its number and is not raised. The Stock window
  shows "paused: selling down" for items it would otherwise restock. Posting goes on as usual.
- Watch for: crafts you tick by hand still go on the queue (only the automatic ones stop). Not tested in game.
  Saved settings: unchanged (same tick box).
Build: https://github.com/usshadowop/crafting_buddy/archive/a23552e251681cb5f8a517aa7604c779b0433a50.zip

## 0.41.1

- **Fix: endless make-first parts and their materials.** When two queued recipes took the same part (Linen Boots and
  Linen Reagent Bag both take Bolt of Linen Cloth), the bolts you held counted only for the first recipe; the second
  asked for all of its bolts again, every time. So each bolt made was followed by 2 more Linen Cloth bought, without
  end. Now what you hold of a part is shared: each recipe takes from what is left, and the plan stops once they have
  enough. Not tested in game. Saved settings: unchanged.
Build: https://github.com/usshadowop/crafting_buddy/archive/6f213047168985d68a1802bb927c2995149cde6b.zip

## 0.41.0

Your rule (Jon, 2026-12-17): today's prices decide; what you paid is for the reports.

- **Crafting** (main window, Stock, Auto, holding a craft that no longer pays) goes by today's prices, as before:
  a craft is made when it sells for more than its materials cost today, by your minimum profit settings.
- **Selling posts goods you have already made at the market price, even under what you paid**, as long as it
  brings more than a vendor pays after the cut. Such a line shows "due (under cost)", and the Profit columns still
  show the loss against what you paid. Goods with no known cost are posted too. The "Minimum" column is now the
  vendor floor.
- **Settings:** "Minimum profit %", "Minimum profit (gold)" and "Craft at anything above cost" (was "Post at
  anything above cost") now decide what gets crafted and restocked, not what made goods sell for. Same saved values.
- Stats and the Selling Profit columns keep counting first in, first out, so you can see which buys went badly.
- Not tested in game. Saved settings: unchanged.
Build: https://github.com/usshadowop/crafting_buddy/archive/5612f8f324d80f66f68e25bf0d3edcb51b3c38e6.zip

## 0.40.1

- **Vendor finder Ping no longer trips the "blocked from an action" box.** The chat line from 0.38.0 named the call:
  SetRaidTarget, the raid marker (/tm) the Ping put over the vendor. The game does not allow it on a vendor NPC.
  Ping now only targets the vendor and pings them; the target frame and the ping show where they stand. Not tested
  in game. Saved settings: unchanged.
Build: https://github.com/usshadowop/crafting_buddy/archive/b1c5fb600675d42f65f4d53d132e2f2fc8cf85a7.zip

## 0.40.0

- **Never a bind-on-pickup item.** Crafting Buddy reads from each recipe's item whether it binds when picked up. Such
  recipes are left out of the main window (and so out of Auto mode), cannot be ticked or given a number of crafts
  (a chat line says why), are never restocked (the Stock window says "binds on pickup") and never appear in Selling.
  One already queued before this build is held, and its materials are freed for other crafts.
- A make-first part that binds on pickup still gets made when it goes into an item that does not.
- Watch for: an item the game has not loaded yet is not known to bind until it loads (a moment after login).
  Not tested in game. Saved settings: unchanged.
Build: https://github.com/usshadowop/crafting_buddy/archive/e580df42db5c92e4bf724ce2965a2513d1255650.zip

## 0.39.0

- **Selling window: an "On AH" column** beside In bags, with how many of that item you have up at the auction house
  now (from the Auctions list; sold ones not counted). The total line adds them up. The window is a little wider.
  It updates whenever the Auctions list is read. Not tested in game. Saved settings: unchanged.
Build: https://github.com/usshadowop/crafting_buddy/archive/726447a7bc50deaeb9f1b7b42e82d6e043adb156.zip

## 0.38.2

- **Selling window rows show the game's item tooltip again**, so TSM's prices (and any other addon's lines) appear
  when you hover an item. Crafting Buddy's own lines (cost, minimum, revenue, status) follow below them, as in the
  Shopping window. Not tested in game. Saved settings: unchanged.
Build: https://github.com/usshadowop/crafting_buddy/archive/6153132cc7b8de154609e236118cd7c1fe07538b.zip

## 0.38.1

- **Expired auctions count as in the mail.** When one of your auctions runs out, its items come back by mail. Until
  now Crafting Buddy only noticed them when you opened the mailbox, so in between Auto could restock items that were
  already on their way back. Now an auction that leaves the Auctions list without selling is counted as in the mail
  straight away (and logged under "Expired"). A cancel you make in the game's own Auctions tab is counted the same
  way; Crafting Buddy's own cancels already were. Opening the mailbox still sets the true count.
- Watch for: an auction that sold and vanished from the list before you saw its "Sold" row is told apart by its
  time left (gone before its end = sold). Not tested in game.
- Saved settings: one new table per character (`ownedSeen`, the last Auctions list); nothing old changes.
Build: https://github.com/usshadowop/crafting_buddy/archive/d64d15277b4ccc846e5f5eab92a481d7d6b90550.zip

## 0.38.0

- **A vendor you stand at now buys everything the Vendor finder sent you there for.** Seen in game: Fine Thread was 90c at Daniel Bartlett and 88c at the auction house, so the Shopping order said "buy at the auction house" and the vendor bought nothing, while the Vendor finder still listed him. The finder and the purchase at an open vendor now use one test: anything a vendor is known to sell is bought there when you open that vendor (the vendor's price is the floor; a copper or two is not worth the walk back).
- **Sold out is said.** When a vendor has limited stock of a reagent and has none right now, chat says so instead of buying nothing in silence.
- **The "blocked from an action" box now names the action.** The game's popup ("CraftingBuddy has been blocked from an action only available to the Blizzard UI") never says which call it was. Crafting Buddy now listens for the game's own report and prints the function's name in red in chat. If the box shows again, paste that chat line; `/console taintLog 1` then /reload also writes the full stack to `Logs\taint.log`.
  - What was blocked when pinging a vendor is not yet known: the Ping button is the same secure macro button as Ench Seller Helper's Find (`/cleartarget`, `/targetexact`, `/tm`, `/ping`), and the screenshot's chat shows the ping itself went out ("On my way to: Daniel Bartlett"). The chat line will say.
- Not tested in game. Saved settings are unchanged.

Build: https://github.com/usshadowop/crafting_buddy/archive/51889b4b080d5da047c8052616792c9506898c52.zip

## 0.37.0

- **"In mail" column in the Sales and profit window** (open it with the Stats button or `/cb stats`). It counts auctions that have sold but whose gold you have not taken from the mail yet. The total line at the top says "N sold, in the mail (about X more once taken)". Hover a line to see how many are in the mail and what they should bring.
  - A sale is known the moment the game says "A buyer has been found for your auction of ..." in chat, or when the Auctions tab shows it Sold, whichever comes first.
  - The expected profit is the price it was up at, less the house's cut, less the item's average cost in the ledger. If the price or the cost is not known, the figure is left out and the count still shows.
  - When you take the gold from the mail, the sale moves into Sold as before. It is never counted twice: a chat line and the Auctions tab naming the same auction are one sale.
  - The chat line names the item but not the stack, so when several auctions of that item are up, the smallest stack is taken as the one that sold. A later read of the Auctions tab corrects it.
- The window is a little wider to fit the column.
- Not tested in game: the exact text of the chat line on Forever is taken from the game's string table and not yet seen. Saved data is unchanged (the waiting sales already saved gain a price).

Build: https://github.com/usshadowop/crafting_buddy/archive/7bb6f6c30a898f77ce3c4054142398f08ad39d0c.zip

## 0.36.0

- **"Nothing listed" box.** When the Selling window reads an item you hold that nobody has up at the auction house, a box pops up. It shows how many you hold, what they cost, the usual price and the vendor price. You type the price to sell at (such as 1g50s) and how many to keep in stock, then press Save.
  - The price you set is used for posting while nobody else lists the item. The stock number is the same stock target as in the Stock window.
  - Skip leaves it for later; you'll be asked again next session.
  - Each item is asked about once per session, and the boxes come one at a time.
  - What you choose goes into the log.
- Pop-up boxes are no longer part of saved window layouts.
- Not tested in game. Saved data gains the prices you set.

Build: https://github.com/usshadowop/crafting_buddy/archive/ec1f0915734a8f9402fb2add3c015ec40d09bab5.zip

## 0.35.0

- **Saved layouts remember whether each window was minimized or expanded.** A layout stores this along with where each window is and whether it's open. Loading a layout minimizes or expands each window to match, including one that is folded right now.
- Each row in the Layouts window now shows how many windows the layout opens and how many of those are minimized. Hovering the row lists every open window as minimized or expanded.
- Not tested in game. Saved layouts keep working: the minimized state was already being saved, and it is now shown and checked by tests.

Build: https://github.com/usshadowop/crafting_buddy/archive/52cacac28c30ffcf99944f104135a0e86b2141d4.zip

## 0.34.0

- **The Selling window has two profit columns:** "Profit each" for one item, and "Profit, all" for every one you hold. For example, 2 boots at 2s each show 2s and 4s. A loss shows in red brackets.
- **Two total lines at the bottom:**
  - Everything you hold at the prices shown: units, revenue and profit.
  - "If liquidated now": revenue and profit if everything sold a copper under today's lowest listing.
- The window is wider to fit the new columns.
- Not tested in game. Saved settings are unchanged.

Build: https://github.com/usshadowop/crafting_buddy/archive/ab99c9768f97bd4c2a4b2ce48e223032a0bd7ef3.zip

## 0.33.1

- The settings no longer run off the bottom of the screen. The settings window is never taller than most of the screen, and the options inside it scroll with the mouse wheel or the scroll bar. The Options > AddOns page scrolls the same way.
- Not tested in game. Saved settings are unchanged.

Build: https://github.com/usshadowop/crafting_buddy/archive/5bc292186a8ec53f0104cbf1a8fcd1b9fd964008.zip

## 0.33.0

- **The vendor finder now knows sellers in the six capital cities** before you visit them: Orgrimmar, Undercity, Thunder Bluff, Stormwind City, Ironforge and Darnassus. The data comes from Wowhead's WoW Forever database. It covers 24 vendors, including Mahu in Thunder Bluff for every thread, dye, bleach and salt, plus the trade and reagent vendors for Coarse Thread, Bleach and Empty Vials.
  - The list is partial: other vendor goods aren't looked up yet, and a vendor may sell more than shown.
  - Once you open a vendor, what you see in game replaces the shipped data.
  - The city map numbers are standard ones not yet checked on Forever. The addon learns the real ones when you stand in each capital.
- **Minimize all** (shared standard S16): a gold "=" button left of the main window's "-" folds every open Crafting Buddy window to its title bar. The windows stay open and keep working. When everything is folded the button shows "+" and brings them all back. `/cb windows minimize` and `/cb windows expand` do the same.
- **Selling window:**
  - A total line under the rows shows units, revenue and profit for everything in your bags. A loss shows in red brackets, and it says how many items have no known cost.
  - A "Liquidate" heading now sits above the per-item tick boxes.
- Not tested in game. Saved data gains the learned city map numbers.

Build: https://github.com/usshadowop/crafting_buddy/archive/61754179a8571befcbcea314f2af3b70ef729746.zip

## 0.32.0

- **Selling window: Revenue and Profit columns.** Revenue is what the units in your bags bring at today's price, after the auction house's cut. Profit is revenue minus their cost. A loss shows in red brackets, like (50s). Hover a line for the breakdown. The window is wider to fit them.
- **Posting costs count as costs now.** Each item's cost includes the deposits you expect to lose on listings that don't sell before one does:
  - It uses your own average deposit for that item and your sale rate. With no rate yet, it counts one lost deposit. It never counts more than three.
  - This applies to the main window's Cost and Profit, the Selling minimum and its loss check, the restock and hold checks, and the new Profit column.
  - Before you have posted an item once, its posting cost is 0.
- **A cancel now costs its deposit** in the sales stats and the profit totals, whoever cancels. The lost deposit is logged.
- **The activity log has a tick box for every kind of entry.** The kinds are: bought (AH), bought (vendor), crafted, held crafts, posted, sold, expired, cancelled, restocks, sale rates, settings, pause, auction house open/close, errors, chat messages and notes.
  - All and None buttons tick or untick every kind at once.
  - New entries: setting changes (what changed and to what), pause and resume, opening and closing the auction house, auction house refusals and failed purchases, expired auctions, and every line Crafting Buddy writes in chat.
  - Chat lines are hidden to start with, because most repeat other entries. Orange or red warnings show under "Errors".
- Not tested in game. Whether the game refunds the deposit when an auction sells is general knowledge, not checked for Forever. The posting cost assumes it does, so only unsold listings are counted. The saved data gains the log's tick box choices.

Build: https://github.com/usshadowop/crafting_buddy/archive/57357d884f76250fdb3838ee319f680d64661974.zip

## 0.31.0

- **My rate now follows sales and cancels as they happen.** It used to count a sale only after you took the gold from the mailbox. Your saved data showed 3 recorded sales against many "Sold" rows, so it read 0.00.
  - A sale counts the moment the Auctions tab shows it as Sold. Taking its mail later doesn't count it twice.
  - A cancel counts when it's made, by Crafting Buddy, Item Sniper or the game's own button. Its "Auction canceled" mail doesn't count it twice.
- **What My rate measures now:** of your auctions of that item that ended in the last 30 days, the share that sold (sold divided by sold + expired + cancelled). Auctions still up don't count either way, and an item with no ended auctions shows "-".
- **Rate changes go into the log** under the new "rate" kind, for example "A cancellation changed Greater Magic Wand's sale rate to 0.50 (was 1.00)".
- Your own auctions are read every time you open the auction house, even with no stock targets set.
- **Auctions run 2 hours by default.** The Selling window has 2h, 8h and 24h buttons, and the one in use is green. The same setting appears in the options.
- Saved settings: an auction length left at the old 24-hour default moves to 2 hours once. The sales data gains two small tables.
- Not tested in game yet.

Build: https://github.com/usshadowop/crafting_buddy/archive/ee58ebae9fadf930b367632801bcd1bde3ec9ab1.zip

## 0.30.0

- A queued craft whose item now sells at a loss, or under your Selling minimum, is **held**: Crafting Buddy will not make it, and the Crafting window shows "held" with the reason. This catches a price drop between buying the materials and crafting (the Runecloth Belt case).
- A held craft's materials are no longer kept for it. Other queued crafts can use them, Shopping stops buying for it, and "Liquidate everything" in Selling can sell the leftovers.
- When the item pays again, the craft comes back into the queue by itself. Both changes go into the log.
- New setting "Hold crafts that no longer pay" (on by default) in the crafting settings. Turn it off to craft regardless.
- Make-first parts such as bolts are still made for the crafts that pay.
- Not tested in game yet. Saved settings are unchanged apart from the new option.

Build: https://github.com/usshadowop/crafting_buddy/archive/ea17ba2ee0946739b6b0245c7cb7050b9efab227.zip

## 0.29.0

Build: https://github.com/usshadowop/crafting_buddy/archive/607099a66ee5e687a7130e97beed579b5bc45b9d.zip

Liquidating.

- **Liquidate everything**: a tick box at the top of the Selling window (the same as the setting). Every crafted
  item goes up at the lowest price on the auction house, a copper under it, whatever it cost. It also sells the
  leftover materials Crafting Buddy bought at the auction house or made for the queue (wool, bolts) that the queue
  no longer needs, marked "leftover". Never vendor goods like thread or dye.
- **One item**: each row of the Selling window has a small tick box at its right end that liquidates just that
  item. It stays ticked until you untick it.
- The liquidation cut now starts at 0% (a copper under the lowest). If yours was still at the old 10%, it is set
  to 0; any other number you chose is kept.
- Not tested in game. Saved settings: the cut as above; a new list of items ticked to liquidate.

## 0.28.0

Build: https://github.com/usshadowop/crafting_buddy/archive/d5f134e6a66bc5f29f266bd5b64225963d3fc35a.zip

The vendor finder.

- When you leave the auction house and the queue still needs vendor goods (thread, dye, vials), a box pops up:
  each item, how many, and who sells it, nearest first. Also the Vendors button on the main window and /cb vendors.
  The "Vendor finder" setting (on to start with) turns the pop-up off.
- A map pin and the game's arrow go on the nearest seller by themselves. "Next vendor" moves to the next one.
- "Ping <vendor>" targets that vendor, puts a circle over them and pings them, like Ench Seller Helper's Find. It
  only reaches a vendor in sight, and each ping needs its own click (the game allows no automatic pings), so
  follow the arrow, then press Ping.
- Who sells what is learned in game: each vendor you open is remembered (name, where you stood, what it sells).
  Until you have opened a vendor that sells an item once, the box says "no seller known yet".
- Not tested in game. Saved data: a new list of vendors seen.

## 0.27.0

Build: https://github.com/usshadowop/crafting_buddy/archive/6f479fcd1ebe3349d063c7784e162b371cd53aa4.zip

The activity log, and three fixes from your screenshot.

- **Log**: a Log button on the main window (and /cb log) opens a list of everything Crafting Buddy does, with
  date and time: purchases at the auction house and from vendors, crafts, posts, sales, cancels, and restocks
  queued or held back. Lines done by the next-step key or the scroll wheel are marked [step]. A button picks one
  kind; Export gives the lines to copy. The newest 3000 are kept in the saved variables (CraftingBuddyDB.log), so
  they can be read later to answer questions.
- **Shopping vs Crafting**: Shopping said "have it all" for Fine Thread while Crafting said the bags lacked it.
  Shopping counts the bank and the mail too; Crafting can only use the bags. Shopping now says where they are
  ("have it: 4 in the bank" / "in the mail") so you know to fetch them.
- **Overlapping money lines** at the bottom of Shopping: now three lines that never wrap.
- **"a post is still on its way" spam**: the scroll wheel stays quiet while a post is on its way.
- Not tested in game. Saved data: a new log list; settings unchanged.

## 0.26.0

Build: https://github.com/usshadowop/crafting_buddy/archive/929f5fb3848b131a494bae090bab11fe8760288c.zip

Choose what the automation does.

- A new section in the settings, "Automation: what the next-step key and wheel do", with four tick boxes: Buy,
  Craft, Sell (post) and Cancel. The next-step key and the scroll wheel only do what is ticked. Buy, Craft and Sell
  start ticked (as before); Cancel starts unticked (it is the old "Auto cancel" box, moved here).
- The buttons and their own keys (Buy, Craft, Post, Cancel) always work, whatever is ticked here.
- Not tested in game. Saved settings: three new options; Auto cancel keeps its setting.

## 0.25.0

Build: https://github.com/usshadowop/crafting_buddy/archive/50cc6f6195bd8dc82ca225f1ee84af3142d015a0.zip

**Window layouts** (the standard for every addon with several windows: `research/WINDOW-LAYOUTS.md` in
`wow_addon_notes`). A **Layouts** button on the main window opens the Layouts window: type a name and press Save
to keep every Crafting Buddy window as it is now (open or not, where, folded or not). A click on a saved name
brings that layout back. Each row has **AH** and **Prof** buttons: press one to make that layout the default at
the auction house or at a profession window, and it loads by itself whenever that place opens (once per opening,
gold text marks the default; a second press clears it). The x on a row deletes the layout. The same by hand:
`/cb layout` opens the window; `/cb layout save <name>`, `load <name>`, `delete <name>`, `default <name> [ah|prof]`,
`default off [ah|prof]`, `list`.

- The settings window, the Layouts window and the export box are never part of a layout.
- Nothing loads while the addon is paused.
- Watch for: the windows the addon opens by itself at a place (Shopping at the auction house when the queue
  needs something) open first; the layout then has the last word, so a default layout that has Shopping closed
  closes it. Save the layout with Shopping open if you want it there.

Saved settings: new `layouts`, `layout` and `defaultLayouts` tables; nothing else changes. Not tested in game.

## 0.24.0

Build: https://github.com/usshadowop/crafting_buddy/archive/25634b6b08aa4ddd15f47f80306cc50be552cd2a.zip

Pause buying.

- A "Pause buying" tick box at the bottom of the Shopping window (also in the settings). Ticked, Crafting Buddy
  buys nothing: the Buy button and key do nothing, vendor mats are not bought, and the order's listings are not
  read. The next-step key and the scroll wheel skip buying and still craft and post. It stays ticked until you
  untick it, also after a /reload.
- Not tested in game. Saved settings: one new option, off to start with.

## 0.23.0

Build: https://github.com/usshadowop/crafting_buddy/archive/1df5c42fb5835b2f27bdf90243e6de03d5703e74.zip

Max stock value.

- A "Max stock value" box at the top right of the main window (also in the settings, under Stock). Type 50g, say.
- While the crafted goods you hold (bags, bank, mail and up for sale) are worth that much or more, nothing new is
  queued to restock, and restock crafts not started yet come off the queue. The Stock window says "stock value
  full" and shows the worth against your limit. Once enough sells, restocking starts again by itself.
- Worth is at today's lowest price, else the usual price, else what the goods cost. Parts like bolts don't count.
- Recipes you tick yourself are not held back: only restocking (stock targets and Auto mode) is.
- Not tested in game. Saved settings: one new option, empty (no limit) to start with.

## 0.22.1

Build: https://github.com/usshadowop/crafting_buddy/archive/0ad5131a8cfd8a7d92174b0ff36abbea38f228c5.zip

A fix: minimized windows no longer blink.

- A minimized window (Shopping, Crafting and the rest) had its rows and text flash in and out. Its redraws (after
  each craft, and every second or two at the auction house) showed them again until the next tidy-up hid them.
  Now nothing inside a minimized window can be shown until you open it again.
- Not tested in game. Saved settings unchanged.

## 0.22.0

Build: https://github.com/usshadowop/crafting_buddy/archive/6cf6471f8c9905e71b24a0b749b119fecec004c2.zip

Cancelling auctions that others have undercut.

- While selling is on and you are at the auction house, Crafting Buddy reads the listings of each crafted item you
  have up, every 5 minutes. An auction is due to be cancelled when more than 2 units of other sellers are listed
  cheaper than it (the number is a setting: "Cancel when more than N are ahead"). Auctions with under an hour left
  are left to run out. Sold ones ("Sold: ... Incoming Amount") never count.
- A Cancel button at the bottom of the Selling window cancels the next one, one per press (the game only allows a
  cancel from a click or key press). Also /cb cancel and a Cancel key under Key Bindings.
- "Auto cancel" setting (off to start with): the next-step key and the scroll wheel cancel too, after any posts.
- The item comes back by mail and can be posted again; the deposit is lost.
- Not tested in game. Saved settings: two new options.

## 0.21.0

Build: https://github.com/usshadowop/crafting_buddy/archive/0ae877ad2e6d280e7a2d2caea5e36c5bbed159a0.zip

Money at the bottom of the Shopping window.

- Gold: what this character holds now.
- Spent on mats: this session (since you logged in), today (since midnight) and the last 7 days. It counts
  auction house buys made with Crafting Buddy, and vendor buys of reagents.
- Profit: the same three spans, from sales after the house's cut, the mats' cost and lost deposits. Sales with
  no known cost are left out, and the line says so.
- Crafted goods unsold: how many finished items you crafted and still hold (bags, bank, mail or up for sale),
  what they are worth at today's lowest price (or the usual price), and what they cost.
- Watch for: spending only counts from this version on, so today and the week start at 0.
- Not tested in game. Saved data: a new "spent" list in the sales record; older builds ignore it.

## 0.20.0

Build: https://github.com/usshadowop/crafting_buddy/archive/4850264496ba12b1daca863be04a1fd1f4b0172c.zip

The order of the scroll, and finished goods in Selling.

- One press or scroll now does things in this order: post a finished item that is ready to post (if selling is
  on), then craft a queued item you can make now (robes, jackets, pants), then the make-first parts (bolts), then
  buying. Before, the parts came first.
- Selling shows every finished item you crafted, even if its recipe has since left the queue or been unticked.
  Your Phoenix Pants were filed as "made" (not for sale) because their recipe was not in the queue when they
  were crafted. A finished item that no recipe uses as a reagent is now always for sale. Parts like bolts still
  stay out of Selling.
- Watch for: an item you crafted before Crafting Buddy kept a record (no cost known) still cannot show, because
  there is no record that Crafting Buddy made it.
- Not tested in game. Saved settings unchanged.

## 0.19.0

Build: https://github.com/usshadowop/crafting_buddy/archive/199d466e871be60efcf8e3235f3a6033dace47cd.zip

Crafting times, and a different ding.

- Each recipe's craft is timed the first time you make it and kept (for every character): the time from one craft
  to the next in a batch, else the cast bar's length. It is a running average, so one odd craft moves it little.
- The crafting window has a Time column: how long what is left of each line takes (32 bolts x 20 s = 10 min 40 s),
  or "not timed" until you have made one.
- While a batch crafts, the top line adds "next scroll in about ..." (ticking down), and the line under it gives
  the total crafting time of everything left, with a note of recipes not timed yet.
- The "next craft ready" sound is now the ready check bell instead of the map ping.

Watch for: the times settling after a few crafts; the bell after each batch.
Not tested in game. Saved settings: a new table of craft times.

## 0.18.0

Build: https://github.com/usshadowop/crafting_buddy/archive/53951cd1a8b206c6f1e13e875813c72b5f20effb.zip

The crafting window counts down as you craft.

- While a batch is crafting, the top line reads e.g. "Crafting Bolt of Woolen Cloth: 12 of 32 made, 20 left",
  and its row shows "12 of 32 made" in blue. Both update with each craft.
- The Left column is redrawn after every craft too (before, only when the bags changed), so the make-first bolts
  and the recipes that use them count down as you go.

Not tested in game. Saved settings: unchanged.

## 0.17.0

Build: https://github.com/usshadowop/crafting_buddy/archive/dffc51208d2cfc15ccff5a1955ab80c3a3619e89.zip

The main window shows how many of yours are up at the auction house.

- A new "On AH" column at the right of the main window: your auctions of each recipe's item still up. It comes from
  the list of your auctions read when you open the auction house, plus your posts, sales and returns since. It can
  be sorted (/cb sort onAH).
- That list is now kept for every item you have up, not only the ones with a stock target.
- The main window is 50 pixels wider for the column.

Watch for: the count matching the game's Auctions tab after you visit the auction house.
Not tested in game. Saved settings: the per-character list of your auctions holds every item now.

## 0.16.0

Build: https://github.com/usshadowop/crafting_buddy/archive/f2377a8588070d4b99044e2a523d2ebe608c73d9.zip

A Pause switch: the whole addon off without the AddOns list and without a /reload.

- **Pause Crafting Buddy**, the first box in the settings (the cog, or Options > AddOns > Crafting Buddy), and
  `/cb pause` (`/cb pause on|off`). Ticked, Crafting Buddy does nothing: no prices read, nothing bought, crafted or
  posted, no key binding works, no sale or craft is recorded, and every window closes and none opens, until you
  untick it. The settings stay within reach: the minimap button (either click), a bare `/cb`, and the game's
  Options page all open the settings while it is paused. Unticking brings back the windows that were open.
- The pause is saved, so a paused Crafting Buddy stays paused over a /reload until you untick it.
- Watch for: anything that still happens while paused (a window opening, a chat line, a purchase). Tell me what,
  and I will close the gap. Mail you take while paused is not recorded as a sale: take it after resuming.
- The same switch is now the standard for every addon (`research/OFF-SWITCH.md` in the notes repository).

Not tested in game. Saved settings: one new setting, `paused` (off to start with); nothing else changed.

## 0.15.2

Build: https://github.com/usshadowop/crafting_buddy/archive/18ba9d185a77352fe7157857b2a7b4eb6d703051.zip

Selling offers only what you crafted for the queue.

- Every craft is still recorded with its cost, but now as one of two kinds: made for a ticked recipe of the queue
  (offered in the Selling window), or anything else (a make-first bolt, a bandage or fish cooked by hand: not
  offered).
- Your older records are sorted once when you log in: what you crafted before is kept for sale only if its recipe
  is ticked now or it has a stock target. Bolts and the like you made earlier are no longer offered.
- Nothing for you to do: it works from what Crafting Buddy records.

Watch for: something you crafted for the queue that does not show in Selling; tell me which.
Not tested in game. Saved settings: the record of crafts is sorted once (settings version 2).

## 0.15.1

Build: https://github.com/usshadowop/crafting_buddy/archive/e84dbdcbf47c84c23a1cea82a5a0db4a40c83bc5.zip

Selling offers only what Crafting Buddy crafted.

- Before, the Selling window listed every item in your bags that one of your recipes makes, whoever made it or
  however you got it. Now it lists only what you crafted with Crafting Buddy on this character, and only as many
  as it crafted (4 crafted and 6 bought: 4 offered).
- A make-first part the queue still needs (bolts for queued boots, say) is not offered either.

Watch for: items you crafted before 0.4.0 (when crafts started being recorded) will not show; tell me if you want
a way to add them.
Not tested in game. Saved settings: unchanged.

## 0.15.0

Build: https://github.com/usshadowop/crafting_buddy/archive/0c67fc5196f3a2d933640529046f7c1d620d9db2.zip

The Selling window uses Item Sniper's posting statuses.

- **due** (blue): goes up next. **yours lowest** (green): your own auction is already the lowest, so nothing more
  goes up until someone lists it for less or yours sell (new: Crafting Buddy now reads your auctions' prices).
  **loss** (red): after the cut it would bring no more than it cost. **vendor** (orange): after the cut a vendor
  pays as much or more. **no price** (red): nobody lists it and it has no usual price. **checking...** (grey):
  its price is being read.
- Crafting Buddy's own stay: **under your minimum** (above cost, under your minimum profit) and **no cost**.
- Hover a row: its status is explained, with your lowest auction and the vendor price when known.
- Liquidation still posts at any price.

Watch for: "yours lowest" after a post, until someone undercuts you.
Not tested in game. Saved settings: unchanged.

## 0.14.1

Build: https://github.com/usshadowop/crafting_buddy/archive/f00b6d231bd251562ff4ca160218e871cb454a75.zip

Buying, crafting and posting run side by side.

- You confirmed in game that buying and posting at the auction house do not stop a craft. So while a batch is
  crafting, a scroll still buys or posts; it only never starts a new craft until the batch is done. Before, a
  scroll during a craft did nothing at all.
- With a craft going and nothing to buy or post, scrolling stays quiet (no "nothing to buy" lines).

Not tested in game. Saved settings: unchanged.

## 0.14.0

Build: https://github.com/usshadowop/crafting_buddy/archive/57128af9ca2fbb7d8d6172b6d8417e5c7b4bd57c.zip

A ding when the next craft is ready.

- When a batch Crafting Buddy started finishes and there is another craft to make, it plays a short ding (the
  map ping sound): your cue to scroll or press again. No ding when nothing is left to craft.
- Settings > Crafting > "Ding when the next craft is ready" (on to start with).

Watch for: the ding after each batch; if the sound is wrong or too quiet, say which you would like.
Not tested in game. Saved settings: one new option.

## 0.13.0

Build: https://github.com/usshadowop/crafting_buddy/archive/f9e935843eb33a3825107d298dd84af7e36cbd6a.zip

The profession a craft needs is opened for you.

- When the next craft belongs to a profession whose window is not open (Tailoring for the bolts, say), a press of
  Craft, the step key, or the scroll wheel at the auction house opens that profession's window; the next press
  crafts. Chat says "opening Tailoring". If a different profession is open, it switches to the right one.
- Settings > Crafting > "Open the profession a craft needs" (on to start with). Off, it only says which to open.
- The scroll wheel is only Crafting Buddy's at the auction house or with a profession open, so away from both, use
  the Craft button or a bound key for the first press.

Watch for: whether the game lets an addon open the window (C_TradeSkillUI.OpenTradeSkill). If chat keeps saying
"open Tailoring to make ..." with the option on, tell me.
Not tested in game. Saved settings: one new option.

## 0.12.8

Build: https://github.com/usshadowop/crafting_buddy/archive/8cb396031b8c534fbf45c82edb7269cc3aa86e07.zip

One scroll (or press) crafts the whole batch, not one at a time.

- Crafting Buddy always asked the game for the whole batch (e.g. 33 Bolts of Woolen Cloth). But every further
  scroll in the short gap between two casts started a new craft, and that most likely stopped the game's repeat,
  so you got one bolt per scroll. Now, while a batch it started is still going, scrolling does nothing; the next
  scroll after the batch ends starts the next one.
- A batch counts as ended when all its crafts are made, when a cast is interrupted or fails, or when nothing has
  been cast for 4 seconds.

Watch for: one scroll making all the bolts in a row; keep still while it crafts (moving stops it, as in the game).
Not tested in game. Saved settings: unchanged.

## 0.12.7

Build: https://github.com/usshadowop/crafting_buddy/archive/94c3c27f4150a12bb70b94b0a4a8ba3519e10ec6.zip

A window opened again after minimizing no longer shows as a tiny strip.

- Minimized, a window used to clip what it draws to its title bar (the game's SetClipsChildren) and stop on
  restore. In game the clipping could stay on, leaving the window as a strip. The same fault Item Sniper had and
  fixed in 1.106.1, fixed the same way: no clipping. Minimizing now hides everything below the title bar, and
  anything the window shows while minimized is put away again within a tenth of a second. On restore it all comes
  back and the window redraws.
- A window that was stuck as a strip comes right with one more minimize and restore (or a /reload).

Watch for: the main window, Shopping and Crafting minimizing to their title bar and coming back whole.
Not tested in game. Saved settings: unchanged.

## 0.12.6

Build: https://github.com/usshadowop/crafting_buddy/archive/f00394a6ef4081f2ad210e56a1c60b1e0dbae85e.zip

The scroll wheel crafts at the auction house once there is nothing left to buy.

- With the auction house and your profession window both open, the wheel (and the step key) now goes buy, then
  craft, then post. Before, at the auction house it only bought or posted and said "nothing to buy now" on every
  tick, even with crafts ready.
- When there is truly nothing to do, chat says so once every 5 seconds instead of on every wheel tick, and says
  why nothing can be crafted (or to open the profession window).

Watch for: one wheel tick crafting the whole stack of a step (e.g. all 40 Bolts of Woolen Cloth), as the game's
Create All does.
Not tested in game. Saved settings: unchanged.

## 0.12.5

Build: https://github.com/usshadowop/crafting_buddy/archive/e890dbd778da9afc73972f4179c5696f94c764cd.zip

Fixes the Lua error at vendors (Order.lua:507, GetMerchantItemInfo).

- This client reads a vendor's items with C_MerchantFrame.GetItemInfo; the old GetMerchantItemInfo fails here.
  Crafting Buddy now uses the new call everywhere it reads a vendor: the vendor auto-buy, reading vendor prices,
  and recording what you paid a vendor (for the cost of your crafts).

Watch for: at a tailoring supplies vendor, the thread and dye the queue needs bought by themselves, with a chat line.
Not tested in game. Saved settings: unchanged.

## 0.12.4

Build: https://github.com/usshadowop/crafting_buddy/archive/678fc381dba69e17a88c9a6cccfa568eb995245a.zip

Buying no longer waits on "another addon is using the auction house".

- The "another addon" was not Crafting Buddy's own price reader (its requests are marked as ours). It is most
  likely Item Sniper's background reads, which keep running while the auction house is open even with its windows
  closed (its enchanting materials are read every 15 seconds, for one). Each one made Crafting Buddy wait 3 seconds.
- Now the Buy press and the shopping order's own reads wait only for the auction house's throttle and for Item
  Sniper's actual sniping scan, not for other background requests. The price reader still stands back for them.
- When Crafting Buddy does wait on another addon, chat names it and the request, e.g. "ItemSniper is using the
  auction house (SearchForItemKeys)", so we can see who it is.

Watch for: the name in a "waiting" message, if one still shows; tell me what it says.
Not tested in game. Saved settings: unchanged.

## 0.12.3

Build: https://github.com/usshadowop/crafting_buddy/archive/cfebe4a56c1a9cb03ec74f31bab373d0047f75aa.zip

Bags in your bag slots are not counted as stock.

- The game's item count includes a bag you are using in a bag slot, and anything you wear. Crafting Buddy now
  leaves those out everywhere it counts what you have: stock, the Selling window, what the queue still needs,
  and "Have" in the windows. Only loose items in your bags (plus bank, mail and your auctions, as before) count.

Watch for: a crafted bag you are using no longer counting toward its stock target, so restocking may queue one more.
Not tested in game. Saved settings: unchanged.

## 0.12.2

Build: https://github.com/usshadowop/crafting_buddy/archive/3a2f611aec9ac2a1c0cd679c9e8d54125e28bc8a.zip

Buying no longer sticks on "Reading the listings of ...".

- The order re-read an item with a "refresh", which only works while the game still holds that item's last
  search. Once the price reader or another addon had searched something else, the refresh got no answer and the
  order waited for good (seen with Wool Cloth). Now it refreshes only when the game says it holds the results,
  as Item Sniper does, and otherwise sends a fresh search.
- A read with no answer in 5 seconds is sent again as a fresh search. After two with no answer, chat says so and
  the order moves on to the next item, coming back to that one a minute later.
- Pressing again while a read is out no longer sends another read (that only restarted the wait). Chat says
  "still reading" instead.

Watch for: the Buy button moving past "Reading the listings" within a few seconds. If an item still gets "no
answer from the auction house twice", tell me which one.
Not tested in game. Saved settings: unchanged.

## 0.12.1

Build: https://github.com/usshadowop/crafting_buddy/archive/0af865e65db21fd4eaff1f560b8d04a8685e7c2c.zip

Ticked recipes outside your filters are marked, and saved settings are checked when the addon loads.

- A ticked recipe always stays in the main window (it is on the queue), even when it does not pass Min profit,
  Min rate, Max cost or the other filters. That is why a losing recipe still showed under "Min profit 10s". Now
  such a recipe has a "!" and an orange name, and its tooltip says it is outside your filters. Untick it to drop it
  from the queue and the list.
- When the addon loads it checks every saved setting: a number saved as text is read as a number, a value below
  or above its limits is brought inside them, and anything that cannot be read goes back to its default. Your
  "10s" was saved correctly; this is a guard for the future.

Watch for: orange "!" recipes in the main window; untick the ones you do not want.
Not tested in game. Saved settings: no new ones; bad values are mended.

## 0.12.0

Build: https://github.com/usshadowop/crafting_buddy/archive/e391def1c769b6b3af80e1ac1ff7456a519030d9.zip

Vendor mats are bought by themselves when you open a vendor.

- When a vendor opens, Crafting Buddy buys the reagents the shopping order says to buy from a vendor (thread,
  vials, dye) that this vendor sells, only as many as the queue still needs, and says in chat what it bought.
- Settings > Buying > "Buy vendor mats when a vendor opens" (on to start with) turns it off.

Watch for: that it buys the right number (the order's "To buy" column), and nothing when the queue needs nothing.
Not tested in game. Saved settings: one new option.

## 0.11.1

Build: https://github.com/usshadowop/crafting_buddy/archive/1f92ed14e0de9c9681e955eb83faf540646c1119.zip

Windows stack properly: the one you open or click is in front, and nothing shows through it.

- Every window has a solid background now (before, the rows of the windows behind showed through it).
- A window comes to the front when it opens and when you click or drag it. Each starts on a layer of its own, so
  their rows no longer mix.

Not tested in game. Saved settings: unchanged.

## 0.11.0

Build: https://github.com/usshadowop/crafting_buddy/archive/1312329dc326c125888ed77837d11ab40ce48dea.zip

Auto mode, and vendor mats from the auction house when you allow it.

- Auto mode (Settings > Stock, off to start with): every recipe the main window shows with its filters as they are
  set (station, Min rate, Min profit, Max cost, Can make now, Skill-ups only, I hold the output; hidden recipes
  left out) gets "Auto mode: keep this many of each" (3 to start with) as its stock target. When one starts to pay
  under your Selling minimum, its crafts go on the queue by themselves, and the next step (key or scroll wheel)
  buys the mats, crafts and posts. When it stops paying, or the filters leave it out, its restock goes (crafts
  already started stay). A target you set for an item by hand wins over the Auto count. The Stock window marks
  Auto targets and counts the ones waiting until they pay.
- "Buy vendor mats here over the vendor price" (Settings > Buying, off to start with) with "Up to % over the vendor
  price" (25 to start with): the order may buy thread, vials and other vendor-sold mats at the auction house up to
  that much over the vendor's price, so you need not leave the auction house. Unticked, it stays as before: one
  copper under the vendor's price, else "buy from vendor".

Watch for: Auto mode with loose filters can queue a lot; set Min profit or Min rate in the main window to keep it
to what sells. Not tested in game. Saved settings: four new options; nothing older changed.

## 0.10.0

Build: https://github.com/usshadowop/crafting_buddy/archive/c5700ce4f7d73830987ec8d5c860e6406cc38d91.zip

Stock targets with restocking by themselves, and one key (or the scroll wheel) for the next step: buy, craft or post.

- The "Stock" button (main window, or `/cb stock`) opens the Stock window. Type an item your recipes make and how
  many to keep, then Set (or `/cb stock Bolt of Mageweave 5`; 0 removes it).
- Stock counts your bags, bank, what you bought that is still in the mail, and your own auctions of it (read when
  you open the auction house and after each post; sales and returns are counted in between).
- When stock falls under the target (after a sale), and the item still pays under your Selling minimum (Minimum
  profit % / gold, or just above cost with that box ticked), the crafts to make up the difference go on the queue
  by themselves. The shopping order then lists the materials, and the crafting window the crafts. An item that no
  longer pays is not restocked; the Stock window says why.
- The next step: a key (Key Bindings > AddOns, or `/cb stepkey <key>`), or the scroll wheel (an option, on to
  start with). At the auction house it buys the next reagent, or posts the next crafted item when there is
  nothing to buy (only with the Selling window ticked). With a profession window open it makes the next craft. One
  action per press, as before.

Watch for: Item Sniper also uses the scroll wheel at the auction house; whichever addon set it last has it. If the
wheel does the wrong addon's thing, untick "Scroll wheel does the next step" here or Item Sniper's wheel option.
Not tested in game. Saved settings: two new options (Restock to the stock targets, Scroll wheel does the next
step); per character, the stock targets and your own auctions as last read.

## 0.9.0

Build: https://github.com/usshadowop/crafting_buddy/archive/80d859240c538d2133869302d3fa8a2084b6391d.zip

The Selling window is an option now, off to start with.

- Settings > Selling > "Selling window (post crafted items)": unticked, there is no Selling button on the main
  window, and `/cb post` and the Post key only say that it is off. Tick it to try posting.

Not tested in game. Saved settings: one new setting (off).

## 0.8.1

Build: https://github.com/usshadowop/crafting_buddy/archive/2121851ac8019a5fb3112341ee0bec2f1507515a.zip

Windows remember where you left them and whether they were minimized.

- Every Crafting Buddy window keeps its place when you drag it, and its folded (minimized) state, across /reload
  and logins.

Not tested in game. Saved settings: a new windows table (where each window is).

## 0.8.0

Build: https://github.com/usshadowop/crafting_buddy/archive/c0d2329f24ebf9d3df423342145820dc691641b1.zip

Crafting Buddy posts what you crafted, never under your minimum profit; every window can be minimized.

- The "Selling" button (main window, or `/cb post`) opens the Selling window: every item your recipes make that is
  in your bags, with what it cost you (the ledger, first in, first out), the lowest listing, the price it would
  post at (a copper under the lowest), your minimum, and whether it will post.
- The Post button (or a key: Key Bindings > AddOns > Crafting Buddy, or `/cb postkey <key>`) makes one post per
  press: all the units in your bags of the next item that may be posted (one piece of gear at a time). The window
  reads each item's lowest price first (press again if it says it is reading).
- Settings, under Selling:
  - Minimum profit % (20 to start with): posts only when what you get after the house's cut is at least that much
    over the cost.
  - Minimum profit (gold): the same as a gold amount per item. With both set, both must be met.
  - Post at anything above cost: ticked, posts whenever you get more than the cost after the cut.
  - Liquidate: post at any price: ticked, posts everything at the lowest listing less "Liquidate: cut %" (10 to
    start with), with no minimum and no cost needed. If the game warns that the price is very low, it confirms.
  - Auction length: 2, 8 or 24 hours (24 to start with).
- Items made or bought before Crafting Buddy have no cost in the ledger: they are not posted (except when
  liquidating) until `/cb cost <item> <price>` sets one.
- Every window has a "-" button next to the X: it folds the window to its title bar ("+" opens it again). Windows
  are dragged anywhere on them, as before.

Watch for: that the price posted is a copper under the lowest listing, and that nothing posts under your minimum.
With nothing listed it posts at the usual price (or TSM's market value). Not tested in game. Saved settings: six
new settings (Selling); nothing older changed.

## 0.7.0

Build: https://github.com/usshadowop/crafting_buddy/archive/0e5de77ebccb17afeede427f2e5319c1a0e144ca.zip

Read every is in seconds now, and a new Auto read tick box reads prices constantly.

- "Read every (seconds)", under Prices in the settings: 5 seconds at least, 600 (10 minutes) to start with. A
  value you had set in minutes is turned into seconds (3 minutes becomes 180).
- "Auto read (constantly, as fast as it can)": off to start with. While the auction house is open, the next read
  starts as soon as one ends. It still sends one request every 1.5 seconds at most, and still waits while Item
  Sniper scans, another addon uses the auction house, or you use the game's auction house window. A read of 500
  items is five requests, about 6 to 8 seconds.

Watch for: with Auto read on, Item Sniper's own searches and posting by hand get fewer free moments at the gate
(the reader stands back, but it takes every free slot). Not tested in game. Saved settings: Read every moved to a
new setting in seconds (the old one in minutes is converted and removed); a new Auto read setting.

## 0.6.0

Build: https://github.com/usshadowop/crafting_buddy/archive/b098e66a10b20a84c1c2365fd97593af436f4558.zip

A minimap button, with an option to show or hide it.

- The button sits on the edge of the minimap (the Crafting Buddy anvil icon). Left-click opens or closes the main
  window, right-click opens the settings. Drag it along the edge to move it; it stays where you put it.
- Shown to start with. "Show the minimap button" (settings window and Options > AddOns, under Minimap) or
  `/cb minimap on|off` hides or shows it.

Watch for: that it does not sit on top of Item Sniper's button (it starts a little further round; drag it if it
does). Not tested in game. Saved settings: two new settings (shown or not, where it sits).

## 0.5.0

Build: https://github.com/usshadowop/crafting_buddy/archive/454dad338291d1aff42590bbcef25add5bda43b8.zip

Crafting Buddy records your crafting sales itself and shows sales and profit in its own window.

- Sales: when you take the gold of an "Auction successful" mail (one by one or with Open All), the sale is
  recorded with its price, the house's cut and the cost of the units sold (first in, first out from the ledger).
  Only items it knows count: outputs of any of your characters' recipes, and items it has in the ledger. It works
  whoever posted them (Item Sniper, by hand, another addon) and whether Item Sniper is installed or not. Chat says
  what each sale made.
- Posts by anyone are counted when the house takes them, with their deposit. Expired and cancelled auctions are
  counted when you take them from the mail, with the deposit lost (an estimate: the average deposit of that item).
- The "Stats" button (or `/cb stats`) opens Sales and profit: per item, made, posted, sold, came back, average price,
  your sale rate, after the cut, cost, deposits lost and profit, over 7, 30, 90 days or all. Headings sort. Export
  gives one line per sale to copy into a spreadsheet.
- The main window's "My rate" column now shows your own sale rate: units sold / units posted, last 30 days.
- A sale whose units have no price in the ledger (made or bought before Crafting Buddy) shows "?" for cost and
  profit until `/cb cost <item> <price>` sets one.

Watch for: a sale counted twice or not at all (tell me which mail). Not tested in game: all of it, in particular the
names in the invoices matching the items. Saved settings: a new sales table; nothing older changed.

## 0.4.0

Build: https://github.com/usshadowop/crafting_buddy/archive/873cdff7a92fc1d2561f08776324163976d75caf.zip

Crafting Buddy crafts the queue, one key press at a time, and knows what each crafted item cost.

- The "Crafting" button (main window or shopping window, or `/cb craft`) opens the crafting window: first what is to
  be made first (bolts and other intermediates the plan makes rather than buys), then the queued recipes. Each line
  says how many are left, how many the bags allow, and "ready", "open Tailoring" or which reagent is short.
- It opens by itself when you open a profession that has something to make (an option).
- The Craft button, a key (Key Bindings > AddOns > Crafting Buddy, or `/cb craftkey <key>`), or the scroll wheel
  while both the crafting window and a profession window are open (an option; the wheel goes back to the camera
  when either closes) makes the next craft: as many as are still to make and the bags allow, in one go.
- Every craft of a known recipe is counted, also the ones you make in the game's own window: the queue counts it
  (a recipe leaves the queue when all its crafts are made), and the ledger takes its reagents out first in, first
  out and records the output at what they cost. Reagents bought before Crafting Buddy have no price in the ledger:
  they are valued at today's price and the lot is marked as partly a guess (`/cb cost` sets a price).
- A key to open and close the main window.

Watch for: whether a press crafts at all (if nothing happens, tell me: the game may want its own window's button),
whether each craft is counted once (watch the Left column). Not tested in game: all of it. Saved settings: two new
options (Scroll wheel crafts, Open with the profession window).

## 0.3.0

Build: https://github.com/usshadowop/crafting_buddy/archive/17617f9b1279ccb1e3dfbb38ec152067ec543ee2.zip

Crafting Buddy buys the reagents your queue needs, one purchase per press, and remembers what each one cost.

- The "Shopping" button on the main window opens the order: every reagent the queue still needs, after what you
  hold in bags, bank and the mail, with intermediates made from cheaper parts listed under "Make first". It opens by
  itself when you open the auction house and the queue needs something.
- Each line has a cap: the most it pays a unit. The cap comes from an equation you set in the options (Buying, Buy
  at most; `Usual*1.25` by default, where Usual is the item's usual lowest price over the last three days, or TSM's
  value until there are readings). A reagent a vendor sells is capped one copper under the vendor's price, and is
  never bought at the auction house at or over it: those lines say "vendor", and the order window's "Buy vendor
  items here" button buys them at an open merchant.
- The Buy button (or a key: Key Bindings > AddOns > Crafting Buddy, or `/cb bind <key>`) makes one purchase per
  press, of the next line: the units listed at or under its cap, all at once. It reads the listings beforehand, so a
  press only buys. If the game's quote comes back over the cap times the units (someone bought the cheap ones), it
  cancels and says so. Gear and other non-stacking items are bought one at a time, the cheapest under the cap.
- It never buys in the background and stands back the same way the price reader does (Item Sniper scanning,
  another addon's search in the last 3 seconds, your hand in the auction house window): the press then says why.
- Reagent ledger: every reagent bought at the auction house or from a vendor is recorded as a lot (units and price),
  and used first in, first out. `/cb cost <item> <price>` sets a price for reagents you already held. Crafting
  will use it from 0.4.0.
- A coin sound plays after a purchase (an option; never the whisper sound).

Watch for: the cap the order shows before you press; whether the quote check cancels when it should. Not tested in
game: all of this, the key binding included. Saved settings: new options (Buy at most, Coin sound after each purchase), a new ledger
table, and the units in the mail are now counted per character.

## 0.2.0

Build: https://github.com/usshadowop/crafting_buddy/archive/32b7dbfcbd078e1d65475d5661b040bf07d10205.zip

Crafting Buddy reads auction house prices itself, keeps three weeks of them by the hour, and draws a heat map.

- While the auction house is open, it reads the lowest price and the units listed of every reagent and every output
  of your recipes: 100 items a request, so a few requests for everything. Again every 10 minutes while the house
  stays open (Read every, in the options). `/cb read prices` reads at once. The line at the top right of the main
  window says how far it got, or what it is waiting for.
- It stands back: never while Item Sniper is scanning (once Item Sniper offers `ItemSniper.IsScanning()`), never
  while any other addon has sent something in the last 3 seconds (it watches every auction house call, so this
  works with today's Item Sniper too), and never while your mouse or keyboard is in the game's auction house window
  or you searched, bought, posted or cancelled there in the last 10 seconds.
- Prices are now: Crafting Buddy's own reading or Item Sniper's, whichever is fresher (under 30 minutes), then TSM,
  then an older own reading, then the vendor when cheaper.
- History: per auction house (faction and neutral apart), per item, per hour: the lowest price, the average of the
  lowest, the most units listed. Kept 21 days, then dropped.
- Heat map: ctrl-click a recipe, or `/cb heat <item>`. Days down, hours across, green cheap, red dear (or by units
  listed). Under it, the cheapest and dearest hour of the day; the recipe tooltip shows that line too.

Watch for: like any addon search, a reading replaces what the game's Browse tab lists at that moment (it waits
while you use the window). Not tested in game: the reader, the item keys it builds (it learns each item's key level
from the first answer), the stand-back. Saved settings: two new options (Read prices, Read every);
`CraftingBuddyPricesDB` now holds readings and history.

## 0.1.0

Build: c6370c8, https://github.com/usshadowop/crafting_buddy/archive/c6370c825145bc48b17649fa500fb27c8f496d8a.zip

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
