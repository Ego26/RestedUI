# RestedUI Teil 6 – Feinschliff – Prüfung im Spiel

Vorbereitung: WoW **komplett neu starten** (neue Bilddateien). Bei Problemen `/rui debug` + Screenshot.

- [ ] **1. Zahnrad-Popover.** Zahnrad oben im Fenster.
  → Gruppen „Darstellung“, „Navigation“, „Fenster“ mit Trennlinien; Schrift als drei Segmente (Klein/Normal/Groß),
  Skalierung/Deckkraft/Danach-Schritte mit −/+ (am Ende ausgegraut), Schalter rechts. Unten „Größe zurücksetzen“
  und „Alle Einstellungen …“. Weicher Schatten. Esc, Klick daneben oder erneuter Klick aufs Zahnrad schließt.
  Segmente hellen beim Darüberfahren auf. Im Optionsfenster (Fenster-Bereich) dieselben Segmente und −/+.
- [ ] **2. Gleicher Stand überall.** Im Popover etwas ändern, dann „Alle Einstellungen …“ → gleicher Wert; im
  Optionsfenster ändern (Popover offen) → Popover zeigt es sofort.
- [ ] **3. Symbole.** Schritte mit Sprechen, Annehmen (!), Abgeben (?), Töten, Sammeln, Fliegen, Ruhestein.
  → Je ein eigenes, einfarbiges Symbol im Kästchen, keine Doppel-Symbole mehr (früher: grauer Punkt + Sprechblase
  bei „Talk to …“); „Click on …“ zeigt einen Mauszeiger. Farbe nur bei Annehmen (gelb), Abgeben/erledigt (grün)
  und Questzielen (gold), sonst neutral. Erledigte Aufgaben zeigen einen grünen Haken.
- [ ] **4. Scrollen.** Fenster kleiner ziehen, bis es scrollt.
  → Oben/unten weiche Ausblendkante (nur wo noch Inhalt ist), rechts schmaler Scrollbalken. Passt alles hinein:
  weder Kante noch Balken. Optionsfenster: langer RestedXP-Reiter (z. B. Look and Feel) zeigt ebenfalls Balken.
- [ ] **5. „Quest fehlt“-Karte.** James-Hyal-Fall (Teil 3, Punkt 1).
  → Dunkle Karte mit orangem Strich links, Titel weiß; Ort grau; Bewertung farbig (grün = lohnt,
  orange = lieber überspringen); Knöpfe gleich breit über die ganze Breite.
- [ ] **6. Nebenbei/Danach.** Lange Zeile (z. B. „The Shadowy Assassin attack …“).
  → Bis zu zwei Zeilen, dann „…“; Symbol oben bündig; Zeile nicht höher als nötig (zwei Zeilen, keine Lücke darunter).
- [ ] **7. Routenkarte, gleiche Zone.** Schritt mit Ziel in deiner Zone.
  → Karte zeigt dich (weißer Pfeil, dreht mit), goldene Punkte zum Ziel, goldener Ring am Ziel, oben Zonenname
  und Restzeit. Runde Ecken. Klick öffnet die Weltkarte.
- [ ] **8. Routenkarte, andere Zone.** Ziel in einer Nachbarzone/weit weg (z. B. Menethil → Southshore).
  → Weiter herausgezoomt (Kontinentkarte), Route mit Flug grün und Ringen am Flugmeister. Kurz über eine Zonengrenze
  (z. B. Wald von Elwynn → Westfall) bleibt es bei der Zonenkarte. Der Ausschnitt springt nicht bei jeder
  Aktualisierung; Zielring nie unter dem Zonennamen. Beim Laufen bleibt der
  Pfeil im Bild (Ausschnitt folgt).
- [ ] **9. Vorschau früherer Schritte** („Zurück“) → Karte nur mit Ziel, ohne Route/Spieler.
- [ ] **10. NPC-Modell blinkt nicht mehr.** Eine Minute auf einem Schritt mit Porträt stehen bleiben.
  → Modell bleibt ruhig. Unbekannter NPC: Modell erscheint nach kurzer Zeit (wird nachgeladen).
