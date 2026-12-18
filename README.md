# Envoy of Above

## Die leere Zeile

### Spielbarer Ablauf

Wähle den Boten. Nach dem ersten Kapiteldialog öffnet sich die Reise zum Regenmarkt. Später erreichst du die Aufträge über **符** oder **門** am Eingang des prozeduralen Dungeons. Eine laufende Reise wird beim erneuten Start fortgesetzt.

1. Lies den Auftrag und öffne das Tor. Die 16 Schauplätze in sechs Reichen verwenden dieselbe SpriteKit-Szene wie der bestehende Dungeon. Joystick, Angriffe, Kollision, Kamera, Lebenspunkte, Inventar und Paktkarten bleiben verfügbar.
2. Besuche **祭** am Einstieg. Dort kannst du meditieren, Gaben einsetzen, einen Vertrag schließen oder einen Schutz vorbereiten. Zwischen Aufträgen ist der Schrein auch über das Reisemenü zugänglich. Ein Wechsel des Eids oder eine abweichende Lösung hat Folgen für Vertrauen und Karma.
3. Folge dem Richtungspfeil zu **跡**. Die optionale Spur bei **隱** im Nordwesten erfordert den passenden Kultivierungsrang und Yin oder ein Artefakt. Eine entdeckte Spur fängt einen Gegenschlag ab. Du kannst sie Yarma oder dem Gericht anvertrauen.
4. Greife den Wächter an oder versuche bei geeigneter Polarität eine friedliche Annäherung. Die Leiste über den Angriffen wirkt fünf Siegel und bei bestehendem Vertrag **神**. Die Kosten stehen unter dem Zeichen. Die Kampfuhr steuert Abklingzeiten und Manifestationen. Das Öffnen von **符** pausiert die Szene.
5. Mit freier Sicht und in Reichweite öffnet **Schicksal wählen** die zulässigen Ausgänge. Besiegen erfordert null Restleben. Versiegeln verlangt einen geschwächten Wächter ohne Panzer, ein zuvor eingesetztes Siegel und genügend Geist. Ein Glutbrief bricht den Schutz. Weitere Lösungen hängen von Seelenkraft und Polarität ab.
6. Nach der Entscheidung führt das Tor in die Aschenhalle. Nach Fähre, Ofen und Gezeiten führt der Weg zunächst über einen Kapitel-Dungeon. Erledige den Kapitelboss und verlasse die Arena, damit der nächste Auftrag verfügbar wird. Das Siegelinventar enthält Fundstücke und gebundene Wesen. Das Ende berücksichtigt die gewählten Lösungen und das Verhältnis zu Yarma und Yanluo Wang.
7. Bei Tod führt der Weg über die Aschenhalle und eine Begegnung mit den Seelenbegleitern oder Yarma zurück. Abgeschlossene Aufträge und Fundstücke bleiben erhalten. Die aktuelle Wächterbegegnung beginnt erneut.

### Technische Integration

