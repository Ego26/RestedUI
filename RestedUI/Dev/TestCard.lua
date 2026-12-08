local ADDON, ns = ...

-- NUR ENTWICKLUNG – kommt nicht ins Release (release.yml löscht RestedUI/Dev samt TOC-Zeile).
-- /rui testkarte (oder testcard): Beispiel der Karte „Noch nicht verfügbar“, um Aussehen, Umbruch
-- und Knöpfe ohne passende Quest zu prüfen. Jeder Aufruf schaltet weiter: nichts fertig → eine
-- Vorquest fertig („Hinführen“ zeigt neben dich) → aus.
local QSvc = ns.QuestService
if not QSvc then return end

local SAMPLE = -1
local TEXT = (GetLocale and GetLocale() == "deDE") and {
  quest = "Step Eins: Stein", pre1 = "Macht gibt recht", pre2 = "Unwürdig Feldherr",
  giver = "Hamur", finisher = "Clugfist",
  [1] = "RestedUI (Dev): Testkarte an – noch nichts fertig. Nochmal /rui testkarte: eine Vorquest fertig.",
  [2] = "RestedUI (Dev): Testkarte – eine Vorquest fertig, „Hinführen“ zeigt neben dich. Nochmal: aus.",
  [0] = "RestedUI (Dev): Testkarte aus.",
  off = "RestedUI (Dev): Der Quest-Check läuft nicht – keine Testkarte.",
} or {
  quest = "Step One: Rock", pre1 = "Might Makes Right", pre2 = "Unworthy Champion",
  giver = "Hamur", finisher = "Clugfist",
  [1] = "RestedUI (dev): test card on – nothing ready yet. /rui testcard again: one pre-quest ready.",
  [2] = "RestedUI (dev): test card – one pre-quest ready, \"Guide me\" points next to you. Again: off.",
  [0] = "RestedUI (dev): test card off.",
  off = "RestedUI (dev): the quest check isn't running – no test card.",
}

local stage, map = 0, nil

-- Stufe weiterschalten (1, 2, 0 = aus); uiMap = Karte des Spielers, damit die Zone echt aussieht
function QSvc:CycleSample(uiMap)
  stage, map = (stage + 1) % 3, uiMap
  self.deferred[SAMPLE], self.guided[SAMPLE] = nil, nil
  self:Refresh()
  return stage
end

-- Haken in Refresh: die Beispielkarte vor allen echten
function QSvc:ExtraPrestep()
  if stage == 0 or self.deferred[SAMPLE] then return nil end
  local me = self.deps.playerPos and self.deps.playerPos()
  local near = me and me.wx and { wx = me.wx + 40, wy = me.wy, instance = me.instance } or nil
  local function npc(name) return { kind = "npc", name = name, uiMap = map } end
  local finisher = npc(TEXT.finisher)
  local p = {
    kind = "wait", questId = SAMPLE, forQuest = SAMPLE, chain = {}, sample = true,
    missingName = TEXT.quest, quest = { name = TEXT.quest }, starter = npc(TEXT.giver), location = near,
    waitFor = {
      { id = -2, name = TEXT.pre1, finisher = finisher, location = near, ready = false },
      { id = -3, name = TEXT.pre2, finisher = finisher, location = near, ready = stage == 2 },
    },
  }
  if stage == 2 and near then p.goal = p.waitFor[2] end
  p.guided = p.goal ~= nil and self.guided[SAMPLE] == true
  return p
end

local function run()
  if not QSvc.deps then print(TEXT.off) return end
  local m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  print(TEXT[QSvc:CycleSample(m)])
end

ns.DevCommands = ns.DevCommands or {}
ns.DevCommands.testkarte, ns.DevCommands.testcard = run, run
