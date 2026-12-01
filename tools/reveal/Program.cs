using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using DBCD;
using DBCD.Providers;

// Erzeugt RestedUIs eigene Aufdeck-Tabelle aus Blizzards Forever-Tabellen
// WorldMapOverlay + WorldMapOverlayTile (vorher mit TACTTool aus der Installation extrahiert).
var dir = args.Length > 0 ? args[0] : "db2";
var outFile = args.Length > 1 ? args[1] : "Reveal.lua";
var dbcd = new DBCD.DBCD(new FileProvider(dir), new GithubDBDProvider());
var ov = dbcd.Load("WorldMapOverlay");
var tiles = dbcd.Load("WorldMapOverlayTile");
Console.WriteLine($"WorldMapOverlay: {ov.Count} Zeilen, Spalten: {string.Join(", ", ov.AvailableColumns)}");
Console.WriteLine($"WorldMapOverlayTile: {tiles.Count} Zeilen, Spalten: {string.Join(", ", tiles.AvailableColumns)}");

int I(DBCDRow r, string f) => Convert.ToInt32(r[f]);

// Kacheln je Overlay: Ebene 0, sortiert nach Zeile/Spalte
var byOverlay = new Dictionary<int, List<(int row, int col, int fdid)>>();
foreach (var kv in (IEnumerable<KeyValuePair<int, DBCDRow>>)tiles)
{
    var t = kv.Value;
    if (I(t, "LayerIndex") != 0) continue;
    var oid = I(t, "WorldMapOverlayID");
    if (!byOverlay.TryGetValue(oid, out var list)) byOverlay[oid] = list = new();
    list.Add((I(t, "RowIndex"), I(t, "ColIndex"), I(t, "FileDataID")));
}

// je Kartengrafik (UiMapArtID): { Breite, Höhe, x, y, Datei-IDs zeilenweise }
var byArt = new SortedDictionary<int, List<string>>();
int overlays = 0;
foreach (var kv in ((IEnumerable<KeyValuePair<int, DBCDRow>>)ov).OrderBy(k => k.Key))
{
    var o = kv.Value;
    if (!byOverlay.TryGetValue(kv.Key, out var list) || list.Count == 0) continue;
    int w = I(o, "TextureWidth"), h = I(o, "TextureHeight");
    var ids = list.OrderBy(t => t.row).ThenBy(t => t.col).Select(t => t.fdid);
    var art = I(o, "UiMapArtID");
    if (!byArt.TryGetValue(art, out var entries)) byArt[art] = entries = new();
    entries.Add($"{{{w},{h},{I(o, "OffsetX")},{I(o, "OffsetY")},{string.Join(",", ids)}}}");
    overlays++;
}

using var sw = new StreamWriter(outFile, false, new System.Text.UTF8Encoding(false));
sw.WriteLine("local ADDON, ns = ...");
sw.WriteLine();
sw.WriteLine("-- Aufdeck-Daten für die Routenkarte: alle Erkundungsgrafiken je Kartengrafik (UiMapArtID).");
sw.WriteLine("-- Erzeugt mit tools/reveal aus Blizzards Tabellen WorldMapOverlay/WorldMapOverlayTile");
sw.WriteLine("-- (WoW Forever, Build " + (args.Length > 2 ? args[2] : "?") + "). Eintrag: { Breite, Höhe, x, y, Datei-IDs … }.");
sw.WriteLine("-- Nicht von Hand bearbeiten.");
sw.WriteLine("ns.RevealData = {");
foreach (var (art, entries) in byArt)
    sw.WriteLine($"  [{art}] = {{ {string.Join(", ", entries)} }},");
sw.WriteLine("}");
Console.WriteLine($"Geschrieben: {outFile} – {byArt.Count} Kartengrafiken, {overlays} Erkundungsgrafiken");

class FileProvider : IDBCProvider
{
    private readonly string dir;
    public FileProvider(string dir) { this.dir = dir; }
    public Stream StreamForTableName(string tableName, string build) => File.OpenRead(Path.Combine(dir, tableName + ".db2"));
}
