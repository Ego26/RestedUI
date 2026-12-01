# RestedUI Teil 1 – Prüfung im Spiel

Vorbereitung: WoW Forever starten. Im Charakter-Auswahlbildschirm unter „AddOns“ muss **RestedUI** aktiviert sein. Im Spiel einmal `/console scriptErrors 1` eingeben, damit Lua-Fehler sichtbar werden.

Bei jedem Punkt: Kästchen abhaken, wenn das Erwartete passiert. Wenn nicht, notier kurz, was stattdessen passiert ist (ein Screenshot hilft sehr).

- [ ] **1. Start.** Einloggen mit einem Charakter, der einen RestedXP-Guide geladen hat.
  → Das RestedUI-Fenster erscheint rechts. Das alte RestedXP-Fenster ist unsichtbar. Es kommt keine Fehlermeldung.

- [ ] **2. RestedXP arbeitet weiter.** Eine Quest annehmen oder abgeben, die der aktuelle Schritt verlangt.
  → Die Aufgabe wird abgehakt (ausgegraut), und der Schritt wechselt automatisch weiter. Auch das automatische Annehmen und Abgeben von RestedXP funktioniert wie vorher.
  **Wichtigster Punkt:** Wenn hier nichts passiert, sofort Bescheid geben.

- [ ] **3. Keine unsichtbaren Knöpfe.** Dorthin klicken, wo vorher das RestedXP-Fenster war.
  → Der Klick geht in die Spielwelt, nichts Unsichtbares reagiert.

- [ ] **4. Zurück/Weiter.** Unten auf „Zurück“ und „Weiter“ klicken.
  → Der Schritt wechselt, und „Schritt x von y“ oben stimmt.

- [ ] **5. Guide-Auswahl.** Oben auf den Guide-Namen klicken.
  → Ein Menü mit denselben Gruppen wie im RestedXP-Menü erscheint. Einen anderen Guide wählen, dann zeigt das Fenster diesen Guide. (Danach wieder zum eigenen Guide zurück.)

- [ ] **6. Manuelle Ziele.** Gibt es im Schritt eine Zeile, die man in RestedXP selbst abhaken konnte, diese anklicken.
  → Sie wird abgehakt (ausgegraut). Nochmal klicken hebt das wieder auf.

- [ ] **7. NPC-Porträt.** Bei einem „Sprich mit …“-Schritt: Wenn RestedXP die NPC-Nummer kennt, ist ein kleines 3D-Bild des NPCs zu sehen.
  → Wenn kein Bild da ist, gibt es auch keine leere Fläche, und der Name steht ganz links.

- [ ] **8. Fokus-Modus.** Zahnrad → „Fokus-Modus“. Dann über *Optionen → Tastaturbelegung → AddOns → RestedUI* eine Taste vergeben und damit umschalten.
  → Oben mittig erscheint der Balken mit der aktuellen Aufgabe, und das Fenster klappt ein. Nochmal umschalten bringt alles zurück.

- [ ] **9. Altes Fenster zurückholen.** `/rui rxp` eingeben.
  → Das RestedXP-Fenster ist wieder sichtbar und bedienbar. Nochmal `/rui rxp` macht es wieder unsichtbar.

- [ ] **10. Position merken.** Das Fenster am Kopf verschieben und über das Zahnrad die Größe ändern, dann `/reload`.
  → Position und Größe bleiben erhalten.

- [ ] **11. Umlaute und Schrift.** Texte mit ä/ö/ü/ß ansehen.
  → Alles wird korrekt und in der neuen Schrift dargestellt.

- [ ] **12. Ohne RestedXP.** RestedXP in der Addon-Liste deaktivieren und einloggen.
  → RestedUI lädt nicht, weil es RestedXP braucht. Es kommen keine Fehler. Danach RestedXP wieder aktivieren.

Weitere Befehle: `/rui` (Fenster zeigen/verstecken), `/rui focus`, `/rui reset` (Positionen zurücksetzen), `/rui help`.
