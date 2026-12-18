# Balance · Basiswerte v1.02

Direkt aus [player.gd](scripts/player.gd) und [infected.gd](scripts/infected.gd) übernommen. Bei Wertänderungen die betroffenen Zeilen mitpflegen. Für Vergleiche immer Mission, Runde, Schwierigkeit, Team, Ausrüstung und Modifikatoren nennen.

## Albert

Direkt spielbar. Dash am Boden über 4 m in 0,26 s, 6 s Abklingzeit ab Aktivierung (Testraum 1 s). Die Bewegungsrichtung wird zu Beginn festgelegt. Wände stoppen den Dash. Währenddessen kann Albert getroffen werden und nicht schießen. Pro Rang gibt es je nach Ausbau 25 cm mehr Reichweite, 6 % kürzere Abklingzeit oder 3,5 % mehr Nachladetempo. Vipers Stealth Suit ist rein kosmetisch.

## Waffen

`WEAPONS` enthält 29 Einträge. Mag/Res steht für Magazin und maximale Reserve. Laden und Intervall sind Rohwerte in Sekunden. * markiert Einzelladung oder Trommel, deren vollständige Ladezeit vom Ablauf abhängt. Schaden gilt pro Projektil, bei Schrot steht die Anzahl davor. Kopf ist der Waffenmultiplikator. M32 verursacht Explosionsschaden außerhalb des direkten Trefferwerts. Flammen, Durchschlag, Rüstung, Streuung, Aufsätze und Klassen beeinflussen die tatsächliche Wirkung.

ID | Waffe | Slot | Preis | Mag/Res | Laden | Intervall | Schaden | Kopf
---|---|---:|---:|---:|---:|---:|---:|---:
rifle | M4A4 | 1 | 0 | 30/180 | 1,75 | 0,115 | 30 | 2,7
ak | AK-47 | 1 | 300 | 30/180 | 2,5 | 0,1 | 36 | 2,6
g36 | G36 | 1 | 450 | 30/240 | 2,2 | 0,08 | 33 | 2,7
wirbel | WIRBEL W-45 | 1 | 600 | 45/270 | 3 | 0,095 | 37 | 2,4
falke | FALKE SK-17 | 1 | 650 | 20/160 | 2,6 | 0,1 | 45 | 2,5
kobalt | KOBALT K-9 | 1 | 560 | 32/224 | 2,05 | 0,078 | 29 | 2,8
p90 | P90 | 1 | 100 | 50/250 | 2,15 | 0,075 | 27 | 3
ump | UMP45 | 1 | 220 | 25/200 | 2,3 | 0,1 | 36 | 2,8
mp7 | MP7 | 1 | 280 | 30/240 | 2 | 0,063 | 25 | 2,9
badger | HONEY BADGER | 1 | 350 | 30/210 | 1,9 | 0,082 | 32 | 2,6
shotgun | SCHROTFLINTE | 1 | 250 | 8/48 | 0,4\* | 0,7 | 12 × 24 | 1,5
pistol | M9 PISTOLE | 2 | 60 | 15/120 | 1,35 | 0,15 | 26 | 3
usp | USP .45 | 2 | 260 | 12/120 | 1,65 | 0,22 | 55 | 2,7
g18 | G18 AUTOMATIK | 2 | 380 | 18/162 | 1,8 | 0,065 | 24 | 2,5
deagle | DESERT EAGLE | 2 | 500 | 7/56 | 2 | 0,38 | 125 | 2,4
hornet | HORNISSE MP-9 | 2 | 380 | 30/180 | 1,7 | 0,049 | 16 | 2,4
revolver | .44 MAGNUM | 2 | 220 | 6/60 | 2,4 | 0,5 | 110 | 2,4
autoshotgun | AUTO-SCHROTFLINTE | 3 | 500 | 12/72 | 2 | 0,3 | 10 × 16 | 1,5
sniper | SCHARFSCHÜTZENGEWEHR | 3 | 450 | 5/40 | 2,6 | 1,2 | 260 | 2,5
launcher | M32 GRANATWERFER | 3 | 900 | 6/18 | 1\* | 1 | 0 | 1
mg | MASCHINENGEWEHR | 3 | 800 | 100/400 | 4,2 | 0,085 | 31 | 2,2
adler | ADLER MG 125 | 3 | nur Fund | 125/250 | 4,85 | 0,08 | 43 | 2,2
mg2 | M21E | 3 | 950 | 75/300 | 4 | 0,09 | 38 | 2,2
minigun | MINIGUN | 3 | 1500 | 200/600 | 4,5 | 0,045 | 21 | 1,8
m14 | M14 | 1 | 320 | 20/140 | 2,3 | 0,2 | 93 | 2,6
svd | SVD DRAGUNOW | 3 | 650 | 10/60 | 2,7 | 0,38 | 165 | 2,4
flamer | FLAMMENWERFER | 3 | 700 | 150/300 | 3,2 | 0,06 | 9 | 1
nitro | DOPPELBÜCHSE .600 | 3 | 650 | 2/36 | 2 | 0,25 | 475 | 1,8
fifty | M107 KALIBER .50 | 3 | 900 | 5/30 | 3,4 | 0,7 | 520 | 2

