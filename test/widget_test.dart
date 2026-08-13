import 'package:flutter_test/flutter_test.dart';
import 'package:sleepnoise/models/sound_track.dart';

void main() {
  test('sono disponibili i suoni previsti', () {
    expect(kSoundTracks.length, 5);
    expect(
      kSoundTracks.map((t) => t.id),
      containsAll(['white_noise', 'rain', 'waves', 'wind', 'birds']),
    );
    for (final track in kSoundTracks) {
      expect(track.asset, startsWith('assets/audio/'));
      expect(track.asset, endsWith('.wav'));
    }
  });
}
