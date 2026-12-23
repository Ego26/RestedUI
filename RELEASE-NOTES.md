## v1.12.0 — finished means finished

This release grew out of playing 45-46 Tanaris again and again.
RestedXP kept jumping ahead to Feralas, opening a guide in the middle
skipped quests that were still open, and nobody could say whether the
guide was really done. RestedUI now checks what your game knows: where
a guide is still open, when it is finished, and what is left to tidy
up at its end. Every new part can be turned off in the settings.

### Added

- **The guide menu shows how far you are in every guide.** A check
  mark when you have turned in all of its quests, otherwise how many
  are still open. Hover a guide to see which quests are missing, with
  their names in your game language. Quests that aren't meant for your
  class, race or season don't count, nor do dungeon quests you switched
  off in RestedXP.
- **Older guides open where something is still open.** RestedXP only
  checks from the step you were last at, so a guide with an open quest
  further back looked finished and the next one loaded straight away.
  A guide you pick in the menu now starts at the first step with a
  quest you can still do. A turn-in for a quest you never took, or a
  follow-up whose pre-quest you never did, doesn't send you back to the
  start. RestedUI knows pre-quests from Questie, or from RestedXP's
  quest data where it has some. When you finish a guide while playing,
  RestedXP moves on by itself as before.
- **A finished guide says so.** Instead of its last step, the window
  shows "Guide finished" in the middle: which guide comes next, "View
  steps" for the step list, and a link to send RestedXP feedback on the
  guide. "Next guide" waits at the bottom. The view stays after a
  reload, on its tab, and when RestedXP would otherwise skip through
  the whole guide and load the next one.
- **Clean up when you finish a guide.** The finished view shows a slim
  "Clean up" bar for everything that belongs to the guide: leftover
  quest items whose quest you have turned in, quests none of the coming
  RestedXP guides continues, and finished quests none of them turns in,
  with who takes them and where. Deleting an item or abandoning a quest
  always asks first. Dungeon keys, parts for later quests and anything
  a coming guide still needs are never offered.
- **The step list shows which steps are still open.** Click "Step X of
  Y": done quest steps are grey with a check mark, open ones stay
  bright, also when they lie behind you. The heading counts the open
  steps.
- **"You're already there" on travel steps.** When a step only takes
  you somewhere by hearthstone or flight and you're already in that
  zone, the step says so and offers "Skip the trip". In 43-44 Tanaris
  the guide used to send you to Theramore just to fly back.
- **Empty bank steps are skipped.** Each item line of a bank step shows
  whether you carry the item. If you carry none of the items to put
  away, the guide moves on and you don't walk to the banker for
  nothing.
- **More keys, in their own entry.** RestedUI now sits right next to
  RestedXP under Options → Key Bindings, with four new keys: "Toggle
  guide window", "Next step", "Previous step" and "Choose a guide".
  They do what the buttons in the window do and are unbound until you
  set them.

### Fixed

- **Names in the guide come from your game.** Translated guides often
  keep English names, like "[Roc Gizzard]". Items and quest names now
  show what your game calls them, wherever it is clear which one is
  meant.
- **Your place in a guide survives a reload.** RestedXP sometimes reads
  a guide in a different version after a reload and lost the step you
  were on, which in 45-46 Tanaris ran you from step 38 to the end and
  on into Feralas. RestedUI now remembers the step by its content and
  puts you back on it.
- **The flight map always marks where to fly.** It now marks the
  destination the first time you open it, and when you haven't learned
  the guide's destination yet, it marks the flight point the guide
  names instead, like Thalanaar instead of Feathermoon.
- **The hearthstone counts the real way from your home.** With your
  hearthstone in Theramore and Gadgetzan as the goal, RestedUI now
  counts the flight from Theramore instead of sending you by tram and
  ship.
- **Walking past a tram entrance or a portal no longer counts as
  boarding.** The arrow only says "On the way to Ironforge" once you
  are actually inside.
- **Step dots on the world map stay where they belong while you zoom,**
  and a dot that holds several steps shows the number of the step that
  is really there.
- **Smaller things:** the line on the small map starts at your arrow
  while you walk, items in a bank step show their tooltip, the minimap
  button also hides the line on the world map, "Up next" no longer
  shows empty steps, and the progress bar lost the line through its
  middle.