- `Spirit/RealmMap.swift` baut aus `Ressource/realm_maps.json` reguläre LevelDefinition-Karten. Die Dungeon-Validierung prüft zusammenhängende Böden. Für jeden Auftrag sind Einstieg, Schrein, Spur, Geheimnis, Begleitergegner, Wächter und Tor festgelegt.
- `Spirit/SpiritCombat.swift` berechnet bestätigte Treffer, Phasenkombinationen und Gegenangriffe. Die frühere Rundenroutine ist entfernt. CombatManager verwaltet die laufenden Lebenspunkte. Die alte Lebensangabe im Reiseprofil bestimmt noch den prozentualen Rückkehrwert nach einem Tod.
- `bosses.json` definiert drei Angriffe pro Gericht. `CourtAttack` erzeugt die Flächen für Warnung und Trefferprüfung. `CourtAnimation` animiert die Insignien. Die zweite Phase verändert Affinitäten, Angriffsfolge und Schaden. In `spirits.json` stehen Temperament, Sichtweite, Polarität und Tempo.
- Die neun Paktkarten beeinflussen Polarität und Phasenfolge. Die Kapitelbosse haben Affinitäten. Der erste Abschluss eines Kapitels stärkt Yarmas Vertrauen. Kultivierung und Begleiter wirken auch im bisherigen Dungeon. Die Audienz reagiert auf die Reise.
- `PlayerStatus.spirit` bleibt optional. Frühere Reiseprofile ohne Checkpoint werden am Karteneingang geladen. Pausieren, Verlassen und Wechsel in den Hintergrund sichern Position und Lebenspunkte. Wächterwunden und Entscheidungen werden bei Aktionen gespeichert. Die letzte Bewegung vor einem abrupten Prozessabbruch kann verloren gehen.
- Die Musik folgt Schauplatz, Kampfphase, Polarität, Schrein und Manifestation. Die persönliche Titelauswahl wird temporär überlagert. Der WAV-Cache unter `Caches/EnvoyMusic-v1` verwendet SHA-256 der Musikdatei und Titelindex. Rendereränderungen erfordern eine neue Cacheversion.
- Das lokale Modell erhält über SpiritLedgerTool einen schreibgeschützten Snapshot und wählt aus kuratierten Antworten. Bei fehlender Verfügbarkeit oder ungültiger Auswahl greift die statische Antwort. Belohnungen und Zustandsänderungen erfolgen ausschließlich in Swift.

### Einordnung

Die Quellen und die Abgrenzung der Spielfiktion stehen in `SOURCES.md`.

### Offline-Archiv und Spielstände

Über **符 → 典** öffnest du das Archiv. Die sieben Register enthalten 74 Einträge zu Gottheiten, spirituellen Wesen, Reichen, Unterweltgerichten, Talismanen, Artefakten und Legenden. Unbekannte Seiten zeigen „Unentdeckt“. Beim Betreten eines Ortes, bei Sichtkontakt mit einem Wächter, beim Lesen einer Spur, beim Wirken oder Verbessern eines Siegels und durch Entscheidungen füllt sich das Archiv. Die Sprache der Einträge lässt sich zwischen Deutsch und Englisch umstellen. Die Kennzeichnung trennt Überlieferung, religiösen Hintergrund, Literatur und Spielfiktion.

Alle Texte liegen in `codex.json`. Die App enthält keine Webansicht, Quellenbuttons oder Browserziele. Der lokale Bildexport bleibt verfügbar. Die Recherche steht ausschließlich in [SOURCES.md](SOURCES.md). Der Offline-Betrieb benötigt für die kuratierten Antworten kein geladenes Sprachmodell.

`SpiritJourney.discoveries` speichert stabile IDs. Bei älteren Spielständen rekonstruiert die App belegbare Entdeckungen aus abgeschlossenen Orten, Spuren, Tod und Siegeln. Frühere Aktionen ohne gespeicherte Spur lassen sich nicht rekonstruieren. Bei einem Dekodierfehler versucht `PlayerManager` die vorherige gültige Fassung aus `envoy.pact.v1.backup`. Ein bewusster Reset erneuert auch die Sicherung. Sind beide Fassungen unlesbar, startet ein neues Profil.

### Im Echtzeitspiel integriert

