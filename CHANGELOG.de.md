# Changelog

Alle nennenswerten Änderungen an RestedUI. Englische Fassung: `CHANGELOG.md`.

## [1.12.0] - 2026-12-23

### Neu

- Vier neue Tasten unter Optionen → Tastenbelegung → RestedUI, alle
  unbelegt, bis du sie setzt: „Guide-Fenster ein/aus“, „Nächster
  Schritt“ (tut, was der Knopf unten tut: am Ende eines Guides lädt sie
  den nächsten), „Vorheriger Schritt“ und „Guide wählen“. Vorheriger
  Schritt und Guide wählen holen das Fenster zurück, auch aus dem
  Fokus-Modus, ebenso die Fenster-Taste, solange der Fokus-Modus an ist.
  Dazu kommen die zwei Tasten, die es schon gab, jetzt „Fokus-Modus
  umschalten“ und „Schritt-NPC markieren“, damit die Namen in die Liste
  passen.
- Das Guide-Menü zeigt, wie weit du in jedem Guide bist: ein Häkchen,
  wenn du alle seine Quests abgegeben hast, sonst wie viele noch offen
  sind. Fährst du mit der Maus über einen Guide, siehst du, welche
  Quests fehlen, mit Namen in deiner Spielsprache. RestedXP springt bei
  einem fertigen Guide sofort zum nächsten, und öffnest du ihn noch
  einmal, springt er gleich weiter. Deshalb konntest du bisher nicht
  nachsehen, ob du mit 45-46 Tanaris wirklich fertig bist. Quests, die
  nicht für deine Klasse, Rasse oder Saison gedacht sind, zählen nicht
  mit, ebenso wenig Dungeon-Quests, die du in RestedXP abgeschaltet
  hast. Teile einer Questreihe mit gleichem Namen stehen einmal da, mit
  ihrer Anzahl. Abschalten unter Einstellungen → Fenster → „Fortschritt
  im Guide-Menü“.
- Ältere Guides öffnen, ohne etwas zu überspringen. RestedXP merkt sich
  nur den Schritt, bei dem du warst, und prüft erst ab dort. Ein Guide
  mit einer offenen Quest weiter vorne sah deshalb fertig aus, und
  RestedXP lud sofort den nächsten. Ein Guide, den du im Menü wählst,
  beginnt jetzt beim ersten Schritt mit einer noch offenen Quest. Ein
  Questziel oder eine Abgabe zählt nur, wenn die Quest in deinem Log
  ist, ein Questziel außerdem nur, solange es noch nicht erfüllt ist.
  Eine Abgabe für eine Quest, die du nie angenommen hast, schickt dich
  also nicht an den Anfang des Guides zurück, und ebenso wenig eine
  Quest, deren Vorquest du nie gemacht hast, etwa die Folgequest dieser
  Abgabe, die du dann gar nicht annehmen kannst. Vorquests kennt
  RestedUI aus Questie oder, wo vorhanden, aus RestedXPs Quest-Daten.
  Ein Tab behält deinen Platz, solange danach noch etwas offen ist.
  Machst du einen Guide beim Spielen fertig, geht RestedXP wie bisher
  von selbst weiter. Abschalten unter Einstellungen → Fenster → „Ältere
  Guides ohne Überspringen öffnen“.
- Ein fertiger Guide sagt das auch. Statt seines letzten Schritts zeigt
  das Fenster mittig „Guide abgeschlossen“ mit einem Häkchen-Emblem:
  welcher Guide als Nächstes kommt, „Schritte ansehen“ für die
  Schrittliste und einen Link, um RestedXP Feedback zum Guide zu
  schicken. „Nächster Guide“ wartet unten im Fenster; ist der nächste
  Guide schon in einem Tab offen, wechselt der Knopf dorthin und
  schließt den fertigen Tab. Die Ansicht bleibt auch dann stehen, wenn
  RestedXPs letzter Schritt den nächsten Guide von selbst laden würde,
  wenn RestedXP den Guide gleich nach dem Öffnen bis zum Ende
  überspringt, und nach einem Reload. Hat RestedXP einen Guide einmal so
  übersprungen, merkt sich RestedUI ihn für deinen aktuellen Quest-Stand
  als fertig und öffnet ihn danach gleich am Ende, aus dem Menü wie über
  den Tab, bis sich deine Quests ändern. Mit „Zurück“ blätterst du durch
  die Schritte.
- Die Schrittliste zeigt, welche Schritte noch offen sind. Klick auf
  „Schritt X von Y“, und jeder Quest-Schritt zeigt, was dein Spiel
  weiß: erledigte grau mit Häkchen, offene hell, auch wenn sie hinter
  dir liegen. Schritte ohne Quest, etwa Laufwege, werden wie bisher
  grau, sobald du an ihnen vorbei bist. Die Überschrift zählt die
  offenen Schritte. Abschalten unter Einstellungen → Fenster → „Offene
  Schritte in der Schrittliste zeigen“.
- Aufräumen, wenn du einen Guide abschließt. Die Ansicht „Guide
  abgeschlossen“ zeigt eine schmale Leiste „Aufräumen“ mit Rucksack und
  der Anzahl, etwa „2 Gegenstände, 1 aufgeben, 3 abgeben“, für alles, was
  zum Guide gehört. Ein Klick öffnet die Liste:
  - Übrige Quest-Gegenstände, jeder mit Tooltip und einem Knopf
    „Löschen“, der vorher nachfragt. Ein Gegenstand zählt nur, wenn die
    Quest, zu der er gehört, schon abgegeben ist: die Quest, die er
    startet, oder die, der RestedXP ihn zuordnet. Er bleibt trotzdem,
    wenn eine Quest in deinem Log ihn nennt oder ein kommender Guide ihn
    erwähnt. Gegenstände ohne bekannte Quest schlägt RestedUI nie vor,
    etwa Dungeon-Schlüssel, Teile für spätere Quests oder Sammelseiten.
  - Quests des Guides, die keiner der kommenden RestedXP-Guides
    fortsetzt oder abgibt, mit einem Knopf „Aufgeben“, der vorher
    nachfragt. RestedUI liest dafür die ganze folgende Guide-Kette. Geht
    das nicht oder gibt es keinen nächsten Guide, bietet es nichts zum
    Aufgeben an.
  - Fertige Quests des Guides, die keiner der kommenden Guides abgibt,
    mit Abgabe-NPC und Gebiet, wenn Questie sie kennt. Abgeben lohnt
    sich noch. Ein Klick zeigt die Quest im Questlog. Quests, die
    RestedXP später selbst abgibt, bleiben aus der Liste, so bleibt sein
    Plan, wie er ist.
  Während du einen Guide spielst, bleibt die Leiste aus dem Weg.
  Abschalten unter Einstellungen → Fenster → „Aufräumen anbieten“.
- „Du bist schon da“ bei Reise-Schritten. Bringt dich ein Schritt nur
  per Ruhestein oder Flug irgendwohin und bist du schon in dem Gebiet,
  in das er fliegt, steht an der Flugzeile „Du bist schon in Tanaris“
  mit dem Knopf „Reise überspringen“. In 43-44 Tanaris schickte dich der
  Guide sonst noch nach Theramore, um zurück nach Tanaris zu fliegen.
  RestedXP überspringt so etwas nur, wenn der Guide es vorsieht, deshalb
  entscheidest du per Knopf. Abschalten unter Einstellungen → Fenster →
  „„Du bist schon da“ bei Reise-Schritten“.
- Leere Bank-Schritte werden übersprungen. Jede Gegenstandszeile eines
  Bank-Schritts zeigt, ob du den Gegenstand dabeihast, und was du nicht
  dabeihast, ist abgehakt. Hast du keinen der Gegenstände zum Einlagern
  dabei, gilt der Schritt als erledigt und der Guide geht weiter – kein
  Weg zum Bankier umsonst. Schritte, die noch etwas anderes verlangen,
  und Schritte, die etwas aus der Bank holen, bleiben, wie sie sind.
  Abschalten unter Einstellungen → Fenster → „Leere Bank-Schritte
  überspringen“.

### Behoben

- RestedUI hat in der Tastenbelegung einen eigenen Eintrag, direkt neben
  RestedXP. Seine Tasten steckten im allgemeinen Bereich „AddOns“,
  deshalb führte Optionen → Tastenbelegung → RestedUI ins Leere.
- Blendest du RestedUI über den Minimap-Knopf aus, verschwindet auch die
  Linie von dir zum Ziel auf der Weltkarte. Sie lief dort weiter mit dir
  mit, obwohl alles andere weg war.
- „Danach“ zeigt keine Schritte ohne Text mehr. Der letzte Schritt von
  45-46 Tanaris stand dort nur als „48 ·“.
- Der Fortschrittsbalken hat keinen Strich mehr in der Mitte. Bei
  durchscheinendem Fenster überlappten obere und untere Hälfte in der
  Mitte und zeigten sich als Linie, gut zu sehen am Anfang eines Guides.
- Namen im Guide kommen aus deinem Spiel. RestedXPs übersetzte Guides
  lassen Namen oft englisch, etwa „[Roc Gizzard]“ oder „Akzeptiert die
  Quest Dunemaul Dues“. Gegenstände hinter einem Gegenstandssymbol
  zeigen jetzt den Namen aus dem Spiel, wenn klar ist, welcher gemeint
  ist. Annahme- und Abgabezeilen sehen aus wie in RestedXPs eigenem
  Fenster, wenn dort die Einstellung für Questnamen an ist: Spielwort und
  Questname aus dem Spiel, etwa „Annehmen [Was die Dünenbrecher
  stahlen]“. Kennt das Spiel einen Namen noch nicht, bleibt RestedXPs
  Text.
