# Modelle, Animationen und Herkunft

## Albert und Viper Stealth

Beide Figuren stammen aus den bereitgestellten Meshy-Rigs vom 18.12.2026. `tools/import_albert.py` liest aus einem angegebenen Quellordner die beiden `*_animate.glb` für Secret Agent (Albert) und Stealth Suit (Viper). Die Konvertierung normalisiert Vipers Zentimeter-Rig auf Meter, behält die Skin-Gewichte, trennt die PBR-Karten und entfernt die eingebetteten Animationen. `SoldierVisual` verwendet die vorhandenen Bewegungsabläufe. Porträts lassen sich im Hintergrund mit `tools/menu_portraits.gd -- --look=albert,viper_stealth` über den Grafikstarter erzeugen.

## Wo liegt was?

| Pfad | Inhalt und Herkunft | Bearbeitung |
|---|---|---|
| `assets/models/` | Gegner, Figuren, Waffen, Farm und Boss. Das [Handbuch](README.md) dokumentiert u. a. Meshy-Rohmodelle des Fireteam-Ausbaus und das G36. Für weitere Modelle Herkunft einzeln klären. | `tools/blender_glb_inspect.py`, `blender_glb_reduce.py`, waffenspezifische `blender_make_*.py` unter `tools/` |
| `assets/models/mixamo/` | Mixamo-FBX und Referenzrigs. Hazmat-Mauler, Skorpion und Viper verwenden unterschiedliche Zuordnungen. | `infected_visual.gd` und `soldier_visual.gd`. Referenzrig, Clip-Tabelle, Root-Skalierung und In-Place-Lauf prüfen. |
| `assets/hands/`, `assets/skins/` | Gebackene Ego-Handformen und Skins | Nach Änderungen an Posen oder Formen [Hände neu backen](TESTING.md). Griff, Magazinwechsel und Ärmel je Look prüfen. |
| `assets/hive/`, `villa/`, `tokyo/`, `finds/` unter `assets/` | Missionsobjekte und Funde | Zugehörige Bau- und Platzierungsskripte prüfen. Ein Austausch kann Pivot, Kollision oder Interaktion verschieben. |
| `assets/surfaces/`, `assets/textures/`, `assets/fire/` | Oberflächen und Effekte | Diffuse, Normalen, Rauheit, Metall und ggf. Leuchtmasken zusammenhalten. Shader unter `scripts/` prüfen. |
| `assets/voice/`, `assets/sounds/`, `assets/music/` | Laut README u. a. ElevenLabs-Stimmen und bearbeitete Effekte. Musikauswahl nach [Dateipräfix](assets/music/LIESMICH.txt). | `radio_takes.gd`, `sound.gd`, `music.gd`, `tools/voice_takes/`. Pegel und Übergänge auch hörend prüfen. |
| `assets/appenweier/`, `data/appenweier*` | OSM und LGL, handmodellierte Gebäude | [Datenstand und Transfer](APPENWEIER.md). `assets/world/` gehört zum separaten Weltentwurf. |

## Quellennachweise

Die [Feuer- und Rauchsequenzen](assets/fire/CREDITS.md) stammen laut lokalem Nachweis von Unity Labs (CC0 1.0). Die Anleitungen für [M32](M32_Bausatz/ANLEITUNG.md), [MG2](MG2_Bausatz/ANLEITUNG.md) und [MP7](MP7_Bausatz/ANLEITUNG.md) beschreiben separate Einbauvorschläge. Vor einer Übernahme mit [den aktiven Waffen](BALANCING.md) vergleichen. Im Spiel trägt der M32 bereits die ID `launcher`, das M21E die ID `mg2`.

Lokale Belege für [Poly Haven](assets/models/polyhaven/LIZENZ_PolyHaven_CC0.txt), [Quaternius](assets/models/trees/LIZENZ_Quaternius_CC0.txt), [generierte Waldbäume](assets/models/forest/LIZENZ_Forest.txt) und [Bodenvegetation](assets/foliage/LIZENZ_Foliage.txt) mitführen. Diese Belege gelten jeweils für die dort beschriebenen Dateien.

Für Musik, neu hinzugekommene Figuren, die Bausätze im Stamm und `CombatArms_Zombie_Treffersounds/` ist die Freigabe zur Weitergabe hier nicht vollständig belegt. Vor Veröffentlichung pro Paket Quelle, Urheber, Nutzungsnachweis, Bearbeitung und tatsächlich exportierte Dateien erfassen. Ein Verzeichnisname allein belegt keine Herkunft.

## Adler MG 125

`tools/blender_make_mg.py` erzeugt mit `--adler --round 4 --tex 2048` die Variante `assets/models/adler.glb`. Ohne `--adler` bleibt das bisherige MG das Ziel. Der Schaft, die Kühlrippen, der längere Lauf, der Tragegriff, der Kasten und die Visiermarken sind Teil der Variante. Die beiden MGs teilen sich die Handpositionen und `WeaponView.FEED_PATH`. Das Schussgeräusch stammt von der M21E. `gun_shots.gd -- --gun=adler --table` zeigt das Fundmodell ohne Arme.