- Die Kapitel um Varkos, Elyth und den Dämonenkönig sind über die Auftragsvoraussetzungen mit Yarmas Pakt und der fehlenden Zeile im Totenbuch verbunden. Bereits aktive Reisen bleiben zugänglich.
- Die sechs Kulissen zeigen Laternenketten, den Fluss mit Bogenbrücke, Gefängnisketten, gebrochene Felsnadeln, schwebende Terrassen und Blütenrosetten. Jede Karte hat eine Truhe, eine beruhigbare Gefahrenstelle und eine optionale Abkürzung **道**. Die passende letzte Phase, die Manifestation oder der Vertrag mit der zuständigen Gottheit öffnet sie. Der Hauptweg bleibt frei.
- `boss_bodies.json` beschreibt 19 Figuren mit eigenen Proportionen, Roben, Insignien, Waffen und Klangparametern. Die zehn Gerichtsverkörperungen haben eigene Kopfbedeckungen oder Schulterformen und Waffenbewegungen. Die Warnflächen entsprechen der Treffergeometrie.
- `SpiritMind` entscheidet lokal anhand von Haltung, Sicht, Bedrohung, Energie, Verbündeten und Gefahren. Neutrale Wesen warten auf Provokation. Manche Wächter können in Phase zwei Verstärkung rufen. Die Wegsuche bleibt im Dungeon.
- Ausweichen, Rückstoß, kurze Trefferpausen, Trefferzahlen und haptische Rückmeldungen ergänzen die bestehende Steuerung. Die 37 Musikstücke bleiben erhalten. Die Wiedergabe wechselt mit Überblendung, sobald der nächste Titel bereitsteht. Kurze Signaltöne begleiten Siegel, Schreine, Manifestationen und Warnungen.

### Teilweise umgesetzt

- Die 16 Karten folgen einer festen Reihenfolge. Die Abkürzungen und Gefahren verwenden gemeinsame Regeln. Die Richter sind fiktionale Verkörperungen ihrer Gesetze. Körperbau und Waffen variieren, mehrere Bewegungen einschließlich Treffer, Abwehr und Auflösung verwenden gemeinsame Animationsabläufe. Manifestationen haben individuelle Werte und Effekte, aber keine durchgehend eigenen Figurenanimationen.
- Sechs Ausgänge gelten für Auftragswächter. Gewöhnliche Gegner behalten ihren Besiegungsablauf. Einige KI-Schwellen und Gerichtsreaktionen stehen in Swift. Beim Laden beginnen Effektzeiten, Gegnerpositionen und angekündigte Angriffe neu.
- Die übrige Oberfläche und die Kapitel sind noch nicht vollständig zweisprachig. Die Einzelquellenprüfung weiterer Figuren bleibt offen.

### Automatisierte Prüfung

Der Xcode-Build und 29 Tests mit `swift test` waren erfolgreich. Die Tests umfassen die zehn Zielpositionen pro Karte, Angriffsmuster, Verträge, sechs Ausgänge, Wiedergeburt, frühere Reiseprofile, Archivmigration, fehlende Ressourcen, ungültige Koordinaten, Webverweise, KI, Dungeon-Erzeugung und Musik.

Die Dateien in `Validation/` sind Xcode-Code-Snippets im Kontext von `GameScene.swift`. Sie verwenden eigene temporäre UserDefaults und gehören weder zum App-Bundle noch zum Swift-Package-Testlauf.

| Prüfung | Ergebnis |
|---|---|
| RealtimeWalk, Dungeon-Seed 729, Feuer alle 12 Schritte bei Zielnähe | 16 Karten und 3 Kapitel abgeschlossen, 12 452 Updates, 2 Versiegelungen |
| RealtimeWalk, Seed 1812 und Intervall 21 | 19 Ziele, 13 651 Updates, 4 Versiegelungen |
| Recovery | Beschädigte Hauptfassung durch Sicherung ersetzt, Entdeckungen erhalten, Reset ohne Rückkehr alter Daten |

Der Lauf steuert die Figur über `setMovement` mit 30 Simulationsschritten pro Sekunde und folgt der Wegsuche ohne Positionszuweisung. Er besucht Schrein, Spur, Wächter und Tor und erzeugt nach jeder Weltkarte einen neuen PlayerManager. Das Skript übernimmt Menüauswahl, Schreinaktion und Kapitelbestätigung. Es prüft weder die vollständige Touch-Bedienung noch einen Prozessneustart. Für die zweite Variante in `RealtimeWalk.swift` die Seed-Konstante 729 durch 1812 und `ticks % 12` durch `ticks % 21` ersetzen.

