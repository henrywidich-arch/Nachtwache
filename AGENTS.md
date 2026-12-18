# Nachtwache · Godot 4.7.2

Auf Deutsch kommunizieren. [Einstieg und Chat-Aufteilung](PROJECT_OVERVIEW.md) bei Bedarf lesen. Für die Aufgabe gezielt [Architektur](ARCHITECTURE.md), [Balance](BALANCING.md), [Assets](ASSETS.md), [Appenweier](APPENWEIER.md), [Roadmap](ROADMAP.md) oder [Verlauf](CHANGELOG.md) nutzen. Aktueller Code und Daten haben Vorrang. Betroffene Dokumentation mitpflegen.

## Arbeitsweise

- Zuerst Git-Status prüfen. Fremde Änderungen und unversionierte Dateien erhalten. Wichtige Modelle vor Austausch wiederherstellbar sichern. Bestehende Gebäudedetails beider Appenweier-Varianten bewahren.
- Realismus und Qualität priorisieren. Performance, Solo, Begleiter und Koop berücksichtigen. Keine kostenpflichtigen Generierungen, Veröffentlichungen oder Pushes ohne vorherige Zustimmung.
- **Automatische Tests ausschließlich im Hintergrund**, auch Blender und Hilfsprogramme. Godot unter Windows über `tools/godot_bg.ps1`, für Grafik nur mit `-Render` auf unsichtbarem Desktop. Keine sichtbaren Ausweichstarts. [Befehle, Hand-Bakes, UI-Capture und Prüfmatrix](TESTING.md).
- Änderungen selbst prüfen. Relevante Godot-Tests und `python3 tools/check_patch_notes.py` ausführen (hier alternativ `python -X utf8 tools/check_patch_notes.py`). Fehler und ungeprüfte Bereiche nennen. In-Memory-Koop ersetzt keinen LAN-/Internettest.

## Patchnotes automatisch pflegen

Für jedes abgeschlossene Paket sichtbarer Änderungen oder Fehlerbehebungen vor Abschluss `data/patch_notes.json` aktualisieren. Das Hauptmenü liest diese Datei direkt. Reine Dokumentation benötigt keinen Spieleintrag.

- Neuester Eintrag entspricht `NetLink.VERSION` in `scripts/net.gd`. Mit Zielbranch main vergleichen. Ist diese Version dort veröffentlicht, Version erhöhen und Eintrag voranstellen. Bei laufendem unveröffentlichtem Paket dessen Eintrag ergänzen. Veröffentlichte Einträge unverändert lassen.
- Neueste zuerst. Jeder Eintrag enthält `version`, kurzen `title` und `sections` mit jeweils `title` und nicht leerer Stringliste `items`. Spielerrelevante Änderungen knapp auf Deutsch gruppieren. Keine Implementierungsdetails, Testinterna oder unbelegten Behauptungen.
- GitHub prüft Konsistenz bei PRs und Pushes auf main und verlangt für Spielcode nach Veröffentlichung eine neue Version samt Notizen.
