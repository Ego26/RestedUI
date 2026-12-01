# RestedUI Teil 2 – Navigation – Prüfung im Spiel

Vorbereitung: WoW **komplett neu starten** (neue Dateien). Teil 1 sollte vorher geprüft sein (`part1-ingame-checklist.md`).
Bei Problemen: `/rui debug` und Screenshot.

- [ ] **1. Pfeil erscheint.** Einen Schritt mit Ziel aufrufen (z. B. „Sprich mit …“).
  → Goldener RestedUI-Pfeil oben in der Bildschirmmitte, darunter „120 m · 0:40“. RestedXPs alter Pfeil ist **nicht** zu sehen.
- [ ] **2. Richtung stimmt.** Auf das Ziel zulaufen, dann umdrehen.
  → Der Pfeil zeigt immer zum Ziel (Spitze nach oben = geradeaus). Entfernung und Zeit werden kleiner. **Falls die Richtung gespiegelt oder um 90° verdreht ist, sofort melden.**
- [ ] **3. Ziel erreicht.** Ans Ziel laufen.
  → Pfeil wird grün; RestedXP hakt den Wegpunkt ab und der Pfeil springt zum nächsten Ziel.
- [ ] **4. Pfeil verschieben.** Pfeil mit der Maus ziehen, `/reload`.
  → Position bleibt. Mit „Fenster sperren“ lässt er sich nicht ziehen.
- [ ] **5. Weltkarte.** Karte öffnen (M).
  → Goldener Zielring am Ziel, goldene Punkte als Weg vom Spieler zum Ziel, kleine Punkte für weitere Wegpunkte, gedimmte Punktlinien bei Guide-Pfaden. RestedXPs eigene Pins sind weg.
- [ ] **6. Minimap.** Herumlaufen.
  → Zielring am Rand der Minimap, wenn das Ziel außerhalb liegt; Punkte des Wegs im Umkreis folgen dem Spieler.
- [ ] **7. Gebiete (mit Questie).** Einen Töten-/Sammeln-Schritt aufrufen.
  → Gegner-/Fundorte als weiche orange Flächen auf Welt- und Minimap. Hat der Schritt kein eigenes Ziel, zeigt der Pfeil auf den nächsten Fundort.
- [ ] **8. Flugroute.** Ein weit entferntes Ziel auf demselben Kontinent mit bekannten Flugpunkten.
  → Hinweis „Zum Flugmeister: …“, grüne Punkte für die Flugstrecke auf der Weltkarte. Am Flugmeister: „Flieg nach …“. Im Flug: „Im Flug“. Nach der Landung führt der Pfeil zum Ziel.
- [ ] **9. Flugpunkt lernen.** Strecke an einem noch unbekannten Flugpunkt vorbei.
  → Hinweis „Unterwegs Flugpunkt lernen: …“.
- [ ] **10. Anderer Kontinent.** Ziel auf einem anderen Kontinent.
  → „Ziel auf anderem Kontinent“, kein sinnloser Pfeil, keine Fehler.
- [ ] **11. Ruhestein-Hinweis.** Ruhestein benutzen, dann einen Guide-Abschnitt, der bald `.hs` nutzt.
  → Unter der Karte: „Ruhestein in 6:12 bereit – Schritt N nutzt ihn“, zählt herunter.
- [ ] **12. Zahnrad-Schalter.** „RestedUI-Pfeil“ aus.
  → RestedXPs alter Pfeil und seine Pins sind wieder da. Wieder an → unsere Anzeige. „Weg auf der Karte“ und „Gebiete auf der Karte“ schalten die Punkte/Flächen.
- [ ] **13. Ohne Questie.** Questie deaktivieren, neu einloggen.
  → Alles außer Gebieten funktioniert, keine Fehler.
- [ ] **14. Ruckler.** Bildrate (z. B. mit `/fps` bzw. Strg+R) mit und ohne RestedUI-Pfeil vergleichen.
  → Kein spürbarer Unterschied.
