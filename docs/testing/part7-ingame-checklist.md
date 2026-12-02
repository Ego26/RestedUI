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
- [ ] **5. Porträts lernen.** Den NPC des aktuellen Schritts ansprechen (oder anvisieren/mit der Maus berühren) → das
  3D-Porträt erscheint sofort (auch nach `/reload` und bei anderen Charakteren; klappt auch, wenn der Guide den
  NPC englisch nennt).
- [ ] **6. Titel lernen.** Mit der Maus über einen NPC mit Titel (z. B. Gastwirt) → unter dem Namen „Gastwirt · Zone“.
- [ ] **7. Fundgebiete** gibt es ohne Questie nicht (Welt-/Minimap ohne orange Flecken) – keine Fehler.
- [ ] **8. Kein Ruckler** beim Login und beim ersten Schritt (RestedUI liest nur RestedXPs schon geparste Schritte).
- [ ] **8b. Kurz nach dem Login** kann die „Quest fehlt“-Karte noch ohne Ort sein, solange RestedXP Guides im
  Hintergrund einliest – nach spätestens etwa einer Minute ist der Ort da.

## C) Kopfzeile
- [ ] **9. Titel und Schritt getrennt.** Kopf zeigt nur den Guide-Titel; „Schritt x von y“ steht mittig im
  abgerundeten Fortschrittsbalken; Klick auf den Balken öffnet die Schrittliste; Rand leuchtet beim Darüberfahren.
- [ ] **10. Segmente/Kacheln.** Im Popover steht „Normal“ im aktiven (goldenen) Segment lesbar; RestedXP-Kacheln
  im Optionsfenster zeigen Name und Beschreibung.
- [ ] **11. Aktive Ziele/Gegenstände im Popover.** Gruppe „Fenster“: Schalter „Aktive Ziele“ und „Aktive Gegenstände“
  blenden RestedXPs Fenster ein/aus (wie in RestedXPs Einstellungen „Aktivieren Aktiv Zielfenster“ bzw.
  „Fenster fuer aktive Items ausblenden“ – dort umgekehrt).
- [ ] **12. Forever-eigene Quests mit Questie.** Fehlt eine Quest, die Questie nicht kennt (Forever-neu), erscheint
  die „Quest fehlt“-Karte trotzdem mit Questgeber/Ort aus den Guides.
- [ ] **13. Karten-Tooltips.** Auf Welt- und Minimap über den goldenen Zielring fahren → was zu tun ist, Hinweis
  (z. B. „Flieg nach Southshore“) und Entfernung · Zeit; über Flugmeister-/Anlegestellen-Ring → wohin es geht;
  über Guide-Wegpunkte → deren Text; über orange Fundgebiete → „Questziele in diesem Gebiet“.
- [ ] **14. Schrift „Groß“.** Im Popover auf „Groß“ → Popover baut sich breiter neu auf, nichts überlappt
  (Segmente, −/+, Fuß-Knöpfe); offenes Optionsfenster ebenso.
- [ ] **15. Folgequests in späteren Guides.** Bei einer fehlenden Quest mit Kette (z. B. „Der vermisste Diplomat“)
  steht „Schaltet N weitere Quests in diesem Guide frei (+M in den nächsten Guides)“, sofern spätere Guides
  Folgequests enthalten (James Hyal hat laut Questie keine Folgequests – dort keine Zeile).
- [ ] **16. Kartentooltip neu.** Über den goldenen Zielring fahren → dunkle RestedUI-Karte: Titel (NPC), Aufgaben
  mit Symbol (Sprechblase, „?“ gold …), Weg-Hinweis mit Reise-Symbol, unten „6 m · 1 s“ (deutsches Spiel in
  Metern, wie der Pfeil) und rechts „Klicken: Schritt öffnen“. Auch bei Schrift „Groß“ nichts abgeschnitten.
- [x] **17. Klick auf Kartenpunkt.** Klick auf der Weltkarte auf Zielring/Flugmeister/Fundgebiet → Weltkarte schließt,
  Leitfenster ist sichtbar (auch wenn vorher zu- oder eingeklappt) beim aktuellen Schritt und sein Rand leuchtet kurz
  gold auf; auf der Minimap genauso (ohne Karte zu schließen). Klick auf einen goldenen Wegpunkt eines anderen
  Schritts → Vorschau dieses Schritts mit „Hierhin springen“. Passiert nichts: `/rui debug` → Zeile `mapclick`.
