import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sound_track.dart';

/// Gestisce la riproduzione simultanea di più suoni in loop, con volume
/// indipendente per traccia e un foreground service che mantiene l'audio
/// attivo quando l'app è in background o a schermo spento.
class SoundscapeController extends ChangeNotifier {
  static const int _serviceId = 1001;
  static const double _defaultVolume = 0.8;
  static const String _kActiveKey = 'preset_active_tracks';
  static const String _kVolumePrefix = 'preset_volume_';
  static const String _kToggleButtonId = 'toggle';

  final Map<String, AudioPlayer> _players = {};
  final Set<String> _active = {};
  final Map<String, double> _volumes = {
    for (final t in kSoundTracks) t.id: _defaultVolume,
  };

  SharedPreferences? _prefs;
  bool _paused = false;
  bool _ready = false;

  bool get isReady => _ready;

  /// Almeno un suono è selezionato.
  bool get hasSelection => _active.isNotEmpty;

  /// C'è audio effettivamente in riproduzione.
  bool get isPlaying => _active.isNotEmpty && !_paused;

  bool isActive(String id) => _active.contains(id);

  double volumeOf(String id) => _volumes[id] ?? _defaultVolume;

  Future<void> init() async {
    // Configura la sessione audio come contenuto musicale.
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    _initForegroundTask();
    // Riceve gli eventi dei pulsanti della notifica (dall'isolate di background).
    FlutterForegroundTask.addTaskDataCallback(_onReceiveTaskData);
    await _requestPermissions();
    await _restorePreset();

    // Precarica un player per traccia, in loop, senza avviare la riproduzione.
    for (final track in kSoundTracks) {
      final player = AudioPlayer();
      await player.setLoopMode(LoopMode.one);
      await player.setVolume(_volumes[track.id]!);
      try {
        await player.setAsset(track.asset);
      } catch (e) {
        debugPrint('Impossibile caricare ${track.asset}: $e');
      }
      _players[track.id] = player;
    }

    // Il preset ripristinato parte in pausa: l'utente preme Riproduci.
    _paused = _active.isNotEmpty;
    _ready = true;
    notifyListeners();
  }

  /// Seleziona/deseleziona un suono. Selezionandolo parte subito (se non in
  /// pausa globale); deselezionandolo si ferma solo quel suono.
  Future<void> toggleTrack(String id) async {
    final player = _players[id];
    if (player == null) return;

    // Aggiorna lo stato e notifica SUBITO: la UI (spunta, slider) non deve
    // dipendere dal completamento delle operazioni audio asincrone.
    final wasActive = _active.remove(id);
    if (!wasActive) {
      _active.add(id);
      _paused = false;
    }
    notifyListeners();

    _applyPlayback();
    if (wasActive) {
      unawaited(player.seek(Duration.zero)); // riparte da capo la prossima volta
    }

    _savePreset();
    await _syncService();
  }

  /// Play/pausa globale dell'intero mix.
  Future<void> togglePlayPause() async {
    if (_active.isEmpty) return;
    _paused = !_paused;
    notifyListeners();

    _applyPlayback();
    await _syncService();
  }

  /// Allinea ogni player allo stato desiderato: suona se attivo e non in pausa.
  void _applyPlayback() {
    for (final track in kSoundTracks) {
      final player = _players[track.id];
      if (player == null) continue;
      final shouldPlay = _active.contains(track.id) && !_paused;
      if (shouldPlay && !player.playing) {
        // Non attendere: il Future di play() si completa solo alla pausa/fine.
        unawaited(player.play());
      } else if (!shouldPlay && player.playing) {
        unawaited(player.pause());
      }
    }
  }

  Future<void> setVolume(String id, double value) async {
    _volumes[id] = value;
    await _players[id]?.setVolume(value);
    _savePreset();
    notifyListeners();
  }

  /// Ferma tutto e libera le risorse.
  Future<void> stopAll() async {
    _active.clear();
    _paused = false;
    for (final player in _players.values) {
      await player.pause();
      await player.seek(Duration.zero);
    }
    _savePreset();
    await _syncService();
    notifyListeners();
  }

