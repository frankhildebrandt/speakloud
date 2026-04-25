# SpeakLoud

SpeakLoud ist eine native macOS-App auf Basis von SwiftUI, die globales In-Place-Diktat bereitstellt.

## Features

- SwiftUI-App, gebaut als Swift Package
- Liquid-Glass UI via `LiquidGlassKit`
- Globaler Hotkey `Cmd + Shift + D` zum Starten/Stoppen der Aufnahme
- Lokale Transkription mit waehlbaren Modellen: Parakeet via `FluidAudio` und Whisper via `WhisperKit`
- Diktatsprache in den Settings waehlbar; die lokalen ASR-Modelle erkennen Sprache modellabhaengig automatisch
- Automatisches Vorladen des ausgewaehlten Transkriptionsmodells beim App-Start
- Mikrofonanzeige mit VU-Meter und automatischer Stopp nach 5 Sekunden Stille
- `SettingsView` fuer AI-Provider-Konfigurationen: OpenAI, Anthropic, OpenRouter, OLLAMA und LM Studio
- Abstraktion fuer OpenAI-kompatible Chat APIs und Anthropic Messages API
- Permissions-Flow fuer Mikrofon und Bedienungshilfen
- In-Place-Einfuegen des finalen Texts in die aktuell fokussierte App

## Voraussetzungen

- macOS 26 oder neuer
- Xcode 26.4 / Swift 6.3
- Apple Silicon empfohlen bzw. fuer lokale Core-ML-Transkription praktisch vorausgesetzt

## Lokales Starten

```bash
swift build
make run
```

`make run` baut ein lokales Debug-`.app`-Bundle und startet daraus die App. Das ist fuer macOS-TCC-Prompts wie Mikrofonzugriff noetig; `swift run SpeakLoudApp` startet nur ein nacktes Executable und ist fuer den Mikrofon-Testmodus nicht geeignet.

Alternativ kann das Package direkt in Xcode geoeffnet werden.

## Bedienung

1. App starten.
2. In den Settings optional eine Diktatsprache, ein Transkriptionsmodell und ein AI-Modell konfigurieren.
3. Mikrofon- und Bedienungshilfen-Zugriff erlauben.
4. In einer beliebigen App `Cmd + Shift + D` druecken und sprechen. SpeakLoud zeigt das Live-Transkript und stoppt nach 5 Sekunden Stille automatisch.
5. SpeakLoud transkribiert lokal und fuegt den Text an der Cursor-Position per Paste ein.

## Transkriptionsmodelle

SpeakLoud bietet in den Settings nur Modelle an, die ueber die eingebundenen Swift-Runtimes unterstuetzt werden:

- `Parakeet TDT 0.6B v3` ueber `FluidAudio`. Das Modell wird bei Bedarf von Hugging Face geladen und lokal gecacht.
- `Whisper Tiny`, `Whisper Base`, `Whisper Small`, `Whisper Medium`, `Whisper Large v3` und `Whisper Large v3 Turbo` ueber `WhisperKit`. WhisperKit laedt die Core-ML-Modelle beim ersten Verwenden automatisch herunter und cached sie lokal.

Der erste Start nach einem Modellwechsel kann daher laenger dauern und Netzwerkzugriff sowie ausreichend freien Speicher benoetigen. Reine NVIDIA-NeMo/Hugging-Face-Parakeet-Varianten ohne Swift-Runtime werden nicht als aktive Auswahl angeboten.

## Architektur

- `InPlaceDictationCoordinator`: Orchestriert Hotkey, Live-Aufnahme, Stille-Ende, optionales AI-Post-Processing und Text-Insertion.
- `AudioCaptureService`: Streamt Mikrofon-Audio an die Transkription und berechnet den Eingangspegel fuer das VU-Meter.
- `TranscriberRegistry`: Waehlt und cached das konfigurierte lokale Transkriptionsbackend.
- `ParakeetTranscriber`: Laedt Parakeet-Modelle ueber `FluidAudio` und kann sie beim App-Start vorladen.
- `WhisperKitTranscriber`: Laedt Whisper-Modelle ueber `WhisperKit` und transkribiert lokal auf Core ML.
- `LanguageModelFactory`: Baut Provider-spezifische Clients fuer OpenAI-kompatible APIs oder Anthropic.
- `PermissionsManager`: Verwaltet Mikrofon- und Accessibility-Status.

## Wichtige Annahmen

- Fuer das im Issue genannte "LiquidUI" wird `LiquidGlassKit` als naheliegende SwiftUI-Liquid-Glass-Bibliothek verwendet.
- Das In-Place-Einfuegen erfolgt ueber die Zwischenablage und ein simuliertes `Cmd+V`, weshalb Accessibility-Zugriff noetig ist.
- OLLAMA und LM Studio werden ueber ihre OpenAI-kompatiblen lokalen Endpunkte eingebunden.
- Das ausgewaehlte Transkriptionsmodell wird beim App-Start vorgeladen und heruntergeladen, falls es lokal noch nicht vorhanden ist.
- Die Diktatsprache steuert Anzeige und optionale AI-Nachbearbeitung. Die lokale Spracherkennung bleibt modellabhaengig.

## Tests

```bash
swift test
```