- [ ] **18. Hinweis-Quest (James Hyal, nicht Magier).** Schritt „Talk to Vincent Hyal / Turn in James Hyal“ ohne
  die Quest → Karte „Optionale Hinweis-Quest: James Hyal“ mit „Nicht nötig – die Folgequest … gibt es auch ohne
  sie“; Pfeil führt NICHT nach Sturmwind; „Überspringen“ ist hervorgehoben, „Hinführen“ geht trotzdem.
- [ ] **19. Hinweis-Quest mit schon angenommener Folgequest.** Hast du „James Hyal“ (1302) schon (oder erledigt) und
  stehst bei Vincent Hyal → keine „Optionale Hinweis-Quest“-Karte; „Turn in James Hyal“ wird still übersprungen,
  RestedXP geht weiter, sobald der Rest des Schritts erledigt ist.
- [ ] **20. Ziel am Pfeil.** Unter dem Pfeil steht, was am Ziel zu tun ist (z. B. „Talk to Vincent Hyal“; beim
  Hinführen zu einer fehlenden Quest „Annehmen: …“), darunter klein Entfernung · Zeit; Reise-Hinweis bleibt oben.
- [ ] **21. Flugziel auf der Flugkarte.** Beim Flugmeister in einem „.fly“-Schritt (z. B. Shellei Brondir → Ironforge)
  die Flugkarte öffnen → Zielknoten pulsiert mit Goldring, darüber Schild „Flieg nach Eisenschmiede/Ironforge“. Auch
  wenn RestedUIs Route einen Flug vorschlägt (Hinweis „Flieg nach …“ am Pfeil). Karte schließen → Markierung weg.
- [ ] **22. Heimat setzen wie Zygor.** Im Schritt „Set your Hearthstone to Southshore“ den Gastwirt ansprechen →
  RestedUI wählt „Macht dieses Gasthaus zu Eurem Heimatort“, der Bestätigungsdialog erscheint sofort, du bestätigst
  selbst. Mit gedrückter Umschalttaste: normales Gespräch. In anderen Schritten: normales Gespräch.
- [ ] **23. Wegpunkt-Schritte.** 32-33 Hillsbrad/Arathi, Schritt „Head to the Alterac Mountains hill located furthest
  west“: Karte zeigt diese Zeile mit Wegpunkt-Symbol (nicht leer), der Pfeil darunter denselben Text.
- [ ] **24. Kein leerer Platz oben.** Schritt ohne NPC (z. B. 32-33 Hillsbrad, „Click the Syndicate Documents“): oben nur
  die Zonenzeile, direkt darunter die Aufgaben – keine Porträt-hohe Lücke.
- [ ] **25. „Im Gasthaus“ / „Im Gebäude“.** Gastwirt-/Heimat-Schritt: Kartenvorschau zeigt rechts oben „Im Gasthaus · 7 s“
  (auch von draußen), drinnen nah „Im Gasthaus · ganz nah“; Zonenname dann ausgeblendet (kein „…“). Einen NPC drinnen
  angesprochen (z. B. Vincent Hyal) → beim nächsten Mal (auch Twink) „Im Gebäude · …“.
- [ ] **26. Kein Rückfall auf RestedXPs Pfeil im Kampf.** Gegner bekämpfen, während der Pfeil läuft → RestedUI-Pfeil und
  -Karte bleiben; `/rui debug` zeigt keinen „secret number value“-Fehler.
- [x] **27. Fundgebiet-Tooltip.** Über einen orangen Fleck fahren → „Questziele in diesem Gebiet“ und darunter die Aufgabe
  (z. B. „Toeten Mountain Lions and Hulking Mountain Lions“) mit Symbol; Klick öffnet den Schritt.
- [ ] **28. „Nebenbei“/„Danach“ ohne „…“.** Lange Zeilen (z. B. „Check the westernmost hill …“) bis drei Zeilen voll
  lesbar; noch längere zeigen beim Darüberfahren den ganzen Text.
- [ ] **29. Umlaute.** Aufgaben „Töten …“ statt „Toeten …“; RestedXP-Optionen im Optionsfenster mit Umlauten
  („Schriftgröße“, „für“, „überspringen“). Namen wie „Raene“ unverändert.
