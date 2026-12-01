# RestedUI Teil 3 – Quest-Check – Prüfung im Spiel

Vorbereitung: WoW **komplett neu starten** (neue Dateien). Questie muss aktiv sein. Bei Problemen `/rui debug` + Screenshot.

- [x] **1. Der James-Hyal-Fall.** Guide „32-33 Hillsbrad/Arathi“ laden, ohne „James Hyal“ (1301) im Questlog.
  *Stand 2026-12-01:* Hinweis kam nicht – Quest-Check stürzte ab (Geo.lua:10, halbe Spielerposition aus Core.lua). Behoben, bitte erneut prüfen.
  → Über der Karte erscheint orange „Quest fehlt: James Hyal“ mit „Annehmen bei Connor Rivers (Sturmwind)“ und einer Bewertung („Lohnt sich …“ oder „Umweg ~X min für ~Y XP – lieber überspringen“). Ggf. „Schaltet N weitere Quests in diesem Guide frei“.
- [ ] **2. Überspringen.** „Überspringen“ klicken.
  → Der Vorschritt verschwindet; „James Hyal abgeben“ **und** die Folgequest „James Hyal annehmen“ (1302) sind übersprungen. Nach `/reload` bleibt das so.
- [ ] **3. Lohnender Vorschritt übernimmt den Pfeil.** Eine fehlende Quest, deren Umweg sich lohnt (nah, viel XP).
  → Der RestedUI-Pfeil und der Kartenring zeigen zum Questgeber; nach dem Annehmen verschwindet der Vorschritt und der Pfeil geht zurück zum Guide-Ziel.
- [ ] **4. „Hinführen“.** Bei einem Vorschritt, der sich nicht lohnt, „Hinführen“ klicken.
  → Pfeil führt jetzt zum Questgeber.
- [ ] **5. Kette.** Fehlt eine Vorquest-Kette (mehrere Quests), steht „Vorher nötig: A, B“ da, und der Pfeil führt zur ersten.
- [ ] **6. Questgeber ohne Ort.** Quest, die von einem Gegenstand startet.
  → „Ort unbekannt (Gegenstand)“, kein „Hinführen“, keine Fehler.
- [ ] **7. Optionale Abgabe.** Ein Guide-Schritt mit optionaler Abgabe (negative ID im Guide) → kein Vorschritt.
- [ ] ~~**8. Guide-Check-Popup.**~~ *Entfernt in Teil 6 (Nutzer: nervig, ohne Nutzen).* Einen Guide laden.
  → Nach ca. 2 s (nur wenn es etwas zu melden gibt): „Guide-Check“ mit „N Quests fehlen (M lohnen sich)“. Abbruch-Vorschläge („Quests im Log, die kein Guide braucht“) erscheinen nur, wenn RestedXP alle Guides lesbar bereithält – meist steht stattdessen „Nicht alle Guides lesbar – keine Abbruch-Vorschläge.“ (gewollt: lieber zu wenig vorschlagen). Esc/„Schließen“ schließt. Kommt pro Guide nur einmal je Sitzung.
- [ ] ~~**9. Abbrechen mit Bestätigung.**~~ *Entfernt in Teil 6.* „Abbrechen“ bei einer überflüssigen Quest.
  → Bestätigungsdialog; erst „Ja“ bricht ab. Nichts wird je ohne Klick abgebrochen.
- [ ] **10. Freigeben.** `/rui unskip`.
  → Chat: „N übersprungene Quests wieder freigegeben.“, die übersprungenen Aufgaben sind wieder offen, die Vorschritte erscheinen wieder (ohne Neuladen).
- [ ] **11. Ohne Questie.** Questie/QuestieDB deaktivieren, neu einloggen.
  → Einmal im Chat „Ohne Questie ist der Quest-Check aus.“, sonst keine Fehler.