## v1.11.1 — the right place, the right face, the right page

Three fixes for things that didn't match: the small map, the NPC
portrait and the page names on the shopping list.

### Fixed

- **The small map in the step card shows where the arrow is leading
  you.** When a step names more than one place, it used to show the
  first one, so in one step it pointed east to Rog'mar while the arrow
  and the world map led west to Sergeant Riftan. It also follows the
  arrow when it moves on within the step. Steps you page through with
  Back still show their own place.
- **The NPC portrait no longer shows the creature of an earlier step.**
  When the game didn't know the step's NPC yet, the old model stayed in
  the frame, so "Venture Co. Foreman" appeared as a blue raptor until
  the next reload. Now the portrait stays empty for a moment and loads
  the right model as soon as the game has it.
- **Stranglethorn pages on the shopping list say which page they are,**
  like "Ch. 1 · Page 4". All of them share the same long name, so every
  row read "The Green Hills of…" and you couldn't tell which one was
  missing. The full name is still in the tooltip.

## v1.11.0 — Stranglethorn pages on the shopping list

### Added

- **The shopping list covers the pages of "The Green Hills of
  Stranglethorn".** The guide only names them in text ("Chapter 1
  requires: Pages 1, 4, 6, 8"), so the list stayed away. Now, with that
  step running, the Auction House lists every page the guide names, and
  pages already in your bags or your bank are checked off. Open your
  bank once first so the game knows what is in it. A click on a chapter
  line lets you pick one of its pages to search for.

## v1.10.0 — the Focus view follows your settings

The small bar of the Focus view now listens to the same sliders as the
guide window, and a right-click on it brings up the settings.

### Added

- **Right-click the Focus bar for the quick settings.** They open right
  next to the bar, so you no longer have to go back to the guide window
  to change something. Can be turned off under All settings → Window
  ("Right-click on the focus bar").

### Fixed

- **The Focus view follows scale, font size and opacity.** Before, the
  bar always kept the same size and the same background, and a larger
  font was cut off until the next step. Now it changes with the sliders
  right away and stays where you put it when you scale it. At 100%
  opacity its background is now fully solid, like the window's.
- **The quick settings close when you switch to the Focus view** instead
  of staying behind on their own.

## v1.9.1 — a number on every spot, flight points as your game names them

Two things you pointed out: quests that can be found in several places
now show the step number at each of them, and flight points use the
names from your own flight map.

### Changed

- **Every spot of a step carries its step number on the map**, the way
  RestedXP does it. When a quest says it can spawn in several places,
  each place now shows the number, not just the first one. Patrol
  rounds keep a single number, so a long round doesn't fill the map
  with the same digits.

### Fixed

- **Flight points carry the names your game shows.** On a German client
  the arrow, the flight bar and the map said "Darkshire, Duskwood" or
  "Menethil Harbor"; now they say "Dunkelhain, Dämmerwald" and "Hafen
  von Menethil", while places the game itself leaves in English, like
  "Stormwind, Elwynn", stay that way. Flight points you haven't learned
  yet keep their English name until you do.

## v1.9.0 — shopping at the Auction House, flights to where you land

When a step asks you to buy something, you no longer type item names into
the Auction House search. And the route takes the way the guide intends:
one flight to where you land, then over the pass instead of the mountains.

### Added

- **Items in a step are clickable.** Point at one to see its tooltip, as
  anywhere in the game, and shift-click it to link it in chat. With the
  Auction House open, a click searches for it there, so "Smoked
  Sagefish" is one click away. A line that names several items, such as
  "Minor Wizard Oil and Smoked Sagefish", lets you pick which one. Can be
  turned off under All settings → Window ("Clickable items").
- **Shopping list at the Auction House.** When a step asks you to buy
  something there, a small list appears next to the Auction House: each
  item with how many you have ("5/20") and a Search button. Click a row
  to search, shift-click it to link the item in chat. Items you already
  have enough of get a check mark. The list only shows up for steps that
  ask you to buy at the Auction House, follows the guide when the step
  changes, and closes with the Auction House. Can be turned off under
  All settings → Window ("Shopping list at the Auction House").

### Fixed

