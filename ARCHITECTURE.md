# Technischer Aufbau

Alle Skriptnamen gelten relativ zu `scripts/`. [Prüfbefehle](TESTING.md) und [Werte](BALANCING.md) sind separat gepflegt.

## Laufzeit und Datenfluss

### Eingabebelegung

`game.gd` hält die Standardbelegung in `BINDINGS` und die aktuelle Belegung in `bindings`. Positive Zahlen sind physische Tastencodes, negative Zahlen Maustasten inklusive Mausrad. Die lokale Einstellung `controls/bindings` in `user://nachtwache.cfg` gilt unabhängig vom Spielstand. `controls_menu.gd` erfasst im Menü die nächste Eingabe. Belegte Plätze tauschen, eine leere Zweittaste übernimmt nur freie Eingaben. Esc bricht die Erfassung ab. Die HUD-Beschriftung nutzt `keys_of`.

### Hive · Simulation Tokio

`tokyo_heights.gd` ergänzt die Straßennavigation um `tk_line` (+10 m) und `tk_ops` (+16 m). Vier Treppen verknüpfen die Ebenen. Die S7 fährt als Kulisse ein, ihre Kollision bleibt am Haltepunkt. `tokyo_night.gd` steuert Beleuchtung, Zugverkehr, lokale Geräusche und Durchsagen. Die Simulation verwendet weder Regenpartikel noch die Regenspur. Die Spiegelungen auf dem Asphalt sind unabhängig vom Wetter. Von den fünf synthetischen Klangbetten läuft nur die vorbeifahrende Bahn. Die Dateien unter `assets/tokyo/night/` stammen aus `tools/tokyo_soundscape.py`, die drei englischen Durchsagen aus lokaler Windows-Sprachsynthese (Zira) mit Funkfilter.

`TokyoTasks.job_of` wählt bei aktiver Halle regulär zur Hälfte den Konvoi, sonst eine der fünf Aufgabenketten in `tokyo_shift.gd`. Endlos behält die drei Terminals. Der Nacht-Seed bestimmt Suchort, Rettung oder Irisabgleich sowie ein bis drei Zusatzereignisse. Der Host synchronisiert Fortschritt, Ereignisbits und Positionen der Geretteten. Bei der Suche entsteht lokal ein einzelnes Kamerabild. `tokyo_convoy.gd` wählt Strecke, Zwischenfall und Zieldauer. Explizites `--tokyo-konvoi` behält die klassische Testfahrt.

Mit Mission 2 und je einem der Schalter `--tokyo-bahn`, `--tokyo-suche`, `--tokyo-strom`, `--tokyo-rettung`, `--tokyo-system` oder `--tokyo-stabil` lässt sich die jeweilige Variante direkt auswählen. Hintergrundtests siehe [TESTING.md](TESTING.md).

1. `project.godot` startet `scenes/main.tscn`. Der Root Nachtwache trägt `game.gd`, sein Kind Waldposten trägt `cabin.gd`. Viel Geometrie und UI entsteht erst im Code. Die kleine Szene allein zeigt die Karte nicht.
2. `play_menu.gd` vermittelt die Auswahl. `game.start_run(test)` wertet Profil, Netzrolle und Testbesuch aus. Bei verbundenem Gast bestimmt der Host die Mission. Beim Kartenwechsel ist `game.cabin` die aktive Kartenreferenz. Vor Zugriff auf farmexklusive Geometrie den Kartentyp prüfen.
3. `begin_wave()`, `alive_cap()`, `spawn_enemy()`, `enemy_defeated()` und `complete_wave()` verbinden Warteschlange, Gegner, Wertung und Nachschub. Neue Gegner benötigen Typdaten, passenden Spawnpfad, Verhalten, Darstellung, Sound und ggf. Netzwerkzustand. Den F1-Spawn und das Entfernen mitprüfen.
4. `player.gd` hält Waffen und Spielerzustand, `player_movement.gd` die Bewegungshilfen. `weapon_view.gd`, `pov_arm.gd` und `melee_view.gd` betreffen die Egoansicht. Die Darstellung anderer Spieler läuft über `remote_survivor.gd`. Render-Layer 1/2 sind Welt/Viewmodel, Physik-Layer 1/2/3 Welt/Spieler/Infizierte.
5. `hud.gd`, `minimap.gd`, `scoreboard.gd` und `shop_screen.gd` zeigen Laufzeitdaten. `ui_kit.gd` und `ui_symbols.gd` bündeln wiederverwendbare Darstellung. `profile.gd` speichert in `user://nachtwache_profile.json`. Beim Erweitern alte Profile mit fehlenden Feldern und ausgemusterten Schwierigkeitsgraden berücksichtigen. Keine echten Spielstände als Testdaten überschreiben.

## Hof 19

