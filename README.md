# SleepNoise

App Android in Flutter per addormentarsi con **rumori bianchi e suoni ambientali** riproducibili in loop, mixabili tra loro e con riproduzione in **background** (schermo spento).

## Funzionalità

- 🎚️ **Mix di più suoni** contemporaneamente, ognuno con **volume indipendente**
- ▶️ **Play / Pausa** globale del mix
- 🌙 **Riproduzione in background** (foreground service): l'audio continua ad app chiusa o schermo spento, con notifica persistente
- 🔔 **Controlli Play / Pausa dalla notifica**, con testo e pulsante che riflettono lo stato
- 💾 **Salvataggio automatico del preset**: i suoni selezionati e i volumi vengono ricordati e ripristinati all'avvio (in pausa)
- 🔁 Loop continui senza click (crossfade sul punto di giunzione)

### Suoni disponibili

| Suono | Descrizione |
|-------|-------------|
| Rumore bianco | Rumore bianco pieno |
| Pioggia leggera | Rumore filtrato + goccioline |
| Onde del mare | Brown noise modulato (risacca) + schiuma |
| Vento | Rumore in banda medio-bassa con raffiche |
| Canto uccelli | Cinguettii sintetici su fondo ariceo |

Gli asset audio sono **WAV loopabili sintetici**, generati via DSP e royalty-free. Possono essere sostituiti con campioni reali mantenendo gli stessi nomi in `assets/audio/`.

## Requisiti

- Flutter 3.41+ / Dart 3.11+
- Android (min SDK 21). iOS non è configurato in questa versione.

## Avvio

```bash
flutter pub get
flutter run
```

Al primo avvio della riproduzione Android chiede il permesso **notifiche** (necessario per la notifica del foreground service).

## Build

```bash
# APK debug
flutter build apk --debug

# APK release (firmato con chiave di debug se non è configurata una keystore)
flutter build apk --release

# APK più leggeri, uno per architettura
flutter build apk --split-per-abi
```

> Per la pubblicazione sul Play Store servono una **keystore dedicata** e `android/key.properties` (non versionato), oppure un **App Bundle** (`flutter build appbundle`).

## Architettura

- **Audio**: un [`just_audio`](https://pub.dev/packages/just_audio) `AudioPlayer` per ogni suono, in `LoopMode.one`, così ogni traccia ha volume proprio e può suonare in contemporanea.
- **Background**: [`flutter_foreground_task`](https://pub.dev/packages/flutter_foreground_task) tiene vivo il processo con una notifica `mediaPlayback` mentre i player continuano a suonare. I pulsanti della notifica scattano in un isolate separato (`TaskHandler`) che inoltra l'evento all'isolate principale via `sendDataToMain` → `addTaskDataCallback`.
- **Sessione audio**: [`audio_session`](https://pub.dev/packages/audio_session) configurata come contenuto musicale.
- **Preset**: [`shared_preferences`](https://pub.dev/packages/shared_preferences) salva suoni attivi e volumi.
- **Stato**: `SoundscapeController` (`ChangeNotifier`); un metodo `_applyPlayback()` riconcilia ogni player con lo stato desiderato (*attivo && non in pausa*).

## Struttura del progetto

```
lib/
  main.dart                     UI (tema scuro, schede suoni, barra play/pausa)
  models/sound_track.dart       Elenco e metadati dei suoni
  audio/soundscape_controller.dart  Motore audio + background + preset
tool/
  generate_audio.dart           Genera i WAV loopabili (dart run tool/generate_audio.dart)
  make_icon.dart                Prepara l'icona (pulizia bordi + foreground adattivo)
assets/
  audio/                        Suoni WAV
  icon/                         Sorgente e derivati dell'icona
```

## Rigenerare gli asset

```bash
# Suoni
dart run tool/generate_audio.dart

# Icona (poi rigenera i mipmap)
dart run tool/make_icon.dart
dart run flutter_launcher_icons
```

## Idee per le prossime versioni

- Sleep timer con fade-out
- Preset multipli con nome
- Altri suoni