- **Flights with stops on the way.** At the flight master in Aerie Peak
  the arrow said "Fly to Menethil Harbor" when you were really headed for
  Darkshire. You pick where you want to land and the game flies the
  stops by itself, so the arrow and the flight map now name the place
  you are going to.
- **The route follows the guide's own waypoints.** When a step puts a
  point in front of the goal, like the pass at the eastern edge of
  Duskwood on the way to Swamp of Sorrows, the route leads through it.
  Before, it flew you to Lakeshire and drew a straight line over
  mountains you cannot cross.

## v1.8.2 — a see-through window, working video links, bars that stay put

Fixes for what you reported after the last update: the opacity slider now
does what it says, "Click here" lines open their link again, and the
target and item bars stay where you drag them.

### Fixed

- **Opacity fades the whole window.** Until now the slider mostly faded
  the frame around the cards, while the cards, tabs, buttons, progress
  bar and map stayed as they were. Now all of them follow the slider.
  Text and icons stay fully readable, and the cards keep a fine light
  outline, so you can still tell them apart at low opacity. The slider
  starts at 20%, the lowest setting.
- **"Click here" lines work again.** Some steps carry a link, such as the
  video that shows the way into the Ruins of Lordaeron. With RestedUI the
  click did nothing. Now it opens RestedXP's own window with the link
  ready to copy, and pointing at the line tells you so.
- **Active Targets and Active Items stay where you put them.** A bar you
  had dragged still moved whenever the guide window got taller or
  shorter, for example when you collapsed and expanded it. Now it stays
  in place, also after a reload. Right-click its title to dock it under
  the window again.
- **The NPC star finds NPCs the game names differently.** In Booty Bay
  the guide says "Captain Aransas" and the German game "Kapitänin
  Aransas", and the star said she wasn't nearby while she stood right
  there. RestedUI now learns the name the game uses: point at the NPC
  once, click or talk to them, and the star finds them from then on, on
  every character.

## v1.8.1 — flights that pay off, and a tidier map

A small update for the route. It now flies whenever that gets you there
faster, and the map shows only the way you actually take.

### Fixed

- **The route flies whenever it is faster.** Until now a flight also had
  to save at least a minute and a quarter of the walking time, except
  right at the flight master. So in Booty Bay, on the way to Hemet
  Nesingwary, the map switched between the flight to Sentinel Hill and
  the long walk north every few steps. Now it flies from anywhere in
  Booty Bay. If you'd rather only fly for a bigger saving, set "Fly if it
  saves at least" under All settings → Navigation; it now starts at 0 s.
- **No extra line on routes with a flight.** The map drew a second line
  from the flight master straight to your goal. It belonged to the
  step's further waypoints, which now start at the goal. While the arrow
  points at a flight master or a dock, the goal line under the arrow,
  the "On the side" highlight and the numbered map dots stay with the
  step you are heading to.

## v1.8.0 — quests you can't take yet, and a quieter flight

Sometimes a guide sends you to a quest giver who has nothing for you yet.
RestedUI now tells you why, and what to do first.

### Added

- **"Not available yet" card.** Now and then a guide asks you to accept a
  quest whose pre-quests are still in your quest log instead of turned in,
  so the quest giver has nothing to offer. RestedUI now shows a card that
  reads like a small step: which pre-quests to turn in first and to whom,
  each marked "to do" or "ready", and then where to accept the quest. Once
  a pre-quest is ready, "Guide me" takes you to the turn-in. "Accept
  later" lets the guide carry on, and when a later step needs the quest,
  RestedUI shows you where to pick it up. Needs Questie or QuestieDB,
  which know the pre-quests. It covers all 15 places in the RestedXP
  guides where this happens, "Step One: Rock" in Riverglades II among
  them.

### Fixed

- When a guide sends you on a flight to the place your hearthstone is set
  to, RestedUI now suggests the hearthstone instead, as it already did for
  boats and zeppelins. Only when the guide doesn't need the hearthstone
  itself soon.
- RestedXP's own flight timer no longer floats at the edge of the screen
  while you fly. RestedUI already shows the flight time in its window.
- The opacity slider shows a percentage again ("40 %") like the other
  sliders.

## v1.7.0 — guide tabs, a Blizzard look, your own font and arrow color

