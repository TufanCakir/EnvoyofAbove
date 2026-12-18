# EnvoyofAbove

## Die leere Zeile

### Vollständig spielbarer Ablauf

Wähle den Boten. Nach dem ersten Kapiteldialog öffnet sich die Reise zum Regenmarkt. Später erreichst du die Aufträge über **符** oder **門** am Eingang des prozeduralen Dungeons. Eine laufende Reise wird beim erneuten Start fortgesetzt.

1. Lies den Auftrag und öffne das Tor. Die 16 Schauplätze in sechs Reichen verwenden dieselbe SpriteKit-Szene wie der bestehende Dungeon. Joystick, Angriffe, Kollision, Kamera, Lebenspunkte, Inventar und Paktkarten bleiben verfügbar.
2. Besuche **祭** am Einstieg. Dort kannst du meditieren, Gaben einsetzen, einen Vertrag schließen oder einen Schutz vorbereiten. Zwischen Aufträgen ist der Schrein auch über das Reisemenü zugänglich. Ein Wechsel des Eids oder eine abweichende Lösung hat Folgen für Vertrauen und Karma.
3. Folge dem Richtungspfeil zu **跡**. Die optionale Spur bei **隱** im Nordwesten erfordert den passenden Kultivierungsrang und Yin oder ein Artefakt. Eine entdeckte Spur fängt einen Gegenschlag ab. Du kannst sie Yarma oder dem Gericht anvertrauen.
4. Greife den Wächter an oder versuche bei geeigneter Polarität eine friedliche Annäherung. Die Leiste über den Angriffen wirkt fünf Siegel und bei bestehendem Vertrag **神**. Die Kosten stehen unter dem Zeichen. Die Kampfuhr steuert Abklingzeiten und Manifestationen. Das Öffnen von **符** pausiert die Szene.
5. Mit freier Sicht und in Reichweite öffnet **Schicksal wählen** die zulässigen Ausgänge. Besiegen erfordert null Restleben. Versiegeln verlangt einen geschwächten Wächter ohne Panzer, ein zuvor eingesetztes Siegel und genügend Geist. Ein Glutbrief bricht den Schutz. Weitere Lösungen hängen von Seelenkraft und Polarität ab.
6. Nach der Entscheidung führt das Tor in die Aschenhalle. Der nächste Auftrag öffnet sich dort. Das Rückkehrtor der Halle führt zur bisherigen Kapitelkampagne. Das Siegelinventar enthält Fundstücke und gebundene Wesen. Das Ende berücksichtigt die gewählten Lösungen und das Verhältnis zu Yarma und Yanluo Wang.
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

### Teilweise umgesetzt

- Die Reise verbindet sechs Reiche über 16 frei begehbare Einzelkarten und die gemeinsame Aschenhalle. Aufgaben folgen einer vorgegebenen Reihenfolge. Alte Kapitel und Reise bleiben als zwei Handlungsstränge erkennbar. Beim Wechsel wird die prozedurale Arena neu aufgebaut.
- Die zehn Gerichte haben eigene Grundrisse, Regeln, Angriffskombinationen, Farben und animierte Insignien. Sie teilen sich ein Grundmodell. Die Gegner reagieren auf Spielzustand und Sichtkontakt, verwenden aber weiterhin die vorhandene Wegsuche. Die sechs Schicksalsentscheidungen gelten für Auftragswächter. Gewöhnliche Gegner behalten ihren bisherigen Besiegungsablauf.
- Die Manifestationen unterscheiden sich durch Farbe, Dauer, Kosten, Tempo, Reichweite, Winkel, Stärke und Phase. Vollständig eigenständige Figurenanimationen fehlen. Laufende Effektzeiten, Gegnerpositionen und bereits angekündigte Angriffe werden beim Neuladen zurückgesetzt.
- Karten, Angriffe und zahlreiche Werte liegen in JSON. Einzelne Reaktionen der Gerichte, KI-Verzweigungen und Schwellenwerte stehen noch in Swift. Die Versionierung der ursprünglichen JSON-Formate wurde beibehalten.

### Prüfung und ausstehende Arbeiten

Der Xcode-Build und 25 Swift-Testing-Tests mit `swift test` bestehen. Die Tests umfassen die Erreichbarkeit aller sechs Interaktions- und Gegnerpositionen je Karte, alle zehn Angriffsmuster, Verträge, sechs Ausgänge, Wiedergeburt, ältere Reiseprofile, Ressourcen, Dungeon-Erzeugung und Musik.

Zusätzliche Xcode-Snippets luden die 16 Karten in einer SKView. Für die Kampfprüfung wurde die Figur direkt zum jeweiligen Wächter gesetzt. Besiegen und Versiegeln öffneten jeweils das Tor. Ein Interaktionstest löste auf jeder Karte die Kontakte an Schrein, Weg, Geheimnis, Wächter und Tor in dieser Reihenfolge aus. Ein weiterer Durchlauf prüfte das Wiederherstellen von Position und 37 Lebenspunkten vor der Versiegelung. Hoch- und Querformat des Regenmarkts wurden als SwiftUI-Previews geprüft.

Offen bleiben komplette Durchläufe per Touch auf Geräten, Langzeitbalance, Instrumentierung von Speicher und Bildrate, VoiceOver und große Textgrößen, Live-Tool-Calling auf kompatibler Hardware, vollständige Übersetzungen und eine breitere Quellenprüfung. Es gibt keine allgemeine Reparatur für beschädigte oder unbekannte spätere Spielstände.
