# RestedUI Teil 7 – Ohne Questie voll nutzbar – Prüfung im Spiel

Vorbereitung: WoW **komplett neu starten** (neue Dateien). Bei Problemen `/rui debug` + Screenshot.

## A) Mit Questie (alles wie bisher)
- [ ] **1. Unverändert.** Quest-Check (James-Hyal-Fall), NPC-Porträts, Fundgebiete, NPC-Titel wie in Teil 3/5/6.

## B) Ohne Questie (Questie und QuestieDB in der Addon-Liste deaktivieren, neu einloggen)
- [ ] **2. Dezenter Hinweis statt Meldung.** Kein Chat-Hinweis; im Optionsfenster (Quest-Check, Navigation) oben
  „Mit Questie zusätzlich: …“; auf der „Quest fehlt“-Karte „Mit Questie: Bewertung nach XP und Vorquest-Ketten“.
- [ ] **3. „Quest fehlt“-Karte.** James-Hyal-Fall → Karte erscheint mit „Annehmen bei Connor Rivers (Sturmwind)“,
  Bewertung nach Zeit („Umweg ~N min (ohne XP-Daten)“), „Hinführen“ führt nach Sturmwind.
- [ ] **4. Ketten** werden ohne Questie nicht erkannt (nur die fehlende Quest selbst) – kein Fehler.
- [ ] **5. Porträts lernen.** Einen NPC anvisieren oder mit der Maus berühren → bei einem Schritt mit diesem NPC
  erscheint das 3D-Porträt (auch nach `/reload` und bei anderen Charakteren).
- [ ] **6. Titel lernen.** Mit der Maus über einen NPC mit Titel (z. B. Gastwirt) → unter dem Namen „Gastwirt · Zone“.
- [ ] **7. Fundgebiete** gibt es ohne Questie nicht (Welt-/Minimap ohne orange Flecken) – keine Fehler.
- [ ] **8. Kein Ruckler beim Login** über ~1 s hinaus (Guides werden 3 s nach dem Login einmal ausgewertet).

## C) Kopfzeile
- [ ] **9. Titel und Schritt getrennt.** Kopf zeigt nur den Guide-Titel; „Schritt x von y“ steht mittig im
  abgerundeten Fortschrittsbalken; Klick auf den Balken öffnet die Schrittliste; Rand leuchtet beim Darüberfahren.
- [ ] **10. Segmente/Kacheln.** Im Popover steht „Normal“ im aktiven (goldenen) Segment lesbar; RestedXP-Kacheln
  im Optionsfenster zeigen Name und Beschreibung.
- [ ] **11. Aktive Ziele/Gegenstände im Popover.** Gruppe „Fenster“: Schalter „Aktive Ziele“ und „Aktive Gegenstände“
  blenden RestedXPs Fenster ein/aus (wie in RestedXPs Einstellungen „Aktivieren Aktiv Zielfenster“ bzw.
  „Fenster fuer aktive Items ausblenden“ – dort umgekehrt).
