using System;
using System.Collections.Generic;
using System.IO;
using DBCD;
using DBCD.Providers;

// Gibt die Ortsnamen (AreaTable, AreaName_lang) des installierten WoW-Forever-Clients als CSV aus:
// ID,Name – Eingabe für tools/placenames/gen.lua. AreaTable vorher mit TACTTool in der Client-Sprache
// extrahieren (siehe README.md).
var dir = args.Length > 0 ? args[0] : "db2";
var outFile = args.Length > 1 ? args[1] : "forever.csv";
var dbcd = new DBCD.DBCD(new FileProvider(dir), new GithubDBDProvider());
var areas = dbcd.Load("AreaTable");
using var sw = new StreamWriter(outFile, false, new System.Text.UTF8Encoding(false));
sw.WriteLine("ID,AreaName_lang");
int n = 0;
foreach (var kv in (IEnumerable<KeyValuePair<int, DBCDRow>>)areas)
{
    var name = Convert.ToString(kv.Value["AreaName_lang"]) ?? "";
    sw.WriteLine($"{kv.Key},\"{name.Replace("\"", "\"\"")}\"");
    n++;
}
Console.WriteLine($"Geschrieben: {outFile} – {n} Orte");

class FileProvider : IDBCProvider
{
    private readonly string dir;
    public FileProvider(string dir) { this.dir = dir; }
    public Stream StreamForTableName(string tableName, string build) => File.OpenRead(Path.Combine(dir, tableName + ".db2"));
}