The biggest update so far. Keep several guides open side by side, give
RestedUI the game's own look if you prefer it, and read the guide window at
a glance. The arrow and the map also know more about boats, flights and
your hearthstone.

### Added

- **Guide tabs.** Tabs above the progress bar keep several guides open at
  once, for example your leveling guide next to a dungeon. Click a tab to
  switch; every guide carries on where you left it. "+" opens another
  guide, "×" closes one, and "»" lists the tabs that don't fit. Each
  character keeps its own tabs. "Guide tabs" under All settings → Window
  turns them off.
- **Blizzard look.** RestedUI can fit in with the game's standard
  interface: dark tooltip background, grey frames, gold headings, red game
  buttons and checkboxes. Switch between Modern and Blizzard under "Look"
  in the gear menu. Modern stays the default.
- **Choose the font.** "Font" in the gear menu picks Inter, Friz Quadrata,
  Arial Narrow or any font another addon shares. Only fonts that can show
  every letter RestedUI writes in your language are offered. The change
  shows at once.
- **Arrow color and sizes.** Give the arrow any color you like; it still
  turns green when you arrive. In the Modern look, color fields open
  RestedUI's own color picker. Window scale and arrow size now go from
  10 % to 200 %, background opacity from see-through to solid, and every
  slider acts while you drag. The window and the arrow stay in place while
  they shrink or grow.
- **Flight time in the guide window.** While you fly, a slim bar shows
  where you're headed and how long until you land. RestedUI learns the
  time of every route you fly and uses it for route planning too.
- **Your experience on grind steps.** When a step asks you to grind to a
  certain amount of experience, a gold bar under the task shows where you
  stand, and after your first kill about how many mobs are left.

### Changed

- **A guide window you can read at a glance.** Three blocks, always in
  the same order: "Now", "On the side" and "Up next". Tasks sit under
  their quest, held together by a stripe in the quest's map color. "On the
  side" now sits below the current step; "On the side at the top" brings
  back the slim bar.
- **One set of settings for all your characters.** RestedUI has its own
  profiles again, separate from RestedXP. A "Default" profile applies to
  every character, so a new one starts with your settings. A card on new
  characters lets you keep them or start an own profile.
- **Boats, flights and the hearthstone.** "Take the boat to Booty Bay"
  shows the crossing as a dashed line across the sea. If the boat goes
  where your hearthstone is set, the arrow suggests the hearthstone
  instead while it's ready. When the guide
  says "Hearth to …" but your hearthstone is set somewhere else, the
  window tells you and the arrow leads where the guide continues.
- **The arrow leads to the step you are doing**, not to an "On the side"
  goal RestedXP puts first. "Arrow leads to the current step" brings back
  RestedXP's choice.
- **"Go" leads you all the way to the NPC**, and **"Before you leave"**
  stays until it's done or you dismiss it. NPCs that walk around show
  their route as a dotted line, and the arrow follows it.
- **Names in your game language.** Translated guides often keep English
  names. RestedUI now shows NPCs, enemies and items in your game language,
  objects too with Questie; names it can't match for sure stay as written.
- **Less work in the background.** RestedUI reads your bags only when
  they change, keeps the minimap lines still while you stand, and redraws
  the window once when RestedXP reports several changes at once.

### Fixed

- **Map dots stay sharp and never overlap.** Steps at the same place
  become one stacked dot like in RestedXP; hover it to see every step,
  click it to pick one. Browsing steps in the window moves the dots along.
- **In combat** the route on the world map and the minimap no longer
  hangs where the fight began; it comes back as soon as the fight ends.
- On a guide's last step, "Next" turns into "Next guide" even with a
  leftover side step.
- Previews of later steps no longer say "Loading …" forever.
- The scroll bar no longer stays behind, a see-through window no longer
  shows a lighter box inside, and the list's fade edges no longer darken
  the window border.
- RestedXP's own window and arrow scale sliders now say that they only
  size RestedXP's hidden frames, and point to RestedUI's own sliders.
- RestedXP's welcome window no longer pops up on new characters.

## v1.6.0 — three views, tick off by click, a shorter gear menu

Most of this update comes from a comment on CurseForge: a smaller window
for those who want more of the game in view, and less said twice. Thank
you for writing it.

### Added