- [ ] **30. Pfeil/Tooltip zeigen den Hauptschritt.** In Süderstade (angehefteter Hinweis „Der Angriff des Shadowy
  Assassin … zufälliges Ereignis“ aktiv): unter dem Pfeil und im Ziel-Tooltip steht der Hauptschritt
  („Sprecht mit Innkeeper Anderson“ bzw. Titel „Innkeeper Anderson“), nicht der Hinweis.
- [ ] **31. Rechtsklick-Menü.** Klick daneben schließt es; bei offenen Aufgaben steht „Als erledigt markieren“ (hakt
  die Aufgabe wie RestedXP ab).
- [ ] **32. Ruhestein schon gebunden.** Am Ziel (Gasthaus Southshore) hakt sich „Bindet euren Ruhestein …“ selbst ab, wenn
  der Unterbereich dem Heimatort entspricht (auch ohne vorheriges Binden mit RestedUI). Sonst: einmal beim Gastwirt binden (RestedUI merkt sich Gastwirt + Ort). Kommt der Schritt
  „Bindet euren Ruhestein in …“ bei diesem Gastwirt erneut (z. B. anderer Guide), hakt er sich selbst ab, solange du
  nicht woanders gebunden hast. Bei Guide-Text = Ortsname des Spiels sofort. Vorher (Altfall): „Als erledigt markieren“.
- [ ] **33. Neue Symbole (Phosphor).** Aufgaben zeigen saubere Symbole: Sprechblase, Schwert (Töten), Rucksack
  (Plündern/Sammeln), zeigende Hand (Anklicken), Vogel (Flug), Haus, Kartennadel, Münzen, Buch, Stern, Haken. „.complete“-
  Ziele: Gegner → Schwert, Gegenstand → Rucksack, Objekt → Hand. Optionsfenster-Kacheln mit den neuen Symbolen; Discord-
  Logo unverändert scharf.
- [x] **34. Fundgebiete farbig je Quest.** Zwei Quests mit Fundgebieten (z. B. Syndikat + Berglöwen) → verschiedene
  Farben (pink, cyan, …); Tooltip-Symbol in derselben Farbe, listet alle offenen Ziele dieser Quest; keine doppelten
  Flecken mehr.
- [ ] **35. Schritt als erledigt markieren.** Rechtsklick auf den aktuellen Schritt (auch auf „Sprecht mit …“) →
  „Schritt als erledigt markieren“ hakt alle offenen Aufgaben ab, RestedXP geht zum nächsten Schritt.
- [ ] **36. Ortsnamen wie im Spiel.** Deutscher Guide: „Bindet euren Ruhestein in Southshore“ (nicht „Süderstade“),
  „Fliegt nach Ironforge“ (nicht „Eisenschmiede“); „Sturmwind“ bleibt (heißt im Client so). Gilt in Fenster, Pfeil,
  Tooltips und Karte. Kein Wort wird mitten im Wort ersetzt.
- [ ] **37. Profile synchron mit RestedXP.** Optionsfenster → RestedXP → „Profile“ (Hinweis oben: gilt für beide;
  keine eigene RestedUI-Profilseite mehr). In RestedXP ein anderes/neues Profil wählen → RestedUI wechselt sofort mit
  (neues Profil startet mit deinen bisherigen RestedUI-Einstellungen); Deckkraft/Schrift/Position ändern, zurück
  wechseln → RestedUI zeigt sofort die Werte des jeweiligen Profils. Kopieren/Zurücksetzen in RestedXP ebenso.
  Gelernte NPCs bleiben in allen Profilen.
- [ ] **38. Deckkraft bis 20 %.** Zahnrad → Deckkraft geht von 100 % bis 20 %, Texte ohne Schatten.- [ ] **39. „Nebenbei“ nach Quest.** Aufgaben stehen unter dem Questnamen (z. B. „Teure Bedrohung“,
  „Auftragsmörder des Syndikats“) mit Punkt und Linie in der Questfarbe – dieselbe Farbe wie das Fundgebiet auf der
  Karte. Hinweise ohne Quest stehen ohne Überschrift. „Danach“: Symbol in der Farbe der zugehörigen Quest. Schwert/
  Rucksack-Symbole auch unter „Nebenbei“.
- [ ] **40. Größe ziehen ohne Ruckeln.** Am Griff unten rechts das Fenster größer/kleiner ziehen → flüssig, Inhalt ordnet
  sich laufend neu an; nach dem Loslassen ist alles aktuell (Karte, Nebenbei, Danach).
