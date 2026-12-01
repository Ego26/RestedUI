# RestedUI Teil 5 – Bilder, Kartenvorschau, Reiserouten – Prüfung im Spiel

Vorbereitung: WoW **komplett neu starten** (neue Dateien). Questie aktiv. Bei Problemen `/rui debug` + Screenshot.

- [ ] **1. NPC-Modelle.** Schritte „Annehmen bei …“, „Abgeben bei …“, „Töte …“ aufrufen.
  → Oben in der Karte ein 3D-Porträt (56 px) des Questgebers/Abnehmers/Gegners neben dem Namen.
  *Stand 2026-12-01:* Porträt bei „Sprich mit Vincent Hyal“ erscheint (3D, richtiges Modell). Annehmen/Abgeben/Töten noch prüfen.
- [ ] **2. Kein falsches Modell.** Ein Schritt, bei dem RestedXP mit einem anderen NPC sprechen lässt als dem Questgeber.
  → Kein Porträt (lieber keins als ein falsches), Name bleibt.
- [x] **3. Kartenvorschau.** Schritt mit Ziel.
  → Unter den Aufgaben ein Ausschnitt der echten Zonenkarte, Ziel als goldener Ring mittig (am Kartenrand verschoben), eigener Standort als weißer Punkt (wenn in derselben Zone), Fundgebiete als orange Flecken. Klick öffnet die Weltkarte auf dieser Zone. Zahnrad → „Kartenvorschau“ schaltet sie ab.
  *Stand 2026-12-01:* War leer: Karte hing 277 px unter dem Ausschnitt (y-Vorzeichen). Behoben, bitte erneut prüfen.
- [ ] **4. Zone ohne Kartengrafik** (z. B. Instanz) → keine Vorschau, keine Fehler.
- [ ] **5. Schiff (Allianz).** Ziel in Theramore/Dustwallow, Spieler im Sumpfland.
  → Hinweis „Nimm das Schiff nach Theramore Isle“, Pfeil zur Anlegestelle in Menethil. **Bitte prüfen, ob die Anlegestelle genau stimmt** (sonst Screenshot mit `/rui debug` und Ort melden – die Koordinaten stammen aus Classic-Wissen). An Bord: „Unterwegs nach Theramore Isle“. Nach Ankunft führt der Pfeil weiter zum Ziel. Schiff verpasst und weggegangen: spätestens nach Fahrtzeit + 2 min plant der Pfeil neu.
- [ ] **6. Weitere Verbindungen prüfen** (soweit möglich): Menethil ↔ Auberdine, **Sturmwind-Hafen ↔ Auberdine (Forever)**, Auberdine ↔ Rut'theran, Ratchet ↔ Booty Bay, Tram Stormwind ↔ Ironforge; Horde: Zeppeline Orgrimmar ↔ Undercity, Orgrimmar ↔ Grom'gol, Undercity ↔ Grom'gol. Abweichende Anlegestellen bitte melden.
- [ ] **7. Linie wie bei Zygor.** Weltkarte bei einer mehrteiligen Route öffnen.
  → Durchgehende Punktlinie: Laufen gold, Flug grün, Schiff blau, Zeppelin violett, Tram grau; Flugmeister und Anlegestellen als farbige Ringe; Endziel zusätzlich als grüner Ring. Minimap zeigt die Punkte in der Nähe in derselben Farbe.
- [ ] **8. Kein Weg über das Meer.** Ziel auf anderem Kontinent ohne passende Verbindung → „Ziel auf anderem Kontinent“ wie bisher.
- [ ] **9. Ruckler.** Weltkarte offen, Route mit vielen Punkten, herumlaufen → keine spürbaren Ruckler.
