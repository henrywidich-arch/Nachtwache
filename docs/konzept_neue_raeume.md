# Konzept: drei neue Räume und wechselnde Wege (Mission 2)

Nach Henrys drei Bildern in `D:\Games\AI Games\Nachtwache` (Lobby, Transit-Hub, Untergrund-Labor).
Name und Logo im Spiel: **UMBRA BIOSYSTEMS** (die Firma der Anlage, wie im Endboss-Raum), Logo:
eine Sonnenfinsternis – silberner Ring, davor eine dunkle Scheibe, rote Korona-Sichel, in einem Sechseck.
Kein Text "versperrt" o. ä. irgendwo in der Welt.

## 1. Die Forschungskaskade (der große Zufallsraum) – `scripts/areale/kaskade.gd`

Ein Areal des Zufallsteils (POOL, Klasse "gross"), 92 × 88 m, 24 m hoch. Ein Schacht, in den fünf
Terrassen-Ebenen wie Stufen hinabführen, jede einen Ring um die tiefere:

| Ebene | Höhe | Ring (Breite) | Thema |
|---|---|---|---|
| E1 Leitstand | 16,8 | außen, 7–10 m | Glas-Leitstand im Norden mit Weltkarte und Pulten, Aussichtsgalerie, Fake-Fenster mit Berglandschaft, Banner, Kisten am Eingang |
| E2 Gewächshäuser | 12,6 | 8–9 m | Glas-Gewächshäuser im Westen und Osten (begehbar, Pflanztische, Grow-Licht), Pflanzkübel |
| E3 Experimente | 8,4 | 8 m | Probentanks mit grün leuchtenden Präparaten (Osten), Glas-Labore (Westen), Kistenplattform mit Logo (Norden) |
| E4 Aqua | 4,2 | 6–7 m | Aquarien in der Stützwand unter E3 (Wasser, Pflanzen, Steine, Blasen, Licht – Fische später) |
| Grund Reaktor | 0 | 30 × 27 m | roter Reaktorkern in der Mitte, Käfig, Dampf, Kühlleitungen, Stege |

**Wege.** Zwischen zwei Ebenen immer zwei Treppen an gegenüberliegenden Seiten, jede an der Stützwand
entlang mit Podest oben, so dass jede Ebene ein geschlossener Rundweg bleibt. Die Treppen liegen von
Ebene zu Ebene versetzt: man geht ein Stück um den Schacht, dann hinunter – eine Spirale nach unten,
aber immer mit zwei Möglichkeiten. Geländer an allen Kanten (nichts fällt ungewollt), Lücken nur an den
Treppenköpfen. Zwei Stege auf E4 führen hinüber zur Plattform um den Kern (Kernring auf 4,2), von dort
eine Treppe auf den Grund.

**Eingänge/Ausgänge.** Hinein oben (E1, 16,8 – Süd/West/Ost) oder unten (Versorgungstunnel); hinaus
unten durch Versorgungstunnel unter den Terrassen (Nord/Ost, 0) oder auf E3 (8,4). Wer oben kommt, muss
ganz hinab zum Kern; wer unten kommt, steigt auf.

**Aufgaben.** Kühlkreisläufe am Kern einschalten (restore, drei Pulte auf verschiedenen Ebenen),
Leitstand-Übersteuerung (hack, Leitstand oben, die Horde kommt die Terrassen hinauf), Kern halten (hold
am Kernring).

**Gegner.** Kommen aus Schächten und Luken auf allen Ebenen; Wächter verteilt auf allen fünf Ebenen.
Wegfindung: jede Ebene ist ein eigenes Raster, Treppen sind Verbindungen; geprüft mit einem
Lauf-Bot, der von jedem Eingang zu jedem Ausgang wirklich läuft.

## 2. Die neue Lobby – `scripts/areale/empfang.gd` ("EMPFANGSHALLE")

Glänzender Marmorboden mit Sechseck-Intarsie, Empfangstresen mit Lichtband ("EMPFANG"), Wand mit
UMBRA-Logo und "FORSCHUNG · ENTWICKLUNG · BIOSICHERHEIT", Ring-Deckenleuchte, Warteecke mit Sofas,
Tischlampen und Pflanzen, große Fake-Fensterfront mit Alpensee-Landschaft (Bild, beleuchtet, mit
Sprossen und tiefem Rahmen), Hinweistafel mit Pfeilen, DNA-Poster, Biogefahr-Schild, Drehkreuze vor
der Dekontaminationsschleuse. Sehr detaillierte Einzelteile: Dome-Kameras mit Wandarm, Monitore mit Fuß
und Rahmen, Ordnerreihen, Bilderrahmen, Telefon, Tastatur.

## 3. Der zweite Bahnhof – `scripts/areale/transithub.gd` ("TRANSIT-HUB")

Der Zug kommt an einem eigenen Bahnsteig an (wie Bahnsteig C, aber im Stil des Bildes): Rezeption
"TRANSIT CHECK-IN", große Aquarienwände über zwei Stockwerke und zwei runde Säulenaquarien (Wasser,
Pflanzen, Licht, Blasen; Fische später), Naturbildschirm mit Dschungelfluss oben rechts, Gleis mit
roten Bodenlichtern, Drehkreuze, Tafeln "BAHNSTEIG A/B · LABORE · DEKONTAMINATION".

## 4. Wechselnde Wege (Missionsstruktur)

Pro Nacht gewürfelt (eigene Würfel, alte Nächte bleiben gleich):
- **Ankunft:** Zug kommt wie bisher im Terminal an, entgleist im Tunnel (wie bisher), **oder kommt im
  Transit-Hub an** (neu).
- **Hauptlobby auslassen:** Nach Absturz oder Transit-Hub endet der erste Abschnitt in manchen Nächten
  **nicht** im Terminal, sondern in der neuen Empfangshalle und von dort per Aufzug direkt in die
  Verwaltung – das Terminal (Hauptlobby) wird dann übersprungen.
- Die Forschungskaskade ist ein normales Zufallsareal.

## 5. Testraum (F1 → WELT)

Neue Knöpfe: Forschungskaskade, Empfangshalle, Transit-Hub (bei den Arealen), dazu unter "Wege":
"Absturz → Empfangshalle", "Transit-Hub → Verwaltung".
