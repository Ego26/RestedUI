# Ortsnamen neu erzeugen (`RestedUI/Data/PlaceNames.lua`)

Deutsche Guides schreiben Orte so, wie sie vor Cataclysm hießen („Süderstade“, „Eisenschmiede“). Der
deutsche WoW-Forever-Client nennt viele davon anders („Southshore“, „Ironforge“). RestedUI ersetzt die
Guide-Namen beim Anzeigen. Die Tabelle enthält nur **Guide-Name → Gebiets-Nummer**; den Namen des
Clients liefert zur Laufzeit `C_Map.GetAreaInfo(Nummer)`.

1. **AreaTable des Clients (deutsch) extrahieren** mit TACTTool ([TACTSharp](https://github.com/wowdev/TACTSharp), MIT):

   ```
   TACTTool.exe -d "C:\Spiele\World of Warcraft" -p wowf -r eu -l deDE -m id -i 1353545 -o db2de\AreaTable.db2
   ```

2. **Als CSV ausgeben** (liest die Tabelle mit [DBCD](https://github.com/wowdev/DBCD)):

   ```
   dotnet run --project tools/placenames -- db2de forever_deDE.csv
   ```

3. **Guide-Schreibweise holen:** AreaTable von WotLK Classic (deDE) als CSV von wago.tools, z. B.
   `https://wago.tools/db2/AreaTable/csv?build=3.4.3.58936&locale=deDE`.
   Retail eignet sich nicht: dort sind Gebiets-Nummern teils für andere Orte wiederverwendet.

4. **Tabelle erzeugen** (aus dem Repo-Root; `--list` zeigt die Paare nur an):

   ```
   luajit tools/placenames/gen.lua forever_deDE.csv wotlk_deDE.csv
   ```

Aufgenommen wird ein Name nur, wenn der Client ihn anders nennt, er eindeutig ist, er nirgends selbst
ein gültiger Client-Name ist, kein Allerweltswort ist („Höhle“, „Gasthaus“ …) und nicht aus
Scherbenwelt/Nordend stammt. Interne Platzhalter des Clients („UNUSED“, „DELETE ME“) fallen weg.