### Einsatzbereiche und Schadensvergleich

[Waffenprofile](scripts/weapon_balance.gd) regeln Schaden und Ausbau. Der erste Meterwert bezeichnet die Grenze für vollen Schaden pro Treffer. Danach fällt er bis zum angegebenen Mindestanteil. Die letzte Ausbaustufe zeigt den maximalen Körperschaden je Schuss im Nahbereich. Bei Schrot zählen alle Kugeln einer Ladung zusammen.

Die letzten drei Spalten zeigen den mittleren Schaden **pro abgegebenem Schuss ohne Ausbau**. Der [Arsenaltest](tools/arsenal_check.gd) simuliert je 2.000 gezielte Schüsse im Stand auf eine Fläche von 50 × 120 cm. Fehlschüsse zählen null. Das Modell berücksichtigt Streuung und Entfernung, keine Kopfzonen, Panzerung, Rückstoßfolgen, Aufsätze oder Klassenboni.

Waffe | Voll bis (m) | Minimum | Je Stufe | Stufe 3 | 5 m | 20 m | 40 m
---|---:|---:|---:|---:|---:|---:|---:
M4A4 | 28 | 78 % | +9 | 57 | 30,0 | 30,0 | 27,9
AK-47 | 30 | 80 % | +10 | 66 | 36,0 | 36,0 | 34,6
G36 | 32 | 76 % | +10 | 63 | 33,0 | 33,0 | 32,0
WIRBEL W-45 | 24 | 70 % | +9 | 64 | 37,0 | 37,0 | 31,4
FALKE SK-17 | 38 | 85 % | +13 | 84 | 45,0 | 45,0 | 44,9
KOBALT K-9 | 30 | 76 % | +12 | 65 | 29,0 | 29,0 | 27,4
P90 | 10 | 40 % | +5 | 42 | 27,0 | 14,7 | 1,8
UMP45 | 15 | 52 % | +8 | 60 | 36,0 | 33,5 | 8,2
MP7 | 12 | 44 % | +7 | 46 | 25,0 | 19,4 | 2,8
HONEY BADGER | 19 | 61 % | +8 | 56 | 32,0 | 31,9 | 21,1
SCHROTFLINTE | 8 | 33 % | +36 | 396 | 271,8 | 17,1 | 0,6
M9 PISTOLE | 14 | 50 % | +7 | 47 | 26,0 | 24,0 | 13,0
USP .45 | 20 | 65 % | +11 | 88 | 55,0 | 55,0 | 38,4
G18 AUTOMATIK | 8 | 34 % | +4 | 36 | 24,0 | 5,8 | 0,8
DESERT EAGLE | 24 | 70 % | +21 | 188 | 125,0 | 125,0 | 102,3
HORNISSE MP-9 | 9 | 36 % | +4 | 28 | 16,0 | 5,6 | 0,7
.44 MAGNUM | 26 | 74 % | +20 | 170 | 110,0 | 110,0 | 98,4
AUTO-SCHROTFLINTE | 6 | 24 % | +20 | 220 | 159,7 | 9,1 | 1,2
SCHARFSCHÜTZENGEWEHR | 90 | 100 % | +44 | 392 | 260,0 | 260,0 | 260,0
MASCHINENGEWEHR | 26 | 69 % | +8 | 55 | 31,0 | 31,0 | 27,1
ADLER MG 125 | 34 | 77 % | +9 | 70 | 43,0 | 43,0 | 42,3
M21E | 32 | 76 % | +10 | 68 | 38,0 | 38,0 | 36,6
MINIGUN | 19 | 54 % | +4 | 33 | 21,0 | 21,0 | 10,6
M14 | 43 | 85 % | +17 | 144 | 93,0 | 93,0 | 93,0
SVD DRAGUNOW | 65 | 93 % | +32 | 261 | 165,0 | 165,0 | 165,0
DOPPELBÜCHSE .600 | 24 | 70 % | +52 | 631 | 475,0 | 475,0 | 400,3
M107 KALIBER .50 | 90 | 100 % | +80 | 760 | 520,0 | 520,0 | 520,0

