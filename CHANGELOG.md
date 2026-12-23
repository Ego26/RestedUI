# Changelog

All notable changes to RestedUI. German version: `CHANGELOG.de.md`.

## [Unreleased]

### Added

- Four new keys under Options → Key Bindings → RestedUI, all unbound
  until you set them. "Toggle guide window", "Next step" (does what the
  button at the bottom does: at the end of a guide it loads the next
  one), "Previous step" and "Choose a guide". Previous step and Choose a
  guide bring the window back, even from focus mode, and so does the
  window key while focus mode is on. They join the two keys that were
  already there, now named "Toggle focus mode" and "Mark the step's NPC"
  so the names fit the list.
- The guide menu shows how far you are in every guide: a check mark
  when you have turned in all of its quests, otherwise how many are
  still open. Hover a guide to see which quests are missing, with
  their names in your game language. RestedXP moves on to the next
  guide as soon as one is finished, and opening it again jumps
  straight ahead, so until now you couldn't check whether you had
  really finished 45-46 Tanaris. Quests that aren't meant for your
  class, race or season don't count, nor do dungeon quests you switched
  off in RestedXP. Parts of a quest chain that share a name are listed
  once, with their count. Turn it off under Settings → Window →
  "Progress in the guide menu".
- Older guides open without skipping anything. RestedXP only remembers
  the step you were at and checks from there, so a guide with an open
  quest further back looked finished and RestedXP loaded the next one
  straight away. A guide you pick in the menu now starts at the first
  step with a quest still open. An objective or turn-in only counts
  when the quest is in your log, and an objective only while it isn't
  done yet, so a turn-in for a quest you never
  took doesn't send you back to the start of the guide. The same goes
  for a quest whose pre-quest you never did, such as the follow-up of
  that turn-in, which you can't pick up then. RestedUI knows pre-quests
  from Questie, or from RestedXP's quest data where it has some. A tab keeps your place unless nothing is left after it. A guide that is really finished shows "Guide
  finished" instead of its last step, in the middle of the window with a checkmark emblem:
  which guide comes next, "View steps" for the step list, and a link to
  send RestedXP feedback on the guide. "Next guide" waits at the bottom
  of the window. It stays there even when RestedXP's last step
  would load the next guide by itself, or when RestedXP skips through the
  whole guide right after you open it, and after a reload. Once RestedXP
  has skipped through a guide like that, RestedUI remembers it as
  finished for your current quests and opens it at the end straight
  away, from the menu and its tab alike, until your quests change. "Back" takes you through the
  steps. If the next guide is already open in a tab, "Next guide"
  switches to that tab and closes the finished one. When you finish a guide while playing, RestedXP moves
  on by itself as before. Turn it off under Settings → Window → "Open
  older guides without skipping".
- The step list shows which steps are still open. Click "Step X of Y"
  and every quest step shows what your game knows: done steps are grey
  with a check mark, open steps stay bright, also when they lie behind
  you. Steps without a quest, like walking somewhere, are grey once
  you're past them, as before. The heading counts the open steps.
  RestedXP's own list only greys out the steps behind you. Turn it off
  under Settings → Window → "Show open steps in the step list".
- Clean up when you finish a guide. The "Guide finished" view shows a
  slim "Clean up" bar with a backpack and the count, such as "2 items,
  1 to abandon, 3 to turn in", for everything that belongs to the guide.
  Click it for the list:
  - Leftover quest items, each with its tooltip and a "Delete" button
    that asks first. An item only counts when the quest it belongs to is
    already turned in: the quest it starts, or the one RestedXP ties it
    to. It still stays when a quest in your log names it or a coming
    guide mentions it. Items without a known quest are never offered,
    such as dungeon keys, parts for later quests or collectible pages.
  - Quests of the guide that none of the coming RestedXP guides
    continues or turns in, with an "Abandon" button that asks first.
    RestedUI reads the whole chain of guides that follows. If it can't,
    or there is no next guide, it offers nothing to abandon.
  - Finished quests of the guide that none of the coming guides turns
    in, with who takes them and where, if Questie knows. They're still
    worth turning in. A click shows the quest in your quest log. Quests
    RestedXP turns in later stay out of the list, so its plan stays as
    it is.
  While you play a guide, the bar stays out of the way. Turn it off
  under Settings → Window → "Offer to clean up".
- "You're already there" on travel steps. When a step only takes you
  somewhere by hearthstone or flight and you're already in the zone it
  flies to, the flight line says "You're already in Tanaris" with a
  "Skip the trip" button. In 43-44 Tanaris the guide still sent you to
  Theramore to fly back to Tanaris. RestedXP skips such steps only when
  the guide asks for it, so RestedUI leaves the choice to you. Turn it
  off under Settings → Window → "\"You're already there\" on travel
  steps".
- Empty bank steps are skipped. Each item line of a bank step shows
  whether you carry the item, and an item you don't carry is ticked off.
  If you carry none of the items to put away, the step counts as done
  and the guide moves on, so you don't walk to the banker for nothing.
  Steps that also ask for something else, and steps that take items out
  of the bank, stay as they are. Turn it off under Settings → Window →
  "Skip empty bank steps".

### Fixed

- RestedUI has its own entry in the key bindings, right next to
  RestedXP. Its keys were tucked away in the general "AddOns" section, so Options → Key
  Bindings → RestedUI led nowhere.
- Hiding RestedUI with the minimap button also hides the line from you
  to the target on the world map. The line kept following you on the
  map even though everything else was gone.
- "Up next" no longer lists steps without any text. The last step of
  45-46 Tanaris showed up as a bare "48 ·".
- The progress bar has no line through its middle anymore. With a
  translucent window, the upper and lower halves of the bar overlapped
  in the middle and showed as a line, easy to see at the start of a
  guide.

- Names in the guide come from your game. RestedXP's translated guides
  often keep English names, like "[Roc Gizzard]" or "Akzeptiert die
  Quest Dunemaul Dues". Items behind an item icon now show the game's
  name when it's clear which item is meant. Accept and turn-in lines
  look like RestedXP's own window when its "quest names" setting is on:
  the game's word and the game's quest name, like "Annehmen [Was die
  Dünenbrecher stahlen]". Where the game doesn't know a name yet,
  RestedXP's text stays.