- `cabin.gd` baut den Hof. `farm_boards.gd` verwaltet Bretter, `farm_events.gd` Ereignisse. Änderungen an Zugängen mit Spieler, `teammate.gd` und Gegnern prüfen.
- `loft_siege.gd` zählt Aufenthalt pro echtem Spieler bis 55 s, außerhalb sinkt der Zähler dreimal so schnell. Welle 9 ist ausgenommen. Ein Versuch pro Nacht. Der Wandreißer (`reisser.gd`) kann einen Gebäudeteil aufbrechen. `farm_collapse.gd` und die Rücksetzung in `clear()` zusammen prüfen, einschließlich blockierter Wegpunkte.
- `farm_night.gd` folgt dem replizierten Rundenstand. `night_echo.gd` erzeugt rein lokale Sichtungen. Kosmetische Effekte dürfen weder den gemeinsamen Zufall noch Kollisionen verändern.
- `infected.gd` bildet die gemeinsame Grundlage. `mutant.gd`, `harvester.gd`, `cru_soldier.gd` und `operator.gd` ergänzen Sonderverhalten. Die zugehörigen Visual-Skripte separat prüfen, besonders Trefferzonen und Zeitpunkt des Schadens.

## Farm 19

`FarmBoards` übermittelt den Werkzeugort und die verbliebenen Bretter über die bestehende Koop-Verbindung. Der Host zieht beim Lösen der Bretter eine Zugangsvariante je Bereich. Die zusätzlichen Schritte zum Freigabechip stehen in der Aufgabe `module`. `locked` sperrt Eingabe und Marker bis zum vorherigen Schritt. Der Host vergibt die persönliche Waffenauswahl nach Öffnung der Kassette über das Ereignis `adler`. Im Hive wird die Adler anhand der Nacht und der belegten versiegelten Lager verteilt. Die Kontrollpunkte speichern sie unabhängig von der gewöhnlichen Fundliste.

Der Host zieht in `StoryDirector.shape` einmal je Storylauf den Kellerzugang, den Laborauftrag und die Bedingung für die Abholung. Die frühen Aufträge wiederholen sich in den Runden 2–4 nicht. In Runde 4 ersetzt in 45 % der Pläne eine Zivilistenrettung den dritten Auftrag. `MissionDirector.plain()` hält die klassische Route für bestehende Prüfungen fest. Die Gäste übernehmen nur aktive Aufgaben, Türen, Gas und Figuren aus dem bestehenden Zustandspaket. Folgeaufträge über `queue_task` verhindern einen verfrühten Wellenabschluss.

Die 63 Grundkombinationen entstehen aus drei Zugängen, sieben Laboraufträgen und drei Abflugbedingungen. `CabinMap._east_lab` verbindet Treppenflur und Servergang über Sektor C. Bei `sequence` bestimmt die Reihenfolge der Aufgabenobjekte die Schaltfolge und ihr Feld `health` den festen Buchstaben der Pumpe (0–2). Bei `coldchain` läuft die Uhr ab Entnahme, bei `archive` erst ab Anschluss am zweiten Objekt. Der Host wertet Nähe und Fortschritt aus.

Der Zivilist bewegt sich auf dem Host als unbewaffneter Begleiter außerhalb der Kampfgruppe. Das Aufgabenobjekt übermittelt Position, Blickrichtung und Abholzeit. Er wartet bei mehr als 12 m Abstand und wird am Landeplatz mit einem Spieler im Umkreis von 5,5 m abgeholt. Der Einsatz läuft nach 210 Sekunden aus. Der letzte Flug mit Nadja bleibt separat. Das Laborleck nutzt die Gaszone `lab`, die außerhalb der zufälligen Hofgase liegt. Die alternative Sprengung entriegelt das vorhandene Tunneltor, sodass beim späteren Rettungshack keine zweite Sprengung erfolgt.

## Hive

`hive.gd` steuert Etappen und Spawns unabhängig von Farmwellen. `hive_map.gd` und `hive_core.gd` bauen Räume, Türen und Wege. `hive_layout.gd` wählt aus einem Seed Ankunft oder Zugunglück, Areale ohne Wiederholung und verbindende Übergänge. Bei Fehlern Seed, Etappe, Eintrittsseite und Netzrolle festhalten. [Raumkonzept](docs/konzept_neue_raeume.md) als Entwurf lesen und mit dem aktuellen Pool abgleichen.

Bei Zugproblemen `hive_transit.gd` und `rail_tunnel.gd` prüfen. `hive_cleaners.gd` steuert die Blutreinigung. Für Stationslogik `hive_stations.gd`, für Bosszustände `boss_fight.gd` und `boss_arena.gd` heranziehen. Bei Änderungen an Türen oder Zielen auch `hive_coop.gd` prüfen.

## Koop

`net.gd` (NetLink) nutzt standardmäßig Port 24565 und einen Gast pro regulärem Host. `net_hello.gd` prüft die Spielversion. Eigene Bewegung und Waffen reagieren lokal. Der Host verwaltet Gegner, Runden und Vorräte. Gäste melden u. a. Treffer und Aufnahmen. Zustände laufen nominell mit 20 Hz, Gegnerbilder mit 15 Hz, Status mit 4 Hz und die Wertung mit 2 Hz.

Bei neuen Feldern Sender und Empfänger gemeinsam ändern, Reihenfolge und Standardwerte prüfen. Dauerzustand von einmaligen Effekten trennen. Nach spätem Laden, Tod und erneutem Start auf doppelte Spawns oder alte Referenzen achten. Für Charaktereffekte auch `kit.gd` und die Flags in `NetLink._state` prüfen. Für neue Tests die vorhandenen Fälle in `verification.gd` oder ein gezieltes `tools/*_check.gd` verwenden.