  // --- Preset (salvataggio automatico) ------------------------------------

  /// Ripristina l'ultimo preset salvato (suoni selezionati + volumi).
  Future<void> _restorePreset() async {
    _prefs = await SharedPreferences.getInstance();
    final saved = _prefs!.getStringList(_kActiveKey) ?? const [];
    for (final track in kSoundTracks) {
      if (saved.contains(track.id)) _active.add(track.id);
      final v = _prefs!.getDouble('$_kVolumePrefix${track.id}');
      if (v != null) _volumes[track.id] = v.clamp(0.0, 1.0);
    }
  }

  /// Salva il preset corrente. Non blocca: scrittura in background.
  void _savePreset() {
    final prefs = _prefs;
    if (prefs == null) return;
    prefs.setStringList(_kActiveKey, _active.toList());
    for (final track in kSoundTracks) {
      prefs.setDouble('$_kVolumePrefix${track.id}', _volumes[track.id]!);
    }
  }

  // --- Foreground service -------------------------------------------------

  void _initForegroundTask() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'sleepnoise_playback',
        channelName: 'Riproduzione in corso',
        channelDescription:
            'Mantiene i suoni attivi quando l\'app è in background.',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: false,
        allowWakeLock: true,
        allowWifiLock: false,
      ),
    );
  }

  Future<void> _requestPermissions() async {
    final permission =
        await FlutterForegroundTask.checkNotificationPermission();
    if (permission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
  }

  /// Evento ricevuto dall'isolate di background (pulsanti della notifica).
  void _onReceiveTaskData(Object data) {
    if (data == _kToggleButtonId) {
      togglePlayPause();
    }
  }

  /// Allinea lo stato del foreground service alla selezione corrente.
  /// Il service (e la notifica coi controlli) resta attivo finché c'è almeno
  /// un suono selezionato, anche in pausa, così il pulsante Riproduci resta
  /// disponibile dalla notifica.
  Future<void> _syncService() async {
    final shouldRun = hasSelection;
    final running = await FlutterForegroundTask.isRunningService;

    if (shouldRun && !running) {
      await FlutterForegroundTask.startService(
        serviceId: _serviceId,
        serviceTypes: [ForegroundServiceTypes.mediaPlayback],
        notificationTitle: 'SleepNoise',
        notificationText: _notificationText(),
        notificationButtons: _notificationButtons(),
        callback: startCallback,
      );
    } else if (shouldRun && running) {
      await FlutterForegroundTask.updateService(
        notificationTitle: 'SleepNoise',
        notificationText: _notificationText(),
        notificationButtons: _notificationButtons(),
      );
    } else if (!shouldRun && running) {
      await FlutterForegroundTask.stopService();
    }
  }

  List<NotificationButton> _notificationButtons() => [
        NotificationButton(
          id: _kToggleButtonId,
          text: isPlaying ? 'Pausa' : 'Riproduci',
        ),
      ];

  String _notificationText() {
    final names = kSoundTracks
        .where((t) => _active.contains(t.id))
        .map((t) => t.name)
        .join(' + ');
    final state = isPlaying ? 'In riproduzione' : 'In pausa';
    return names.isEmpty ? state : '$state · $names';
  }

  @override
  void dispose() {
    FlutterForegroundTask.removeTaskDataCallback(_onReceiveTaskData);
    for (final player in _players.values) {
      player.dispose();
    }
    FlutterForegroundTask.stopService();
    super.dispose();
  }
}

/// Punto d'ingresso dell'isolate di background del foreground service.
/// Deve essere una funzione top-level annotata con `@pragma('vm:entry-point')`.
@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(_SleepNoiseTaskHandler());
}

/// Gira nell'isolate di background: inoltra i tap dei pulsanti della notifica
/// all'isolate principale (dove vivono i player audio).
class _SleepNoiseTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}

  @override
  void onNotificationButtonPressed(String id) {
    FlutterForegroundTask.sendDataToMain(id);
  }

  @override
  void onNotificationPressed() {
    FlutterForegroundTask.launchApp();
  }
}
