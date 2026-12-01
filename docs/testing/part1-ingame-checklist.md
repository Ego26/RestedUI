# RestedUI Teil 1 – Prüfung im Spiel

Vorbereitung: WoW Forever starten. Im Charakter-Auswahlbildschirm unter „AddOns“ muss **RestedUI** aktiviert sein. Im Spiel einmal `/console scriptErrors 1` eingeben, damit Lua-Fehler sichtbar werden.

Bei jedem Punkt: Kästchen abhaken, wenn das Erwartete passiert. Wenn nicht, notier kurz, was stattdessen passiert ist (ein Screenshot hilft sehr).

- [x] **1. Start.** Einloggen mit einem Charakter, der einen RestedXP-Guide geladen hat.
  → Das RestedUI-Fenster erscheint rechts. Das alte RestedXP-Fenster ist unsichtbar. Es kommt keine Fehlermeldung.
  Nach einem kompletten WoW-Neustart (nicht nur `/reload`) sind alle Texte da: NPC-Name, Ort, „Zurück“, „–“.
  Mit RestedXP-Beta-Features + V2-Oberfläche: Auch das V2-Fenster (Schrittliste links) bleibt unsichtbar, auch nach Ortswechsel und Schrittwechsel.
  *Stand 2026-12-01:* Fenster erscheint, kein Startfehler (`/rui debug`), klassisches und V2-Fenster unsichtbar. Offen: Texte direkt nach komplettem Neustart bestätigen.

- [ ] **2. RestedXP arbeitet weiter.** Eine Quest annehmen oder abgeben, die der aktuelle Schritt verlangt.
  → Die Aufgabe wird abgehakt (ausgegraut), und der Schritt wechselt automatisch weiter. Auch das automatische Annehmen und Abgeben von RestedXP funktioniert wie vorher.
  **Wichtigster Punkt:** Wenn hier nichts passiert, sofort Bescheid geben.

- [ ] **3. Keine unsichtbaren Knöpfe.** Dorthin klicken, wo vorher das RestedXP-Fenster war, und dort am Mausrad drehen.
  → Der Klick geht in die Spielwelt, nichts Unsichtbares reagiert. Das Mausrad zoomt die Kamera.

- [ ] **4. Zurück/Weiter.** Unten auf „Zurück“ und „Weiter“ klicken.
  → Der Schritt wechselt, und „Schritt x von y“ oben stimmt.

- [ ] **5. Guide-Auswahl.** Oben auf den Guide-Namen klicken.
  → Ein Menü mit denselben Gruppen wie im RestedXP-Menü erscheint. Untermenüs bleiben auf dem Bildschirm (am rechten Rand öffnen sie nach links). Einen anderen Guide wählen, dann zeigt das Fenster diesen Guide. (Danach wieder zum eigenen Guide zurück.)
  → Anweisungszeilen wie „Sprich mit …“ sind normal hell, nicht ausgegraut. Es gibt keine Zeilen, die dauerhaft „Lädt …“ zeigen.
  *Stand 2026-12-01:* Menü mit Gruppen und Untermenüs erscheint, Anweisungszeilen hell, kein „Lädt …“. Offen: Untermenü am rechten Rand, anderen Guide laden.

- [ ] **6. Manuelle Ziele.** Gibt es im Schritt eine Zeile, die man in RestedXP selbst abhaken konnte, diese anklicken.
  → Sie wird abgehakt (ausgegraut). Nochmal klicken hebt das wieder auf.

- [ ] **7. NPC-Porträt.** Bei einem „Sprich mit …“-Schritt: Wenn RestedXP die NPC-Nummer kennt, ist ein kleines 3D-Bild des NPCs zu sehen.
  → Wenn kein Bild da ist, gibt es auch keine leere Fläche, und der Name steht ganz links.
  → Bei einem langen Schritt mit Scrollen im Fenster: Das Porträt verschwindet beim Hochscrollen sauber und malt nicht über den Kopf des Fensters.

- [ ] **8. Fokus-Modus.** Zahnrad → „Fokus-Modus“. Dann über *Optionen → Tastaturbelegung → AddOns → RestedUI* eine Taste vergeben und damit umschalten.
  → Oben mittig erscheint der Balken mit der aktuellen Aufgabe, und das Fenster klappt ein. Nochmal umschalten bringt alles zurück.

- [ ] **9. Altes Fenster zurückholen.** `/rui rxp` eingeben.
  → Das RestedXP-Fenster ist wieder sichtbar und bedienbar. Nochmal `/rui rxp` macht es wieder unsichtbar.

