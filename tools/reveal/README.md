# Aufdeck-Daten neu erzeugen (`RestedUI/Data/Reveal.lua`)

Die Routenkarte deckt Zonen vollständig auf. Die Spiel-API liefert nur bereits erkundete Grafiken,
deshalb liefert RestedUI eine eigene Tabelle aller Erkundungsgrafiken mit. Sie stammt direkt aus
Blizzards Tabellen `WorldMapOverlay` und `WorldMapOverlayTile` der installierten WoW-Forever-Version
(TACT-Produkt `wowf`) – nicht aus anderen Addons.

Nach einem Forever-Patch mit neuen Kartengrafiken:

1. **Tabellen extrahieren** mit TACTTool aus [TACTSharp](https://github.com/wowdev/TACTSharp) (MIT):

   ```
   TACTTool.exe -d "C:\Spiele\World of Warcraft" -p wowf -r eu -m id -i 1134579 -o db2\WorldMapOverlay.db2
   TACTTool.exe -d "C:\Spiele\World of Warcraft" -p wowf -r eu -m id -i 1957212 -o db2\WorldMapOverlayTile.db2
   ```

   (TACTSharp zielt teils auf .NET 11; mit .NET 10 in `TACTSharp.csproj` nur `net10.0` eintragen.)

2. **Lua-Tabelle erzeugen** mit diesem Programm (liest die Tabellen mit
   [DBCD](https://github.com/wowdev/DBCD), Definitionen aus WoWDBDefs):

   ```
   dotnet run --project tools/reveal -- <db2-Ordner> RestedUI/Data/Reveal.lua <Build>
   ```

   Build steht in `.build.info` bzw. im TACTTool-Log (z. B. `1.60.1.71139`).

Zur Laufzeit wählt `C_Map.GetMapArtID(mapID)` den passenden Eintrag; fehlt er, zeigt die Karte das
bereits Erkundete über `C_MapExplorationInfo.GetExploredMapTextures`.