- Your place in a guide survives a reload. RestedXP sometimes reads a
  guide in a different version after a reload, and then it can't find
  the step you were on. It continued from the bare step number instead
  and ran over everything already done, in 45-46 Tanaris from step 38
  to 46 and on the next reload straight into 46-47 Feralas. This also
  happens without RestedUI. RestedUI now remembers which step you were
  on by its content and puts you back on it, or on the step before it
  when that version doesn't have it. Turn it off under Settings →
  Window → "Keep my place in the guide".
- Items in a bank step show their tooltip. In "Put these items in your
  bank" the item lines are plain text in RestedXP, so hovering them did
  nothing. They now get the items of the bank line, matched by their
  icon. Bank items don't end up on the shopping list.
- The flight map marks where to fly when you haven't learned the
  guide's destination yet. In Gadgetzan the guide says to fly to
  Feathermoon, or to Thalanaar if you don't have that flight path.
  Without Feathermoon the flight map showed nothing at all. It now
  marks the flight point the guide names instead ("Fly to Thalanaar
  (destination not learned yet)"). If the guide names none, it marks
  the one RestedUI's route would take.
- The line on the small map in the step card starts at your arrow
  while you walk. It was only redrawn when the route changed, so its
  start stayed where you had been and the line no longer led from
  your arrow to the ring.
- Step dots on the world map stay where they belong while you zoom.
  A dot that touched your own arrow moved to just below it, and
  whether it touched depended on the zoom, so zooming out pushed the
  45 in Tanaris under your arrow and zooming in put it back. Like
  RestedXP and Zygor, dots now never leave their place; your arrow
  simply lies on top while you stand on one. A dot that holds several
  steps now carries the number of the step that is really there:
  zoomed out over Gadgetzan it showed 49 at the place of 51, so the 49
  seemed to jump when you zoomed in.
- Walking past a tram entrance or a portal no longer counts as
  boarding. In Stormwind the arrow switched to "On the way to
  Ironforge" just because you passed the tram, and stayed there for
  minutes; the portal in Darnassus did the same. Neither moves you
  through the world, so RestedUI only treats you as on your way once
  you are actually inside or through. If you walk away, it plans the
  way again.
- The hearthstone counts the real way from your home. With your
  hearthstone in Theramore and Gadgetzan as the goal, RestedUI compared
  it against walking from Theramore to Gadgetzan. Without a mount that
  looked too slow, so the route switched to the tram and the ship. Now
  it counts the flight from Theramore, picks the hearthstone, and the
  map line shows the flight too.
- The flight map marks your destination the first time you open it.
  When you open a flight master, RestedXP first records the flight
  paths you know and RestedUI plans the way again. The arrow already
  said "Fly to Gadgetzan" while the flight map stayed empty until you
  closed and opened it again. It now updates as soon as the new route
  is ready.

## [1.11.1] - 2026-12-22

### Fixed

- The small map in the step card shows where the arrow is leading you.
  When a step names more than one place, it used to show the first one,
  so in one step it pointed east to Rog'mar while the arrow and the world
  map led west to Sergeant Riftan. Steps you page through with Back
  still show their own place.
- The NPC portrait no longer shows the creature of an earlier step. When
  the game didn't know the step's NPC yet, the old model stayed in the
  frame, so "Venture Co. Foreman" appeared as a blue raptor until the
  next reload. Now the portrait stays empty for a moment and loads the
  right model as soon as the game has it.
- The Stranglethorn pages on the shopping list say which page they are,
  like "Ch. 1 · Page 4". All of them share the same long name, so every
  row read "The Green Hills of…" and you couldn't tell which one was
  missing. The full name is still in the tooltip.

## [1.11.0] - 2026-12-22

### Added

- The shopping list also covers the pages of "The Green Hills of
  Stranglethorn". The guide only names them in text ("Chapter 1
  requires: Pages 1, 4, 6, 8"), so the list stayed away. Now, with that
  step running, the Auction House lists every page the guide names,
  and pages already in your bags or your bank are checked off. A click
  on a chapter line lets you pick one of its pages to search for.

## [1.10.0] - 2026-12-20

### Added

- Right-click the bar in the Focus view to open the quick settings,
  right next to it. Can be turned off under All settings → Window
  ("Right-click on the focus bar").

### Fixed

- The quick settings close when you switch to the Focus view instead of
  staying behind on their own.
- The Focus view follows your scale, font size and opacity settings.
  Before, the bar always kept the same size and the same background, and
  a larger font was cut off until the next step. Now it changes with the
  sliders right away and stays where you put it when you scale it. At
  100% opacity its background is now fully solid, like the window's.

## [1.9.1] - 2026-12-13

### Changed

- Every spot of a step carries its step number on the map, the way
  RestedXP does it. When a quest says "this can spawn in several
  places, they are marked on your map", each place now shows the
  number, not just the first one. Patrol rounds keep a single number,
  so a long loop doesn't fill the map with the same digits.

### Fixed

- Flight points carry the names your game shows on the flight map. On a
  German client the arrow, the flight bar and the map said "Darkshire,
  Duskwood" or "Menethil Harbor"; now they say "Dunkelhain, Dämmerwald"
  and "Hafen von Menethil", while places the game itself leaves in
  English, like "Stormwind, Elwynn", stay that way. Flight points you
  haven't learned yet keep their English name until you do.

## [1.9.0] - 2026-12-13

### Added

- Items in a step are clickable. Point at one to see its tooltip, as
  anywhere in the game, and shift-click it to link it in chat. With the
  Auction House open, a click searches for it there, so you no longer
  type "Smoked Sagefish" by hand. A line that names several items, such
  as "Minor Wizard Oil and Smoked Sagefish", lets you pick which one.
  Can be turned off under All settings → Window ("Clickable items").
- Shopping list at the Auction House. When the current step asks you to
  buy something there, a small list appears next to the Auction House:
  each item with how many you have ("5/20") and a Search button. Items
  you already have enough of are checked off. It only shows up for
  steps that ask you to buy at the Auction House, and it follows the
  guide when the step changes. Can be turned off under All settings →
  Window ("Shopping list at the Auction House").

### Fixed

- Flights with stops on the way. At the flight master in Aerie Peak the
  arrow said "Fly to Menethil Harbor" when you were really headed for
  Darkshire. You pick where you want to land and the game flies the
  stops by itself, so the arrow and the flight map now name the place
  you are going to.
- The route follows the guide's own waypoints. When a step puts a point
  in front of the goal, like the pass at the eastern edge of Duskwood on
  the way to Swamp of Sorrows, the route leads through it. Before, it
  flew you to Lakeshire and drew a straight line over the mountains you
  cannot cross.

## [1.8.2] - 2026-12-08

### Fixed

- The opacity setting now makes the whole window see-through. Before, it
  mostly faded the frame around the cards: the cards sit on top of the
  window background and stayed dark, and the tabs, buttons, progress bar
  and map didn't change at all. Now all of them follow the slider. Text
  and icons stay fully readable, and the cards keep a fine light outline,
  so they still stand out against the window at low opacity. The slider
  now starts at 20%, the lowest setting, instead of jumping back there
  from 0%.
- The Active Targets and Active Items bars stay where you put them. Once
  you had dragged them, they still moved whenever the guide window got
  taller or shorter, for example when you collapsed and expanded it. Now
  a dragged bar stays in place, as it does in RestedXP. Right-click its
  title to dock it under the window again. Bars you never dragged still
  sit under the window as before.
- "Click here" lines work again. Some steps carry a link, such as the
  video that shows how to reach the Ruins of Lordaeron dungeon. With
  RestedUI the click did nothing, and you had to turn RestedUI off to get
  the address. Now a click on the line opens RestedXP's own window with
  the link ready to copy, and pointing at the line tells you so.
- The star that selects and marks the step's NPC also finds NPCs whose
  name the game spells differently from the guide. In Booty Bay the guide
  says "Captain Aransas" and the German game "Kapitänin Aransas", and the
  click only said she wasn't nearby, although she stood right there.
  RestedUI now learns the name the game really uses: point at her once
  with the mouse, click her or talk to her, and the star finds her by
  that name from then on, on every character. It only learns from an NPC
  whose last name matches the guide's, and only for NPCs you talk to,
  never for enemies.

## [1.8.1] - 2026-12-08

### Fixed

- The route now takes a flight whenever it is faster than walking. Until
  now a flight also had to save at least a minute and a quarter of the
  walking time, except right at the flight master. So from Booty Bay to
  Hemet Nesingwary the map showed the flight to Sentinel Hill at the
  flight master and the long walk north a few steps away. Now it flies
  from anywhere in Booty Bay. If you'd rather only fly for a bigger
  saving, set "Fly if it saves at least" under All settings → Navigation;
  it now starts at 0 s.
- With a flight in the route, the map no longer draws an extra line from
  the flight master straight to the goal. It belonged to the step's
  further waypoints (Ajeck Rouack and Sir S. J. Erlgadin after
  Nesingwary), which now start at the goal as they should. The same goes
  for everything else that needs the step you are heading to while the
  arrow points at a flight master or a dock on the way: the goal line
  under the arrow, the "On the side" highlight in the window and the
  numbered map dots.

## [1.8.0] - 2026-12-08

### Added

- **"Not available yet" card.** Now and then a guide asks you to accept a
  quest you can't get yet, because its pre-quests are still in your quest
  log instead of turned in. The quest check now lays it out like a small
  step: which pre-quests to turn in first, grouped by the NPC and zone
  where they go, each marked "to do" or "ready", and below that where to
  accept the quest. The symbols are the ones from your step, "?" for a
  turn-in and "!" for an accept. As soon as a pre-quest is ready, "Guide
  me" takes you to the turn-in. "Accept later" ticks off the accept step
  like RestedXP's own skip box, so the guide carries on; when a later
  step needs the quest, the card tells you where to pick it up. A step
  that turns in the pre-quest right before the accept, the usual order,
  shows no card. Needs Questie or QuestieDB, which know the pre-quests.
  Checked against every RestedXP guide: it covers all 15 places where
  this happens, "Step One: Rock" in Riverglades II among them.

### Fixed

- A flight to the place your hearthstone is set to now suggests the
  hearthstone, like boats and zeppelins already did: the arrow turns into
  the hearthstone (click it to cast) with "Hearth to Booty Bay (instead
  of flying)", and the window shows a green hint. This works even though
  the guide's flight steps have no waypoint, where the arrow used to
  stay empty. RestedUI only does this
  when the guide doesn't need your hearthstone itself in the next few
  steps and you aren't on a flight already. "Use the hearthstone smartly"
  turns it off.