- P90 und MP7 eignen sich für schnelle Wechsel auf kurze Distanz. UMP45 hat die größte Reichweite unter den MPs. Ab der jeweiligen Grenze kommt ein zweiter Streukegel hinzu. Die erste Teilstrecke prüft Deckung und Visiere. In Bewegung steigt die Grundstreuung dieser Waffen und der G18 um maximal 16 %, sonst um bis zu 40 %.
- Die Kobalt beginnt unter dem G36 und überholt es mit der dritten Schadenstufe (65 gegenüber 63). Die Falke trifft pro Schuss härter und trägt nur 20 Patronen. Die M14 bleibt ein starkes präzises Einzelgewehr, dessen Treffer am zweiten Ziel noch 75 % vor individuellen Gegnerfaktoren anrichten.
- Die Pumpflinte bündelt 288 Schaden in einer Ladung, die automatische Variante 160. Die mittlere Wirkung fällt früher ab als der Einzelschaden, weil Teile der Ladung vorbeigehen. Der Versuch mit einem Ziel erfasst keine Folgetreffer auf eine Horde.
- M32 und Flammenwerfer sind Flächenwaffen mit +15 % je Stufe. Die M32 hat 224 maximalen Explosionsschaden vor Distanz und Boni (280 × 0,8). Der Flammenwerfer reicht 10 m und trifft für 9 pro Intervall von 0,06 s vor Nachbrennen und Resistenzen. Spezialwaffen der Klassen verwenden Ladung im regulären Spiel.
- Für Wellenvergleiche auf Normal hat ein gewöhnlicher Mauler bei aktivem Hordenfaktor ohne weitere Modifikatoren in Runde 1 rund 171 HP, in Runde 10 rund 284 HP. Die M4A4 braucht damit auf kurze Distanz 6 bzw. 10 Körpertreffer ohne Ausbau und 3 bzw. 5 auf Stufe 3. Botwaffen nutzen eigene Werte in `teammate.gd`.

### Schaden pro Sekunde mit Magazinwechsel

Für diesen Vergleich dauert ein Zyklus Magazininhalt × Schussintervall plus volle Ladezeit. Bei der Pumpflinte zählt jede der acht Patronen einzeln. Die Rechnung setzt maximale Kadenz und ausreichend Munition voraus. Sie ist eine Näherung ohne Anlaufzeit, Eingabeverzögerung, Rückstoß und Rundung auf Physikframes. Bei der Doppelbüchse zählt nur der direkte Treffer. Die 20-m-Spalte nutzt den mittleren Schaden aus dem Versuch oben, alle übrigen Spalten setzen vollständige Treffer im Nahbereich voraus.

