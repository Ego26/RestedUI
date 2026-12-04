![RestedUI](assets/banner-1696.png)

# RestedUI

**A modern UI for RestedXP** · [Deutsch](#deutsch)

RestedXP has some of the fastest leveling routes there are. RestedUI keeps them exactly as they are and gives
them an interface that tells you at a glance where to go, who to talk to and what you are still missing.

RestedXP stays the brain: guides, imports, step logic and quest automation all come from RestedXP. RestedUI only
replaces what you see and click.

## Features

**Guide window**
- One clear card for the current step: what to do, with whom and where, plus a progress bar for the guide
- Preview of the next steps; *Back* shows earlier steps without moving the guide
- Step list and right-click menu: skip a step, mark it as done or go to any step
- NPC portrait with title and a small route map for the step
- Focus mode: a slim bar with nothing but the current task
- Guide menu like RestedXP's: pick a guide, import new ones, open the settings

**Navigation**
- Its own arrow with distance and time left, on foot or mounted
- Routes over flight masters, boats, zeppelins and the tram, so you see whether walking or flying is faster
- One route line on the world map and the minimap, coloured by how you travel
- Follows the guide's waypoints: the line runs through all points of a step, also on to the target while in flight
- Star on the NPC: one click or key targets the NPC you need and marks it (a skull for enemies)

**Quest check**
- Notices when a step wants you to turn in a quest you never picked up
- Weighs the detour against what it is worth and recommends *Guide me* or *Skip*

**Settings**
- One settings window for RestedUI and every RestedXP option, with tooltips
- Profiles stay in sync with your RestedXP profile

**With Questie or QuestieDB (optional)**
RestedUI works fully without Questie. With Questie or just its database QuestieDB installed, it also rates
detours by XP, follows pre-quest chains and marks the areas on the map where quest mobs and items are found.

## Requirements

- **WoW Forever** only
- **[RestedXP Guides](https://www.restedxp.com/)** (required) with its guides
- **Questie** or **QuestieDB** (optional)

## Installation

1. Download the latest release, or the repository via *Code → Download ZIP*.
2. Copy the `RestedUI` folder into `World of Warcraft\_forever_\Interface\AddOns\`, so that the path ends in
   `AddOns\RestedUI\RestedUI.toc`.
3. Restart the game or type `/reload`.

## Commands

| Command | What it does |
|---|---|
| `/rui` | Show or hide the guide window |
| `/rui focus` | Toggle focus mode |
| `/rui rxp` | Show or hide the RestedXP window |
| `/rui options` | Open the settings |
| `/rui reset` | Reset window positions |
| `/rui unskip` | Release all skipped quests |
| `/rui debug` | Print diagnostics (please include them in bug reports) |

Minimap button: left-click toggles the guide window, right-click opens the settings.

## Bugs and ideas

Please open an [issue](https://github.com/Ego26/RestedUI/issues). For bugs, add the output of `/rui debug`, the
guide you are using and, if possible, a screenshot.

## Development

The logic is plain Lua and is tested headless with Lua 5.1 or LuaJIT:

```
luajit tests/run.lua            # all tests
luajit tests/run.lua navigator  # one test file
luajit tools/check.lua          # syntax check of all addon files
```

`tools/` and `branding/tools/` contain the generators for textures, icons, the logo and place-name data.

## License and credits

RestedUI is licensed under the [GNU GPL v3](LICENSE). It is not affiliated with RestedXP.

Bundled third-party work, each under its own license:
- [LibStub](https://www.wowace.com/projects/libstub) (public domain), CallbackHandler-1.0 (BSD) and
  [HereBeDragons](https://github.com/Nevcairiel/HereBeDragons) (BSD); see [RestedUI/Libs](RestedUI/Libs/README.md)
- [Inter](https://rsms.me/inter/) font (SIL Open Font License, [OFL.txt](RestedUI/Media/Fonts/OFL.txt))
- [Phosphor Icons](https://phosphoricons.com/) (MIT, [license](RestedUI/Media/Textures/LICENSE-phosphor-icons.txt))

Created by ego26.

---

## Deutsch

**Modernes UI für RestedXP.**

RestedXP hat mit die schnellsten Leveling-Routen, die es gibt. RestedUI lässt sie genau so, wie sie sind, und gibt
ihnen eine Bedienung, die dir auf einen Blick sagt, wohin du musst, mit wem du reden sollst und was dir noch fehlt.
Guides, Import, Schrittlogik und Quest-Automatik kommen weiter von RestedXP; RestedUI ersetzt nur, was du siehst
und anklickst.

- **Guide-Fenster:** klare Karte für den aktuellen Schritt, Vorschau der nächsten Schritte, Schrittliste mit
  Rechtsklick-Menü (überspringen, als erledigt markieren, springen), NPC-Porträt, Routenkarte, Fokus-Modus,
  Guide-Menü mit Import
- **Navigation:** eigener Pfeil mit Entfernung und Restzeit, Routen über Flugmeister, Schiffe, Zeppeline und Tram,
  Routenlinie auf Welt- und Minimap (durch alle Wegpunkte des Schritts, auch im Flug), Stern auf dem NPC per Klick
  oder Taste
- **Quest-Check:** erkennt fehlende Quests und empfiehlt *Hinführen* oder *Überspringen*
- **Einstellungen:** ein Fenster für RestedUI und alle RestedXP-Optionen; Profile laufen synchron mit RestedXP
- **Mit Questie oder QuestieDB (optional):** Umwege nach XP bewerten, Vorquest-Ketten folgen, Fundgebiete auf der Karte

**Voraussetzungen:** nur WoW Forever, RestedXP Guides (erforderlich), Questie oder QuestieDB (optional).

**Installation:** den Ordner `RestedUI` nach `World of Warcraft\_forever_\Interface\AddOns\` kopieren und
`/reload` eingeben. `/rui` zeigt die Befehle. Fehler bitte als
[Issue](https://github.com/Ego26/RestedUI/issues) melden, mit der Ausgabe von `/rui debug`.
