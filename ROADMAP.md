# Priorisierte Roadmap

Vorschläge aus der Übernahme vom 17.12.2026. Die Reihenfolge berücksichtigt zuerst Datenverlust und Reproduzierbarkeit, danach Spielqualität. Keine dieser Aufgaben ist bereits als Veröffentlichung zugesagt.

## P0 · Lokalen Stand sichern und reproduzieren

1. **Wiederherstellbaren Stand von v1.02 anlegen.** GitHub-main steht auf v1.00. Zahlreiche neue Skripte und Ressourcen liegen nur lokal vor, z. B. `loft_siege.gd`, `hive_cleaners.gd`, Gelände und Handformen. Vor größeren Eingriffen lokale Sicherung samt unversionierten Abhängigkeiten prüfen. Fertig, wenn eine separate Arbeitskopie ohne den bisherigen Importcache startet und das Gelände lädt. Keine pauschale Aufnahme von Rohpaketen, Caches oder Sicherungen.
2. **Export und Herkunft prüfen.** Die bisherigen Autoshotgun-Dateien sind als gelöscht markiert, vier nummerierte Varianten sind neu. Soundreferenzen und tatsächlichen Paketinhalt prüfen. Beide Geländedateien sind in den Exportfiltern genannt. Auf sauberer Kopie Menü, Patchnotes, Schüsse und Kartenwechsel im Export prüfen. Vor Weitergabe die offenen [Quellennachweise](ASSETS.md) schließen.

## P1 · Spielbarkeit absichern

3. **Koop-Regression für v1.02.** Hof mit Brettern, Wanddurchbruch, Mutanten und Wiederbelebung, Hive mit identischem Seed und Zugübergang, danach Mission 3. Erst [automatisierte Prüfungen](TESTING.md), anschließend zwei echte Rechner. Abnahme bei übereinstimmenden Türen, Zerstörungen, Gegnerzahlen und Missionszielen auch nach Neustart.
4. **Appenweier begehbar ausbauen.** Zuerst Gebäudekanten, Brückenhöhen und KI-Umwege außerhalb der alten Straße prüfen. Dann Haus 13a und Torbau als Referenz für Detailgrad nutzen, Feuerwehr und Märkte ausbauen. Bahnhof, Schule und B3 abschnittsweise ergänzen. Für jeden Abschnitt Wege, Kollision, Ladezeit und bestehende Fassaden mit der [Kartenakte](APPENWEIER.md) abgleichen. Eine Ablösung der alten Mission bleibt eine eigene Entscheidung.
5. **Last und Schwierigkeit messen.** Je einen reproduzierbaren Lauf mit Sturm und später Welle, Hive-Übergang und Geländesprung aufnehmen. Gerät, Auflösung, Seed, Gegnerzahl, Ladezeit, Speicher und 95. Perzentil der Framezeit erfassen. Anschließend Waffen, Wiederbelebungen und Munitionsverbrauch solo, mit Bots und zu zweit vergleichen. Erst danach konkrete Zielwerte festlegen.

## P2 · Wartung und Feinschliff

6. **Spielhandbuch abgleichen.** Veraltete Truppbefehle und historische Waffenangaben in der README prüfen. Standardbelegung mit HUD und einem frischen Profil vergleichen. Für Balance auf die [Wertetabellen](BALANCING.md) verweisen.
7. **Große Skripte schrittweise entlasten.** Bei der nächsten passenden Änderung einen abgegrenzten Ablauf aus `game.gd`, `cabin.gd` oder `hive_map.gd` mit bestehendem Test absichern. Erst dann auslagern. Start, Kartenwechsel und Rückkehr dürfen keine alten Nodes oder Signale behalten.
8. **Atmosphäre im Spiel bewerten.** Hörtest zu Regen, Funk, Schritten und Tunnelübergängen, Sichtprüfung von Handposen und Trefferreaktionen. Prüfen, ob lokale Erscheinungen von echten Gefahren unterscheidbar bleiben. Automatische Tests decken diese Wahrnehmung nur teilweise ab.