- Dein Platz im Guide übersteht einen Reload. RestedXP liest einen Guide
  nach einem Reload manchmal in einer anderen Fassung ein und findet
  dann den Schritt nicht mehr, bei dem du warst. Es machte stattdessen
  bei der bloßen Schrittnummer weiter und lief über alles Erledigte
  hinweg, in 45-46 Tanaris von Schritt 38 auf 46 und beim nächsten
  Reload gleich bis 46-47 Feralas. Das passiert auch ohne RestedUI.
  RestedUI merkt sich jetzt, bei welchem Schritt du warst, an seinem
  Inhalt und stellt dich wieder dorthin, oder auf den Schritt davor,
  wenn es ihn in dieser Fassung nicht gibt. Abschalten unter
  Einstellungen → Fenster → „Platz im Guide halten“.
- Gegenstände in einem Bank-Schritt zeigen ihren Tooltip. In „Pack
  folgende Items in deine Bank“ sind die Gegenstandszeilen bei RestedXP
  nur Text, Drüberfahren tat nichts. Sie bekommen jetzt die Gegenstände
  der Bank-Zeile, zugeordnet über ihr Symbol. In die Einkaufsliste
  kommen Bank-Gegenstände nicht.
- Die Flugkarte zeigt, wohin du fliegen sollst, auch wenn du das Ziel
  des Guides noch nicht gelernt hast. In Gadgetzan sagt der Guide:
  nach Feathermoon fliegen, oder nach Thalanaar, falls dir dieser
  Flugpunkt fehlt. Ohne Feathermoon zeigte die Flugkarte gar nichts.
  Jetzt markiert sie den Flugpunkt, den der Guide als Ersatz nennt
  („Flieg nach Thalanaar (Ziel noch nicht gelernt)“). Nennt er keinen,
  markiert sie den, über den RestedUIs Route führen würde.
- Die Linie auf der kleinen Karte in der Schrittkarte beginnt beim
  Laufen an deinem Pfeil. Sie wurde nur neu gezeichnet, wenn sich die
  Route änderte. Ihr Anfang blieb deshalb dort stehen, wo du vorher
  warst, und die Linie führte nicht mehr von deinem Pfeil zum Ring.
- Die Schritt-Punkte auf der Weltkarte bleiben beim Zoomen an ihrem
  Ort. Ein Punkt, der deinen eigenen Pfeil berührte, rückte direkt
  darunter, und ob er ihn berührte, hing vom Zoom ab: Herausgezoomt
  rutschte die 45 in Tanaris unter deinen Pfeil, hineingezoomt sprang
  sie zurück. Wie bei RestedXP und Zygor verlassen Punkte ihren Ort
  jetzt nie; stehst du auf einem, liegt dein Pfeil einfach obendrauf.
  Ein Punkt mit mehreren Schritten trägt jetzt die Nummer des Schritts,
  der wirklich dort liegt: Herausgezoomt stand über Gadgetzan die 49 am
  Ort der 51, und beim Hineinzoomen schien die 49 zu springen.
- An einem Tram-Eingang oder einem Portal vorbeizulaufen gilt nicht
  mehr als Einsteigen. In Sturmwind wechselte der Pfeil auf „Unterwegs
  nach Ironforge“, nur weil du an der Tram vorbeigegangen bist, und
  blieb minutenlang dabei. Beim Portal in Darnassus war es genauso.
  Beide bewegen dich nicht durch die Welt, deshalb zählst du erst als
  unterwegs, wenn du wirklich drin oder hindurch bist. Gehst du weg,
  plant RestedUI den Weg neu.
- Der Ruhestein rechnet ab dem Heimatort mit dem echten Weg. Mit
  Ruhestein in Theramore und Ziel Gadgetzan verglich RestedUI ihn mit
  dem Fußweg von Theramore nach Gadgetzan. Ohne Reittier wirkte das zu
  langsam, und die Route sprang auf Tram und Schiff um. Jetzt zählt der
  Flug ab Theramore, der Ruhestein wird gewählt, und die Linie auf der
  Karte zeigt den Flug mit.
- Die Flugkarte markiert dein Ziel schon beim ersten Öffnen. Beim
  Flugmeister trägt RestedXP zuerst deine bekannten Flugpunkte ein,
  danach plant RestedUI den Weg neu. Der Pfeil sagte schon „Flieg nach
  Gadgetzan“, die Flugkarte blieb aber leer, bis du sie geschlossen und
  wieder geöffnet hast. Jetzt erscheint die Markierung, sobald die neue
  Route steht.

## [1.11.1] - 2026-12-22

### Behoben

- Die kleine Karte in der Schrittkarte zeigt, wohin der Pfeil dich
  gerade führt. Nannte ein Schritt mehrere Orte, zeigte sie bisher den
  ersten: In den Flusslanden lag ihr Ziel im Osten bei Rog'mar, während
  Pfeil und Weltkarte nach Westen zu Sergeant Riftan führten. Schritte,
  durch die du mit „Zurück“ blätterst, zeigen weiter ihren eigenen Ort.
- Das NPC-Porträt zeigt nicht mehr die Kreatur eines früheren Schritts.
  Kannte das Spiel den NPC des Schritts noch nicht, blieb das alte
  Modell stehen, und „Großknecht der Venture Co.“ erschien bis zum
  nächsten Neuladen als blauer Raptor. Jetzt bleibt das Porträt kurz
  leer und lädt das richtige Modell, sobald das Spiel es kennt.
- Die Schlingendorntal-Seiten in der Einkaufsliste sagen, welche Seite
  sie sind, etwa „Kap. 1 · Seite 4“. Alle tragen denselben langen Namen,
  deshalb stand in jeder Zeile „Die Grünen Hügel de…“ und man sah nicht,
  welche fehlt. Der volle Name steht weiter im Tooltip.

## [1.11.0] - 2026-12-22

### Neu

- Die Einkaufsliste kennt jetzt auch die Seiten von „Die grünen Hügel
  des Schlingendorntals“. Der Guide nennt sie nur im Text („Kapitel 1
  erfordert: Seiten 1, 4, 6, 8“), deshalb blieb die Liste bisher weg.
  Läuft dieser Schritt, zeigt das Auktionshaus jetzt jede Seite, die der
  Guide nennt, und hakt ab, was schon in Taschen oder Bank liegt. Ein
  Klick auf eine Kapitelzeile lässt dich eine ihrer Seiten suchen.

## [1.10.0] - 2026-12-20

### Neu

- Rechtsklick auf die Leiste in der Fokus-Ansicht öffnet die
  Schnell-Einstellungen direkt daneben. Abschaltbar unter Alle
  Einstellungen → Fenster („Rechtsklick auf die Fokus-Leiste“).

### Behoben

- Die Schnell-Einstellungen schließen sich beim Wechsel in die
  Fokus-Ansicht, statt allein stehen zu bleiben.
- Die Fokus-Ansicht folgt deinen Einstellungen für Skalierung,
  Schriftgröße und Deckkraft. Bisher blieb die Leiste immer gleich groß
  und gleich deckend, und eine größere Schrift wurde bis zum nächsten
  Schritt abgeschnitten. Jetzt ändert sie sich sofort mit den Reglern und
  bleibt beim Skalieren an ihrem Platz. Bei 100 % Deckkraft ist ihr
  Hintergrund jetzt ganz deckend, wie der des Fensters.

## [1.9.1] - 2026-12-13

### Geändert

- Jeder Ort eines Schritts trägt auf der Karte seine Schrittnummer, wie
  bei RestedXP. Sagt eine Quest „kann an mehreren Orten erscheinen, sie
  sind auf deiner Karte markiert“, steht die Nummer jetzt an jedem Ort
  und nicht nur am ersten. Rundgänge behalten eine einzige Nummer, damit
  eine lange Runde die Karte nicht mit derselben Zahl füllt.

### Behoben

- Flugpunkte heißen so wie auf der Flugkarte des Spiels. Im deutschen
  Client zeigten Pfeil, Flugleiste und Karte „Darkshire, Duskwood“ oder
  „Menethil Harbor“; jetzt steht dort „Dunkelhain, Dämmerwald“ und
  „Hafen von Menethil“. Orte, die auch das Spiel englisch lässt, etwa
  „Stormwind, Elwynn“, bleiben so. Noch nicht gelernte Flugpunkte
  behalten ihren englischen Namen, bis du sie lernst.

## [1.9.0] - 2026-12-13

### Neu

- Gegenstände im Schritt sind anklickbar. Mit der Maus darauf siehst du
  ihren Tooltip wie überall im Spiel, Shift-Klick fügt sie in den Chat
  ein. Bei offenem Auktionshaus sucht ein Klick den Gegenstand dort, du
  musst „Geräucherter Weisenfisch“ also nicht mehr abtippen. Nennt eine
  Zeile mehrere Gegenstände, etwa „Schwaches Zauberöl und Geräucherter
  Weisenfisch“, wählst du aus, welchen. Abschaltbar unter Alle
  Einstellungen → Fenster („Gegenstände anklickbar“).
- Einkaufsliste am Auktionshaus. Verlangt der aktuelle Schritt einen
  Kauf im Auktionshaus, erscheint daneben eine kleine Liste: jeder
  Gegenstand mit deinem Stand („5/20“) und einem Suchen-Knopf. Was du
  schon in ausreichender Menge hast, ist abgehakt. Die Liste erscheint
  nur bei Schritten mit Kauf im Auktionshaus und folgt dem Guide, wenn
  der Schritt wechselt. Abschaltbar unter Alle Einstellungen → Fenster
  („Einkaufsliste am Auktionshaus“).

### Behoben

- Flüge mit Zwischenstopps. Am Flugmeister in Aerie Peak sagte der
  Pfeil „Flieg nach Hafen von Menethil“, obwohl es eigentlich nach
  Dunkelhain ging. Du wählst den Ort, an dem du landen willst, die
  Zwischenstopps fliegt das Spiel von selbst. Pfeil und Flugkarte nennen
  jetzt dieses Ziel.
- Die Route folgt den Wegpunkten des Guides. Setzt ein Schritt einen
  Punkt vor das Ziel, etwa den Pass am Ostrand des Dämmerwalds auf dem
  Weg in die Sümpfe des Elends, führt die Route darüber. Vorher ging es
  per Flug nach Seenhain und dann in gerader Linie über Berge, über die
  man nicht kommt.

