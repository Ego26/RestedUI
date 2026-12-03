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