- **Three views: Normal, Compact and Focus.** Pick one under "View" at the
  top of the gear menu. Compact keeps only "On the side", the current step
  and its map in the window. Point at the window and the title and
  progress bar appear above it, "Up next" and the buttons below it,
  without moving the step. Focus is the old focus mode: just the slim bar
  with the task and the arrow. Its key binding and `/rui focus` still work
  and take you back to the view you came from.
- **Tick off tasks with a click.** Every task in the current step and in
  "On the side", and every step under "Up next", has a circle in front of
  it. It ticks itself as soon as the game sees the task done; click it to
  tick a task by hand, the same as RestedXP's check boxes, and click again
  to take the tick back. Done objectives now stay ticked in their place
  instead of folding into one line.
- **Switch off the NPC portrait.** "NPC portrait" under All settings →
  Window hides the 3D portrait in the step card; the card gets shorter.

### Changed

- **Focus mode says everything once.** The guide window now disappears in
  focus mode. The bar at the top shows the current task, the arrow shows
  the way without repeating it. Click the bar to bring the window back.
- **A shorter gear menu.** It now holds only what you change on the go:
  view, font, scale, opacity, "Up next" steps, "On the side", the arrow,
  the route on the map and the window lock. Everything else is under "All
  settings".

### Fixed

- **Tooltips in the gear menu no longer cover the entries below.**
- **Step numbers on the map no longer run together.** Waypoints of the
  steps you are on are now numbered circles too, with a tooltip. When one
  sits on the same spot as a step under "Up next", the two circles stand
  side by side instead of reading as "6866".

## v1.5.0 — the next steps back on the map, "On the side" folds up again

A few changes after the first days with 1.4.0.

### Added

- **The next steps on the map.** The steps under "Up next" now show on the
  world map as gold circles with the step number inside, as they did with
  RestedXP's own map pins. Hover one to see what the step is about; click
  it to preview the step in the guide window. As many as "Up next" shows.
  Switch off "Next steps on map" under Navigation.

### Changed

- **"On the side" folds up again on the next step.** Opened, the list could
  push the new step out of the window. It now stays open while you're on
  the same step and folds back into the slim bar when you move on.
- **The step number is shown once.** The progress bar already reads
  "Step 38 of 94", so the line under the step title goes back to
  "Innkeeper · Desolace". Numbers stay under "Up next" and on the map
  waypoints.

## v1.4.0 — ready before you leave town, your group in view, and what you asked for

This update checks your bags and armour before the guide sends you out of
town, shows where your group is, and tells you when a quest needs more
reputation. Four of the changes come straight from your comments on
CurseForge. Thank you for writing them.

### Added

- **Before you leave.** When the guide is about to send you out of a town
  and your next target is far away, a short card lists what's still to do:
  armour at 31 %, only one bag slot left (with what your grey items would
  fetch), food and drink running low, ammo for hunters, new spells at your
  trainer. Things that are fine get a green line, such as your hearthstone
  being set here. Nothing to do, nothing shows.
- **"Go" takes you there.** Each line with an NPC in town (needs Questie)
  has a "Go" button: the arrow leads you to the nearest smith, innkeeper,
  vendor or trainer and returns to the guide once you've talked to them.
  While the card is open, a small note under the arrow names what's
  missing; click it to open the list. Switch it all off under Display
  ("Check before you leave"), or click "Fine as is" until you leave town.
- **Your group in the guide window.** In a party, a "Group" card shows each
  member with level and XP and where they are: "Same step", "2 steps
  behind", "1 step ahead" or "Other guide". Click someone behind or ahead to
  preview their step. On the same step, your tasks show how far the others
  are: "Uranov 15/30 · Mira 30/30". It uses what RestedXP already shares;
  RestedUI sends nothing itself, and RestedXP's own "Active Party Steps"
  window stays hidden.
- **Reputation you still need.** If a quest can only be turned in or
  accepted at a certain reputation, the step says so, checked against your
  own standing: "Needs Friendly with Gelkis Clan to turn in", a slim bar
  like the game's reputation bar, and "Your standing: Neutral 1200/3000 ·
  1800 to go". Once you get there, it turns green: "Gelkis Clan: Friendly
  reached". RestedXP's grind steps and reputation objectives get the same
  bar.