## [1.8.2] - 2026-12-08

### Behoben

- Die Deckkraft-Einstellung macht jetzt das ganze Fenster durchsichtig.
  Bisher blendete sie vor allem den Rahmen um die Karten aus: Die Karten
  liegen auf dem Fensterhintergrund und blieben dunkel, und Tabs, Knöpfe,
  Fortschrittsbalken und Karte änderten sich gar nicht. Jetzt folgen sie
  alle dem Regler. Schrift und Symbole bleiben voll lesbar, und die Karten
  behalten eine feine helle Randlinie, damit sie sich auch bei geringer
  Deckkraft vom Fenster abheben. Der Regler beginnt jetzt bei 20 %, der
  kleinsten Stufe, statt von 0 % dorthin zurückzuspringen.
- Die Leisten „Aktive Ziele“ und „Aktive Gegenstände“ bleiben dort, wo
  du sie hinziehst. Einmal verschoben, wanderten sie trotzdem mit, sobald
  das Guide-Fenster höher oder niedriger wurde, etwa beim Ein- und
  Ausklappen. Jetzt bleibt eine gezogene Leiste stehen, wie in RestedXP.
  Rechtsklick auf ihren Titel dockt sie wieder unter dem Fenster an.
  Leisten, die du nie verschoben hast, sitzen wie bisher unter dem
  Fenster.
- „Click here“-Zeilen funktionieren wieder. Manche Schritte enthalten
  einen Link, etwa das Video, das zeigt, wie man in den Dungeon Ruinen von
  Lordaeron kommt. Mit RestedUI tat der Klick nichts, und man musste
  RestedUI ausschalten, um an die Adresse zu kommen. Jetzt öffnet ein
  Klick auf die Zeile RestedXPs eigenes Fenster mit dem Link zum
  Kopieren, und die Maus auf der Zeile sagt das auch.
- Der Stern, der den NPC des Schritts auswählt und markiert, findet jetzt
  auch NPCs, deren Namen das Spiel anders schreibt als der Guide. In Booty
  Bay sagt der Guide „Captain Aransas“, das deutsche Spiel „Kapitänin
  Aransas“, und der Klick meldete nur, sie sei nicht in der Nähe, obwohl
  sie direkt daneben stand. RestedUI lernt jetzt den Namen, den das Spiel
  wirklich verwendet: Einmal mit der Maus auf sie zeigen, sie anklicken
  oder ansprechen, und der Stern findet sie ab dann unter diesem Namen,
  auf jedem Charakter. Gelernt wird nur von einem NPC mit demselben
  Nachnamen wie im Guide und nur bei NPCs zum Ansprechen, nie bei
  Gegnern.

## [1.8.1] - 2026-12-08

### Behoben

- Die Route nimmt jetzt einen Flug, sobald er schneller ist als Laufen.
  Bisher musste ein Flug außerdem mindestens eine Minute und ein Viertel
  der Laufzeit sparen, außer direkt am Flugmeister. Von Booty Bay zu
  Hemet Nesingwary zeigte die Karte deshalb am Flugmeister den Flug nach
  Späherkuppe und ein paar Schritte weiter den langen Fußweg nach
  Norden. Jetzt fliegt sie von überall in Booty Bay. Wer nur bei
  größerer Ersparnis fliegen will, stellt „Fliegen ab einer Ersparnis
  von“ unter Alle Einstellungen → Navigation ein; der Regler beginnt
  jetzt bei 0 s.
- Mit einem Flug in der Route zeichnet die Karte keine zusätzliche Linie
  mehr vom Flugmeister direkt zum Ziel. Sie gehörte zu den weiteren
  Wegpunkten des Schritts (Ajeck Rouack und Sire S. J. Erlgadin nach
  Nesingwary), und die beginnen jetzt wie gedacht am Ziel. Dasselbe gilt
  für alles andere, was den Schritt am Ziel braucht, während der Pfeil
  unterwegs auf einen Flugmeister oder Anleger zeigt: die Ziel-Zeile am
  Pfeil, die „Nebenbei“-Hervorhebung im Fenster und die nummerierten
  Punkte auf der Karte.

## [1.8.0] - 2026-12-08

### Hinzugefügt

- **Karte „Noch nicht verfügbar“.** Ab und zu will ein Guide, dass du
  eine Quest annimmst, die es noch gar nicht gibt, weil ihre Vorquests
  noch in deinem Questlog stehen statt abgegeben zu sein. Der Quest-Check
  zeigt das jetzt wie einen kleinen Schritt: welche Vorquests du zuerst
  abgibst, gruppiert nach NPC und Zone der Abgabe, jede mit „offen“ oder
  „fertig“, darunter, wo du die Quest annimmst. Die Symbole sind die aus
  deinem Schritt, „?“ für Abgeben und „!“ für Annehmen. Ist eine Vorquest
  fertig, bringt dich „Hinführen“ zur Abgabe. „Später annehmen“ hakt die
  Annahme ab wie RestedXPs eigenes Überspringen-Kästchen, damit der Guide
  weitergeht; braucht ein späterer Schritt die Quest, zeigt dir die Karte,
  wo du sie bekommst. Gibt ein Schritt die Vorquest direkt vor der
  Annahme ab, die übliche Reihenfolge, kommt keine Karte. Braucht Questie
  oder QuestieDB, die die Vorquests kennen. Gegen alle RestedXP-Guides
  geprüft: Sie deckt alle 15 Stellen ab, an denen das vorkommt, darunter
  „Step One: Rock“ in Riverglades II.

### Behoben

- Ein Flug zu dem Ort, an dem dein Ruhestein gesetzt ist, schlägt jetzt
  den Ruhestein vor, wie es Boot und Zeppelin schon taten: Der Pfeil wird
  zum Ruhestein (Klick wirkt ihn) mit „Ruhestein nach Booty Bay (statt
  Flug)“, im Fenster steht eine grüne Zeile. Das klappt auch, obwohl die
  Flug-Schritte im Guide keinen Wegpunkt haben; dort blieb der Pfeil
  bisher leer. RestedUI macht das nur, wenn
  der Guide den Ruhestein in den nächsten Schritten nicht selbst braucht
  und du nicht schon in der Luft bist. „Ruhestein klug nutzen“ schaltet
  es ab.
- RestedXPs eigener Flugbalken schwebt im Flug nicht mehr am Bildrand. Er
  gehört zu RestedXPs ausgeblendetem Fenster, also blendet RestedUI ihn
  aus, solange das eigene Fenster die Flugzeit zeigt; schaltest du
  „Flugzeit im Fenster“ aus, ist RestedXPs Balken wieder da. RestedXPs
  andere Timer bleiben, wie sie sind.
- Der Quest-Check hat eine Vorquest, die nur in deinem Log stand, schon
  als erledigt gezählt. Schickte dich ein Guide zu einer Quest, die es
  noch nicht gab, zeigte er deshalb gar nichts an.
- Der Regler für die Deckkraft zeigt wieder Prozent („40 %“) wie die
  anderen Regler, statt „0.40“.

## [1.7.0] - 2026-12-07

### Hinzugefügt

- **Guide-Tabs.** Tabs über dem Fortschrittsbalken halten mehrere Guides
  gleichzeitig offen, etwa deinen Leveling-Guide neben einem Dungeon. Ein
  Klick auf einen Tab wechselt; RestedXP merkt sich deinen Schritt in
  jedem Guide, also macht jeder dort weiter, wo du warst. „+“ öffnet einen
  weiteren Guide in einem neuen Tab, „×“ schließt einen, und passen die
  Tabs nicht mehr hin, listet „»“ die übrigen. Lange Namen enden auf
  „...“; zeig auf einen Tab, um den ganzen Titel zu lesen. Wählst du im
  Menü am Titel einen Guide, ersetzt er den Tab, auf dem du bist, oder
  springt zu seinem Tab, wenn er schon offen ist. Jeder Charakter hat
  seine eigenen Tabs. „Guide-Tabs“ unter Alle Einstellungen → Fenster
  schaltet sie ab.
- **Pfeilfarbe.** Mit „Pfeilfarbe“ unter Navigation in den Einstellungen
  kann der Pfeil unterwegs jede Farbe tragen. Am Ziel wird er weiter
  grün, und Flüge und Schiffe behalten ihre eigenen Farben, damit diese
  Signale nicht verloren gehen. Ein Knopf daneben setzt ihn wieder auf
  Gold.
- **Farbwähler im RestedUI-Stil.** Im Modern-Look öffnen Farbfelder einen
  eigenen Farbwähler neben den Einstellungen: Farbrad und
  Helligkeitsbalken des Spiels, eine Reihe RestedUI-Farben zum schnellen
  Wählen, „vorher“ und „jetzt“ nebeneinander (Klick auf „vorher“ geht
  zurück), ein Hex-Feld und, wo eine Farbe durchsichtig sein darf, ein
  Deckkraft-Regler. Der Pfeil ändert sich schon beim Ziehen; Abbrechen
  oder Esc stellt die alte Farbe wieder her. Der Blizzard-Look behält den
  Farbwähler des Spiels.
- **Größen als Regler.** Skalierung des Fensters, Pfeilgröße und
  Hintergrund-Deckkraft sind jetzt Regler über den ganzen Bereich:
  Fenster und Pfeil von 10 % bis 200 %, der Hintergrund von ganz
  durchsichtig bis deckend. Jeder Regler in den Einstellungen wirkt jetzt
  schon beim Ziehen statt erst beim Loslassen, und das Zahnrad-Menü bleibt
  stehen, während das Fenster darunter wächst oder schrumpft. Beides ein
  Wunsch auf CurseForge.
