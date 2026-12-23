# Designstudie 2.0

Entwurf fuer ein moderneres, uebersichtlicheres Aussehen von BuildSchmiede DE (22.12.2026).
Umsetzung in Phasen seit 0.3.3 (23.12.2026), siehe Abschnitt unten.

- `BuildSchmiede_DE_Designstudie_2.0.pdf` – Begruendung, Gestaltungsprinzipien, Bildschirme, Umsetzungsplan
- `01_startfenster.png` – Startfenster mit Weiterbauen, Import, Charakteren und zuletzt geoeffneten Builds
- `02_baum.png` – Baum mit umbrechender Werkzeugleiste und Kennwert-Karten
- `03_vergleich.png` – Zwei-Spalten-Vergleich mit farbigem Unterschied
- `04_designsystem.png` – Farben, Schriften, Raster, Knoepfe, Zustaende

Grafiken: nur Original-Bilder von Grinding Gear Games (web.poecdn.com) und aus Path of Building.

## Umsetzungsstand

- **Phase 1 (0.3.3):** Gestaltungsbausteine in `src/Modules/Design.lua` (Farben, Schriften, Raster, Karten, Knopfzustaende).
  Angewendet auf Knoepfe, Karten-Abschnitte (SectionControl), Kopfleiste und Seitenleiste im Build-Fenster,
  Tab-Leiste der offenen Builds und die Kennwert-Karte im Startfenster. „Speichern“ ist der Primaerknopf.
  Listen, Auswahlfelder, Eingabefelder und Fenster (PopupDialog) ebenfalls im neuen Stil.
  Test: `buildschmiede/tools/test_design.lua`.
- Phase 2 (Kopfbereiche), Phase 3 (Navigationsleiste links), Phase 4 (Kennwert-Karten) folgen.