Waffe | Ohne Ladepause | Mit Laden | Mit Laden auf 20 m | Mit Laden auf Stufe 3
---|---:|---:|---:|---:
M4A4 | 261 | 173 | 173 | 329
AK-47 | 360 | 196 | 196 | 360
G36 | 412 | 215 | 215 | 411
WIRBEL W-45 | 389 | 229 | 229 | 396
FALKE SK-17 | 450 | 196 | 196 | 365
KOBALT K-9 | 372 | 204 | 204 | 458
P90 | 360 | 229 | 125 | 356
UMP45 | 360 | 188 | 174 | 313
MP7 | 397 | 193 | 150 | 355
HONEY BADGER | 390 | 220 | 219 | 385
SCHROTFLINTE | 411 | 262 | 16 | 360
M9 PISTOLE | 173 | 108 | 100 | 196
USP .45 | 250 | 154 | 154 | 246
G18 AUTOMATIK | 369 | 145 | 35 | 218
DESERT EAGLE | 329 | 188 | 188 | 282
HORNISSE MP-9 | 327 | 151 | 53 | 265
.44 MAGNUM | 220 | 122 | 122 | 189
AUTO-SCHROTFLINTE | 533 | 343 | 20 | 471
SCHARFSCHÜTZENGEWEHR | 217 | 151 | 151 | 228
MASCHINENGEWEHR | 365 | 244 | 244 | 433
ADLER MG 125 | 538 | 362 | 362 | 589
M21E | 422 | 265 | 265 | 474
MINIGUN | 467 | 311 | 311 | 489
M14 | 465 | 295 | 295 | 457
SVD DRAGUNOW | 434 | 254 | 254 | 402
DOPPELBÜCHSE .600 | 1900 | 380 | 380 | 505
M107 KALIBER .50 | 743 | 377 | 377 | 551

## Gegner

`TYPES` enthält auch Menschen, Maschinen und Bosse. HP und Tempo sind Startwerte, +HP der Zuwachs je weiterer Runde. Schaden ist das Feld `damage`, das bei Spezialangriffen oder Schusswaffen allein wenig aussagt. Ertrag entspricht `reward`, getrennt vom Score.