- **Deine Erfahrung bei Farm-Schritten.** Verlangt ein Schritt, bis zu
  einer bestimmten Erfahrung zu farmen („Farmt, bis ihr 57.500
  Erfahrungspunkte in Stufe 37 seid“), zeigt jetzt eine goldene Leiste
  unter der Aufgabe deinen Stand („41.230 / 57.500 EP“). Nach dem ersten
  Kill steht dazu, wie viele Gegner ungefähr noch fehlen, gerechnet aus
  deinen letzten fünf Kills und mit Erholungsbonus. Vorher steht dort
  keine geratene Zahl. Unterhalb der Zielstufe zeigt die Leiste deine
  aktuelle Stufe. RestedXPs eigener Text bleibt, wie er ist. „XP-Fortschritt
  bei Farm-Schritten“ in den Einstellungen schaltet es ab. Danke für die
  Idee.
- `/rui fonts` listet jede Schrift, die RestedUI anbieten kann, und sagt,
  warum eine in der Schriftliste fehlt (welche Zeichen ihr fehlen oder dass
  sie noch nicht geladen ist).
- **Aussehen „Blizzard“.** RestedUI fügt sich auf Wunsch in die
  Standard-Oberfläche des Spiels ein statt im eigenen modernen Stil:
  Fenster bekommen den dunklen Tooltip-Hintergrund und den grauen
  Tooltip-Rahmen, Überschriften leuchten in Blizzard-Gold, Text trägt den
  Schatten des Spiels, Knöpfe sind die roten Spielknöpfe, die
  Schrittleiste ist ein Statusbalken wie im Spiel, und Karten im Fenster
  trennen dünne goldene Linien statt runder Kästen. Schalter in den
  Einstellungen werden zu Spiel-Kästchen. „Aussehen“ im Zahnrad-Menü unter
  Darstellung (und unter Alle Einstellungen → Fenster) wechselt zwischen
  Modern und Blizzard; nach deiner Bestätigung lädt die Oberfläche neu.
  Modern bleibt Standard. Danke für den Wunsch auf CurseForge.
- **Schriftart wählen.** „Schriftart“ im Zahnrad-Menü bestimmt die Schrift
  für alles, was RestedUI zeichnet: Inter, Friz Quadrata (die Schrift des
  Spiels), Arial Narrow oder jede Schrift, die ein anderes Addon über
  LibSharedMedia teilt. „Passend zum Aussehen“ nimmt Inter bei Modern und
  Friz Quadrata bei Blizzard. Zur Wahl stehen nur Schriften, die alles
  darstellen, was RestedUI in deiner Sprache schreibt: jeden Buchstaben
  (auf einem deutschen Client etwa die Umlaute), jede Ziffer, jedes
  Satzzeichen. Eine früher gewählte Schrift, die das nicht schafft, wird
  nicht benutzt; RestedUI zeichnet dann mit „Passend zum Aussehen“. Die Änderung wirkt sofort, ohne
  Reload; „Schriftgröße“ bleibt, wo sie war.
- **Flugzeit im Guide-Fenster.** Im Flug zeigt eine schmale Leiste oben
  im Fenster, wohin es geht und wie lange noch bis zur Landung. RestedUI
  lernt jetzt die Dauer jeder Strecke, die du fliegst: Strecken, die
  RestedXP nicht kennt, haben ab dem zweiten Flug eine genaue Zeit, und
  auch der Pfeil plant damit. Beim ersten Flug wird geschätzt und „ca.
  1:40“ angezeigt. Sind weder Ziel noch Zeit bekannt (nach einem Reload im
  Flug), bleibt die Leiste weg. „Flugzeit im Fenster“ unter Alle
  Einstellungen → Fenster schaltet die Leiste ab.

### Geändert

- **Ein Guide-Fenster, das man auf einen Blick versteht.** Es hat jetzt
  drei Blöcke, immer in derselben Reihenfolge und jeder mit eigener
  Überschrift: „Jetzt · Schritt 50“ für das, was gerade dran ist,
  „Nebenbei · 3 Aufgaben“ für das, was du unterwegs mitnimmst, und
  „Danach“. Alles zum aktuellen Schritt steht unter Jetzt: eine fehlende
  Quest, die du zuerst holen solltest, der NPC mit Porträt, Aufgaben und
  Karte, der Ruhestein-Hinweis, „Bevor du gehst“ und deine Gruppe.
- **Aufgaben stehen unter ihrer Quest.** In Jetzt und Nebenbei steht der
  Name der Quest über ihren Aufgaben, und ein farbiger Streifen links hält
  sie zusammen, in der Farbe, die die Quest auch auf der Karte hat.
  Aufgaben ohne Quest (irgendwohin gehen, mit jemandem sprechen, fliegen)
  stehen für sich. Unter Danach zeigt ein schmaler Streifen die Farbe der
  Quest. Schritte, Texte und Reihenfolge von RestedXP bleiben, wie sie
  sind. Ein Klick auf den Questnamen öffnet die Quest weiter im Questlog;
  „Questnamen“ blendet die Namen aus, die Streifen bleiben.
- **Nebenbei steht jetzt unter dem aktuellen Schritt.** Mit diesem Update
  stellen sich deine Einstellungen einmal um. Lieber die schmale Leiste
  oben? Schalte „Nebenbei oben“ unter Alle Einstellungen → Fenster wieder
  ein.
- **Die Karte zeigt die Überfahrt.** Sagt der Guide „Nehmt das Boot nach
  Booty Bay“ (oder einen Zeppelin), endet die Linie nicht mehr am Anleger:
  Eine gestrichelte Linie führt übers Meer bis dorthin, wo das Boot
  anlegt, auf der Kontinentkarte und auf der Azeroth-Karte. Sie bleibt
  auch beim Zoomen mit OpenMap stehen, das dabei zwischen diesen Karten
  wechselt.
- **Beim Blättern wandern die Kartenpunkte mit.** Blätterst du mit
  „Zurück“ zu einem früheren Schritt, zeigen die nummerierten Punkte auf
  der Karte diesen Schritt und die danach, genau wie das Fenster. Pfeil
  und Linie bleiben beim Schritt, an dem du bist; „Zum aktuellen Schritt“
  stellt alles zurück.
- **RestedUI hat wieder eigene Profile, getrennt von RestedXP.** Bisher
  folgte RestedUI RestedXPs Profil, und weil RestedXP für jeden
  Charakter ein eigenes anlegt, fing jeder neue Charakter bei null an.
  Jetzt gilt ein Profil „Standard“ für alle Charaktere. Deine aktuellen
  Einstellungen wandern beim ersten Einloggen hinein, die alten Profile
  je Charakter bleiben in der Liste. Verwaltet werden sie unter Alle
  Einstellungen → RestedUI-Profil.
- **„Bevor du gehst“ verschwindet nicht mehr von selbst.** Einmal
  angezeigt, bleibt die Karte, bis alles darauf erledigt ist oder du
  „Passt so“ klickst, auch wenn du den Ort schon verlassen hast („Noch
  offen aus …“). Der Schalter unter Alle Einstellungen schaltet sie
  weiterhin ganz ab.
- **„Hin“ führt bis zum NPC.** Bisher sprang der Pfeil nach drei Minuten,
  beim Verlassen des Orts oder bei jedem Gespräch zurück zum Guide. Jetzt
  bleibt er, bis du beim NPC bist oder sein Fenster öffnest; nochmal auf
  „Hin“ klicken führt wieder zum Guide.
- **Laufwege für NPCs, die herumlaufen.** Manche Händler und Questgeber
  laufen herum, etwa der Superverkaufomat 680 in Desolace. „Hin“ führte
  bisher zu einer leeren Stelle. Jetzt steht ihr Weg als gepunktete
  goldene Linie auf der Weltkarte und in der Karte im Fenster, „Hin“
  folgt ihm, und der Pfeil sagt „läuft herum“, dann „in Sichtweite“,
  sobald das Spiel den NPC zeigt. „Laufwege von NPCs“ unter Alle
  Einstellungen → Navigation schaltet das ab.
- **Namen im Guide in Spielsprache.** Übersetzte RestedXP-Guides lassen
  Namen oft englisch („Sprecht mit Smeed Scrabblescrew“, „Plündert sie
  für Crudely Dried Meats“). RestedUI zeigt NPCs und Gegner jetzt über
  RestedXPs eigene Namensliste, Gegenstände über das Spiel selbst und mit
  Questie auch die meisten Objekte in deiner Spielsprache. Was sich nicht
  sicher zuordnen lässt, bleibt wie bei RestedXP. Im englischen Spiel
  ändert sich nichts; „Namen im Guide in Spielsprache“ unter Alle
  Einstellungen → Fenster schaltet es ab.
- **Eine Karte für neue Charaktere.** Nutzt ein Charakter RestedUI zum
  ersten Mal, steht oben im Fenster „Neuer Charakter – nutzt deine
  Einstellungen „Standard“ wie alle anderen Charaktere“, mit den Knöpfen
  „Behalten“ und „Eigenes Profil“. Die Karte bleibt, bis du dich
  entscheidest; nach „Eigenes Profil“ bestätigt sie kurz, dass
  Änderungen ab jetzt nur für diesen Charakter gelten. „Hinweis für neue
  Charaktere“ schaltet sie ab.
- **Weniger Arbeit im Hintergrund.** RestedUI liest deine Taschen jetzt
  erst, wenn sie sich ändern, statt im Ort alle zwei Sekunden, übersetzt
  die Schritte des Guides einmal pro Aktualisierung, lässt die Linien auf
  der Minikarte in Ruhe, solange du stehst, sortiert die Punkte auf der
  Weltkarte nur neu, wenn du sie verschiebst oder zoomst, liest Questies
  Suchgebiete einmal pro Quest, achtet auf Stufenaufstiege nur in deiner
  Gruppe und zeichnet das Fenster einmal neu, wenn RestedXP mehrere
  Änderungen im selben Moment meldet.

### Behoben

- Im RestedXP-Reiter der Einstellungen sagen RestedXPs Regler für Fenster-
  und Pfeilgröße jetzt, dass sie nur RestedXPs eigenes Fenster und seinen
  Pfeil ändern, die RestedUI ausblendet, und wo RestedUIs eigene Regler
  sitzen. Bisher sah es aus, als täten sie nichts.
