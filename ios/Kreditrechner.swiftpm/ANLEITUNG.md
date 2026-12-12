# Kreditrechner – native iPad-App

Eigenständige App in Swift/SwiftUI. Sie braucht kein Internet: Rechnen, Diagramme und
Excel-Export laufen komplett auf dem Gerät. Die Eingaben bleiben gespeichert.

## Weg A – direkt auf dem iPad mit „Swift Playgrounds“ (kostenlos)

1. „Swift Playgrounds“ von Apple aus dem App Store laden.
2. Die Datei `Kreditrechner-iPad-App.zip` in der Dateien-App antippen. Sie wird entpackt.
3. Den Ordner `Kreditrechner.swiftpm` antippen. Er öffnet sich in Swift Playgrounds.
4. Oben auf ▶ („App ausführen“) tippen. Die App startet im Vollbild.

Die App läuft dann **innerhalb von Swift Playgrounds**, offline und so oft du willst.
Mit eigenem Symbol auf dem Home-Bildschirm geht es nur mit einem Apple-Entwicklerkonto
(99 € pro Jahr): In Playgrounds „App-Einstellungen“ → „App Store Connect“ → hochladen,
dann über die App „TestFlight“ installieren.

## Weg B – mit einem Mac und Xcode

1. Xcode aus dem Mac App Store installieren.
2. `Kreditrechner.swiftpm` doppelklicken. Das Projekt öffnet sich in Xcode.
3. iPad per Kabel anschließen und oben als Ziel auswählen.
4. Unter „Signing & Capabilities“ die eigene Apple-ID als Team wählen.
5. ▶ drücken. Die App wird mit eigenem Symbol auf dem iPad installiert.

Mit einer kostenlosen Apple-ID läuft die Installation **7 Tage** und muss dann
erneut aus Xcode aufgespielt werden. Mit dem Entwicklerkonto (99 €/Jahr) hält sie
ein Jahr, oder du verteilst sie über TestFlight.

Beim ersten Start auf dem iPad: Einstellungen → Allgemein → VPN & Geräteverwaltung
→ Entwickler-App vertrauen. Ab iOS 16 zusätzlich: Einstellungen → Datenschutz &
Sicherheit → Entwicklermodus einschalten.

## Dateien

| Datei | Inhalt |
|---|---|
| `LoanModel.swift` | Rechenkern (Annuität, Sondertilgung, Schlussrate, Zinsperioden) |
| `LoanStore.swift` | Eingaben, Speicherung, Moduswechsel |
| `InputPanel.swift` | Eingabeseite links |
| `ResultsView.swift` | Kennzahlen, Tilgungsplan, Aufteilung, Kreditverlauf |
| `XLSXWriter.swift` | Excel-Datei ohne fremde Bibliothek |
| `ContentView.swift` | Aufbau, Kopieren, Excel-Export über das Teilen-Menü |