ID | HP | +HP | m/s | Schaden | Ertrag
---|---:|---:|---:|---:|---:
reisser | 1150 | 65 | 2,15 | 32 | 180
boner | 520 | 40 | 1,35 | 37 | 130
aberration | 620 | 45 | 1,6 | 30 | 150
stitchborn | 320 | 26 | 4,5 | 16 | 90
sporehost | 440 | 34 | 1,7 | 18 | 130
amalgam | 800 | 60 | 3,1 | 24 | 190
riplasher | 530 | 42 | 4,1 | 22 | 170
fire_zombie | 110 | 7 | 4,5 | 9 | 40
bear | 1150 | 85 | 5,7 | 30 | 260
bio_beast | 520 | 45 | 6,2 | 18 | 150
bio_brute | 800 | 60 | 3,5 | 26 | 180
shambler | 80 | 6 | 0,95 | 9 | 12
harvester | 1200 | 90 | 5,2 | 0 | 450
mauler | 95 | 7 | 2,45 | 9 | 25
charger | 85 | 4 | 3,1 | 50 | 35
burster | 42 | 2,5 | 3,4 | 26 | 20
striker | 120 | 6 | 4,5 | 12 | 45
ripper | 70 | 5 | 6 | 8 | 30
spiker | 170 | 9 | 3,2 | 14 | 45
leech | 45 | 3 | 6,4 | 6 | 30
stalker | 900 | 0 | 6,5 | 30 | 500
prowler | 3000 | 0 | 8,6 | 17 | 800
boss | 11000 | 0 | 2,2 | 34 | 2500
shark | 1100 | 0 | 3,4 | 42 | 400
monkey | 70 | 0 | 5,6 | 8 | 40
monkey_thrower | 60 | 0 | 5 | 6 | 45
ape | 900 | 0 | 3,4 | 30 | 600
cru_assault | 150 | 5 | 3,3 | 0 | 45
cru_shotgunner | 160 | 5 | 3,6 | 0 | 50
cru_heavy | 320 | 5 | 2,3 | 0 | 80
cru_marksman | 120 | 5 | 3,1 | 0 | 60
cru_medic | 140 | 5 | 3,5 | 0 | 60
cru_commander | 240 | 5 | 3,2 | 0 | 90
cru_elite | 260 | 6 | 3,5 | 0 | 110
phantom | 1250 | 34 | 4 | 0 | 350
havoc | 1750 | 46 | 3,6 | 0 | 400
ghost | 1050 | 30 | 3,9 | 0 | 350
cru_shield | 190 | 5 | 1,9 | 0 | 70
cru_bastion | 280 | 8 | 1,55 | 14 | 70
cru_fire | 230 | 6 | 3,3 | 0 | 90
juggernaut | 1100 | 55 | 2 | 0 | 400
healer | 230 | 12 | 2,1 | 8 | 90
crusher | 2400 | 0 | 2,9 | 44 | 400

## Havoc und Riplasher

Havocs feindliche Granaten verursachen im Zentrum 52 statt 70 Schaden in einem Radius von 5 statt 6 m. Die Zündzeit beträgt Flugzeit plus 0,95 statt 0,7 s. Reguläre Soldaten und die Granaten der Spieler behalten ihre Werte. Der getarnte Riplasher schleicht ab 7,2 m mit 68 % seines normalen Tempos und beschleunigt bis zur Sichtbarkeit bei 3,6 m.

## Aufträge auf Farm 19

- Brecheisen und Hammer liegen zu 38 % auf der Werkbank und sonst gemeinsam an einer erreichbaren Stelle im Hof. Pro Bereich bleiben bei Freigabe zu 38 % alle Bretter, zu 40 % an einem Zugang nur zwei bis vier, zu 22 % ist ein Weg offen.
- Wenn ein Platz oben verfügbar ist, benötigt der Abwurf zu 44 % keinen Chip. Zu 18 % kommt ein Bohrer mit, zu 20 % liegt er im Hof und zu 18 % ist ein Spindschlüssel zu suchen. Der Spind braucht 2,4 s, die Kassette 6 s.
- In 60 % der gebohrten Kassetten ist die Adler eine der drei persönlichen Optionen. Das ergibt bei verfügbarem Obergeschoss 22,8 % der Abwürfe. Im Hive beträgt die Chance 25 %, wenn mindestens ein versiegeltes Lager belegt ist. Pro Nacht gibt es höchstens einen solchen Fund. Der interne Wert 1.450 dient der Verrechnung, im normalen Spiel bietet der Shop sie nicht an.

Drei mögliche Kellerzugänge, sieben Laboraufträge und drei Wege zum Abflug ergeben 63 Kombinationen. Die Zivilistenrettung in Runde 4 wird unabhängig davon ausgelost. Die Basiswerte in [mission.gd](scripts/mission.gd) gelten vor Schwierigkeits- und Wertungsfaktoren.