- [ ] **41. Info und Urheber.** Optionsfenster: oben rechts im Kopf „v1.0.0 · Created by ego26“; Eintrag „Info“ zeigt
  Logo, „RestedUI“, „Version 1.0.0“, „Created by ego26“ (gold), Beschreibung, Voraussetzungen, Danksagungen, Lizenz.
- [ ] **42. Kartenvorschau: weit weg nur der Zielort.** In einem anderen Gebiet und weiter als ~1500 yd (~1,4 km) vom
  Ziel: Vorschau zeigt nah herangezoomt nur den Zielort (Ring, Fundgebiete), ohne Linie und Spielerpfeil; oben rechts
  weiter die Wegzeit. Näher als ~1500 yd (z. B. Southshore → Alteracgebirge) oder im selben Gebiet: Spielerpfeil und
  Linie wie bisher. An der Grenze kein Hin- und Herspringen (raus erst ab ~1700 yd).
- [ ] **43. Koordinaten in der Vorschau.** Unten links die Zielkoordinaten („42.3, 67.1“, hell auf dunklem Feld), auch
  bei Hinweis „Im Gasthaus …“. Stimmen mit der Weltkarte überein.
- [ ] **44. Vorschau zoomen und verschieben.** Über der Kartenvorschau: Mausrad zoomt (Stelle unter der Maus bleibt),
  Ziehen verschiebt, Karte füllt immer den Ausschnitt; kurzer Klick öffnet weiter die Weltkarte, Rechtsklick holt die
  automatische Ansicht zurück, ebenso ein neues Ziel. Hilfe-Tooltip beim Darüberfahren. Koordinaten klein unten links
  auf dunklem Feld (nicht mehr oben neben der Zone).
- [ ] **45. Vorschau wie die Weltkarte.** Ziel im Nachbargebiet (z. B. Southshore → Alteracgebirge): Vorschau zeigt deine
  Karte mit dir, Linie und Ziel – wie die Weltkarte. Hineinzoomen höchstens 1,5× (nicht verwaschen). Fundgebiete in der
  Vorschau in der Questfarbe (je Quest eine eigene Farbe – wie Liste und große Karte). Koordinaten hell lesbar.
- [ ] **46. Fundgebiete auch im Nachbargebiet.** In Hillsbrad stehen, aktive Quests im Alteracgebirge (Berglöwen, Syndikat):
  Weltkarte zeigt die farbigen Fundgebiete auch dort (wie vorher nur, wenn man selbst im Alteracgebirge stand).
- [ ] **47. Fundgebiete gut sichtbar.** Auf Welt-, Minimap und Vorschau heben sich die Flecken deutlich von der Karte ab
  (kräftiger; Farben aus der Addon-Palette: Rot, Blau, Violett, dann Orange).
- [ ] **48. Im Questgebiet: Hinweis, Linie bleibt.** Zwischen den Gegnern eines Töte-/Sammel-Schritts (≤ ~70 yd
  von einem farbigen Fleck dieses Schritts): über dem Pfeil steht „Im Questgebiet“. Pfeil, Linie und Zielring führen
  weiter zum Guide-Punkt (nicht grün, bis man dort ist). Außerhalb kein Hinweis.
- [ ] **49. Kein falsches „Im Gebäude“.** Bei Töte-/Sammel-Schritten erscheint in der Vorschau kein „Im Gebäude“, auch
  wenn man vorher drinnen mit einem NPC gesprochen hat. Gastwirt/Questgeber drinnen zeigen es weiter.
- [ ] **50. Linie über den Flecken, Grün wirklich grün.** Auf Welt- und Minimap liegt die Wegelinie über den farbigen
  Fundflecken, Zielring und Wegpunkte darüber; Tooltip und Klick auf Flecken funktionieren weiter (auch nach Zoomen und
  Kartenwechsel). Fleckenfarben Rot/Blau/Violett (kein Rosa/Türkis). Pfeil „erreicht“ in klarem Grün statt Türkis.
- [ ] **51. Wegpunkte verständlich.** Über einem kleinen goldenen Punkt auf der Weltkarte: Titel des Schritts, seine
  offenen Aufgaben mit Symbol und unten „Wegpunkt 2 von 3 dieses Schritts“ (bei nur einem Punkt ohne Nummer). Klick
  öffnet weiter den Schritt.