- **"On the side" at the top.** The tasks you can do along the way now sit
  in a slim bar at the top of the window, as in RestedXP. Folded up, it
  shows the quest names, the task the arrow is leading you to and how many
  tasks there are; click it to see them all. Switch off "On the side at
  the top" to keep the old place.
- **Easier to find: choosing a guide.** A small arrow after the guide name
  in the title bar shows that a click opens the guide list, and the gear
  menu now starts with a "Choose guide" button.
- **Step numbers are back.** "Step 38 · Innkeeper · Desolace" above the
  tasks, numbers in front of the steps under "Up next", and on the
  waypoints of the world map. Switch off "Step numbers" under Display.
- **The quest behind each task.** Objectives name the quest they belong to;
  click the name to open the quest in your quest log. Switch off "Quest
  names" under Display.

### Changed

- **Sharper icons.** Icons come in several pixel sizes and are shown at
  exactly the size they were drawn for on your screen, in slightly larger
  round badges. Small icons look crisp instead of pixelated or blurry.

## v1.3.0 — the whole journey, crossings on the map, a star that answers at once

The arrow no longer gives up at the first harbour. RestedUI now plans the
whole way to your target – ships, zeppelins, flights and portals included –
and draws it on the map.

### Added

- **The whole way, not just the next bit.** A target on another continent
  used to get "Target on another continent". Now RestedUI plans the entire
  journey, with as many changes as it takes: from Ironforge to Darnassus it
  takes you to Menethil Harbor, onto the ship to Auberdine, onto the next one
  to Rut'theran Village and through the portal up into the city.
- **Hearth, then sail.** If your hearthstone sets you down next to a harbour,
  the plan uses it for targets across the sea too: hearth first, then the
  ship or zeppelin.
- **Crossings on the map.** Ships and zeppelins are drawn as dashed lines, so
  you see at a glance where you walk and where you ride. The Azeroth map
  shows the whole journey across both continents.
- **Docks tell you where it goes next.** Hover a dock to see on which
  continent the journey continues; a click opens that map. Where you come
  ashore, the ring tells you where you arrived from.
- **The journey in the target's tooltip,** leg by leg with travel times –
  "1 Walk to Menethil Harbor · 1:20", "2 Take the ship to Auberdine · 4:00" –
  with the one you're on highlighted.

### Changed

- **Arrow off means no arrow.** Turning off "RestedUI arrow" no longer brings
  back RestedXP's arrow.
- **Arrow, route and areas are separate switches.** "Route on map" works
  without the arrow, so you can follow the line on the map and keep the
  screen free.

### Fixed

- **The star answers right away.** The "marked" or "mark removed" message
  after a click on the star or skull could stay silent. Now it appears the
  moment you click – once per click, in combat too.
- **Quest areas stay on the map** when you turn off the RestedUI arrow to
  use RestedXP's own.

## v1.2.0 — names as the game shows them, the Deeprun Tram, hearth with one click

RestedUI now calls NPCs and mobs what WoW Forever calls them, finds its way
through the Deeprun Tram, and lets you hearth straight from the arrow.

### Added

- **Hearth with one click.** When the arrow says "Use your hearthstone", it
  shows your hearthstone instead of a little house – click it to hearth. In
  combat the click waits until the fight is over.
- **The star tells you what it did.** A click on the star or skull confirms
  it: "Young Stranglethorn Tiger marked", or "Mark removed from …" when you
  click the same target again.

### Changed

- **QuestieDB is enough.** XP rating of detours, pre-quest chains and quest
  areas on the map work with QuestieDB on its own, just like with the full
  Questie.

### Fixed

- **Names as the game shows them.** WoW Forever names some NPCs differently
  from RestedXP's translation – "Ausgrabungsleiter Stormpike" instead of
  "Sturmlanze", "Caylais Moonfeather" instead of "Teldira Mondfeder". The
  star couldn't find them and the card showed the wrong name. RestedUI now
  asks the game, and uses its name for the star and skull, the card title
  and subtitle, quest givers, the arrow and the map tooltip. Portraits show
  up for these NPCs too.
- **Long NPC titles fit on the card.** A title like "Abgesandter des
  Scharlachroten Kreuzzugs" wraps onto a second line instead of running off
  the edge.