- RestedXP's own flight timer bar no longer floats at the edge of the
  screen during a flight. It belongs to RestedXP's hidden window, so
  RestedUI hides it while its own window shows the flight time; turn
  "Flight time in the window" off and RestedXP's comes back. RestedXP's
  other timers stay as they are.
- The quest check counted a pre-quest that was only in your log as done.
  So when a guide sent you to accept a quest that wasn't available yet,
  it showed nothing at all.
- The opacity slider shows a percentage again ("40 %") like the other
  sliders, instead of "0.40".

## [1.7.0] - 2026-12-07

### Added

- **Guide tabs.** Tabs above the progress bar keep several guides open at
  once, for example your leveling guide next to a dungeon. Click a tab to
  switch; RestedXP remembers your step in every guide, so each one carries
  on where you left it. "+" opens another guide in a new tab, "×" closes
  one, and when the tabs no longer fit, "»" lists the rest. Long names end
  in "..."; point at a tab to read the full title. Picking a guide from
  the menu at the title replaces the tab you're on, or jumps to its tab if
  it's already open. Each character keeps its own tabs. "Guide tabs"
  under All settings → Window turns them off.
- **Arrow color.** "Arrow color" under Navigation in the settings lets
  the arrow wear any color while you're on the way. It still turns green
  when you arrive, and flights and boats keep their own colors, so those
  signals don't get lost. A button next to it sets it back to gold.
- **A color picker in RestedUI's style.** In the Modern look, color
  fields open RestedUI's own picker next to the settings: the game's
  color wheel and brightness bar, a row of RestedUI colors for a quick
  pick, "before" and "now" side by side (click "before" to go back), a
  hex field and, where a color may be see-through, an opacity slider.
  The arrow changes while you drag; Cancel or Esc puts the old color
  back. The Blizzard look keeps the game's own picker.
- **Sizes as sliders.** Window scale, arrow size and background opacity
  are now sliders over the whole range: the window and the arrow go from
  10 % to 200 %, the background from fully see-through to solid. Every
  slider in the settings now acts while you drag instead of when you let
  go, and the gear menu stays put while the window grows or shrinks
  under it. Both wishes came from CurseForge.