- [ ] **11. Schatten.** Fenster, Popover, Menüs, Schrittliste, Fokusleiste, Optionsfenster haben einen weichen
  Schatten; Klicks direkt neben dem Fenster gehen weiterhin in die Spielwelt.
- [ ] **12. Deckkraft.** Deckkraft auf 60 % → Fenster, Schatten, Ausblendkanten und Kartenecken passen zusammen.
- [ ] **13. Eingeklappt.** Fenster mit fester Höhe scrollen lassen, dann Fokus-Modus an.
  → Keine Ausblendkante und kein Scrollbalken unterhalb der Kopfzeile.

## Nachtrag (Spieltest-Rückmeldungen, 2026-12-01)

- [ ] **14. Popover am linken Rand.** Fenster ganz links → Popover öffnet sich nach rechts, nichts abgeschnitten,
  kein „…“; deutlich kürzer (RestedXP-Fenster-Schalter nur noch im Optionsfenster).
- [ ] **15. Tooltips.** Über jede RestedUI-Einstellung fahren (Popover und Optionsfenster, auch direkt über Schalter
  oder Regler) → Erklärung erscheint.
- [ ] **16. RestedXP-Aktionen** (Schnellzugriff oben) als Kacheln in zwei Spalten; Rand leuchtet beim Darüberfahren.
- [ ] **17. „?“ gelb-gold** wie im Spiel (Haken bleibt grün).
- [ ] **18. Kein Guide-Check-Fenster** mehr beim Laden eines Guides.
- [ ] **19. Zurückspringen nach „Überspringen“.** Quest überspringen, weiterspielen, dann über die Schrittliste
  zum Schritt davor und „Hierhin springen“ → RestedXP bleibt dort, die „Quest fehlt“-Karte erscheint wieder.
- [ ] **20. Hinführen abbrechen.** „Hinführen“ → Knopf wird „Hinführen beenden“ → Pfeil wieder auf RestedXPs Ziel,
  auch bei automatisch gelenkten (lohnenden) Vorquests.
- [ ] **21. Bewertung nachvollziehbar.** „Der vermisste Diplomat“: „Vorher nötig: … (6 Teile)“; unter der Bewertung
  „Weg ~X min + N Quests ~Y min · ≈ A XP/min, dein Tempo ≈ B XP/min“.
- [ ] **22. „Aktive Ziele“ verschieben.** Am Titel ziehen → bleibt dort und wandert mit dem Fenster mit; Rechtsklick
  auf den Titel → wieder unter dem Fenster. Im Kampf nicht ziehbar; beginnt ein Kampf beim Ziehen oder
  verschwindet die Leiste (Ziel tot), bleibt nichts am Mauszeiger hängen.
- [ ] **23. Dünne Linien.** Weltkarte, Minimap und Routenkarte: durchgehende, dünne Linie (2–3 px) statt Punkte;
  Minimap: Linie endet sauber am Rand, folgt beim Laufen, Zoomen und Drehen, liegt unter dem Zielring.
  Weltkarte: auch Abschnitte über eine Zonengrenze sind in der Zonenansicht zu sehen; Linienbreite bleibt beim
  Zoomen gleich. In einer Instanz keine stehengebliebenen Linien auf der Minimap.
- [ ] **24. Karte aufgedeckt.** Routenkarte zeigt die ganze Zone aufgedeckt (eigene Daten aus Forever, auch unerkundet;
  stimmt mit Leatrix/OpenMap überein); nicht mehr verschwommen.
- [ ] **25. Im Gebäude.** Im Gasthaus nah am NPC → oben rechts „Im Gebäude · ganz nah“; unter dem NPC-Namen z. B.
  „Gastwirt · Sumpfland“.
