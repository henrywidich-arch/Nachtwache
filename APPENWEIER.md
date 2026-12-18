# Appenweier in Nachtwache

## Mission und Gelände unterscheiden

Im regulären Missionsmenü lädt Mission 3 die ebene Sander Straße mit Wellen. In `scripts/game.gd → start_run()` erhält `APPENWEIER.enter` nur beim Testraumbesuch mit `Sandbox.SURVEY_VISIT` die Geländeoption. Beide Karten verwenden den gemeinsamen Gebäudecode. Die separate Szene `scenes/world.tscn` gehört nicht zu Appenweier.

Der vorliegende Datensatz verwendet EPSG:25832, OSM vom 15.12.2026 und DGM1 von 2018. Der lokale Ursprung liegt bei E 424194 und N 5376352. X wächst nach Osten, Z nach Süden. Für die absolute Höhe 146 m zum lokalen Y addieren. Bei einer Neuerzeugung die Felder `origin`, `bounds` und `datum` aus der JSON-Datei erneut prüfen.

F4 speichert die Draufsicht. Planerdateien unter `planung/` bzw. im Export unter `user://planung/` getrennt von den Kartendaten in `data/` behandeln. Für den Vergleich vor und nach Änderungen Haus 13a, Torbau (Bergheimer), Hofzufahrt, Feuerwehr, Drogerie und Markt aus derselben Perspektive prüfen. Bestehende Planungsbilder vorher sichern. Bahnhof, Schule und B3 sind Orientierungspunkte und noch kein Beleg für fertig modellierte Gebäude.

## In Godot testen

Im Testraum öffnet F1 → Welt beide Varianten. „Appenweier · Dort spawnen“ lädt die ältere, ebene Straße. „Gelände · Appenweier“ lädt die größere, nach Norden ausgerichtete Karte mit dem übertragenen Gebäudebestand. F6 schaltet den Flugmodus um. F3 öffnet den Planer. Die Planungsdateien der beiden Karten bleiben getrennt.

Die neue Karte hat Sprungpunkte vor Haus 13a, Torbau, Feuerwehr und Drogerie. Das Haus und die Werkhalle besitzen Innenräume. Die Märkte und die Feuerwehr sind Außenmodelle. Die übrigen Ortsbereiche haben flache Grundrisse. Die Geschäftsnamen im Spiel sind erfunden.

## Woran weiterarbeiten

- Die Gebäude entstehen in `scripts/appenweier_map.gd`. Änderungen an den gemeinsamen Gebäudefunktionen wirken auf beide Karten. Die Daten in `data/appenweier.json` verwenden das lokale Koordinatensystem der alten Straße.
- `scripts/appenweier_block.gd` baut auf dem Gelände nur den Gebäudebestand samt Hof, Garten und Einfahrt. `scripts/appenweier_terrain.gd` setzt den Block über seine gemeinsame Transformation ein. Straßen, Himmel und Gelände stammen von der großen Karte.
- `tools/appenweier_block.py` ordnet 22 Polygone nach OpenStreetMap-ID zu. Bezugspunkt ist der Flächenschwerpunkt von 13a. Der Maßstab und die Drehung werden über alle Schwerpunkte bestimmt. Zusammenhängende Gebäudeteile bleiben auf einer gemeinsamen Höhe. Separat stehende Bauten erhalten Lagekorrekturen und eigene Fundamente. Die Übereinstimmung der Polygone misst den Transfer zwischen zwei OSM-Datensätzen. Die handgezeichneten Details der Fassaden, Dächer und Anbauten sind Näherungen.
- `tools/appenweier_terrain.py` erzeugt `data/appenweier_terrain.dat` und `data/appenweier_terrain.json` zusammen. Die Quelldateien und Paketabhängigkeiten stehen im Skriptkopf. Bei geänderten OSM-IDs die Zuordnung vor dem Neubau überprüfen.
- Die Höhen stammen aus dem DGM1 von 2018 und werden auf 2 m abgetastet. Straßen und Fundamente sind örtlich geglättet. Brücken haben derzeit eine vereinfachte Höhenfläche. Die Orientierung für die KI außerhalb des alten Ausschnitts berücksichtigt im Gelände bislang keine Umwege um Häuser.

## Prüfen

Godot für diesen Nutzer immer im Hintergrund starten. Die Projektregeln stehen in `AGENTS.md`. Der Geländetest prüft die neun Sprungpunkte, Eingänge, Gebäudekollisionen, Flugmodus und Rückkehr zur Farm.

```powershell
powershell -NoProfile -File tools\godot_bg.ps1 -Seconds 360 -GodotArgs " --fixed-fps 60 --quit-after 950 -s res://tools/terrain_check.gd -- --no-warm-up"
python -X utf8 tools/check_patch_notes.py
git diff --check
```

Datenquelle LGL, www.lgl-bw.de, [dl-de/by-2-0](https://www.govdata.de/dl-de/by-2-0) und [© OpenStreetMap-Mitwirkende, ODbL](https://www.openstreetmap.org/copyright).
