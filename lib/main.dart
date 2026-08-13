import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import 'audio/soundscape_controller.dart';
import 'models/sound_track.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterForegroundTask.initCommunicationPort();
  runApp(const SleepNoiseApp());
}

class SleepNoiseApp extends StatelessWidget {
  const SleepNoiseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SleepNoise',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C8CFF),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF0E1116),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final SoundscapeController _controller = SoundscapeController();

  @override
  void initState() {
    super.initState();
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // WithForegroundTask gestisce il ciclo di vita del servizio in background.
    return WithForegroundTask(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('SleepNoise'),
          centerTitle: true,
          backgroundColor: Colors.transparent,
        ),
        body: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            if (!_controller.isReady) {
              return const Center(child: CircularProgressIndicator());
            }
            return Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Text(
                    'Scegli uno o più suoni da mixare.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final track in kSoundTracks)
                        _TrackCard(
                          track: track,
                          active: _controller.isActive(track.id),
                          volume: _controller.volumeOf(track.id),
                          onToggle: () => _controller.toggleTrack(track.id),
                          onVolume: (v) => _controller.setVolume(track.id, v),
                        ),
                    ],
                  ),
                ),
                _PlaybackBar(controller: _controller),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TrackCard extends StatelessWidget {
  final SoundTrack track;
  final bool active;
  final double volume;
  final VoidCallback onToggle;
  final ValueChanged<double> onVolume;

  const _TrackCard({
    required this.track,
    required this.active,
    required this.volume,
    required this.onToggle,
    required this.onVolume,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      color: active
          ? scheme.primaryContainer.withValues(alpha: 0.35)
          : const Color(0xFF171B22),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: active ? scheme.primary : Colors.white12,
          width: active ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            ListTile(
              onTap: onToggle,
              leading: CircleAvatar(
                backgroundColor: active
                    ? scheme.primary
                    : Colors.white10,
                child: Icon(
                  track.icon,
                  color: active ? Colors.black : Colors.white70,
                ),
              ),
              title: Text(
                track.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: Icon(
                active ? Icons.check_circle : Icons.circle_outlined,
                color: active ? scheme.primary : Colors.white30,
              ),
            ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 200),
              crossFadeState: active
                  ? CrossFadeState.showFirst
                  : CrossFadeState.showSecond,
              firstChild: Row(
                children: [
                  const Icon(Icons.volume_up, size: 20, color: Colors.white54),
                  Expanded(
                    child: Slider(
                      value: volume,
                      onChanged: onVolume,
                    ),
                  ),
                ],
              ),
              secondChild: const SizedBox(width: double.infinity, height: 0),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaybackBar extends StatelessWidget {
  final SoundscapeController controller;

  const _PlaybackBar({required this.controller});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = controller.hasSelection;
    final playing = controller.isPlaying;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                !enabled
                    ? 'Nessun suono selezionato'
                    : playing
                        ? 'In riproduzione'
                        : 'In pausa',
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            FilledButton.icon(
              onPressed: enabled ? controller.togglePlayPause : null,
              style: FilledButton.styleFrom(
                backgroundColor: scheme.primary,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              ),
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
              label: Text(playing ? 'Pausa' : 'Riproduci'),
            ),
          ],
        ),
      ),
    );
  }
}
