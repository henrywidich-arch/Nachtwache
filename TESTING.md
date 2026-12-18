# Prüfungen und Werkzeuge

## Steuerung und Tokio-Rundblick

`tools/godot_bg.ps1 -GodotArgs "--fixed-fps 60 -s res://tools/bindings_check.gd -- --no-warm-up"` prüft die Belegung, das Konfigurationsformat und die Menüs. Mit `-Render` entsteht eine Bildschirmaufnahme. `tools/godot_bg.ps1 -Render -Resolution 1600x900 -GodotArgs "-s res://tools/tokyo_turn_check.gd -- --no-warm-up"` prüft auf der Kreuzung, dass der allgemeine Regen stummgeschaltet ist und die Halle weder Regenpartikel noch die lokale Regenspur lädt. Anschließend misst der Test zwei Kameradrehungen von je 180 Bildern. Den ersten und zweiten Durchlauf separat vergleichen. Der Hintergrundstarter nutzt Dummy-Audio.

## Albert und Viper

`tools/godot_bg.ps1 -GodotArgs "--fixed-fps 60 -s res://tools/albert_check.gd -- --no-warm-up"` prüft Profil, Bot-Outfit, Dash-Richtungen, Wandkontakt, Abklingzeit und Sprungzustand. Mit `-Render` kommen die Charaktermenüs unter `tools/ui_review/albert/` hinzu. `tools/kit_check.gd` deckt die übrigen Charaktere mit ab.

## Hive · Tokio

Jeweils über den unten beschriebenen Hintergrundstarter mit `-GodotArgs "--fixed-fps 60 -s res://tools/tokyo_shift_check.gd -- --no-warm-up"` und entsprechendem Skriptnamen prüfen.

- `tokyo_check.gd` prüft Wege und Kollisionsfreiheit der vier Treppen in beiden Richtungen. `tokyo_hive_check.gd` prüft die Einbindung in die Anlage, `tokyo_tasks_check.gd` die klassische Terminalaufgabe.
- `tokyo_shift_check.gd` spielt die fünf Aufträge inklusive beider Suchausgänge mit versetzter Spielfigur durch. Es prüft Pausen, Eskorten, Zustandsübernahme, Waffenfunde und Kern. Mit `-Render` entsteht zusätzlich ein Kamerabild unter `tools/ui_review/tokyo_new/`.
- `convoy_check.gd` prüft die Fahrbahnen, `tokyo_incident_check.gd` beide Konvoistörungen mit Wiederanfahrt.
- `tokyo_play_shots.gd` mit `-Render -Resolution 960x540` ohne feste Bildrate und mit `-- --no-warm-up --tokyo-bahn --out=res://tools/ui_review/tokyo_play_new` misst den Weg vom Terminal zur Kreuzung und beobachtet Begleiter und Infizierte. Kein LAN-Test.

## Ausschließlich im Hintergrund

In PowerShell aus dem Projektstamm starten. `tools/godot_bg.ps1` sucht Godot 4.7.2 oder nutzt `NACHTWACHE_GODOT`. Standard ist headless mit Dummy-Audio. Bei nötiger Grafik ausschließlich `-Render` verwenden. Dann läuft Godot über `tools/run_hidden.ps1` auf einem unsichtbaren Desktop. Bei Fehler abbrechen und Ursache klären, kein sichtbarer Ersatzstart. Exit 124 bedeutet Timeout. Immer auch Endmeldung sowie Skriptfehler kontrollieren.

Beispiel für einen isolierten Lauf bei gesperrtem Logordner oder zum Schutz des echten Profils. Das temporäre APPDATA gilt nur für den Test und wird danach zurückgesetzt.

```powershell
$previous = $env:APPDATA
try {
    $env:APPDATA = Join-Path $env:TEMP ('nacht-check-' + [guid]::NewGuid())
    New-Item -ItemType Directory $env:APPDATA | Out-Null
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\godot_bg.ps1 -Seconds 360 -GodotArgs " --fixed-fps 60 -s res://tools/terrain_check.gd -- --no-warm-up"
    if ($LASTEXITCODE -ne 0) { throw "Godot-Test fehlgeschlagen ($LASTEXITCODE)" }
} finally {
    $env:APPDATA = $previous
}
```

## Passende Argumente für GodotArgs

Das führende Leerzeichen im Beispiel beibehalten. Vor `--` stehen Engine-Optionen, dahinter Spielargumente.

| Aufgabe | Argumente |
|---|---|
| Allgemein | ` -- --smoke-test --only=feedback,coop_controls,coop_hive,loadout` |
| Sprung, Laufen und Hindernisse | ` --fixed-fps 60 -- --smoke-test --only=movement` |
| Klassischer Hive und Stationen | ` --fixed-fps 60 -- --smoke-test --only=hive` (Dialoge laufen sonst ggf. der Bewegung voraus) |
| Farmvarianten, Zivilist, Labor und Abflug | ` --fixed-fps 60 -- --no-warm-up --smoke-test --only=farm_routes,story,voices` |
| Koop Hof mit Bots | ` -s res://tools/coop_memory_check.gd -- --mission=1 --bots` |
| Koop Hive | ` -s res://tools/coop_memory_check.gd -- --mission=2` |
| Charaktere, Gase, Ausrüstung, Marken | ` -s res://tools/kit_check.gd -- --no-warm-up` |
| Charakterwechsel über F1 und Rückkehr ins Spiel | ` --fixed-fps 60 -s res://tools/test_menu_check.gd -- --no-warm-up` |
| Amalgam, Sprint, Blick und Treffer | ` --fixed-fps 60 -s res://tools/mutants_check.gd -- --no-warm-up --only=amalgam,blows,spit,walk` |
| Mutanten beim Koop-Gast | ` --fixed-fps 60 -s res://tools/mutants_coop_check.gd -- --no-warm-up` |
| Hände nach Pose- oder Formänderungen neu backen | ` -s res://tools/bake_hands.gd` schreibt nach `assets/hands/`, benötigt python3, NumPy und scikit-image. Ohne Bake erscheinen einfache Teile. |
| UI und Kartenvorschauen | Nur mit **-Render** am Wrapper und ` -- --ui-review-check --no-warm-up`. Schreibt nach `tools/ui_review/` und verändert Vorschaubilder in `assets/menu/`. |

