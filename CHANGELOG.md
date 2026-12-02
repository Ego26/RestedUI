# Changelog

All notable changes to RestedUI. German version: `CHANGELOG.de.md`.

## [Unreleased]

### Fixed

- **The arrow pointed at a side quest instead of the current step.** RestedXP
  hands the arrow to the first open waypoint of all active steps, side steps
  included, and drops a waypoint once you reach it. So while the step said
  "kill the mercenaries here", the arrow led 1200 m away to a courier from the
  side list. The arrow now belongs to the current step: its next open
  waypoint, or, once you are there, its area. Side quests keep their pins on
  the map; only a step without any waypoint of its own still leaves the arrow
  to RestedXP's choice.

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
