// Genera la feature graphic 1024x500 per la scheda Play Store.
// Uso: dart run tool/make_feature_graphic.dart
import 'dart:io';
import 'dart:math';
import 'package:image/image.dart' as img;

void main() {
  const w = 1024, h = 500;
  final fg = img.Image(width: w, height: h);

  // Sfondo: gradiente verticale blu notte (coerente con l'icona).
  final topC = [0x14, 0x2b, 0x63]; // #142B63
  final botC = [0x08, 0x11, 0x30]; // #081130
  for (var y = 0; y < h; y++) {
    final t = y / (h - 1);
    final r = (topC[0] + (botC[0] - topC[0]) * t).round();
    final g = (topC[1] + (botC[1] - topC[1]) * t).round();
    final b = (topC[2] + (botC[2] - topC[2]) * t).round();
    for (var x = 0; x < w; x++) {
      fg.setPixelRgb(x, y, r, g, b);
    }
  }

  // Stelle sparse.
  final rnd = Random(7);
  for (var i = 0; i < 40; i++) {
    final x = rnd.nextInt(w);
    final y = rnd.nextInt(h);
    final rad = rnd.nextBool() ? 1 : 2;
    final a = 90 + rnd.nextInt(130);
    img.fillCircle(fg,
        x: x, y: y, radius: rad, color: img.ColorRgba8(255, 255, 255, a));
  }

  // Icona a sinistra.
  final icon = img.decodeImage(
      File('assets/icon/app_icon_legacy.png').readAsBytesSync())!;
  const iconSize = 320;
  final iconScaled = img.copyResize(icon,
      width: iconSize, height: iconSize, interpolation: img.Interpolation.cubic);
  img.compositeImage(fg, iconScaled, dstX: 70, dstY: (h - iconSize) ~/ 2);

  // Titolo e sottotitolo (bitmap font ingrandito per dimensione maggiore).
  final title = _renderText('SleepNoise', img.arial48, 255, 255, 255, scale: 2);
  img.compositeImage(fg, title, dstX: 450, dstY: 175);

  final subtitle =
      _renderText('Suoni per dormire', img.arial24, 176, 188, 255, scale: 2);
  img.compositeImage(fg, subtitle, dstX: 452, dstY: 285);

  Directory('playstore').createSync(recursive: true);
  File('playstore/feature_graphic.png').writeAsBytesSync(img.encodePng(fg));
  stdout.writeln('playstore/feature_graphic.png ${w}x$h');
}

/// Disegna [text] su un buffer trasparente e lo ingrandisce di [scale].
img.Image _renderText(String text, img.BitmapFont font, int r, int g, int b,
    {int scale = 1}) {
  final tmp = img.Image(width: text.length * font.size + 40, height: font.size + 20, numChannels: 4);
  img.drawString(tmp, text, font: font, x: 0, y: 4, color: img.ColorRgb8(r, g, b));
  // Ritaglia al contenuto orizzontale reale.
  var maxX = 0;
  for (var y = 0; y < tmp.height; y++) {
    for (var x = 0; x < tmp.width; x++) {
      if (tmp.getPixel(x, y).a > 0 && x > maxX) maxX = x;
    }
  }
  final cropped = img.copyCrop(tmp, x: 0, y: 0, width: maxX + 2, height: tmp.height);
  if (scale == 1) return cropped;
  return img.copyResize(cropped,
      width: cropped.width * scale,
      height: cropped.height * scale,
      interpolation: img.Interpolation.cubic);
}