Auftrag | Tokens | Punkte | Bedingung
---|---:|---:|---
Zivilist | 240 | 900 | 210 s Zeit, Abholung dauert 16 s
Ortung und Iris | 75 | 800 | 7 s Ortung, dann zum Offizier
Ersatzterminal | 75 | 400 | 18 s in 4,5 m Reichweite, pausiert beim Weggehen
Festplatten | 200 | 700 | Drei Laufwerke in 170 s
Gasleck | 200 | 400 | Ventil schließen, 5 s entlüften
Notkühlung | 200 | 400 | Zweite Konsole binnen 24 s, erneuter Versuch möglich
Pumpen | 210 | 700 | Drei Pumpen in wechselnder Reihenfolge, bei Fehler zurück zum Anfang
Serum | 220 | 750 | Ab Entnahme 28 s bis zum Analysegerät, danach neue Probe holen
Archiv | 230 | 800 | Rekorder anschließen und 22 s im Umkreis von 4,5 m bleiben, Fortschritt pausiert außerhalb
Sprengung | 200 | 400 | 9 s Zünder, 6 m Sicherheitsabstand
Störsender oder Landefeuer | 75 | 400 | Akku lösen oder 20 s in 4,5 m Reichweite bleiben

## Skalierung und Wirtschaft

Der Amalgam trifft beim seitlichen Hieb nach 0,40 s, beim Faustschlag nach 0,44 s und beim schweren Hieb nach 0,52 s. Die Angriffsphase dauert 1,08 s. Der Basisabstand zwischen zwei Angriffen bleibt 1,90 s. Bei freier Sicht kann er aus 5–13 m Entfernung bis zu 0,92 s beschleunigen (Spitze ×1,72). Die Entscheidung fällt in `scripts/mutant.gd`, die Bewegung bleibt kollisionsgeprüft.

Aus [Profile.DIFFICULTIES](scripts/profile.gd). Alle Spalten sind Faktoren.

Stufe | Horde | Spezial | Tempo | Schaden | HP der Horde (brood) | Preise | Heilung
---|---:|---:|---:|---:|---:|---:|---:
Leicht | 0,8 | 0,75 | 0,95 | 0,7 | 1,4 | 0,85 | 1,25
Normal | 1 | 1 | 1 | 1 | 1,8 | 1 | 1
Schwer | 1,25 | 1,4 | 1,07 | 1,25 | 2,2 | 1,2 | 0,8
Albtraum | 1,5 | 1,8 | 1,14 | 1,5 | 2,6 | 1,4 | 0,65

- Ausgangs-HP sind `(health + health_per_round × (Runde − 1)) × rules.health` mit Standardfaktor 1. Bei aktivem `brood_on` folgt für gewöhnliche Infizierte zusätzlich `brood`. Menschen und `BROOD_APART` sind ausgenommen. `EVENT_HEAVY` und Crusher verwenden relativ zu Normal `brood / 1,8`. Crusher erhalten bis Runde 6 zusätzlich Faktor 0,55, in Runde 7–9 Faktor 0,75.
- `game.gd → ROUNDS` legt die Grundbesetzung fest. `alive_cap()` begrenzt gleichzeitig aktive Gegner. Solo ohne Bots auf Normal sind es zu Beginn 8 und ab Runde 7 regulär 14. Jeder Bot und der aktive Partner erhöhen die erste Grenze um zwei. Über 1,8 senkt die zusätzliche HP-Skalierung das Limit.
- `kit.gd → WHO, ABILITIES, GEAR_VALUES` verbindet Charakterboni, Fähigkeiten und Ausrüstung. Die drei Ränge einer Aufwertung kosten 100/200/350 Dienstmarken. Dauerhafte Käufe in `profile.gd` getrennt von Shoppreisen der Nacht und `TRADE_IN` (0,5) prüfen. Für Klassen und Funde auch `skills.gd`, `rewards.gd` und `gear_finds.gd` lesen.

Bei Balanceversuchen zunächst ohne Boni messen, dann mit identischem Gegner und gleichen Distanzen die Zeit bis zum Ausschalten, verbrauchte Munition, Nachladepausen und eingehenden Schaden vergleichen. Bei Wellen zusätzlich Dauer und Restvorrat vor dem nächsten Einkauf erfassen.