- **Your experience on grind steps.** When a step asks you to grind to a
  certain amount of experience ("Grind until you are 57,500 xp into
  level 37"), a gold bar under the task now shows where you stand
  ("41,230 / 57,500 XP"). After your first kill it also says about how
  many mobs are left, worked out from your last five kills and counting
  your rested bonus. Until then it shows no guessed number. Below the
  target level, the bar shows your current level instead. RestedXP's
  own text stays as it is. "XP progress on grind steps" in the settings
  turns it off. Thanks for the idea.
- `/rui fonts` lists every font RestedUI can offer and says why one is
  missing from the font list (which letters it lacks, or that it hasn't
  loaded yet).
- **Blizzard look.** RestedUI can now fit in with the game's standard
  interface instead of its own modern style: windows get the dark tooltip
  background and grey tooltip frame, headings turn Blizzard gold, text
  carries the game's shadow, buttons are the red game buttons, the step
  bar is a game status bar, and cards in the window are separated by thin
  gold lines instead of rounded boxes. Switches in the settings become
  game checkboxes. "Look" under the gear menu → Display (and All
  settings → Window) switches between Modern and Blizzard; switching
  reloads the interface after you confirm. Modern stays the default.
  Thanks for the suggestion on CurseForge.
- **Choose the font.** "Font" in the gear menu picks the font for
  everything RestedUI draws: Inter, Friz Quadrata (the game's font),
  Arial Narrow, or any font another addon shares through LibSharedMedia.
  "Match the look" uses Inter for Modern and Friz Quadrata for Blizzard.
  Only fonts that can show everything RestedUI writes in your language
  are offered: every letter (umlauts on a German client, for example),
  digit and punctuation mark. A font chosen earlier that falls short is
  not used; RestedUI draws with "Match the look" instead. The change shows
  at once, no reload needed; "Font size" stays where it was.
- **Flight time in the guide window.** While you fly, a slim bar at the
  top of the window shows where you're headed and how long until you
  land. RestedUI now learns the time of every route you fly, so routes
  RestedXP doesn't know get an exact time from the second flight on; the
  arrow uses them for route planning too. On a first flight the time is
  estimated and shown as "about 1:40". If neither destination nor time is
  known (after a reload in flight), the bar stays hidden. "Flight time in
  the window" under All settings → Window turns the bar off.

### Changed

- **A guide window you can read at a glance.** It now has three blocks,
  always in the same order, each with its own heading: "Now · step 50"
  for what to do right now, "On the side · 3 tasks" for what you pick up
  along the way, and "Up next". Everything about the current step sits in
  Now: a missing quest to grab first, the NPC with portrait, the tasks
  and map, the hearthstone hint, "Before you leave" and your group.
- **Tasks sit under their quest.** In Now and On the side, a quest's name
  heads its tasks, and a colored stripe on the left holds them together,
  in the same color the quest has on the map. Tasks without a quest (go
  somewhere, talk to someone, fly) stand on their own. Up next gets a thin
  stripe in the quest's color. RestedXP's steps, texts and order stay as
  they are. Clicking a quest name still opens it in your quest log;
  "Quest names" hides the names, the stripes stay.
- **On the side now sits below the current step.** Your settings switch
  over once with this update. Prefer the slim bar at the top? Turn "On the
  side at the top" back on under All settings → Window.
- **The map shows the sea crossing.** When the guide says "Take the boat to
  Booty Bay" (or a zeppelin), the line no longer stops at the dock: a
  dashed line continues across the sea to where the boat lands, on the
  continent map and on the map of Azeroth. It also stays put while you
  zoom with OpenMap, which switches between those maps as you go.
- **Browsing steps moves the map dots with you.** Page back with "Back" to
  an earlier step, and the numbered dots on the map show that step and
  the ones after it, just like the window. Arrow and line stay with the
  step you are on; "Back to current step" puts everything back.
- **RestedUI has its own profiles again, separate from RestedXP.** Before,
  RestedUI followed RestedXP's profile, and since RestedXP makes one per
  character, every new character started from scratch. Now one "Default"
  profile applies to all your characters. Your current settings move
  into it the first time you log in; the old per-character profiles stay
  in the list. Manage them under All settings → RestedUI profile.
- **"Before you leave" no longer disappears on its own.** Once it shows,
  it stays until everything on it is done or you click "Fine as is", even
  after you've left town ("Still open from …"). The switch under All
  settings still turns it off completely.
- **"Go" leads you all the way to the NPC.** The arrow used to switch back
  to the guide after three minutes, when you left town or when you talked
  to anyone. Now it stays until you reach the NPC or open their window;
  click "Go" again to head back to the guide.
- **Walking routes for NPCs that wander.** Some vendors and quest givers
  walk around, like the Super-Seller 680 in Desolace. "Go" used to lead to
  an empty spot. Now their route shows as a dotted gold line on the world
  map and in the window's map, "Go" follows it, and the arrow says "walks
  around", then "in sight" as soon as the game shows the NPC. "Walking
  routes of NPCs" under All settings → Navigation turns it off.
- **Names in the guide in your game language.** Translated RestedXP
  guides often keep names in English ("Talk to Smeed Scrabblescrew",
  "Loot them for Crudely Dried Meats"). RestedUI now shows NPCs and enemies
  from RestedXP's own name list, items from the game itself and, with
  Questie, most objects in your game language. Names it can't match for
  sure stay as RestedXP wrote them. Nothing changes in an English client;
  "Names in the guide in game language" under All settings → Window
  turns it off.
- **A card for new characters.** The first time a character uses
  RestedUI, the top of the window says "New character – uses your settings
  "Default" like all your other characters", with the buttons "Keep" and
  "Own profile". The card stays until you choose; after "Own profile" it
  confirms that changes now only apply to this character. "Hint for new
  characters" turns it off.
- **Less work in the background.** RestedUI now reads your bags only
  after they change instead of every two seconds in town, translates the
  guide's steps once per update, leaves the minimap lines alone while you
  stand still, sorts the world map dots again only when you pan or zoom,
  looks up Questie's search areas once per quest, listens for level-ups
  only in your group, and redraws the window once when RestedXP reports
  several changes at the same moment.

### Fixed

- In the RestedXP tab of the settings, RestedXP's "Window Scale" and
  "Arrow Scale" now say that they only size RestedXP's own window and
  arrow, which RestedUI hides, and where to find RestedUI's own sliders.
  Before, it looked as if they did nothing.
- Changing the size of the guide window or the arrow no longer moves
  them. The arrow used to slide up when you made it smaller and down when
  you made it bigger; now it shrinks and grows around its middle, and the
  window keeps its top left corner where you put it. Switching profiles
  still puts both where that profile has them.
- With a see-through background, the guide window no longer shows a
  lighter box inside a darker edge. Its shadow now lies only outside the
  window.
- The soft fades at the top and bottom of the guide window's list no
  longer lay a dark veil over the window's border; they are only as wide
  as the cards.
- The slim scroll bar on the right of the guide window no longer stays
  behind after the list it belongs to is gone, for example after
  collapsing the window or right after logging in without a guide.
  Thanks for the report on CurseForge.
- Zoomed out on the world map, the dot your line leads to no longer loses
  its step number when one of the small extra waypoints of another step
  slides under it. The two still become one stacked dot with both steps
  in its list, but the number stays on it.
- A quest objective in the preview of another step no longer says
  "Loading …" forever. RestedXP only fills in objectives for the steps
  you are on; for the others RestedUI now shows where you stand from your
  quest log (for example "Primitive Key: 1/1"), as long as the quest is
  in it, and ticks the objective once it is done. The guide text sits
  under its objective again.
- Steps where you circle an area instead of heading to one spot (Ruins
  of Zul'Kunda in Stranglethorn, for example) now show their zone and the
  map in the window again. The map centers on the first point of the
  circuit; the arrow keeps following RestedXP as before.
- Switching fonts no longer nudges the buttons and windows. The menus
  and the buttons for "View" and "Font size" always keep room for Friz
  Quadrata, the widest font the game brings; only a font wider still
  makes them grow.
- An open list in the settings (for example the font list) now closes
  when you click next to it, and when the settings menu closes. Before,
  it stayed on screen on its own.
- "2002" and "2002 Bold" are gone from the font list. The game doesn't
  have these files and draws Friz Quadrata instead, so picking them
  changed nothing. Any font the game draws exactly like Friz Quadrata is
  left out the same way.
- The font list no longer leaves out good fonts such as Arial Narrow,
  Expressway or Oswald. The game reports text widths in whole pixels, and
  many real letters came out exactly as wide as the box it draws for a
  missing one. RestedUI now measures larger and compares a run of ten,
  which tells the two apart; fonts that really lack a letter (Harry P,
  MoK) stay out.
- A step with several waypoints, such as a round you walk to find mobs,
  no longer shows its number on the map more than once. The number sits
  on the point the arrow leads to; the other waypoints of that step are
  small gold dots, and their tip still says "2 of 11".
- In combat, the route on the world map no longer starts where you stood
  when the fight began. The game hides your position from addons while
  you fight, so the line from you stayed stuck at that spot (with OpenMap
  its dots even ran across your character). Until the fight ends, the map
  now leaves out the part that starts at you; the target and the rest of
  the route stay.
- On the minimap, route lines and dots now step aside while you fight.
  With your position hidden, they hung at the spot where the fight began
  and slid across the minimap as you moved. They return as soon as the
  fight ends; quest areas and the target ring stay.
- Your arrow on the minimap is no longer buried under quest areas and
  route dots. The minimap draws its own arrow below everything addons put
  on it, so RestedUI's dots that touch the arrow now turn almost clear.
- Map tips no longer list the same step twice. When a step's target and
  one of its waypoints sat on the same spot, the dot said "2 steps here"
  and showed that step two times; it now shows the step once, as a normal
  dot.
- Map tips for later steps no longer show "Loading …". RestedXP only
  fills in some task texts once a step is reached; until then the tip
  leaves those lines out instead of showing a placeholder that never
  went away.
- In map tips, the symbol next to a task that runs over several lines
  now sits beside its first line, as in the guide window, instead of
  halfway down.
- The focus bar no longer shows a box at the end of a long task. It cut
  the text by bytes, which could split an umlaut in half; it now counts
  letters and ends with "..." like the game does.
- When the guide says "Hearth to …" but your hearthstone is set somewhere
  else (for example because you didn't change it), an orange line below
  says "Your hearthstone takes you to Booty Bay." The arrow no longer plans
  with the hearthstone as if it took you where the guide expects. Instead,
  the arrow and the map line lead to where the guide continues, with
  "(instead of hearthing)" below the arrow. Once you arrive there, the
  hearthstone task counts as done and the guide moves on.
- When the guide sends you by boat or zeppelin to the place your
  hearthstone is set to, the arrow says "Hearth to Booty Bay (instead of
  the boat)", like Zygor, as long as the hearthstone is ready. The step
  counts as done once you arrive, and once you're there the arrow never
  sends you back to the dock or to the flight that would have taken you
  to it, even when that flight is still listed as a side step. The guide window says so under the
  task, and the map line still shows the way to the boat in case you'd
  rather keep your hearthstone. RestedXP always sends you to the dock.
  "Use the hearthstone smartly" under All settings → Navigation turns
  both off.
- In flight the map shows the line to the landing place again after a
  "Fly to …" step that started right at the flight master. RestedUI now
  takes the landing place from that step when the flight itself doesn't
  tell it.
- On the last step of a guide, "Next" turns into "Next guide" even while
  a leftover side step is still listed, and takes you there. Before, it
  stayed "Next" and nothing happened, because RestedXP waits for every
  side step to be done first. A guide without a follow-up offers
  "Choose guide" instead.
- The yellow dots and step numbers on the world map are sharp again
  instead of pixelated, also after zooming the map, and the numbers sit
  exactly in the middle of their dots. Dots never lie on top of each
  other and never leave their place. Steps at the same place, or dots
  that would touch when you zoom out, become one dot like in RestedXP:
  it shows the first step's number with a second dot peeking out behind
  it, like a small stack of coins, and stays visible at every zoom level.
  Hover it to see every step there, each with its own tasks; click it to
  pick the step you want to open. The
  dot the line leads to is numbered too and stays exactly where the line
  ends. Your own arrow lies on top and the line starts just past it; a
  dot under your arrow sits right below it, so no number is hidden.
  Later steps are drawn a little fainter, like in RestedXP.
- The arrow and the map line lead to the step you are doing, like Zygor.
  RestedXP sends the arrow to an "On the side" goal first; that goal now
  keeps its own dot on the map, and the line no longer seems to end at an
  unrelated step that happens to be in the same spot. "Arrow leads to the
  current step" under All settings → Navigation brings back RestedXP's
  choice.
- After a reload in flight, RestedUI still knows where you are flying:
  the flight bar, the arrow and the map line carry on. If the landing
  spot is unknown, the map shows no line instead of a straight one from
  the plane to the target.
- RestedXP's welcome window "Welcome, select a guide" no longer pops up on
  new characters. You pick the guide in the RestedUI window; RestedXP's
  menu still opens it by hand.
- Without a loaded guide, the window keeps the height you dragged it to
  instead of shrinking when you let go, and "Choose guide" sits in the
  middle.
- The quick settings on the gear always hang at the side of the guide
  window, to the right or, at the right edge of the screen, to the left,
  and switch sides when you move the window.
- The guide window no longer twitches every two seconds while "Before you
  leave" is open; only the distances update.
- The resize grip sits inside the rounded corner, and the scroll bar is a
  slim rounded bar in the gap next to the cards.
- The list on the left of All settings no longer runs out of the window;
  it scrolls when there are more entries than fit.
- The RestedUI profile page is short: one sentence instead of the long
  library texts, "Reset profile" at the end.
- Switching RestedXP's profile no longer makes the guide window blink;
  while RestedXP reloads the guide, the window keeps showing the step.

## [1.6.0] - 2026-12-06

### Added

- **Three views: Normal, Compact and Focus.** Pick one under "View" at the
  top of the gear menu. Compact keeps only "On the side", the current step
  and its map in the window. Point at the window and the title and
  progress bar appear above it, "Up next" and the buttons below it,
  without moving the step. Focus replaces the old "Focus mode" switch; its
  key binding and `/rui focus` still work and return you to the view you
  came from.
- **Tick off tasks with a click.** Every task in the current step and in
  "On the side", and every step under "Up next", has a circle in front of
  it. It ticks itself as soon as the game sees the task done; click it to
  tick a task by hand, the same as RestedXP's check boxes, and click again
  to take the tick back. A task ticked in "On the side" stays there until
  the step changes, so a slip of the mouse is easy to undo. Done
  objectives now stay ticked in their place instead of folding into one
  line. "Tick off by click" under All settings → Window turns this off.
- **Switch off the NPC portrait.** "NPC portrait" under All settings →
  Window hides the 3D portrait in the step card; the name and place stay,
  and the card gets shorter.

### Changed

- **Focus mode says everything once.** The guide window now disappears in
  focus mode instead of shrinking to its title bar. The bar at the top
  shows the current task without the zone, and the arrow shows the way
  without repeating the task; it still names a different target, such as
  an "On the side" task. Click the bar to bring the window back. Clicking
  a point on the map does the same.
- **A shorter gear menu.** It now holds only what you change on the go:
  view, font, scale, opacity, "Up next" steps, "On the side", the arrow,
  the route on the map and the window lock. Everything else is under "All
  settings", RestedXP's "Active targets" and "Active items" in its
  RestedXP tab.

### Fixed

- **Tooltips in the gear menu no longer cover the entries below.** They
  now open beside the menu, level with the entry you point at.
- **Step numbers on the map no longer run together.** Waypoints of the
  steps you are on are now numbered circles like the ones under "Up next",
  with the same tooltip when you point at them. When both lead to the same
  spot, for example the same NPC, the two circles sit side by side.
  Before, numbers such as 66 and 68 read as one, "6866", and the waypoint
  hid under the other circle.

## [1.5.0] - 2026-12-06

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
  "Step 38 of 94", so the line under the step title goes back to "Innkeeper
  · Desolace". Numbers stay under "Up next" and on the map waypoints.

## [1.4.0] - 2026-12-06

### Added

- **Before you leave.** When the guide is about to send you out of a town
  and your next target is far away, a short card appears under the current
  step: armour at 31 %, only one bag slot left (with what your grey items
  would fetch), food and drink running low, ammo for hunters, new spells
  since your last trainer visit. Things that are already fine get a green
  line, such as your hearthstone being set here. Nothing shows when there is
  nothing to do. The card stays while you walk through town, not just
  inside the inn, and goes once you leave.
- **"Go" takes you there.** Each line with an NPC in town (needs Questie)
  has a "Go" button: the arrow leads you to the nearest smith, innkeeper,
  vendor or trainer and returns to the guide as soon as you talk to them.
- **A hint at the arrow.** While the card is open, a small orange note under
  the arrow names what's still missing ("3 things left in Nijel's Point ·
  Repair, Bags, Food"). Click it to open the list.
- **Switch it off** under Display ("Check before you leave"). Or just click
  "Fine as is": the card stays away until you leave town.
- **Your group in the guide window.** In a party, a "Group" card lists every
  member with level and XP and shows where they are: "Same step", "2 steps
  behind", "1 step ahead" or "Other guide", with their current step
  underneath. Click someone who is behind or ahead to preview their step.
  The data comes from RestedXP, so it works for everyone in the group who
  uses RestedXP; RestedUI itself sends nothing.
- **Their progress under your tasks.** On the same step, each of your tasks
  shows how far the others are, names in class colour: "Uranov 15/30 ·
  Mira 30/30". You can see at a glance who still needs kills.
- **Reputation you still need.** If a quest can only be turned in or
  accepted at a certain reputation, the step now says so, checked against
  your own standing: "Needs Friendly with Gelkis Clan to turn in" in
  orange, a slim bar filling up like the game's reputation bar, and
  underneath "Your standing: Neutral 1200/3000 · 1800 to go". Once you get
  there the line turns green with a check, "Gelkis Clan: Friendly reached",
  so you know the turn-in will work. Before, the arrow led you to the NPC
  and nothing happened when you talked to them. This works for every quest,
  from the quest's own objectives or, with Questie, from its requirements.
- **Every reputation step, not just turn-ins.** RestedXP's grind steps
  ("Grind to Friendly with Gelkis Clan") and reputation objectives while
  the quest is running get the same bar and "Your standing" line under
  them. With Questie, quests you can only pick up below a certain standing
  tell you when you're already past it: "Only available below Friendly
  with Booty Bay".
- **One group window, not two.** While RestedUI shows the group, RestedXP's
  own "Active Party Steps" window stays hidden, even with RestedXP's guide
  window switched on. Turn "Show your group" off under Display and
  RestedXP's window comes back.
- **"On the side" at the top.** The tasks you can do along the way now sit
  in a slim bar at the top of the guide window, as in RestedXP, instead of
  further down under the current step. Folded up, it shows each quest's
  name, the task the arrow is leading you to and how many tasks there are
  in total; click the bar to see them all. Prefer the old place? Switch off
  "On the side at the top" under Display.
- **Easier to find: choosing a guide.** A small arrow after the guide name
  in the title bar shows that it opens the guide list ("Click to choose
  another guide"), and the gear menu now starts with a "Choose guide"
  button. The arrow can be switched off ("Guide menu at the title").
- **Step numbers are back.** The current step shows its number above the
  tasks ("Step 38 · Innkeeper · Desolace"), the steps under "Up next" start
  with theirs, and the waypoints on the world map carry the number of
  their step. Switch off "Step numbers" under Display.
- **The quest behind each task.** Objectives name the quest they belong to,
  with a dot in the quest's colour from the map. Click the name to open the
  quest in your quest log. Switch off "Quest names" under Display.

### Changed

- **Sharper icons.** RestedUI's icons now come in several pixel sizes, and
  each one is shown at exactly the pixel size it was drawn for on your
  screen, with crisp edges and in slightly larger round badges. Small icons
  in the guide window look sharp instead of pixelated or blurry.

## [1.3.0] - 2026-12-05

### Added

- **The whole way, not just the next bit.** Until now the route stopped at
  the first ship or zeppelin, and a target on another continent only got
  "Target on another continent". RestedUI now plans the entire journey, with
  as many changes as it takes: from Ironforge to Darnassus it takes you to
  Menethil Harbor, onto the ship to Auberdine, onto the next one to
  Rut'theran Village and through the portal up into the city. Flight, ship,
  flight works the same way.
- **Hearth, then sail.** If your hearthstone sets you down next to a harbour,
  the plan now uses it for targets across the sea as well: hearth first, then
  the ship or zeppelin.
- **Ships and zeppelins on the map.** Crossings are drawn as dashed lines, so
  you can tell at a glance where you walk and where you ride. Zoom out to the
  Azeroth map to see the whole journey across both continents, stops
  included.
- **Docks tell you where it goes next.** Hover the dock on the map and it
  says on which continent the journey continues; a click opens that map.
  Where you come ashore, the ring tells you where you arrived from.
- **The journey in the target's tooltip.** Hovering the target ring lists
  every leg with its travel time – "1 Walk to Menethil Harbor · 1:20",
  "2 Take the ship to Auberdine · 4:00" – and highlights the one you are on.

### Fixed

- **The star answers right away.** A click on the star or skull could stay
  silent: RestedUI waited for the game to confirm the mark, and the message
  got lost on the way. Now it appears the moment you click, "marked" or "mark
  removed", and is corrected in the rare case the game decides otherwise. One
  click gives exactly one message, whether your actions fire on pressing or
  on releasing the key, and in combat, where the game keeps the mark hidden,
  you still learn what happened.
- **Quest areas without the RestedUI arrow.** Turning off "RestedUI arrow"
  to use RestedXP's own arrow also took the coloured quest areas off the
  map, although they have nothing to do with the arrow. They now stay on
  the world map and the minimap as long as "Areas on map" is on. Hiding
  everything with the minimap button still hides them too.

### Changed

- **Arrow off means no arrow.** Turning off "RestedUI arrow" used to bring
  back RestedXP's arrow instead. Now there is no arrow at all, which is what
  you want when you turn it off – RestedXP's arrow stays hidden as well.
- **Arrow, route and areas are separate switches.** "Route on map" now works
  without the arrow too, so you can follow the line on the map and keep the
  screen free. The arrow size is greyed out while the arrow is off, and the
  route settings while both the arrow and the route are off.

## [1.2.0] - 2026-12-04

### Added

- **The star tells you what it did.** A click on the star or skull now
  confirms it: "Young Stranglethorn Tiger marked", with the mark itself in
  front. Clicking again on the same target takes the mark off, and RestedUI
  says that too, so you no longer have to look for the icon above its head.
- **Hearth with one click.** When the arrow says "Use your hearthstone", it
  now shows the hearthstone just as it looks in your bags instead of a little
  house, and clicking it casts it. In combat, where the game doesn't let you
  hearth anyway, the click rests until the fight is over.

### Changed

- **QuestieDB is enough.** RestedUI's extras – XP rating of detours,
  pre-quest chains and quest areas on the map – come from Questie's
  database. Installing QuestieDB on its own unlocks them just like the full
  Questie, and the texts in RestedUI now say so.

### Fixed

- **Names as the game shows them.** In Ironforge the star looked for
  "Ausgrabungsleiter Sturmlanze", RestedXP's German name, while WoW Forever
  calls him "Ausgrabungsleiter Stormpike" – so it kept saying he wasn't
  nearby, even right in front of him. RestedUI now asks the game what an NPC
  or mob is called and uses that name everywhere: for the star and the
  skull, the card title and its subtitle ("Innkeeper", "Flight Master"), the
  quest giver on "Quest missing" cards, the line above the arrow and the map
  tooltip. The guide's names stay as a fallback for the star, and portraits
  and "Inside" hints now also show up for NPCs whose names differ. This also
  covers flight masters, vendors and other NPCs with no quest in the step:
  with Questie or QuestieDB, RestedUI looks them up by name, so the
  hippogryph master in Auberdine is "Caylais Moonfeather" as in the game,
  not "Teldira Mondfeder" from RestedXP's list.
- **Long NPC titles fit on the card.** A title under the NPC's name such as
  "Abgesandter des Scharlachroten Kreuzzugs" ran off the edge of the card and
  was cut. It now wraps onto a second line.
- **The arrow knows the Deeprun Tram.** Inside the tram it only said
  "Target on another continent" and showed nothing. Now it shows a tram and
  tells you which way to ride – "Take the tram to Ironforge" – heading
  where the guide wants you to go, or else to the station that gets you to
  your target faster. Once you're on the right platform, the arrow points
  you to the exit: "Head out to Ironforge". On ships and zeppelins the
  arrow also shows what you're riding instead of going blank, and the map
  tooltip uses the same symbols.
- **No more "missing quest" for quests you can't get.** In Mount Hyjal an
  Alliance character was told "Quest missing … Location unknown" for a
  Horde quest that had slipped into a step both factions share. RestedUI now
  only asks you to catch up on quests you can actually pick up: quests of the
  other faction, another race or another class no longer show up – with
  Questie or QuestieDB this is checked for every quest, without them RestedUI
  goes by what your faction's guides contain.
- **Thin borders stay complete at any scale.** At some UI or window scales
  one side of a border vanished – most visibly the gold frame around the
  NPC portrait, which lost its right edge. Borders are now always at least
  one screen pixel wide and adjust when you change the scale.
- **Portraits show up before you get there.** The 3D model of an NPC or mob
  stayed empty until you came within sight of it, because the game only
  knows what a creature looks like once it has seen it. RestedUI now asks
  the server for the creature as soon as the step comes up, so the portrait
  is there while you're still on your way.
- **The star says when no one is in reach.** Clicking it while the mob or
  NPC was out of sight – the tigers 170 metres off, say – made the game
  answer "You can't do that right now". RestedUI now sets the mark only when
  it actually found someone and otherwise tells you so: "Young Stranglethorn
  Tiger isn't nearby".

## [1.1.0] - 2026-12-03

### Added

- **The hearthstone is part of the route.** When the guide says to hearth
  ("Hearth to Theramore") and your hearthstone is ready, the arrow turns
  into a hearthstone with "Use your hearthstone: Theramore" instead of
  sending you there on foot or by air. RestedUI learns where your
  hearthstone takes you – when you set it at an innkeeper and every time
  you use it – and from then on also knows how long the rest of the way
  is. Without a hearth step in the guide it suggests the hearthstone only
  when it saves a lot of time and the guide doesn't need it in the next few
  steps.

### Changed

- **Objectives first, guide text underneath.** A step with quest objectives
  used to list RestedXP's guide text at the top and the same objectives again
  below, with their progress. Each objective is now one line with its count
  on the right ("Hollow Vulture Bone 4/10"), and the guide text that belongs
  to it sits small underneath, mob and item names still coloured. Finished
  objectives fold into a single "5 objectives done" line; click it to see
  them. Guide text that fits no objective stays at the top as before.

- **"On the side" and "Up next" sit on cards.** Both lists used to float on
  the window background, with smaller icons and text set further left than
  the step above them. Each now has a card of its own with the same
  background, padding, icon position, text size and dividers as the step.

### Fixed

- **"Run to" names the right zone.** In a German game a step heading for
  Duskwood said "Lauf zum Teufelswald" – that's Felwood, on another
  continent. The slip is in RestedXP's translation; the step itself knows
  the right map. RestedUI now checks the zone named in the text against the
  step's map and shows the game's own name for it, so arrow, step card and
  the side list all say Dämmerwald.
- **Flying from a flight master you are about to learn.** Standing at
  Gadgetzan's flight master with Theramore as the goal, the arrow sent you on
  foot across half of Kalimdor, because RestedUI only flew from flight points
  you already knew. Talking to the flight master learns it and opens the
  flight map in the same go, so one you are standing at now counts: the
  arrow says to learn it and fly. A newly learned flight point also counts
  at once, where RestedUI used to notice it only up to 45 seconds later.

- **The star finds the NPC in a non-English game.** The guides name NPCs in
  English, so in a German game the star looked for "Trackmaster Zherin"
  instead of "Rennstreckenleiter Zherin", found no one and the game answered
  "You can't do that right now". RestedUI now takes the names in your game's
  language from RestedXP's own translations, the same ones its targeting
  macro uses, and the step card shows that name too. WoW Forever leaves some
  NPCs untranslated ("Captain Garran Mumm"), so the star tries the guide's
  name as well and lands on whichever one the game knows.

- **Route and quest areas stay on the world map in combat, OpenMap included.**
  In a fight OpenMap swaps the world map for a view of its own and carries
  over only map icons, so RestedUI's line and coloured quest areas vanished
  until the fight was over. When the map underneath turns see-through,
  RestedUI now draws the route as a dotted line and the quest areas as map
  icons, which OpenMap takes along; the solid line is back after the fight.

- **RestedXP's yellow buttons are readable.** In the guide import and the
  feedback form that RestedUI opens, RestedXP draws its main buttons ("Copy
  Link", "Import Spliced String") in light yellow with light text. RestedUI
  now gives them dark text; nothing else about RestedXP's windows changes.

## [1.0.0] - 2026-12-03

### Added

- **Guide window.** One card for the current step: what to do, whom to talk
  to and where, with the NPC's 3D portrait and title, a progress bar for the
  guide and a small map of the way there. A preview of the next steps; *Back*
  shows earlier steps without moving the guide. Step list and right-click menu
  to skip a step, mark it as done or go to any step. Guide menu like
  RestedXP's, with *Import guide* and the settings. When the arrow leads to a
  side quest, that task is marked in the side list.
- **Navigation.** Its own arrow with distance and time left, on foot or
  mounted. Routes over flight masters, boats, zeppelins, the tram and the
  portal between Darnassus and Rut'theran Village; walking time allows for the
  real way round, and standing at a flight master, any time a flight saves is
  reason to take it. A side target of the guide is labelled "On the side:"
  under the arrow.
- **Flight display.** In flight the arrow turns into a flight icon with the
  landing place, a countdown to touchdown and, if the journey goes on, the
  next leg after landing ("Then: Take the ship to Menethil Harbor"). Data
  comes from RestedXP's flight records.
- **Route line.** One line on the world map and the minimap, coloured by how
  you travel. It starts at your character and follows every step, runs through
  all waypoints of a step, carries on from the landing point in flight and
  stops at the edge of target, flight master and dock rings. A portal shows as
  a pair of rings. Soft edges, no jagged slants. Quest areas from Questie as
  coloured spots.
- **Star on the NPC.** A star button in the guide card and a key binding target
  the step's NPC and set a raid marker: a star to talk to, a skull for enemies.
  Forever allows raid markers only on a click or key press, so this is never
  automatic.
- **Quest check.** Spots quests a step expects but you never picked up, rates
  the detour against what it is worth and offers *Guide me* or *Skip*. Works
  without Questie from RestedXP's own guide steps; with Questie it also rates
  by XP and follows pre-quest chains.
- **Settings.** One window for RestedUI and every RestedXP option, with
  tooltips; quick settings behind the gear, docked beside the guide window.
  Profiles stay in sync with RestedXP's.
- **Focus mode.** A slim bar with nothing but the current task.
- **Show and hide.** A left-click on the minimap button or `/rui` hides the
  guide window together with the arrow, the map line, the rings and the focus
  bar, and brings them all back.
- **Map tooltips** for the target, waypoints and quest areas; a click opens the
  step in the guide window. Points on the map hand the mouse to a quest icon
  underneath.
