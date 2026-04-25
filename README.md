# SpeakLoud

SpeakLoud ist eine native macOS-App auf Basis von SwiftUI, die globales In-Place-Diktat bereitstellt.

## Features

- SwiftUI-App, gebaut als Swift Package
- Liquid-Glass UI via `LiquidGlassKit`
- Globaler Hotkey `Cmd + Shift + D` zum Starten/Stoppen der Aufnahme
- Lokales Live-Transkript mit NVIDIA Parakeet EOU Streaming via `FluidAudio`
- Mikrofonanzeige mit VU-Meter und automatischer Stopp nach 5 Sekunden Stille
- `SettingsView` fuer AI-Provider-Konfigurationen: OpenAI, Anthropic, OpenRouter, OLLAMA und LM Studio
- Abstraktion fuer OpenAI-kompatible Chat APIs und Anthropic Messages API
- Permissions-Flow fuer Mikrofon und Bedienungshilfen
- In-Place-Einfuegen des finalen Texts in die aktuell fokussierte App

## Voraussetzungen

- macOS 26 oder neuer
- Xcode 26.4 / Swift 6.3
- Apple Silicon empfohlen bzw. fuer Parakeet-CoreML praktisch vorausgesetzt

## Lokales Starten

```bash
swift build
swift run SpeakLoudApp
```

Alternativ kann das Package direkt in Xcode geoeffnet werden.

## Bedienung

1. App starten.
2. In den Settings optional ein AI-Modell konfigurieren.
3. Mikrofon- und Bedienungshilfen-Zugriff erlauben.
4. In einer beliebigen App `Cmd + Shift + D` druecken und sprechen. SpeakLoud zeigt das Live-Transkript und stoppt nach 5 Sekunden Stille automatisch.
5. SpeakLoud transkribiert lokal und fuegt den Text an der Cursor-Position per Paste ein.

## Architektur

- `InPlaceDictationCoordinator`: Orchestriert Hotkey, Live-Aufnahme, Stille-Ende, optionales AI-Post-Processing und Text-Insertion.
- `AudioCaptureService`: Streamt Mikrofon-Audio an die Transkription und berechnet den Eingangspegel fuer das VU-Meter.
- `ParakeetStreamingTranscriber`: Laedt Parakeet-EOU-Streaming-Modelle ueber `FluidAudio` lazy beim ersten Einsatz.
- `LanguageModelFactory`: Baut Provider-spezifische Clients fuer OpenAI-kompatible APIs oder Anthropic.
- `PermissionsManager`: Verwaltet Mikrofon- und Accessibility-Status.

## Wichtige Annahmen

- Fuer das im Issue genannte "LiquidUI" wird `LiquidGlassKit` als naheliegende SwiftUI-Liquid-Glass-Bibliothek verwendet.
- Das In-Place-Einfuegen erfolgt ueber die Zwischenablage und ein simuliertes `Cmd+V`, weshalb Accessibility-Zugriff noetig ist.
- OLLAMA und LM Studio werden ueber ihre OpenAI-kompatiblen lokalen Endpunkte eingebunden.
- Die Parakeet-EOU-Streaming-Modelle werden beim ersten Live-Transkriptionslauf heruntergeladen, falls sie lokal noch nicht vorhanden sind.

## Tests

```bash
swift test
```
