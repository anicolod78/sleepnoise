// Generatore di suoni ambientali loopabili (WAV PCM 16-bit mono, 44.1kHz).
//
// Genera tre asset sintetici, royalty-free, con crossfade sul punto di loop
// per una riproduzione continua senza click:
//   - white_noise.wav  : rumore bianco
//   - rain.wav         : pioggia leggera (rumore filtrato + goccioline)
//   - waves.wav        : onde del mare (brown noise modulato + schiuma)
//
// Uso:  dart run tool/generate_audio.dart
//
// I file migliori (campioni reali) possono sostituire questi WAV mantenendo
// gli stessi nomi in assets/audio/.

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const int sampleRate = 44100;
const double twoPi = 2 * pi;

void main() {
  final outDir = Directory('assets/audio');
  outDir.createSync(recursive: true);

  _write('assets/audio/white_noise.wav', _whiteNoise(seconds: 10), 'white noise');
  _write('assets/audio/rain.wav', _rain(seconds: 16), 'rain');
  _write('assets/audio/waves.wav', _waves(seconds: 20), 'waves');
  _write('assets/audio/wind.wav', _wind(seconds: 18), 'wind');
  _write('assets/audio/birds.wav', _birds(seconds: 20), 'birds');

  stdout.writeln('Fatto.');
}

// --- Sorgenti -------------------------------------------------------------

/// Rumore bianco pieno, leggermente attenuato.
Float64List _whiteNoise({required int seconds}) {
  final rnd = Random(1);
  final n = (seconds + 1) * sampleRate; // margine per il crossfade
  final buf = Float64List(n);
  for (var i = 0; i < n; i++) {
    buf[i] = (rnd.nextDouble() * 2 - 1) * 0.6;
  }
  return _loopify(buf, seconds);
}

/// Pioggia leggera: rumore passa-basso ("shhh") + goccioline sparse.
Float64List _rain({required int seconds}) {
  final rnd = Random(2);
  final n = (seconds + 1) * sampleRate; // margine per il crossfade
  final buf = Float64List(n);

  // Strato di fondo: rumore filtrato passa-basso (uno-polo).
  double lp = 0;
  const alpha = 0.10;
  for (var i = 0; i < n; i++) {
    final white = rnd.nextDouble() * 2 - 1;
    lp += alpha * (white - lp);
    buf[i] = lp * 0.9;
  }

  // Goccioline: brevi transienti passa-alto con decadimento esponenziale.
  final dropCount = (seconds * 40);
  for (var d = 0; d < dropCount; d++) {
    final start = rnd.nextInt(n - 2000);
    final len = 300 + rnd.nextInt(700);
    final amp = 0.15 + rnd.nextDouble() * 0.25;
    double prev = 0;
    for (var i = 0; i < len; i++) {
      final white = rnd.nextDouble() * 2 - 1;
      final hp = white - prev; // passa-alto grezzo
      prev = white;
      final env = exp(-i / (len * 0.35));
      buf[start + i] += hp * env * amp;
    }
  }

  return _loopify(buf, seconds);
}

/// Onde del mare: brown noise modulato in ampiezza (risacca) + schiuma.
Float64List _waves({required int seconds}) {
  final rnd = Random(3);
  final n = (seconds + 2) * sampleRate;
  final buf = Float64List(n);

  // Brown noise (integrazione del bianco con leak per evitare deriva DC).
  double brown = 0;
  final brownRaw = Float64List(n);
  for (var i = 0; i < n; i++) {
    final white = rnd.nextDouble() * 2 - 1;
    brown = (brown + 0.02 * white) * 0.997;
    brownRaw[i] = brown;
  }
  // Normalizza il brown noise.
  var maxAbs = 1e-9;
  for (final v in brownRaw) {
    if (v.abs() > maxAbs) maxAbs = v.abs();
  }
  final norm = 0.9 / maxAbs;

  // Schiuma: rumore passa-alto leggero sovrapposto ai picchi d'onda.
  double lp = 0;

  // LFO della risacca: numero intero di cicli sul loop -> continuità.
  final loopSamples = seconds * sampleRate;
  const swellCycles = 6; // ~ un'onda ogni 3.3s con loop di 20s
  for (var i = 0; i < n; i++) {
    final phase = (i % loopSamples) / loopSamples;
    final swell = 0.5 - 0.5 * cos(twoPi * swellCycles * phase); // 0..1
    final body = brownRaw[i] * norm;

    // Schiuma modulata dall'ampiezza dell'onda (più forte sulla cresta).
    final white = rnd.nextDouble() * 2 - 1;
    lp += 0.4 * (white - lp);
    final foam = (white - lp) * 0.25 * swell * swell;

    buf[i] = (body * (0.35 + 0.65 * swell) + foam) * 0.9;
  }

  return _loopify(buf, seconds);
}

