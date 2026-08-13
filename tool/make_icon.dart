// Prepara gli asset per flutter_launcher_icons a partire da assets/icon/app_icon.png:
//   - app_icon_legacy.png     : icona full-bleed con gli angoli bianchi riempiti di blu
//   - app_icon_foreground.png : disegno rimpicciolito nella "safe zone" su fondo blu,
//                               per l'icona adattiva (Android 8+) senza tagliare la luna
//
// Uso:  dart run tool/make_icon.dart
import 'dart:io';
import 'dart:math';
import 'package:image/image.dart' as img;

const double foregroundScale = 0.80; // quanto del canvas occupa il disegno

bool _isWhite(img.Pixel p) => p.r > 228 && p.g > 228 && p.b > 228;

void main() {
  final src = img.decodeImage(File('assets/icon/app_icon.png').readAsBytesSync())!;
  final n = src.width;

  // 1. Stima il raggio degli angoli arrotondati scandendo la riga superiore.
  int radius = 0;
  for (var x = 0; x < n ~/ 2; x++) {
    if (!_isWhite(src.getPixel(x, 0))) {
      radius = x;
      break;
    }
  }
  if (radius < 10) radius = (n * 0.18).round();
  final r = radius;
  stdout.writeln('raggio angoli stimato: $r px');

  // 2. Riempi i 4 angoli bianchi col blu locale campionato appena dentro il bordo.
  final cleaned = img.Image.from(src);
  final centers = [
    [r, r, 0, 0], // TL
    [n - 1 - r, r, n - 1, 0], // TR
    [r, n - 1 - r, 0, n - 1], // BL
    [n - 1 - r, n - 1 - r, n - 1, n - 1], // BR
  ];
  final navies = <img.Pixel>[];
  for (final c in centers) {
    final cx = c[0], cy = c[1], cornerX = c[2], cornerY = c[3];
    final sx = (cx + (cornerX == 0 ? 3 : -3)).clamp(0, n - 1);
    final sy = (cy + (cornerY == 0 ? 3 : -3)).clamp(0, n - 1);
    final navy = src.getPixel(sx, sy);
    navies.add(navy);

    final x0 = cornerX == 0 ? 0 : n - r;
    final y0 = cornerY == 0 ? 0 : n - r;
    for (var y = y0; y < y0 + r; y++) {
      for (var x = x0; x < x0 + r; x++) {
        final outsideX = cornerX == 0 ? x < cx : x > cx;
        final outsideY = cornerY == 0 ? y < cy : y > cy;
        if (!outsideX || !outsideY) continue;
        final dx = x - cx, dy = y - cy;
        if (sqrt(dx * dx + dy * dy) >= r - 1) {
          cleaned.setPixelRgb(x, y, navy.r, navy.g, navy.b);
        }
      }
    }
  }
  // 2b. Rimuovi il riflesso chiaro (rim light) lungo il bordo superiore,
  //     ridipingendo una fascia col blu del cielo pescato più internamente.
  const band = 40; // spessore fascia dal bordo verso l'interno
  const shiftIn = 56; // quanto pescare più internamente il blu pulito
  // Bordo dritto superiore (tra i due angoli).
  for (var x = r; x <= n - 1 - r; x++) {
    for (var y = 0; y < band; y++) {
      final s = cleaned.getPixel(x, y + shiftIn);
      cleaned.setPixelRgb(x, y, s.r, s.g, s.b);
    }
  }
  // Angoli superiori: inpaint radiale verso il centro del raggio.
  void fixTopCorner(int ccx, int ccy, int x0, int x1) {
    for (var y = 0; y <= r; y++) {
      for (var x = x0; x <= x1; x++) {
        final dx = x - ccx, dy = y - ccy;
        final d = sqrt(dx * dx + dy * dy);
        if (d <= r && d >= r - band) {
          final f = (d - shiftIn) / d;
          final sx = (ccx + dx * f).round().clamp(0, n - 1);
          final sy = (ccy + dy * f).round().clamp(0, n - 1);
          final s = cleaned.getPixel(sx, sy);
          cleaned.setPixelRgb(x, y, s.r, s.g, s.b);
        }
      }
    }
  }

  fixTopCorner(r, r, 0, r); // alto-sinistra
  fixTopCorner(n - 1 - r, r, n - 1 - r, n - 1); // alto-destra

  File('assets/icon/app_icon_legacy.png')
      .writeAsBytesSync(img.encodePng(cleaned));

  // 3. Colore di fondo = blu reale del perimetro (lati e basso, salto il top
  //    che ha il bagliore) così la cornice del disegno combacia col fondo.
  final edge = [
    cleaned.getPixel(2, n ~/ 2), // sinistra
    cleaned.getPixel(n - 3, n ~/ 2), // destra
    cleaned.getPixel(n ~/ 2, n - 3), // basso
  ];
  var rr = 0.0, gg = 0.0, bb = 0.0;
  for (final p in edge) {
    rr += p.r;
    gg += p.g;
    bb += p.b;
  }
  final br = (rr / edge.length).round();
  final bg = (gg / edge.length).round();
  final bbl = (bb / edge.length).round();
  String hex(int v) => v.toRadixString(16).padLeft(2, '0');
  stdout.writeln('adaptive_icon_background = #${hex(br)}${hex(bg)}${hex(bbl)}');

  // 4. Foreground: canvas blu pieno + disegno pulito ridimensionato e centrato.
  final fg = img.Image(width: n, height: n);
  img.fill(fg, color: img.ColorRgb8(br, bg, bbl));
  final sw = (n * foregroundScale).round();
  final scaled = img.copyResize(cleaned,
      width: sw, height: sw, interpolation: img.Interpolation.cubic);
  final off = ((n - sw) / 2).round();
  img.compositeImage(fg, scaled, dstX: off, dstY: off);
  File('assets/icon/app_icon_foreground.png')
      .writeAsBytesSync(img.encodePng(fg));

  stdout.writeln('Generati: app_icon_legacy.png, app_icon_foreground.png');
}
