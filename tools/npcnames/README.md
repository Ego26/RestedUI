# NPC-Schreibweisen neu erzeugen (`RestedUI/Data/NpcNames.lua`)

Die deutsche Guide-Übersetzung schreibt NPC-Namen uneinheitlich (übersetzt, englisch, Mehrzahl, z. B.
„Klobige Berglöwe“ und „Hulking Mountain Lions“). Die Tabelle ordnet jede Schreibweise dem englischen
Grundnamen zu (wie in `.mob`/`.target`). Den Namen, den das Spiel verwendet, lernt RestedUI zur Laufzeit
(Töten-Ziele im Questlog, angesehene NPCs; englische Namen über Questie) und setzt ihn in die farbigen
NPC-Namen des Guide-Textes ein.

Nach einem Update des Guide-Pakets (aus dem Repo-Root; `--list` zeigt die Paare nur an):

```
luajit tools/npcnames/gen.lua "<AddOns>/RXPReloaded Vanilla/Forever/Forever.lua" "<AddOns>/RXPReloaded Vanilla/Forever/Forever_DE.lua"
```

Verglichen wird Guide → Schritt → Zeile, nur wo die Anzahl übereinstimmt. Mehrere Namen derselben Art
in einer Zeile zählen nur, wenn sie unübersetzt gleich sind (die Übersetzung kann die Reihenfolge
vertauschen). Schreibweisen, die zu verschiedenen Grundnamen führen, fallen weg.
