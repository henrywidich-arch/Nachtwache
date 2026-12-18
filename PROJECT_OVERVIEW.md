# Nachtwache · Einstieg für neue Chats

Stand der Übernahme am 17.12.2026 · lokaler Spielstand im Quellcode v1.02 · Godot 4.7.2. Für den aktuellen Versionsvergleich siehe [Verlauf](CHANGELOG.md). Zuerst [Projektregeln](AGENTS.md) lesen, dann nur die passende Zeile unten verfolgen.

## Was wird gespielt?

Ein düsterer Ego-Survival-Shooter für eine Person oder zwei im Koop. Der Trupp verteidigt sich gegen Infizierte und bewaffnete C.R.U.-Einheiten. Hörbare Gefahren, unklare Sicht und kurze Erscheinungen ergänzen den Kampf. Spielbare Looks, Fähigkeiten, Klassen, Waffenaufsätze, Skins und Funde verändern die Ausrüstung. Vorräte einer Nacht und dauerhaft ausgegebene Dienstmarken getrennt betrachten.

| Bereich | Aktueller Ablauf | Einstieg unter `scripts/` |
|---|---|---|
| Hof 19 | Zehn reguläre Wellen, Pausen für Einkauf und Ausbau, Geschichte mit Labor und Evakuierung, auch Endlosspiel. Haus, Keller, Obergeschoss und Scheune bestimmen Laufwege und Verteidigung. | `game.gd`, `cabin.gd`, `mission.gd`, `story.gd` |
| The Hive | Villa, Spiegelzugang, Bahnhof und Zug, Forschungsanlage, Rätsel und Boss. Ziele und Haltephasen steuern die Mission. Der variable Abschnitt kombiniert zwei bis sechs Areale. | `hive.gd`, `hive_layout.gd`, `areale/`, `puzzles/`, `boss_fight.gd` |
| Appenweier | Mission 3 spielt Wellen auf der ebenen Sander Straße. Der Testraum bietet zusätzlich das große Gelände mit übertragenen Gebäuden. | [Kartenakte](APPENWEIER.md) |
| Testraum | Solo zum Prüfen von Gegnern, Ausrüstung, Karten und Animationen. F1 öffnet das Menü, F3 den Planer, F4 speichert die Draufsicht, F6 schaltet Flug um. | `sandbox.gd`, `plan_board.gd` |
| Separater Weltentwurf | `--world` lädt eine eigene 3 × 3 km große Landschaft. Diese Szene ist unabhängig vom DGM von Appenweier. | `scenes/world.tscn`, `scripts/world/open_world.gd` |

Standardbefehle laut Eingabebelegung in `game.gd` sind **5 folgen**, **6 oder X halten**, **7 frei bewegen**. Die ältere Passage „Dein Team“ im [Spielhandbuch](README.md) nennt noch 4/5/6. Bei abweichenden Angaben die Belegung im Profil und im Spiel prüfen.

Unter **F1 → Charaktere** kannst du im Testraum alle spielbaren Charaktere mit ihren Fähigkeiten und den passenden Armen ausprobieren. Die dort angezeigte Taste löst die Fähigkeit nach Schließen des Menüs aus. Die Auswahl gilt für den laufenden Testraumbesuch, auch ohne Freischaltung im Profil.

## Empfohlene Chat-Aufteilung

| Chat | Zuerst lesen | Typische Abnahme |
|---|---|---|
| Hof 19 und Gegner | [Architektur](ARCHITECTURE.md), Abschnitt Hof | Welle, Gebäudeschaden, Neustart und Gast |
| Hive und Story | [Architektur](ARCHITECTURE.md), Abschnitt Hive | Gleicher Seed, Übergänge, klassische Route, Boss |
| Appenweier | [Kartenakte](APPENWEIER.md) | Beide Varianten, Geländeübergänge und Planer |
| Waffen, Charaktere und Fortschritt | [Balance](BALANCING.md) | Basiswerte, Aufwertungen, gespeichertes Profil |
| Modelle, Animation und Audio | [Assets](ASSETS.md) | Quelle, Sicherung, Perspektiven, Laufzeitkosten |
| Koop, Performance und Veröffentlichung | [Technik](ARCHITECTURE.md) und [Prüfungen](TESTING.md) | Host/Gast, Exportinhalt, Versionsgleichheit |

Pro Chat ein konkretes Ziel, betroffene Dateien und einen reproduzierbaren Test nennen. Bei parallelen Chats Änderungen an `game.gd`, `net.gd` und den Patchnotes nacheinander zusammenführen. Zum Abschluss Ergebnis, offene Prüfung und nächste Aufgabe in der passenden Fachdatei bzw. [Roadmap](ROADMAP.md) festhalten. Ein neuer Chat braucht dafür keinen vollständigen alten Verlauf.