- Ändert man die Größe von Guide-Fenster oder Pfeil, wandern sie nicht
  mehr weg. Der Pfeil rutschte beim Verkleinern nach oben und beim
  Vergrößern nach unten; jetzt wird er um seine Mitte kleiner und
  größer, und das Fenster behält seine linke obere Ecke dort, wo du es
  hingestellt hast. Beim Profilwechsel kommen beide weiterhin dorthin, wo
  das Profil sie hat.
- Mit durchscheinendem Hintergrund zeigt das Guide-Fenster keinen
  helleren Kasten mehr in einem dunkleren Rand. Sein Schatten liegt jetzt
  nur noch außen.
- Die weichen Ausblendkanten oben und unten an der Liste im Guide-Fenster
  legen keinen dunklen Schleier mehr über den Fensterrand; sie sind nur
  noch so breit wie die Karten.
- Der schmale Scrollbalken rechts im Guide-Fenster bleibt nicht mehr
  stehen, wenn die Liste, zu der er gehört, weg ist, etwa nach dem
  Einklappen oder direkt nach dem Login ohne Guide. Danke für die Meldung
  auf CurseForge.
- Herausgezoomt auf der Weltkarte verliert der Punkt, zu dem deine Linie
  führt, nicht mehr seine Schrittnummer, wenn einer der kleinen
  Zusatz-Wegpunkte eines anderen Schritts darunter rutscht. Beide werden
  weiter ein gestapelter Punkt mit beiden Schritten in der Liste, die
  Nummer bleibt aber darauf.
- Ein Questziel in der Vorschau eines anderen Schritts zeigt nicht mehr
  für immer „Lädt …“. RestedXP füllt Ziele nur für die Schritte, die
  gerade dran sind; für die anderen zeigt RestedUI jetzt deinen Stand aus
  dem Questlog (etwa „Primitiver Schlüssel: 1/1“), solange die Quest
  darin steht, und hakt das Ziel ab, sobald es erledigt ist. Der
  Guide-Text steht wieder unter seinem Ziel.
