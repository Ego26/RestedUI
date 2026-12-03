# Changelog

All notable changes to RestedUI. German version: `CHANGELOG.de.md`.

## [Unreleased]

### Changed

- **Hiding the guide hides everything.** A left-click on the minimap button
  (or `/rui`) used to close only the window, while the arrow, the line, the
  target rings and the focus bar stayed on screen and on the maps. Now they go
  with it, and come back together when you show the guide again. Focus mode
  stays on in the meantime.

- **The arrow in flight.** Instead of a bare "In flight", the arrow turns into
  a flight icon, says where you are flying to and counts down to the landing,
  next to the distance to your target. Destination and flight time come from
  RestedXP, the same data behind its flight bar. If the journey goes on after
  landing, say with the ship from Auberdine, the line under the arrow already
  tells you ("Then: Take the ship to Menethil Harbor"), and the maps draw the
  way on from the landing place.

- **You can see when the arrow leads to a side quest.** The guide often sends
  the arrow to a side step first, for example to a courier who only walks his
  road every few minutes, while the card shows the main step. The arrow keeps
  following the guide, but the line under it now starts with "On the side:",
  and in the guide window that task is marked with a small arrow and stands
  out from the rest of the side list.

### Fixed

- **The arrow sends you to the flight master when flying is faster.** Standing
  next to the gryphon master in Ironforge with Menethil Harbor as your target,
  the arrow told you to walk, because it compared the flight with a straight
  line across the mountains. Walking time now allows for the real way round,
  and when you are already at a flight master, any time the flight saves is
  reason enough to take it.

- **The way down from Darnassus goes through the portal.** On top of
  Teldrassil the arrow drew a straight line down the tree to the flight master
  in Rut'theran Village, or straight across the sea to the ship in Auberdine.
  RestedUI now knows that Darnassus is only reached through the portal: the
  arrow first leads to the portal ("Take the portal to Rut'theran Village"),
  then on to the flight master or the ship. The maps mark the portal's way in
  and way out with a pink ring each, without a line through the trunk.

- **The line on the maps moves with you.** The line from your character to
  the target used to start where you had stood a moment ago and only caught up
  every second or so, on the world map not until the route changed. It now
  starts exactly at your character and follows every step, on the minimap and
  on the open world map. It is also drawn with soft edges, so slanted lines no
  longer look jagged, it stops at the edge of the target ring (and of flight
  master and dock rings) instead of running into it, and on the minimap it
  starts just beside your arrow rather than across it.

## [1.0.0] - 2026-12-02

### Added

- **Guide window.** One card for the current step: what to do, whom to talk
  to and where, with the NPC's 3D portrait and title, a progress bar for the
  guide and a small map of the way there. A preview of the next steps; *Back*
  shows earlier steps without moving the guide. Step list and right-click menu
  to skip a step, mark it as done or go to any step. Guide menu like
  RestedXP's, with *Import guide* and the settings.
- **Navigation.** Its own arrow with distance and time left, on foot or
  mounted. Routes over flight masters, boats, zeppelins and the tram. One route
  line on the world map and the minimap, coloured by how you travel; it runs
  through all waypoints of a step and, in flight, on from the landing point to
  the target. Quest areas from Questie as coloured spots.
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
- **Map tooltips** for the target, waypoints and quest areas; a click opens the
  step in the guide window. Points on the map hand the mouse to a quest icon
  underneath.
