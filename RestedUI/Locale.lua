local ADDON, ns = ...

ns.LOCALES = {
  enUS = {
    NO_GUIDE = "No guide loaded",
    CHOOSE_GUIDE = "Choose guide",
    STEP_X_OF_Y = "Step %d of %d",
    NEXT_UP = "Up next",
    ON_THE_SIDE = "On the side",
    LOADING = "Loading …",
    PREV = "Back",
    NEXT = "Next",
    NEXT_GUIDE = "Next guide",
    FOCUS_MODE = "Focus mode",
    LOCK = "Lock window",
    SCALE = "Scale",
    FONT_SIZE = "Font",
    FONT_small = "Small",
    FONT_normal = "Normal",
    FONT_large = "Large",
    OPACITY = "Opacity",
    NEXT_COUNT = "Up next: %d",
    SHOW_SIDE = "Show on the side",
    RESET_SIZE = "Reset size",
    SHOW_RXP = "Show RestedXP window",
    FAIL_NOTICE = "RestedUI: This RestedXP version (%s) is not supported yet – RestedXP keeps working as usual.",
    BINDING_FOCUS = "Toggle focus mode",
    MORE_GUIDES = "More guides",
    RXP_HIDDEN_HINT = "RestedUI: The RestedXP window is hidden in RestedXP's own settings, so RestedXP pauses its guide. Please show it again there (RestedXP settings) – RestedUI makes it invisible on its own.",
    START_ERROR = "RestedUI: Start failed, the RestedXP window stays visible. Error:",
    HELP = "RestedUI commands:\n/rui – show/hide window\n/rui focus – toggle focus mode\n/rui rxp – show/hide RestedXP window\n/rui reset – reset positions\n/rui debug – print diagnostics",
  },
  deDE = {
    NO_GUIDE = "Kein Guide geladen",
    CHOOSE_GUIDE = "Guide wählen",
    STEP_X_OF_Y = "Schritt %d von %d",
    NEXT_UP = "Danach",
    ON_THE_SIDE = "Nebenbei",
    LOADING = "Lädt …",
    PREV = "Zurück",
    NEXT = "Weiter",
    NEXT_GUIDE = "Nächster Guide",
    FOCUS_MODE = "Fokus-Modus",
    LOCK = "Fenster sperren",
    SCALE = "Skalierung",
    FONT_SIZE = "Schrift",
    FONT_small = "Klein",
    FONT_normal = "Normal",
    FONT_large = "Groß",
    OPACITY = "Deckkraft",
    NEXT_COUNT = "Danach: %d",
    SHOW_SIDE = "Nebenbei zeigen",
    RESET_SIZE = "Größe zurücksetzen",
    SHOW_RXP = "RestedXP-Fenster zeigen",
    FAIL_NOTICE = "RestedUI: Diese RestedXP-Version (%s) wird noch nicht unterstützt – RestedXP läuft normal weiter.",
    BINDING_FOCUS = "Fokus-Modus umschalten",
    MORE_GUIDES = "Weitere Guides",
    RXP_HIDDEN_HINT = "RestedUI: Das RestedXP-Fenster ist in den RestedXP-Einstellungen ausgeblendet – dadurch pausiert RestedXP den Guide. Bitte dort wieder einblenden; RestedUI macht es selbst unsichtbar.",
    START_ERROR = "RestedUI: Start fehlgeschlagen, das RestedXP-Fenster bleibt sichtbar. Fehler:",
    HELP = "RestedUI-Befehle:\n/rui – Fenster zeigen/verstecken\n/rui focus – Fokus-Modus umschalten\n/rui rxp – RestedXP-Fenster zeigen/verstecken\n/rui reset – Positionen zurücksetzen\n/rui debug – Diagnose ausgeben",
  },
}

local locale = type(GetLocale) == "function" and GetLocale() or "enUS"
local active = ns.LOCALES[locale] or ns.LOCALES.enUS
local fallback = ns.LOCALES.enUS

ns.L = setmetatable({}, {
  __index = function(_, key)
    return active[key] or fallback[key] or key
  end,
})