- Schritte, bei denen man ein Gebiet abläuft statt einen Ort anzusteuern
  (etwa die Ruinen von Zul'Kunda im Schlingendorntal), zeigen im Fenster
  wieder ihre Zone und den Kartenausschnitt. Die Karte zeigt den ersten
  Punkt der Runde; der Pfeil folgt wie bisher RestedXP.
- Ein Schriftwechsel verschiebt Knöpfe und Fenster nicht mehr ein Stück.
  Die Menüs und die Knöpfe von „Ansicht“ und „Schriftgröße“ halten immer
  Platz für Friz Quadrata frei, die breiteste Schrift des Spiels; nur eine
  noch breitere Schrift macht sie größer.
- Eine aufgeklappte Liste in den Einstellungen (etwa die Schriftliste)
  schließt jetzt bei einem Klick daneben und wenn das Einstellungsmenü
  zugeht. Vorher blieb sie allein auf dem Bildschirm stehen.
- „2002“ und „2002 Bold“ stehen nicht mehr in der Schriftliste. Das Spiel
  hat diese Dateien nicht und zeichnet stattdessen Friz Quadrata, die
  Wahl änderte also nichts. Jede Schrift, die das Spiel genau wie Friz
  Quadrata zeichnet, bleibt ebenso draußen.
- Die Schriftliste lässt gute Schriften wie Arial Narrow, Expressway oder
  Oswald nicht mehr weg. Das Spiel meldet Textbreiten in ganzen Pixeln,
  und viele echte Buchstaben waren genau so breit wie das Kästchen, das es
  für ein fehlendes Zeichen zeichnet. RestedUI misst jetzt größer und
  vergleicht zehn Zeichen am Stück, das trennt beides; Schriften, denen
  wirklich ein Zeichen fehlt (Harry P, MoK), bleiben draußen.
- Ein Schritt mit mehreren Wegpunkten, etwa eine Runde zum Absuchen,
  zeigt seine Nummer auf der Karte nicht mehr mehrfach. Die Nummer steht
  am Punkt, zu dem der Pfeil führt; die übrigen Wegpunkte des Schritts
  sind kleine goldene Punkte, ihr Tipp nennt weiter „2 von 11“.
- Im Kampf beginnt die Route auf der Weltkarte nicht mehr dort, wo du zu
  Kampfbeginn standest. Das Spiel verbirgt Addons die Position, solange du
  kämpfst; die Linie ab dir hing deshalb an dieser Stelle fest (mit OpenMap
  liefen ihre Punkte sogar über deine Figur). Bis der Kampf vorbei ist,
  fehlt jetzt das Stück, das bei dir beginnt; Ziel und restliche Route
  bleiben.
- Auf der Minimap treten Routenlinien und -punkte im Kampf beiseite. Weil
  das Spiel deine Position verbirgt, hingen sie an der Stelle vom
  Kampfbeginn und rutschten beim Laufen über die Minimap. Nach dem Kampf
  sind sie sofort wieder da; Questgebiete und der Zielring bleiben.
- Dein Pfeil auf der Minimap verschwindet nicht mehr unter Questgebieten
  und Routenpunkten. Die Minimap zeichnet ihren Pfeil unter alles, was
  Addons darauf legen; Punkte von RestedUI, die ihn berühren, werden
  deshalb fast durchsichtig.
- Kartentipps zeigen denselben Schritt nicht mehr doppelt. Lagen Ziel und
  ein Wegpunkt eines Schritts an derselben Stelle, hieß es „2 Schritte
  hier“ mit zweimal demselben Schritt; jetzt steht er einmal da, als
  normaler Punkt.
- Kartentipps späterer Schritte zeigen kein „Lädt …“ mehr. RestedXP füllt
  manche Aufgabentexte erst, wenn der Schritt dran ist; bis dahin lässt
  der Tipp diese Zeilen weg, statt einen Platzhalter zu zeigen, der nie
  verschwand.
- In Kartentipps sitzt das Symbol neben einer mehrzeiligen Aufgabe jetzt
  auf Höhe der ersten Zeile wie im Guide-Fenster, nicht auf halber Höhe.
- Die Fokusleiste zeigt am Ende einer langen Aufgabe kein Kästchen mehr.
  Sie kürzte den Text nach Bytes und konnte dabei einen Umlaut zerteilen;
  jetzt zählt sie Buchstaben und endet wie das Spiel mit „...“.
- Sagt der Guide „Ruhestein nach …“, dein Heimatort ist aber ein anderer
  (etwa weil du ihn nicht umgesetzt hast), steht darunter in Orange
  „Dein Ruhestein führt nach Beutebucht.“ Der Pfeil plant dann nicht mehr
  mit dem Ruhestein, als brächte er dich ans Ziel des Guides. Stattdessen
  führen Pfeil und Kartenlinie dorthin, wo der Guide weitergeht, unter dem
  Pfeil steht „(statt Ruhestein)“. Bist du dort angekommen, gilt die
  Ruhestein-Aufgabe als erledigt und der Guide geht weiter.
- Schickt dich der Guide mit Boot oder Zeppelin genau dorthin, wo dein
  Ruhestein gesetzt ist, sagt der Pfeil wie bei Zygor „Ruhestein nach Booty
  Bay (statt Boot)“, solange der Ruhestein bereit ist. Bei Ankunft gilt
  der Schritt als erledigt, und dort angekommen schickt dich der Pfeil
  nie zurück zum Anleger oder zu dem Flug, der dich hingebracht hätte,
  auch wenn dieser Flug noch als Nebenbei-Schritt dasteht.
  Im Guide-Fenster steht das unter der Aufgabe,
  und die Kartenlinie zeigt weiter den Weg zum Boot, falls du den
  Ruhestein lieber aufheben willst. RestedXP schickt dich immer zum
  Anleger.
  „Ruhestein klug nutzen“ unter Alle Einstellungen → Navigation schaltet
  beides ab.
- Im Flug zeigt die Karte wieder die Linie zum Landeplatz, auch nach einem
  „Fliegt nach …“-Schritt, der direkt beim Flugmeister begann. Verrät der
  Flug selbst den Landeplatz nicht, nimmt RestedUI ihn aus diesem Schritt.
- Am letzten Schritt eines Guides wird „Weiter“ zu „Nächster Guide“, auch
  wenn noch ein übrig gebliebener Nebenbei-Schritt dasteht, und bringt dich
  dorthin. Vorher blieb es bei „Weiter“ und nichts passierte, weil RestedXP
  erst wartet, bis jeder Nebenbei-Schritt erledigt ist. Hat ein Guide keinen
  Nachfolger, steht dort „Guide wählen“.
- Die gelben Punkte und Schrittnummern auf der Weltkarte sind wieder scharf
  statt verpixelt, auch nach dem Zoomen der Karte, und die Zahlen sitzen
  genau in der Mitte ihrer Punkte. Punkte liegen nie übereinander und
  verlassen nie ihren Ort. Schritte am selben Ort oder Punkte, die sich
  beim Herauszoomen berühren würden, werden wie bei RestedXP ein Punkt: Er
  zeigt die Nummer des ersten Schritts, dahinter schaut ein zweiter Punkt
  hervor wie ein kleiner Münzstapel, und er bleibt auf jeder Zoomstufe
  sichtbar. Fährst du darüber, siehst du jeden Schritt dort mit seinen
  Aufgaben; ein Klick lässt dich den Schritt wählen, der sich öffnen soll. Der Punkt, zu dem die Linie führt, trägt auch seine
  Nummer und steht genau am Ende der Linie. Dein eigener Pfeil liegt
  obenauf und die Linie beginnt kurz dahinter; ein Punkt unter deinem
  Pfeil steht direkt darunter, damit keine Nummer verdeckt ist. Spätere
  Schritte sind etwas blasser, wie bei RestedXP.
- Pfeil und Kartenlinie führen zum Schritt, den du gerade machst, wie bei
  Zygor. RestedXP schickt den Pfeil zuerst zu einem Nebenbei-Ziel; das
  behält jetzt einen eigenen Punkt auf der Karte, und die Linie endet nicht
  mehr scheinbar an einem fremden Schritt, der zufällig an derselben Stelle
  liegt. „Pfeil zum aktuellen Schritt“ unter Alle Einstellungen →
  Navigation stellt RestedXPs Wahl wieder her.
- Nach einem Reload im Flug weiß RestedUI weiter, wohin du fliegst:
  Flugleiste, Pfeil und Kartenlinie laufen weiter. Ist der Landeplatz
  unbekannt, zeigt die Karte keine Linie statt einer geraden vom Flugzeug
  zum Ziel.
- RestedXPs Begrüßungsfenster „Welcome, select a guide“ springt bei
  neuen Charakteren nicht mehr auf. Den Guide wählst du im RestedUI-Fenster;
  aus RestedXPs Menü lässt sich das Fenster weiter von Hand öffnen.
- Ohne geladenen Guide behält das Fenster die Höhe, auf die du es gezogen
  hast, statt beim Loslassen zu schrumpfen, und „Guide wählen“ steht mittig.
- Die Schnell-Einstellungen am Zahnrad hängen immer seitlich am
  Guide-Fenster, rechts daneben oder am rechten Bildschirmrand links
  daneben, und wechseln die Seite mit, wenn du das Fenster verschiebst.
- Das Guide-Fenster zittert nicht mehr alle zwei Sekunden, solange „Bevor
  du gehst“ offen ist; nur die Entfernungen ändern sich.
- Der Griff zum Ziehen sitzt innerhalb der runden Ecke, der Scrollbalken
  ist ein schmaler, runder Balken in der Lücke neben den Karten.
- Die Liste links in Alle Einstellungen läuft nicht mehr unten aus dem
  Fenster; sie scrollt, wenn mehr Einträge da sind als hineinpassen.
- Die Seite RestedUI-Profil ist kurz: ein Satz statt der langen Texte
  der Bibliothek, „Profil zurücksetzen“ steht am Ende.
- Beim Wechsel des RestedXP-Profils blinkt das Guide-Fenster nicht mehr;
  solange RestedXP den Guide neu lädt, bleibt der Schritt stehen.

## [1.6.0] - 2026-12-06

### Hinzugefügt

- **Drei Ansichten: Normal, Kompakt und Fokus.** Zu wählen unter
  „Ansicht“ ganz oben im Zahnrad-Menü. Kompakt zeigt im Fenster nur
  „Nebenbei“, den aktuellen Schritt und seine Karte. Zeigt die Maus aufs
  Fenster, erscheinen Titel und Fortschritt darüber, „Danach“ und die
  Knöpfe darunter, ohne dass der Schritt springt. Fokus ersetzt den
  bisherigen Schalter „Fokus-Modus“; seine Tastenbelegung und
  `/rui focus` funktionieren weiter und führen zurück in die Ansicht, aus
  der du kamst.
- **Aufgaben per Klick abhaken.** Vor jeder Aufgabe im aktuellen Schritt
  und in „Nebenbei“ und vor jedem Schritt unter „Danach“ steht ein Kreis.
  Er hakt sich selbst ab, sobald das Spiel die Aufgabe als erledigt sieht;
  ein Klick hakt von Hand ab, genau wie RestedXPs Kästchen, ein zweiter
  nimmt den Haken zurück. In „Nebenbei“ abgehakte Aufgaben bleiben bis
  zum nächsten Schritt stehen, ein Fehlklick lässt sich also
  zurücknehmen. Erledigte Ziele bleiben jetzt abgehakt an ihrer Stelle,
  statt in einer Zeile zu verschwinden. „Abhaken per Klick“ unter Alle
  Einstellungen → Fenster schaltet das ab.
- **NPC-Porträt abschaltbar.** „NPC-Porträt“ unter Alle Einstellungen →
  Fenster blendet das 3D-Porträt in der Schrittkarte aus; Name und Ort
  bleiben, die Karte wird niedriger.

### Geändert

- **Der Fokus-Modus sagt alles nur einmal.** Das Guide-Fenster
  verschwindet im Fokus-Modus jetzt ganz, statt zur Titelleiste
  einzuklappen. Die Leiste oben zeigt die aktuelle Aufgabe ohne Zone, der
  Pfeil den Weg, ohne die Aufgabe zu wiederholen; ein anderes Ziel, etwa
  eine Nebenbei-Aufgabe, nennt er weiterhin. Ein Klick auf die Leiste holt
  das Fenster zurück, ebenso ein Klick auf einen Punkt der Karte.
- **Kürzeres Zahnrad-Menü.** Es enthält nur noch, was man unterwegs
  umstellt: Ansicht, Schrift, Skalierung, Deckkraft, Danach-Schritte,
  „Nebenbei“, den Pfeil, den Weg auf der Karte und das Sperren des
  Fensters. Alles andere steht unter „Alle Einstellungen“, RestedXPs
  „Aktive Ziele“ und „Aktive Gegenstände“ dort im RestedXP-Reiter.

### Behoben

- **Tooltips im Zahnrad-Menü verdecken die Einträge darunter nicht mehr.**
  Sie öffnen sich jetzt neben dem Menü, auf Höhe des Eintrags.
- **Schrittnummern auf der Karte laufen nicht mehr ineinander.** Wegpunkte
  der Schritte, an denen du gerade bist, sind jetzt nummerierte Kreise wie
  die unter „Danach“, mit demselben Tooltip beim Darüberfahren. Führen
  beide an dieselbe Stelle, etwa zum selben NPC, stehen die Kreise
  nebeneinander. Vorher lasen sich Nummern wie 66 und 68 als eine,
  „6866“, und der Wegpunkt lag unter dem anderen Kreis versteckt.

## [1.5.0] - 2026-12-06

### Hinzugefügt

- **Die nächsten Schritte auf der Karte.** Die Schritte unter „Danach“
  erscheinen jetzt auf der Weltkarte als goldene Kreise mit der
  Schrittnummer darin, wie früher mit RestedXPs eigenen Kartenpunkten.
  Beim Überfahren siehst du, worum es im Schritt geht; ein Klick zeigt die
  Vorschau im Guide-Fenster. Es sind so viele, wie „Danach“ zeigt.
  Abschaltbar unter Navigation („Nächste Schritte auf der Karte“).

### Geändert

- **„Nebenbei“ klappt beim nächsten Schritt wieder zu.** Aufgeklappt konnte
  die Liste den neuen Schritt aus dem Fenster schieben. Jetzt bleibt sie
  offen, solange du im selben Schritt bist, und wird beim Wechsel wieder
  zur schmalen Leiste.
- **Die Schrittnummer steht nur einmal da.** Der Fortschrittsbalken zeigt
  schon „Schritt 38 von 94“, deshalb steht unter dem Schritttitel wieder
  nur „Gastwirt · Desolace“. Die Nummern unter „Danach“ und an den
  Wegpunkten der Karte bleiben.

## [1.4.0] - 2026-12-06

### Hinzugefügt

- **Bevor du gehst.** Schickt dich der Guide aus einem Ort hinaus und liegt
  das nächste Ziel weit weg, erscheint unter dem Schritt eine kurze Karte:
  Rüstung bei 31 %, nur noch ein Taschenplatz frei (samt dem, was deine
  grauen Sachen bringen), Essen und Trinken gehen zur Neige, Munition für
  Jäger, neue Zauber seit dem letzten Besuch beim Lehrer. Was schon passt,
  steht grün darunter, etwa dass dein Ruhestein hier gesetzt ist. Gibt es
  nichts zu tun, erscheint auch nichts. Die Karte bleibt, während du durch
  den Ort läufst, nicht nur im Gasthaus, und verschwindet, wenn du ihn
  verlässt.
- **„Hin“ bringt dich hin.** Jede Zeile mit einem NPC im Ort (braucht
  Questie) hat einen „Hin“-Knopf: Der Pfeil führt zum nächsten Schmied,
  Gastwirt, Händler oder Lehrer und kehrt zum Guide zurück, sobald du mit
  ihm sprichst.
- **Hinweis am Pfeil.** Solange die Karte offen ist, nennt ein kleiner
  oranger Hinweis unter dem Pfeil, was noch fehlt („Noch 3 Dinge in Nijel's
  Point · Reparieren, Taschen, Essen“). Ein Klick darauf öffnet die Liste.
- **Abschaltbar** mit einem Schalter unter Darstellung. Oder einfach
  „Passt so“ klicken: Dann bleibt die Karte weg, bis du den Ort verlässt.
- **Deine Gruppe im Guide-Fenster.** In einer Gruppe zeigt die Karte
  „Gruppe“ jedes Mitglied mit Stufe und XP und wo es gerade steht:
  „Gleicher Schritt“, „2 Schritte zurück“, „1 Schritt voraus“ oder „Anderer
  Guide“, darunter sein aktueller Schritt. Ein Klick auf jemanden, der
  zurück oder voraus ist, zeigt dessen Schritt als Vorschau. Die Daten
  kommen von RestedXP, es klappt also mit allen in der Gruppe, die RestedXP
  nutzen; RestedUI selbst sendet nichts.
- **Ihr Stand unter deinen Aufgaben.** Auf demselben Schritt steht unter
  jeder deiner Aufgaben, wie weit die anderen sind, Namen in Klassenfarbe:
  „Uranov 15/30 · Mira 30/30“. So siehst du sofort, wem noch Kills fehlen.
- **Ruf, der noch fehlt.** Lässt sich eine Quest erst ab einem bestimmten
  Ruf abgeben oder annehmen, steht das jetzt beim Schritt, abgeglichen mit
  deinem eigenen Ruf: „Abgabe erst mit Freundlich bei Gelkisklan“ in Orange,
  eine schmale Leiste, die sich wie der Rufbalken des Spiels füllt, und
  darunter „Dein Ruf: Neutral 1200/3000 · noch 1800“. Ist der Ruf erreicht,
  wird die Zeile grün mit Haken, „Gelkisklan: Freundlich erreicht“, und du
  weißt, dass die Abgabe klappt. Bisher führte der Pfeil zum NPC, und beim
  Ansprechen passierte nichts. Das gilt für jede Quest, aus ihren eigenen
  Zielen oder, mit Questie, aus ihren Voraussetzungen.
- **Jeder Ruf-Schritt, nicht nur Abgaben.** RestedXPs Farm-Schritte („Farme
  bis Freundlich bei Gelkisklan“) und Rufziele während der Quest bekommen
  dieselbe Leiste und die Zeile „Dein Ruf“ darunter. Mit Questie sagen
  Quests, die es nur unterhalb einer Rufstufe gibt, wenn du schon darüber
  bist: „Annahme nur unter Freundlich bei Beutebucht“.
- **Ein Gruppenfenster statt zwei.** Solange RestedUI die Gruppe zeigt,
  bleibt RestedXPs eigenes Fenster „Active Party Steps“ ausgeblendet, auch
  wenn RestedXPs Guide-Fenster eingeschaltet ist. Schaltest du „Gruppe
  zeigen“ unter Darstellung aus, kommt RestedXPs Fenster zurück.
- **„Nebenbei“ oben.** Was du unterwegs miterledigen kannst, steht jetzt in
  einer schmalen Leiste oben im Guide-Fenster, wie bei RestedXP, statt
  weiter unten unter dem Schritt. Zugeklappt zeigt sie die Namen der
  Quests, die Aufgabe, zu der der Pfeil gerade führt, und wie viele
  Aufgaben es insgesamt sind; ein Klick auf die Leiste zeigt alle. Lieber
  wie vorher? Schalte „Nebenbei oben“ unter Darstellung aus.
- **Guide wählen, leichter zu finden.** Ein kleiner Pfeil hinter dem
  Guide-Namen in der Titelleiste zeigt, dass sich dort die Guide-Liste
  öffnet („Klicken, um einen anderen Guide zu wählen“), und das Zahnrad-Menü
  beginnt jetzt mit dem Knopf „Guide wählen“. Der Pfeil lässt sich
  abschalten („Guide-Auswahl am Titel“).
- **Schrittnummern sind zurück.** Der aktuelle Schritt zeigt seine Nummer
  über den Aufgaben („Schritt 38 · Gastwirt · Desolace“), die Schritte
  unter „Danach“ beginnen mit ihrer, und die Wegpunkte auf der Weltkarte
  tragen die Nummer ihres Schritts. Abschaltbar unter Darstellung
  („Schrittnummern“).
- **Die Quest hinter jeder Aufgabe.** Unter den Zielen steht, zu welcher
  Quest sie gehören, mit einem Punkt in der Farbe der Quest auf der Karte.
  Ein Klick auf den Namen öffnet
  die Quest im Questlog. Abschaltbar unter Darstellung („Questnamen“).

### Geändert

- **Schärfere Symbole.** RestedUIs Symbole gibt es jetzt in mehreren
  Pixelgrößen, und jedes wird auf deinem Bildschirm genau in der Pixelgröße
  gezeigt, für die es gezeichnet ist, mit klaren Kanten und in etwas
  größeren runden Plaketten. Kleine Symbole im Guide-Fenster wirken scharf
  statt pixelig oder verschwommen.

## [1.3.0] - 2026-12-05

### Hinzugefügt

- **Der ganze Weg, nicht nur das nächste Stück.** Bisher endete die Route am
  ersten Schiff oder Zeppelin, und ein Ziel auf einem anderen Kontinent
  bekam nur „Ziel auf anderem Kontinent“. Jetzt plant RestedUI die komplette
  Reise, mit so vielen Umstiegen wie nötig: Von Eisenschmiede nach Darnassus
  geht es zum Hafen von Menethil, mit dem Schiff nach Auberdine, mit
  dem nächsten nach Rut'theran und durch das Portal hinauf in die Stadt.
  Flug, Schiff, Flug funktioniert genauso.
- **Ruhestein, dann aufs Schiff.** Bringt dich der Ruhestein an einen Hafen,
  nutzt der Plan ihn jetzt auch für Ziele jenseits des Meeres: erst der
  Ruhestein, dann Schiff oder Zeppelin.
- **Schiffe und Zeppeline auf der Karte.** Überfahrten sind gestrichelt
  gezeichnet – so siehst du sofort, wo du läufst und wo du fährst. Auf der
  Azeroth-Karte siehst du die ganze Reise über beide Kontinente, mit allen
  Umstiegen.
- **Die Anlegestelle sagt, wie es weitergeht.** Fährst du auf der Karte über
  die Anlegestelle, steht dort, auf welchem Kontinent die Reise weitergeht;
  ein Klick öffnet die Karte dort. Wo du an Land gehst, nennt der Ring, woher
  du kommst.
- **Die Reise im Tooltip des Ziels.** Über dem Zielring steht jede Etappe mit
  ihrer Reisezeit – „1 Zu Fuß nach Menethil Harbor · 1:20“, „2 Nimm das
  Schiff nach Auberdine · 4:00“ – und die, auf der du gerade bist, ist
  hervorgehoben.

### Behoben

- **Der Stern antwortet sofort.** Ein Klick auf Stern oder Totenkopf konnte
  stumm bleiben: RestedUI wartete auf die Bestätigung des Spiels, und
  unterwegs ging die Meldung verloren. Jetzt erscheint sie im Moment des
  Klicks, „markiert“ oder „Markierung entfernt“, und wird korrigiert, falls
  das Spiel ausnahmsweise anders entscheidet. Ein Klick ergibt genau eine
  Meldung, egal ob deine Aktionen beim Drücken oder beim Loslassen der Taste
  auslösen. Auch im Kampf, wo das Spiel das Zeichen verbirgt, erfährst du,
  was passiert ist.
- **Questgebiete ohne RestedUI-Pfeil.** Wer „RestedUI-Pfeil“ ausschaltete,
  um RestedXPs eigenen Pfeil zu nutzen, verlor damit auch die farbigen
  Questgebiete auf der Karte, obwohl sie mit dem Pfeil nichts zu tun haben.
  Sie bleiben jetzt auf Welt- und Minimap, solange „Gebiete auf der Karte“
  an ist. Alles ausblenden über den Minimap-Knopf blendet sie weiter mit aus.

### Geändert

- **Pfeil aus heißt kein Pfeil.** Wer „RestedUI-Pfeil“ ausschaltete, bekam
  stattdessen den Pfeil von RestedXP zurück. Jetzt gibt es dann gar keinen
  Pfeil – genau das, was man mit dem Ausschalten will; auch RestedXPs Pfeil
  bleibt ausgeblendet.
- **Pfeil, Weg und Gebiete sind getrennte Schalter.** „Weg auf der Karte“
  funktioniert jetzt auch ohne Pfeil: Du kannst der Linie auf der Karte
  folgen und den Bildschirm frei halten. Die Pfeilgröße ist ausgegraut,
  solange der Pfeil aus ist, die Routen-Einstellungen, solange Pfeil und Weg
  beide aus sind.

## [1.2.0] - 2026-12-04

### Hinzugefügt

- **Der Stern sagt, was er getan hat.** Ein Klick auf Stern oder Totenkopf
  bestätigt jetzt: „Junger Schlingendorntiger markiert“, mit dem Zeichen
  davor. Ein zweiter Klick auf dasselbe Ziel nimmt das Zeichen wieder weg,
  und auch das sagt RestedUI – du musst nicht mehr nach dem Symbol über dem
  Kopf suchen.
- **Ruhestein per Klick.** Sagt der Pfeil „Benutze deinen Ruhestein“, zeigt
  er jetzt den Ruhestein so, wie du ihn aus deinen Taschen kennst, statt
  eines kleinen Hauses – und ein Klick darauf benutzt ihn. Im Kampf, wo das
  Spiel den Ruhestein ohnehin nicht zulässt, ruht der Klick bis nach dem
  Kampf.

### Geändert

- **QuestieDB reicht.** RestedUIs Extras – XP-Bewertung von Umwegen,
  Vorquest-Ketten und Fundgebiete auf der Karte – kommen aus Questies
  Datenbank. QuestieDB allein schaltet sie genauso frei wie das ganze
  Questie, und RestedUIs Texte sagen das jetzt auch.

### Behoben

- **Namen so, wie das Spiel sie zeigt.** In Eisenschmiede suchte der Stern
  nach „Ausgrabungsleiter Sturmlanze“, dem Namen aus RestedXPs Übersetzung –
  WoW Forever nennt ihn aber „Ausgrabungsleiter Stormpike“. So hieß es selbst
  direkt vor ihm, er sei nicht in der Nähe. RestedUI fragt jetzt beim Spiel
  nach, wie ein NPC oder Gegner heißt, und nutzt diesen Namen überall: für
  Stern und Totenkopf, Kartentitel und Untertitel („Gastwirt“,
  „Flugmeister“), den Questgeber auf „Quest fehlt“-Karten, die Zeile über
  dem Pfeil und den Kartentooltip. Die Namen aus dem Guide bleiben für den
  Stern als Rückfall, und Porträts und „Im Gebäude“-Hinweise erscheinen jetzt
  auch bei NPCs mit abweichendem Namen. Das gilt auch für Flugmeister, Händler
  und andere NPCs ohne Quest im Schritt: Mit Questie oder QuestieDB sucht
  RestedUI sie über ihren Namen, so heißt die Hippogryphenmeisterin in
  Auberdine „Caylais Moonfeather“ wie im Spiel statt „Teldira Mondfeder“ aus
  RestedXPs Liste.
- **Lange NPC-Titel passen auf die Karte.** Ein Titel unter dem NPC-Namen wie
  „Abgesandter des Scharlachroten Kreuzzugs“ lief über den Kartenrand hinaus
  und wurde abgeschnitten. Er bricht jetzt in eine zweite Zeile um.
- **Der Pfeil kennt die Tiefenbahn.** In der Tiefenbahn stand nur „Ziel auf
  anderem Kontinent“, sonst nichts. Jetzt zeigt der Pfeil eine Bahn und sagt,
  in welche Richtung du fährst – „Nimm die Tram nach Ironforge“ –: dorthin,
  wohin der Guide dich schickt, sonst zu der Station, von der aus dein Ziel
  schneller erreichbar ist. Bist du am richtigen Bahnsteig angekommen, zeigt
  der Pfeil zum Ausgang: „Geh raus nach Ironforge“. Auf Schiffen und
  Zeppelinen zeigt der Pfeil ebenfalls, womit du unterwegs bist, statt leer zu
  bleiben, und der Kartentooltip nutzt dieselben Symbole.
- **Kein „Quest fehlt“ mehr für Quests, die du gar nicht bekommst.** Am Hyjal
  meldete RestedUI einem Allianz-Charakter „Quest fehlt: Die Flaggen unserer
  Vorfahren – Ort unbekannt“ – eine Horde-Quest, die in einem Schritt steckte,
  den beide Fraktionen teilen. RestedUI schickt dich jetzt nur noch zu Quests,
  die du wirklich annehmen kannst: Quests der anderen Fraktion, eines anderen
  Volks oder einer anderen Klasse tauchen nicht mehr auf – mit Questie oder
  QuestieDB wird das für jede Quest geprüft, ohne sie richtet sich RestedUI
  nach den Guides deiner Fraktion.
- **Dünne Rahmen bleiben bei jeder Skalierung vollständig.** Bei manchen UI-
  oder Fenstergrößen verschwand eine Seite eines Rahmens – am deutlichsten
  beim Goldrahmen ums NPC-Porträt, dem rechts die Kante fehlte. Rahmen sind
  jetzt immer mindestens einen Bildschirmpixel breit und passen sich an,
  wenn du die Skalierung änderst.
- **Porträts erscheinen, bevor du da bist.** Das 3D-Modell eines NPCs oder
  Gegners blieb leer, bis er in Sichtweite kam – das Spiel kennt das Aussehen
  einer Kreatur erst, wenn es sie gesehen hat. RestedUI fragt die Kreatur
  jetzt beim Server an, sobald der Schritt dran ist; das Porträt ist also
  schon da, während du noch unterwegs bist.
- **Der Stern sagt, wenn niemand in Reichweite ist.** Ein Klick, während der
  Gegner oder NPC außer Sicht war – etwa die Tiger 170 Meter entfernt –,
  brachte nur „Das könnt ihr im Moment nicht tun“. RestedUI setzt das
  Zeichen jetzt nur, wenn es jemanden gefunden hat, und sagt sonst klar:
  „Junger Schlingendorntiger ist nicht in der Nähe“.

## [1.1.0] - 2026-12-03

### Hinzugefügt

- **Der Ruhestein gehört zur Route.** Sagt der Guide „Ruhestein nach
  Theramore“ und ist dein Ruhestein bereit, wird der Pfeil zum Ruhestein mit
  „Benutze deinen Ruhestein: Theramore“, statt dich zu Fuß oder per Flug
  dorthin zu schicken. RestedUI merkt sich, wohin dein Ruhestein führt –
  beim Setzen am Gastwirt und bei jeder Benutzung – und kennt ab dann auch
  den restlichen Weg. Ohne Ruhestein-Schritt im Guide schlägt RestedUI ihn
  nur vor, wenn er viel Zeit spart und der Guide ihn in den nächsten
  Schritten nicht selbst braucht.

### Geändert

- **Ziele zuerst, Guide-Text darunter.** Ein Schritt mit Questzielen zeigte
  oben RestedXPs Guide-Text und darunter dieselben Ziele noch einmal mit
  Fortschritt. Jetzt ist jedes Ziel eine Zeile mit dem Zähler rechts
  („Hohler Geierknochen 4/10“), der Guide-Text dazu steht klein darunter –
  Gegner- und Gegenstandsnamen weiter farbig. Erledigte Ziele werden zu einer
  Zeile „5 Ziele erledigt“ zusammengefasst; ein Klick klappt sie auf.
  Guide-Text, der zu keinem Ziel passt, bleibt wie bisher oben.

- **„Nebenbei“ und „Danach“ stehen auf Karten.** Beide Listen lagen bisher
  direkt auf dem Fensterhintergrund, mit kleineren Symbolen und Texten, die
  weiter links saßen als beim Schritt darüber. Jetzt hat jede ihre eigene
  Karte mit demselben Hintergrund, denselben Abständen, derselben
  Symbolposition, Schriftgröße und Trennlinien wie der Schritt.

### Behoben

- **„Lauf zu …“ nennt die richtige Zone.** Ein Schritt in den Dämmerwald
  hieß „Lauf zum Teufelswald“ – das liegt auf einem anderen Kontinent. Der
  Fehler steckt in RestedXPs deutscher Übersetzung; der Schritt selbst kennt
  die richtige Karte. RestedUI gleicht die Zone im Text jetzt mit der Karte
  des Schritts ab und zeigt den Namen, den das Spiel dafür verwendet –
  Pfeil, Schrittkarte und Nebenbei-Liste sagen also Dämmerwald.
- **Fliegen ab einem Flugmeister, den du gerade lernst.** Am Flugmeister von
  Gadgetzan mit Ziel Theramore schickte dich der Pfeil zu Fuß quer durch
  halb Kalimdor – RestedUI flog nur ab Flugpunkten, die du schon kanntest.
  Ansprechen lernt den Flugpunkt und öffnet im selben Zug die Flugkarte;
  deshalb zählt jetzt auch einer, an dem du gerade stehst: Der Pfeil sagt,
  ihn zu lernen und zu fliegen. Ein frisch gelernter Flugpunkt zählt
  außerdem sofort – bisher bemerkte RestedUI ihn erst bis zu 45 Sekunden
  später.

- **Der Stern findet den NPC auch im deutschen Spiel.** Die Guides nennen
  NPCs auf Englisch, also suchte der Stern „Trackmaster Zherin“ statt
  „Rennstreckenleiter Zherin“, fand niemanden, und das Spiel meldete „Das
  könnt Ihr im Moment nicht tun“. RestedUI nimmt die Namen jetzt in der
  Spielsprache aus RestedXPs eigenen Übersetzungen – denselben, die sein
  Zielmakro nutzt –, und auch die Schrittkarte zeigt diesen Namen. WoW
  Forever lässt manche NPCs unübersetzt („Captain Garran Mumm“), deshalb
  versucht der Stern zusätzlich den Namen aus dem Guide und trifft den, den
  das Spiel kennt.

- **Route und Questgebiete bleiben im Kampf auf der Weltkarte, auch mit OpenMap.**
  Im Kampf tauscht OpenMap die Weltkarte gegen eine eigene Ansicht und nimmt
  nur Kartensymbole mit – RestedUIs Linie und die farbigen Questgebiete
  verschwanden, bis der Kampf vorbei war. Wird die Karte darunter
  durchsichtig, zeichnet RestedUI die Route jetzt als Punktlinie und die
  Questgebiete als Kartensymbole, die OpenMap mitnimmt; nach dem Kampf ist
  die durchgehende Linie wieder da.

- **RestedXPs gelbe Knöpfe sind lesbar.** Im Guide-Import und im
  Feedback-Formular, die RestedUI öffnet, zeichnet RestedXP seine
  Hauptknöpfe („Copy Link“, „Import Spliced String“) hellgelb mit heller
  Schrift. RestedUI gibt ihnen jetzt dunkle Schrift; sonst ändert sich an
  RestedXPs Fenstern nichts.

## [1.0.0] - 2026-12-03

### Neu

- **Guide-Fenster.** Eine Karte für den aktuellen Schritt: was zu tun ist, mit
  wem und wo, mit 3D-Porträt und Titel des NPCs, einem Fortschrittsbalken für
  den Guide und einer kleinen Karte des Wegs. Vorschau der nächsten Schritte;
  *Zurück* zeigt frühere Schritte, ohne den Guide zu verstellen. Schrittliste
  und Rechtsklick-Menü zum Überspringen, Abhaken oder Springen. Guide-Menü wie
  bei RestedXP, mit *Guide importieren* und den Einstellungen. Führt der Pfeil
  zu einer Nebenbei-Quest, ist diese Aufgabe in der Nebenbei-Liste markiert.
- **Navigation.** Eigener Pfeil mit Entfernung und Restzeit, zu Fuß oder
  beritten. Routen über Flugmeister, Schiffe, Zeppeline, die Tram und das
  Portal zwischen Darnassus und Rut'theran; die Laufzeit rechnet mit dem
  echten Umweg, und wer am Flugmeister steht, fliegt, sobald der Flug Zeit
  spart. Ein Nebenbei-Ziel des Guides steht unter dem Pfeil mit „Nebenbei:“.
- **Flug-Anzeige.** Im Flug wird der Pfeil zum Flugsymbol mit Landeplatz,
  Countdown bis zur Landung und, wenn die Reise weitergeht, dem nächsten
  Abschnitt nach der Landung („Danach: Nimm das Schiff nach Hafen von
  Menethil“). Die Daten stammen aus RestedXPs Flugaufzeichnungen.
- **Routenlinie.** Eine Linie auf Welt- und Minimap, gefärbt nach Reiseart.
  Sie beginnt bei deiner Figur und geht jeden Schritt mit, läuft durch alle
  Wegpunkte eines Schritts, im Flug vom Landeplatz weiter und endet am Rand von
  Ziel-, Flugmeister- und Anleger-Ringen. Ein Portal erscheint als Ringpaar.
  Weiche Kanten, keine gezackten Schrägen. Questgebiete aus Questie als
  farbige Flecken.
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
- **Ein- und ausblenden.** Ein Linksklick auf den Minimap-Knopf oder `/rui`
  blendet das Guide-Fenster samt Pfeil, Kartenlinie, Ringen und Fokusleiste
  aus und bringt alles zusammen zurück.
- **Karten-Tooltips** für Ziel, Wegpunkte und Questgebiete; ein Klick öffnet
  den Schritt im Guide-Fenster. Punkte auf der Karte geben die Maus an ein
  Questsymbol darunter ab.