- [ ] **10. Position merken.** Das Fenster am Kopf verschieben und über das Zahnrad die Größe ändern, dann `/reload`.
  → Position und Größe bleiben erhalten.

- [x] **11. Umlaute und Schrift.** Texte mit ä/ö/ü/ß ansehen.
  → Alles wird korrekt und in der neuen Schrift dargestellt.
  *Geprüft 2026-12-01:* „Zurück“, „Größe: 100 %“, „Sumpfland“ korrekt in Inter.

- [ ] **12. Ohne RestedXP.** RestedXP in der Addon-Liste deaktivieren und einloggen.
  → RestedUI lädt nicht, weil es RestedXP braucht. Es kommen keine Fehler. Danach RestedXP wieder aktivieren.

Weitere Befehle: `/rui` (Fenster zeigen/verstecken), `/rui focus`, `/rui reset` (Positionen zurücksetzen), `/rui help`.

## Teil 1b – Leiste, Fenstergröße, Anpassung

Wichtig: Nach diesem Update WoW **komplett neu starten** (neue Datei im Addon).

- [x] **13. Leiste „Aktive Ziele“/„Aktive Gegenstände“.** Einen Schritt mit NPC/Gegner bzw. Quest-Gegenstand aufrufen.
  → Die Rahmen erscheinen in RestedUI-Optik direkt unter dem Fenster, nebeneinander. Klick visiert den NPC an bzw. benutzt den Gegenstand. Ohne Gegenstände rückt „Aktive Ziele“ ganz nach links. Die Rahmen lassen sich nicht mehr einzeln wegziehen.
- [ ] **14. Leiste am Rand und im Kampf.** Fenster ganz an den unteren Bildschirmrand schieben; danach im Kampf das Fenster verschieben.
  → Unten ohne Platz sitzt die Leiste über dem Fenster. Im Kampf bleibt sie stehen und dockt nach dem Kampf wieder an. Keine Meldung „Aktion blockiert“.
- [ ] **15. Fenstergröße.** Am Griff rechts unten ziehen (breiter/schmaler, höher/kürzer), dann `/reload`.
  → Grenzen ca. 280 × 220 bis 600 breit. Texte brechen um, langer Inhalt scrollt. Größe bleibt nach `/reload`. „Fenster sperren“ blendet den Griff aus. Zahnrad → „Größe zurücksetzen“ macht die Höhe wieder automatisch.
- [ ] **16. Zahnrad-Menü.** Schrift (Klein/Normal/Groß), Deckkraft, „Danach: 0–5“, „Nebenbei zeigen“, „Skalierung“ durchklicken.
  → Jede Einstellung wirkt sofort und bleibt nach `/reload`. Die Leiste folgt der Deckkraft.

## Teil 1c – Zurück, Rechtsklick-Menü, Schrittliste

- [ ] **17. Zurück zeigt Vorschau.** Ein paar Schritte weiterspielen, dann „Zurück“ (auch bei „Innkeeper Anderson“ mit der leeren Sprungmarke davor).
  → Oben steht „Vorschau – Schritt N“ mit dem zuletzt besuchten Schritt. Kein Zurückwerfen nach vorne. Mehrmals „Zurück“ geht weiter zurück, „Weiter“ wieder vor bis zum aktuellen Schritt. Gibt es keinen früheren Schritt, ist „Zurück“ ausgegraut.
- [ ] **18. Hierhin springen / Zum aktuellen Schritt.** In der Vorschau beide Knöpfe ausprobieren.
  → „Hierhin springen“ setzt RestedXP auf diesen Schritt (bei schon erledigten Schritten springt RestedXP wie gewohnt weiter). „Zum aktuellen Schritt“ beendet die Vorschau.
- [ ] **19. Rechtsklick-Menü.** Rechtsklick auf die Karte, eine Aufgabe, eine „Nebenbei“- und eine „Danach“-Zeile.
  → Menü mit: Zu Schritt N springen bzw. Schritt überspringen, Aufgabe überspringen/zurücknehmen (nur auf Aufgaben), Guide neu laden, Anderen Guide wählen, RestedXP-Optionen, Feedback zu Schritt N. Jeder Eintrag tut, was er sagt.
- [ ] **20. Schrittliste.** Auf „Schritt x von y“ klicken.
  → Liste aller Schritte, aktueller in Gold, erledigte ausgegraut, Mausrad scrollt. Linksklick zeigt die Vorschau, Rechtsklick das Menü. Esc schließt.
- [ ] **21. Linksklick auf Aufgaben** tut absichtlich nichts (später: Pfeil auf dieses Ziel). Ein Linksklick auf eine „Danach“-Zeile zeigt deren Vorschau.
