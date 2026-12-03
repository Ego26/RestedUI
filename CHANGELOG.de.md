# Changelog

Alle nennenswerten Änderungen an RestedUI. Englische Fassung: `CHANGELOG.md`.

## [Unveröffentlicht]

### Geändert

- **Guide ausblenden blendet alles aus.** Ein Linksklick auf den
  Minimap-Knopf (oder `/rui`) schloss bisher nur das Fenster; Pfeil, Linie,
  Zielringe und Fokusleiste blieben auf dem Bildschirm und auf den Karten.
  Jetzt verschwinden sie mit, und alles kommt zusammen zurück, wenn du den
  Guide wieder zeigst. Der Fokus-Modus bleibt dabei eingeschaltet.

- **Der Pfeil im Flug.** Statt nur „Im Flug“ wird der Pfeil zu einem
  Flugsymbol, nennt das Flugziel und zählt bis zur Landung herunter, neben der
  Entfernung zu deinem Ziel. Flugziel und Flugzeit kommen von RestedXP, aus
  denselben Daten wie seine Flugleiste. Geht die Reise nach der Landung weiter,
  etwa mit dem Schiff ab Auberdine, steht das schon unter dem Pfeil („Danach:
  Nimm das Schiff nach Hafen von Menethil“), und die Karten zeigen den Weg ab
  dem Landeplatz.

- **Man sieht, wenn der Pfeil zu einer Nebenbei-Quest führt.** Der Guide
  schickt den Pfeil oft zuerst zu einem Nebenbei-Schritt, etwa zu einem
  Kurier, der seinen Weg nur alle paar Minuten abläuft, während die Karte den
  Hauptschritt zeigt. Der Pfeil folgt weiter dem Guide, aber die Zeile darunter
  beginnt jetzt mit „Nebenbei:“, und im Guide-Fenster ist diese Aufgabe mit
  einem kleinen Pfeil markiert und hebt sich vom Rest der Nebenbei-Liste ab.

### Behoben

- **Der Pfeil schickt dich zum Flugmeister, wenn Fliegen schneller ist.** Wer
  in Eisenschmiede beim Greifenmeister stand und zum Hafen von Menethil wollte,
  sollte laufen, weil der Pfeil den Flug mit der Luftlinie über die Berge
  verglich. Die Laufzeit rechnet jetzt mit dem echten Umweg, und wer schon am
  Flugmeister steht, fliegt, sobald der Flug überhaupt Zeit spart.

- **Von Darnassus geht es durchs Portal hinunter.** Oben auf Teldrassil zog
  der Pfeil eine Luftlinie den Baum hinab zum Flugmeister in Rut'theran oder
  quer übers Meer zum Schiff in Auberdine. RestedUI weiß jetzt, dass Darnassus
  nur über das Portal erreichbar ist: Der Pfeil führt erst zum Portal („Nimm
  das Portal nach Rut'theran Village“), dann weiter zum Flugmeister oder zum
  Schiff. Auf den Karten sind Ein- und Ausgang des Portals mit je einem rosa
  Ring markiert, ohne Linie durch den Stamm.

- **Die Linie auf den Karten geht mit dir mit.** Die Linie von deiner Figur
  zum Ziel begann bisher dort, wo du kurz zuvor gestanden hattest, und wurde
  nur etwa jede Sekunde nachgezogen, auf der Weltkarte sogar erst, wenn sich
  die Route änderte. Jetzt beginnt sie genau bei deiner Figur und folgt jedem
  Schritt, auf der Minimap wie auf der offenen Weltkarte. Außerdem hat sie
  weiche Kanten, schräge Linien sehen nicht mehr gezackt aus, sie endet am Rand
  des Zielrings (und der Ringe an Flugmeistern und Anlegern), statt hinein zu
  laufen, und auf der Minimap beginnt sie neben deinem Pfeil statt quer
  darüber.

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