Spezialfälle unter `tools/` gezielt wählen, etwa `reisser_check.gd`, `boards_coop_check.gd`, `farm_events_coop_check.gd`, `mutants_coop_check.gd`, `cleaner_check.gd`, `transit_check.gd` oder `appenweier_coop_check.gd`. Skriptkopf und Abbruchbedingungen lesen. Speichertests mit zwei Welten nutzen echte RPC-Serialisierung. Paketverlust, Latenz und Erreichbarkeit brauchen einen gesonderten LAN- oder Internettest.

## Lokale Bestandsaufnahme vom 17.12.2026

- Godot 4.7.2 über den Wrapper bestätigt. Python 3.12.10 über `python`. `python3` verweist hier auf WindowsApps. Für den Patchcheck funktioniert `python -X utf8 tools/check_patch_notes.py`. Bei Generatoren mit festem python3-Aufruf Interpreter vorab prüfen.
- NumPy und Pillow gefunden. Für den Geländeneubau fehlen diesem Python SciPy, pyproj und Shapely 2, für Hände scikit-image. Für bestehende gebackene Daten ist keine Neuinstallation nötig. Bei Bedarf isolierte Umgebung verwenden.
- Git 2.55 und lesender GitHub-Zugriff über `git ls-remote origin refs/heads/main` bestätigt. GitHub CLI war nicht im PATH. Für normale Git-Arbeit genügt Git.
- Blender 5.1.2 mit MCP-Add-on 2.9 (Protokoll 22) aktualisiert und per Szenenabfrage geprüft. Vor Nutzung `get_addon_status` und `get_scene_info` prüfen. Die separate Instanz auf dem unsichtbaren Desktop NachtwacheBlenderMCP läuft über `tools/run_hidden.ps1` mit `--factory-startup --disable-autoexec --addons blender_mcp`. Der Wrapper beendet sie nach 12 Stunden, daher Arbeit frühzeitig separat speichern. Kein dauerhafter Autostart eingerichtet. Keine laufende Nutzerszene für Tests ändern.
- Meshy-Kontoabfrage erfolgreich. Bildgenerierung und Websuche als Werkzeuge verfügbar. Keine Probeproduktion. Vor kostenpflichtigen Aufträgen Umfang und Kosten abstimmen.

Für Bilder der neuen Aufgaben den Block `farm_routes` allein mit `--farm-pictures` und dem Wrapper-Schalter `-Render` ausführen. Bilder liegen in `tools/ui_review/farm_routes/`. Der Koop-Test mit Bots prüft auch das Gasventil, den separaten Abflug und die gemeinsame Pumpenfolge. `farm_routes` prüft alle 63 Grundkombinationen, beide Zugänge zum Ostflügel, Bedienpositionen und Wiederholungsversuche. `drill.png` und `adler_case.png` zeigen den Bohrvorgang und die Belohnung. `landing.png`, `hall.png`, `isolation.png`, `exit.png`, `east.png` und `archive.png` zeigen die Kellerräume mit Kameralicht.

## Waffenvergleich

`powershell -NoProfile -ExecutionPolicy Bypass -File tools/godot_bg.ps1 -Seconds 500 -GodotArgs " --fixed-fps 60 -s res://tools/arsenal_check.gd -- --no-warm-up"` prüft die vier Ausbaustände aller 29 Waffen, simuliert gezielte Schüsse auf drei Distanzen und durchläuft die Nachladeposen. Für MG und ADLER prüft der Test zusätzlich Gurtenden, Nachschwingen, Schussimpuls, Teilfüllung, Griff am Gurtglied, Einlegen der letzten Patrone und Handpositionen. Er prüft an den beweglichen Stützhänden auch Fingeröffnung, Unterarm und Rückkehr in die Ausgangspose. Für die Sichtprüfung mit `-Render` eignet sich `-s res://tools/gun_reload_shots.gd -- --gun=adler --day --fast --moments=0.08,0.14,0.54,0.62,0.73,0.78,0.84,0.94` (auch mit `--gun=mg`). Sollwerte stehen in [BALANCING.md](BALANCING.md#einsatzbereiche-und-schadensvergleich).

Für die Bildprüfung vor `-GodotArgs` zusätzlich `-Render -Resolution 640x360` einsetzen. Unter `tools/ui_review/arsenal/` entstehen vier Bilder mit je sieben Waffen in der Reihenfolge von `Survivor.WEAPONS`. Die fünf Spalten zeigen 13, 26, 41, 60 und 83 % der Animation. Arm, Magazin und Kameranähe auch zwischen diesen Stichproben im Testraum prüfen.
