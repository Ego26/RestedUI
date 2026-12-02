# Changelog

Alle nennenswerten Änderungen an RestedUI. Englische Fassung: `CHANGELOG.md`.

## [Unveröffentlicht]

### Behoben

- **Der Pfeil zeigte auf eine Nebenbei-Quest statt auf den aktuellen
  Schritt.** RestedXP gibt den Pfeil dem ersten offenen Wegpunkt aller aktiven
  Schritte, Nebenbei-Schritte eingeschlossen, und streicht einen Wegpunkt,
  sobald man ihn erreicht. Während der Schritt „Töte die Söldner hier“ hieß,
  führte der Pfeil deshalb 1200 m weit zu einem Kurier aus der
  Nebenbei-Liste. Jetzt gehört der Pfeil dem aktuellen Schritt: sein nächster
  offener Wegpunkt oder, wenn man schon dort ist, sein Gebiet. Nebenbei-Quests
  behalten ihre Punkte auf der Karte; nur bei einem Schritt ganz ohne eigenen
  Wegpunkt bleibt es bei RestedXPs Wahl.

## [1.0.0] - 2026-12-02

### Neu

- **Guide-Fenster.** Eine Karte für den aktuellen Schritt: was zu tun ist, mit
  wem und wo, mit 3D-Porträt und Titel des NPCs, einem Fortschrittsbalken für
  den Guide und einer kleinen Karte des Wegs. Vorschau der nächsten Schritte;
  *Zurück* zeigt frühere Schritte, ohne den Guide zu verstellen. Schrittliste
  und Rechtsklick-Menü zum Überspringen, Abhaken oder Springen. Guide-Menü wie
  bei RestedXP, mit *Guide importieren* und den Einstellungen.
- **Navigation.** Eigener Pfeil mit Entfernung und Restzeit, zu Fuß oder
  beritten. Routen über Flugmeister, Schiffe, Zeppeline und die Tram. Eine
  Routenlinie auf Welt- und Minimap, gefärbt nach Reiseart; sie läuft durch
  alle Wegpunkte eines Schritts und im Flug vom Landeplatz weiter zum Ziel.
  Questgebiete aus Questie als farbige Flecken.
- **Stern auf dem NPC.** Ein Stern-Knopf in der Guide-Karte und eine Taste
  wählen den NPC des Schritts als Ziel und setzen einen Raidmarker: Stern zum
  Ansprechen, Totenkopf für Gegner. Forever erlaubt Raidmarker nur auf Klick
  oder Tastendruck, deshalb nie automatisch.
- **Quest-Check.** Erkennt Quests, die ein Schritt erwartet, die du aber nie
  angenommen hast, wägt den Umweg gegen den Ertrag ab und bietet *Hinführen*
  oder *Überspringen*. Funktioniert ohne Questie aus RestedXPs eigenen
  Guide-Schritten; mit Questie zusätzlich nach XP und entlang von
  Vorquest-Ketten.
- **Einstellungen.** Ein Fenster für RestedUI und alle RestedXP-Optionen, mit
  Tooltips; Schnelleinstellungen hinter dem Zahnrad, angeheftet neben dem
  Guide-Fenster. Profile laufen synchron mit RestedXP.
- **Fokus-Modus.** Eine schmale Leiste nur mit der aktuellen Aufgabe.
- **Karten-Tooltips** für Ziel, Wegpunkte und Questgebiete; ein Klick öffnet
  den Schritt im Guide-Fenster. Punkte auf der Karte geben die Maus an ein
  Questsymbol darunter ab.