Für beide Gurt-MGs berechnet `WeaponView.BeltMotion` in der Egoansicht eine gedämpfte Auslenkung zwischen Kastenaustritt und Zuführung. Die Patronen richten sich an der Kurve aus. Beim Kastenwechsel steuert `_belt_reload` die Stützhand samt Handgelenk. Am Ersatzkasten steht ein kurzes Gurtende über. Finger und Gurt verwenden dieselbe Position aus `_link_pose`. Die Hand hält die zweite Patrone, bei nur einem Schuss die erste. `pose_belt` berücksichtigt die verfügbare Munition. Die M21E hat eine Trommel und behält ihren eigenen Ablauf.

Bei den Waffen aus `WeaponView.GUNS` trennt `SupportBatch` den Unterarm vom Handschuh. `SupportHand` dreht den Unterarm um das Handgelenk und erstellt die Fingerbewegung als Blend Shape aus der vorhandenen Hand samt Nähten und Nägeln. Die Hand-Bakes bleiben unverändert. Für Aufnahmen und Spiel dieselbe Funktion `pose_support` verwenden.

## Farmkeller

`CabinMap._cellar_finish` verwendet aus `assets/hive/tex` die vorhandenen Textursätze `concrete_wall_008`, `painted_plaster_wall`, `concrete_floor_worn_001` und `metal_plate_02`. Die Projektion im Weltkoordinatensystem hält die Oberflächen über Bauteilgrenzen hinweg zusammen. Rot im ARM-Bild steuert die Umgebungsverdeckung, Grün die Rauheit. Die Laborbänke und das Archiv nutzen `microscope_b.glb`, `microscope_c.glb` und `gas_cylinder.glb` aus `assets/hive/user`. Alle übrigen neuen Details entstehen beim Kartenaufbau. Keine neuen externen Modelle oder Lizenzen.

## Sicherer Austausch

1. Original, Texturen, Rig, Importparameter und zugehörige Generatoren sichern. Bei unversionierten Dateien reicht ein Git-Verweis nicht. Wiederherstellbare Kopie außerhalb des Importbaums behalten.
2. In einem separaten Ausgabeordner arbeiten. Vor Blender-Skripten Ein- und Ausgabepfade sowie Szenenlöschung prüfen. Nur in einer isolierten Hintergrundinstanz ausführen. Kostenpflichtige Dienste vorher abstimmen.
3. In Godot Maßstab, Pivot, Material, Clipübergänge, Trefferzonen und Schatten vergleichen. Bei Waffen Ego- und Fremdansicht prüfen. Für Menschen und Gegner auch mehrere gleichzeitig sichtbare Instanzen messen.
4. Quelldatei, zugehörige `.import`-Einstellungen und benötigte gebackene Ressourcen gemeinsam prüfen. `.godot/` ist lokaler Cache. Beim Export auf fehlende Laufzeitdateien und versehentlich enthaltene Rohdaten achten.

## ElevenLabs für die Audioproduktion

Unter Windows verwendet das offizielle CLI die Windows-Anmeldeinformationsverwaltung. Mit `npx.cmd -y @elevenlabs/cli@1.20.0 auth status` den Status prüfen. Bei Bedarf mit `auth login` im Browser anmelden. Für einen reinen Lesetest zeigt `npx.cmd -y @elevenlabs/cli@1.20.0 voices search --query "length(voices)" --format json` die Anzahl der Stimmen auf der ersten Ergebnisseite. Mit `auth logout` die lokale Anmeldung entfernen.

Für die Farmvarianten wurden 46 englische Takes mit Eleven v4 aufgenommen. ColemanNEW und Nadja2 nutzen die bestehenden Filter in `tools/make_voices.js`. Viper, Scorpion und Raven haben neun kurze Reaktionen und sechs zweiteilige Gespräche. Texte und Reihenfolge stehen in `scripts/radio.gd`, die Beschränkung der Gespräche auf die Farm in `scripts/squad_banter.gd`. Die vorhandenen Abstände zwischen Gesprächen bleiben gleich.

Für den Ostflügel kommen 49 weitere englische Aufnahmen mit Eleven v4 hinzu (zusammen 95). ColemanNEW und Nadja2 teilen sich 13 zusätzliche Varianten vorhandener Sprüche und zwölf Zeilen für die neuen Aufträge. Die drei Truppmitglieder sprechen je acht Zeilen für zwölf weitere Dialoge auf der Farm. `EAST_LINES` wird nach den bisherigen Takes angehängt, damit die Nummern der Audiodateien stabil bleiben.

Kostenpflichtige Generierungen nur nach Zustimmung. Rohaufnahmen außerhalb des Spiels ablegen und per `tools/make_voices.js` oder `tools/make_sounds.js` aufbereiten. Keine Zugangsdaten ins Projekt übernehmen.