Der separate Regeltest `guardianCosts` zählt Treffer über 16 Wächter. Nahkampf (729) benötigte 157 Treffer, bevorzugter Siegeleinsatz (1812) 157 mit acht bezahlten Siegeln und gemischter Einsatz (4103) 159 mit fünf. Hier fehlen Zeitregeneration, Ausweichbewegungen und gegnerische Treffer. Die geringe Zahl bezahlter Siegel begrenzt den Vergleich. Daraus folgt noch keine Aussage über die beste Ausrüstung oder die Schwierigkeit im Echtzeitspiel.

### Messungen und Sichtprüfung

Ein Xcode-Simulatorlauf von `SceneMetrics.swift` mit 390 × 844 Punkten und 120 Updates pro Karte ergab folgende Werte. Die Zeitmessung um `update` schließt Rendering, GPU und die Darstellung durch SwiftUI aus.

| Messgröße | Ergebnis |
|---|---|
| Initialisierung von Daten, Szene, SKView und Manager | 222,75 ms |
| Szenenknoten einschließlich Wurzel nach dem Laden | 126–168 |
| Laden einer Karte im Mittel | 12,53 ms |
| 1 920 Update-Aufrufe, Median / 95. Perzentil | 0,022 / 0,106 ms |
| 100 Profiländerungen einschließlich Übergabe an UserDefaults, mittlere Dauer | 0,395 ms |
| Synthese von Titelindex 15 ohne Cache | 217,33 ms für 470 444 Byte |

Im iPhone-18-Pro-Simulator mit iOS 27.2 wurde ein bestehender Spielstand bis zum Archiv geöffnet. Sieben Kategorien, 24 von 74 Entdeckungen, gesperrte Seiten und Rotation wurden geprüft. Aufgefallen sind Sprachmischung und Überlagerungen. Nachfolgende Anpassungen an Sprachauswahl, HUD-Zugänglichkeit und Charakterauswahl benötigen eine erneute Sichtprüfung. Die SwiftUI-Vorschauen des Regenmarkts deckten Hoch- und Querformat ab. Es gab keinen vollständigen XCUIAutomation-Durchlauf und keinen Test auf physischer Hardware.

### Offene Abnahme auf iPhone und iPad

- [ ] Mit leerem Testprofil im Flugmodus starten. Prolog, Yarma, Tutorial, ersten Auftrag und Portal per Touch durchlaufen. Alle sieben Archive einschließlich Sprachwechsel ohne Browser und mit deaktiviertem Sprachmodell prüfen.
- [ ] Auf kleinem iPhone und iPad in beiden Ausrichtungen gleichzeitig laufen, angreifen, ausweichen und Siegel kombinieren. Safe Areas, VoiceOver, große Schrift und reduzierte Bewegung kontrollieren.
- [ ] Mit mehreren Ausrüstungen und Verträgen alle 16 Karten und drei Kapitel spielen. Truhen, Nebenwege, beide Bossphasen, alle Konfliktlösungen, Tod, Rückkehr und verschiedene Enden protokollieren.
- [ ] Vor und nach einem Tor pausieren, App in den Hintergrund schicken, vollständig beenden und neu starten. Position, Leben, Vertrag, Codex, Beute und einmalige Belohnungen vergleichen.
- [ ] Telefonunterbrechung und Wechsel der Audioausgabe testen. Musikwechsel bei leerem und warmem Cache anhören. Auf kompatibler Hardware lokale Tool-Aufrufe und statischen Rückfall vergleichen.
- [ ] Mindestens 30 Minuten mit Instruments messen. Frametimes, Draw Calls, Texturspeicher, Partikel, KI, Wegsuche, Kollisionen, Speicherwachstum, Modellbedarf, Hauptthread und Temperatur bei wiederholtem Szenenwechsel protokollieren.