- **The arrow knows the Deeprun Tram.** Instead of "Target on another
  continent" it shows a tram and the way to ride – "Take the tram to
  Ironforge" – and on the right platform it points you to the exit. Ships
  and zeppelins show what you're riding as well.
- **No "Quest missing" for quests you can't get.** Quests of the other
  faction, another race or another class no longer show up as missing.
- **Portraits show up before you get there,** not only once the NPC is in
  sight.
- **Thin borders stay complete at any scale** – the gold frame around the
  portrait no longer loses its right edge.
- **The star says when no one is in reach** instead of the game's "You can't
  do that right now".

## v1.1.0 — hearthstone in the route, tidier steps, fixes for German games

The arrow now knows your hearthstone, the step card leads with what you
actually have to do, and a handful of things that went wrong in a German game
are fixed.

### Added

- **The hearthstone is part of the route.** When the guide says to hearth and
  your hearthstone is ready, the arrow turns into a hearthstone with "Use your
  hearthstone: Theramore" instead of sending you there on foot or by air.
  RestedUI learns where your hearthstone takes you, so it also knows how long
  the rest of the way is. Without a hearth step in the guide it suggests the
  hearthstone only when it saves a lot of time and the guide doesn't need it
  in the next few steps.

### Changed

- **Objectives first, guide text underneath.** Each quest objective is one
  line with its count on the right ("Hollow Vulture Bone 4/10"), and the guide
  text that belongs to it sits small underneath. Finished objectives fold into
  a single "5 objectives done" line; click it to see them.
- **"On the side" and "Up next" sit on cards** with the same background,
  icons and text size as the step above them.

### Fixed

- **The star finds the NPC in a non-English game.** It used to look for the
  English name and the game answered "You can't do that right now". It now
  uses the name in your game's language, and for the NPCs WoW Forever leaves
  in English it tries the guide's name as well.
- **"Run to" names the right zone.** RestedXP's German text sends you to the
  Teufelswald when the step means Duskwood; RestedUI now names the zone the
  step actually leads to.
- **Flying from a flight master you are about to learn.** Standing at an
  unknown flight master, the arrow used to send you on foot. Now it says to
  learn the flight point and fly, and a newly learned flight point counts at
  once instead of up to 45 seconds later.
- **Route and quest areas stay on the world map in combat,** OpenMap
  included.
- **RestedXP's yellow buttons are readable** in the guide import and the
  feedback form.

## v1.0.0 — first release

RestedUI gives the RestedXP guides of WoW Forever a modern interface. The
routes stay exactly as RestedXP wrote them; RestedUI changes what you see and
click.

### Added

- **A guide window that shows the step at a glance.** One card says what to
  do, whom to talk to and where, with the NPC's portrait and title and a small
  map of the way there. Below it come the next steps, and *Back* shows earlier
  ones without moving the guide.
- **An arrow that knows the way.** It shows distance and time left and plans
  the route over flight masters, boats, zeppelins, the tram and the portal in
  Darnassus, telling you where to change. It takes the flight whenever that
  beats walking the long way round. When the guide sends you to a side quest
  first, the line under the arrow says so.
- **In flight, the arrow becomes a flight icon.** It names your landing place,
  counts down to touchdown and already tells you what comes next, such as the
  ship waiting in Auberdine.
- **A route line on the world map and the minimap,** coloured by how you
  travel. It starts right at your character and moves with every step, runs
  through all the waypoints of a step and stops at the edge of the target
  ring; the time left counts the whole way.
- **A star on the NPC you need.** Click the star in the guide window, or press
  one key, and the NPC becomes your target with a star above its head; enemies
  get a skull. Set the key under Key Bindings › AddOns › RestedUI.
- **A quest check.** When a step wants a quest you never picked up, RestedUI
  notices before you get stuck, weighs the detour against what it is worth and
  recommends *Guide me* or *Skip*.
- **One settings window** for RestedUI and every RestedXP option, with quick
  settings behind the gear. Profiles follow RestedXP's.
- **Focus mode:** a slim bar with nothing but the current task.
- **One click hides it all.** A left-click on the minimap button hides the
  guide window together with the arrow, the map line and the focus bar, and
  brings them back together.

RestedUI needs RestedXP Guides. Questie is optional: with it, detours are also
rated by XP, pre-quest chains are followed and the map shows where quest mobs
and items are found.