/// Vento: rumore filtrato in banda medio-bassa con raffiche (gust) modulate.
Float64List _wind({required int seconds}) {
  final rnd = Random(4);
  final n = (seconds + 2) * sampleRate;
  final buf = Float64List(n);
  final loopSamples = seconds * sampleRate;

  double lp1 = 0, lp2 = 0, hiss = 0;
  for (var i = 0; i < n; i++) {
    final white = rnd.nextDouble() * 2 - 1;
    lp1 += 0.045 * (white - lp1); // banda bassa
    lp2 += 0.006 * (white - lp2); // sub-bassa
    final band = lp1 - lp2; // "aria" medio-bassa
    hiss += 0.5 * (white - hiss); // fruscio acuto (foglie)

    final ph = (i % loopSamples) / loopSamples;
    // Raffiche: somma di LFO con numero intero di cicli -> loop continuo.
    final gust = 0.35 +
        0.35 * (0.5 - 0.5 * cos(twoPi * 3 * ph)) +
        0.20 * (0.5 - 0.5 * cos(twoPi * 7 * ph)) +
        0.10 * (0.5 - 0.5 * cos(twoPi * 13 * ph));
    buf[i] = (band * 3.2 + (white - hiss) * 0.08 * gust) * gust;
  }

  _normalize(buf, 0.75);
  return _loopify(buf, seconds);
}

/// Canto di uccelli: cinguettii sintetici (sweep sinusoidali) su fondo ariceo.
Float64List _birds({required int seconds}) {
  final rnd = Random(5);
  final n = (seconds + 2) * sampleRate;
  final buf = Float64List(n);

  // Fondo tenue e ovattato.
  double lp = 0;
  for (var i = 0; i < n; i++) {
    final white = rnd.nextDouble() * 2 - 1;
    lp += 0.02 * (white - lp);
    buf[i] = lp * 0.05;
  }

  // Cinguettii: gruppi di sillabe con sweep di frequenza ed inviluppo.
  final chirpCount = seconds * 6;
  for (var c = 0; c < chirpCount; c++) {
    var pos = rnd.nextInt(n - sampleRate);
    final syllables = 2 + rnd.nextInt(4);
    for (var s = 0; s < syllables; s++) {
      final len = (0.04 + rnd.nextDouble() * 0.09) * sampleRate ~/ 1;
      final f0 = 2200.0 + rnd.nextDouble() * 2200;
      final f1 = f0 * (0.6 + rnd.nextDouble() * 0.9);
      final amp = 0.16 + rnd.nextDouble() * 0.12;
      var phase = 0.0;
      for (var i = 0; i < len && pos + i < n; i++) {
        final t = i / len;
        final f = f0 + (f1 - f0) * t;
        phase += twoPi * f / sampleRate;
        final env = sin(pi * t); // attacco/rilascio morbido
        buf[pos + i] += (sin(phase) + 0.3 * sin(2 * phase)) * env * amp;
      }
      pos += len + ((0.02 + rnd.nextDouble() * 0.05) * sampleRate).round();
      if (pos >= n - sampleRate) break;
    }
  }

  _normalize(buf, 0.9);
  return _loopify(buf, seconds);
}

// --- Utilità --------------------------------------------------------------

/// Normalizza il buffer al picco assoluto [peak].
void _normalize(Float64List buf, double peak) {
  var maxAbs = 1e-9;
  for (final v in buf) {
    if (v.abs() > maxAbs) maxAbs = v.abs();
  }
  final g = peak / maxAbs;
  for (var i = 0; i < buf.length; i++) {
    buf[i] *= g;
  }
}

/// Ritaglia [seconds] secondi e applica un crossfade fra la coda e la testa
/// per rendere il punto di loop impercettibile.
Float64List _loopify(Float64List src, int seconds) {
  final n = seconds * sampleRate;
  final xf = (0.5 * sampleRate).round(); // 0.5s di crossfade
  final out = Float64List(n);
  for (var i = 0; i < n; i++) {
    out[i] = src[i];
  }
  for (var i = 0; i < xf; i++) {
    final t = i / xf; // 0 -> 1
    // All'inizio del loop mescola la coda (src[n+i]) che precede src[0].
    out[i] = src[i] * t + src[n + i] * (1 - t);
  }
  return out;
}

void _write(String path, Float64List samples, String label) {
  final bytes = _encodeWav(samples);
  File(path).writeAsBytesSync(bytes);
  final secs = samples.length / sampleRate;
  stdout.writeln(
      '${label.padRight(12)} -> $path  (${secs.toStringAsFixed(1)}s, ${(bytes.length / 1024).round()} KB)');
}

Uint8List _encodeWav(Float64List samples) {
  final n = samples.length;
  final dataBytes = n * 2;
  final buffer = ByteData(44 + dataBytes);

  void writeString(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      buffer.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  writeString(0, 'RIFF');
  buffer.setUint32(4, 36 + dataBytes, Endian.little);
  writeString(8, 'WAVE');
  writeString(12, 'fmt ');
  buffer.setUint32(16, 16, Endian.little); // PCM chunk size
  buffer.setUint16(20, 1, Endian.little); // PCM
  buffer.setUint16(22, 1, Endian.little); // mono
  buffer.setUint32(24, sampleRate, Endian.little);
  buffer.setUint32(28, sampleRate * 2, Endian.little); // byte rate
  buffer.setUint16(32, 2, Endian.little); // block align
  buffer.setUint16(34, 16, Endian.little); // bits per sample
  writeString(36, 'data');
  buffer.setUint32(40, dataBytes, Endian.little);

  var offset = 44;
  for (var i = 0; i < n; i++) {
    var s = samples[i];
    if (s > 1) s = 1;
    if (s < -1) s = -1;
    buffer.setInt16(offset, (s * 32767).round(), Endian.little);
    offset += 2;
  }
  return buffer.buffer.asUint8List();
}
