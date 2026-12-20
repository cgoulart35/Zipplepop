import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// How a look renders solid shapes. This is what makes the looks feel like
/// different materials rather than recolored copies of each other.
enum Finish {
  glossy,
  glow,
  soft,
  chunky,
  carved,
  planet,
  glass,
  cutout,
  plain,
  waxy,
  leaf,
  frost,
  metal,
  stitched,
  halftone,
  iced,
  chalked,
  haunted,
  striped,
}

/// A complete visual style ("look") the player can pick.
enum Look {
  // In the order they are offered: playful, natural, dark, then plain.
  candy(
    title: 'Candy',
    blurb: 'Bright and squishy',
    finish: Finish.glossy,
    brightness: Brightness.light,
    background: [Color(0xFFFFD6EC), Color(0xFFD9E4FF), Color(0xFFCFF7EE)],
    ink: Color(0xFF43275C),
    card: Color(0xCCFFFFFF),
    well: Color(0x2643275C),
    palette: [
      Color(0xFFFF5FA2),
      Color(0xFFFF9A3D),
      Color(0xFFFFCB2E),
      Color(0xFF35CF8D),
      Color(0xFF36B3FF),
      Color(0xFF9A6BFF),
    ],
  ),
  bakery(
    title: 'Bakery',
    blurb: 'Iced and sprinkled',
    finish: Finish.iced,
    brightness: Brightness.light,
    background: [Color(0xFFFFF3E2), Color(0xFFFFE6DA), Color(0xFFFFDCE4)],
    ink: Color(0xFF5B3423),
    card: Color(0xF2FFFBF4),
    well: Color(0x335B3423),
    palette: [
      Color(0xFFF2748C),
      Color(0xFFF7A865),
      Color(0xFFF9DC7A),
      Color(0xFF9AD3A2),
      Color(0xFF86C5E8),
      Color(0xFFBE9BE0),
    ],
  ),
  retro(
    title: 'Retro',
    blurb: 'Chunky 90s plastic',
    finish: Finish.chunky,
    brightness: Brightness.light,
    background: [Color(0xFFFFE9B8), Color(0xFFFFDCA0), Color(0xFFBFE6DD)],
    ink: Color(0xFF2A2440),
    card: Color(0xFFFFF8E7),
    well: Color(0x332A2440),
    palette: [
      Color(0xFFE8484F),
      Color(0xFFF58A2A),
      Color(0xFFF6C324),
      Color(0xFF1FA887),
      Color(0xFF2B7FD1),
      Color(0xFF7D4FC0),
    ],
  ),
  comic(
    title: 'Comic',
    blurb: 'Bold ink and dots',
    finish: Finish.halftone,
    brightness: Brightness.light,
    background: [Color(0xFFC8F0FF), Color(0xFF9DE0FF), Color(0xFF7CCBFA)],
    ink: Color(0xFF15152B),
    card: Color(0xFFFFFFFF),
    well: Color(0x3315152B),
    palette: [
      Color(0xFFF23D4F),
      Color(0xFFFF8B1F),
      Color(0xFFFFD91F),
      Color(0xFF2FBF5B),
      Color(0xFF2479F2),
      Color(0xFF9B45E0),
    ],
  ),
  plush(
    title: 'Plush',
    blurb: 'Stitched and huggable',
    finish: Finish.stitched,
    brightness: Brightness.light,
    background: [Color(0xFFFBEFE6), Color(0xFFF6E3E4), Color(0xFFE9E1F2)],
    ink: Color(0xFF5A4038),
    card: Color(0xF2FFFAF5),
    well: Color(0x2E5A4038),
    palette: [
      Color(0xFFEF8E9B),
      Color(0xFFF4B183),
      Color(0xFFF3D58A),
      Color(0xFF9CCBA0),
      Color(0xFF8DBBE0),
      Color(0xFFBDA3DC),
    ],
  ),
  pastel(
    title: 'Pastel',
    blurb: 'Soft and calm',
    finish: Finish.soft,
    brightness: Brightness.light,
    background: [Color(0xFFF8F1EC), Color(0xFFEFEFF7), Color(0xFFEAF3EF)],
    ink: Color(0xFF55506A),
    card: Color(0xE6FFFFFF),
    well: Color(0x1A55506A),
    palette: [
      Color(0xFFF2B5C4),
      Color(0xFFF6CDAE),
      Color(0xFFF1E0A4),
      Color(0xFFB4DDC2),
      Color(0xFFAED1EC),
      Color(0xFFCBBDEB),
    ],
  ),
  paper(
    title: 'Paper',
    blurb: 'Cut out and scribbled',
    finish: Finish.cutout,
    brightness: Brightness.light,
    background: [Color(0xFFFCF9F0), Color(0xFFF8F4E8), Color(0xFFF3EEDF)],
    ink: Color(0xFF3B3B46),
    card: Color(0xFFFFFEF9),
    well: Color(0x1F3B3B46),
    palette: [
      Color(0xFFEE7272),
      Color(0xFFF5A65B),
      Color(0xFFF5D356),
      Color(0xFF78C081),
      Color(0xFF64A7DE),
      Color(0xFFA687D0),
    ],
  ),
  wood(
    title: 'Wood',
    blurb: 'Warm and hand carved',
    finish: Finish.carved,
    brightness: Brightness.light,
    background: [Color(0xFFF1DDBD), Color(0xFFE6C99C), Color(0xFFD9B582)],
    ink: Color(0xFF41281A),
    card: Color(0xF2FFF6E6),
    well: Color(0x4041281A),
    palette: [
      Color(0xFFC4583F),
      Color(0xFFD98A3A),
      Color(0xFFE2B54F),
      Color(0xFF7F9C55),
      Color(0xFF5590A3),
      Color(0xFF93648C),
    ],
  ),
  garden(
    title: 'Garden',
    blurb: 'Leafy and fresh',
    finish: Finish.leaf,
    brightness: Brightness.light,
    background: [Color(0xFFF1F6DC), Color(0xFFDCEFC9), Color(0xFFC3E4C4)],
    ink: Color(0xFF274029),
    card: Color(0xD9FFFFFF),
    well: Color(0x2E274029),
    palette: [
      Color(0xFFE4688A),
      Color(0xFFF09A4E),
      Color(0xFFF2CB4B),
      Color(0xFF5FAE5B),
      Color(0xFF5AA5C9),
      Color(0xFF9C7BC8),
    ],
  ),
  jungle(
    title: 'Jungle',
    blurb: 'Stripes and big leaves',
    finish: Finish.striped,
    brightness: Brightness.dark,
    background: [Color(0xFF0E2B20), Color(0xFF143D2A), Color(0xFF1C5233)],
    ink: Color(0xFFF1F7DC),
    card: Color(0x26E9F7C8),
    well: Color(0x33E9F7C8),
    palette: [
      Color(0xFFEE5A3F),
      Color(0xFFF59331),
      Color(0xFFF9CB3C),
      Color(0xFF6CC757),
      Color(0xFF2FB3C7),
      Color(0xFFC06BE0),
    ],
  ),
  ocean(
    title: 'Ocean',
    blurb: 'Glassy and cool',
    finish: Finish.glass,
    brightness: Brightness.light,
    background: [Color(0xFFD5F4F1), Color(0xFFA3DDEB), Color(0xFF74BFE0)],
    ink: Color(0xFF0A3554),
    card: Color(0xCCFFFFFF),
    well: Color(0x330A3554),
    palette: [
      Color(0xFFFF8274),
      Color(0xFFFFB06E),
      Color(0xFFFFE38C),
      Color(0xFF35C9A5),
      Color(0xFF1F88DB),
      Color(0xFF7574E8),
    ],
  ),
  ice(
    title: 'Ice',
    blurb: 'Frosty and clear',
    finish: Finish.frost,
    brightness: Brightness.light,
    background: [Color(0xFFF2FAFF), Color(0xFFDCEEFB), Color(0xFFC2DFF4)],
    ink: Color(0xFF1F3C5C),
    card: Color(0xD9FFFFFF),
    well: Color(0x2B1F3C5C),
    palette: [
      Color(0xFFE79BBE),
      Color(0xFFF2C1A0),
      Color(0xFFEFE3A6),
      Color(0xFF84D3C6),
      Color(0xFF6FB2E8),
      Color(0xFF9C9FEA),
    ],
  ),
  neon(
    title: 'Glow',
    blurb: 'Dark and electric',
    finish: Finish.glow,
    brightness: Brightness.dark,
    background: [Color(0xFF0B0720), Color(0xFF150C36), Color(0xFF071B2E)],
    ink: Color(0xFFF1EBFF),
    card: Color(0x1FFFFFFF),
    well: Color(0x24FFFFFF),
    palette: [
      Color(0xFFFF3D9A),
      Color(0xFFFF8A2B),
      Color(0xFFF7F052),
      Color(0xFF39FF9C),
      Color(0xFF2BE0FF),
      Color(0xFFB07CFF),
    ],
  ),
  space(
    title: 'Space',
    blurb: 'Deep, dark and floaty',
    finish: Finish.planet,
    brightness: Brightness.dark,
    background: [Color(0xFF060919), Color(0xFF0E1638), Color(0xFF1D1247)],
    ink: Color(0xFFE9ECFF),
    card: Color(0x1FFFFFFF),
    well: Color(0x29FFFFFF),
    palette: [
      Color(0xFFEA6F95),
      Color(0xFFF0A05C),
      Color(0xFFF2D188),
      Color(0xFF5CCFB9),
      Color(0xFF6A8BFF),
      Color(0xFFA67AFA),
    ],
  ),
  steam(
    title: 'Steampunk',
    blurb: 'Brass and rivets',
    finish: Finish.metal,
    brightness: Brightness.dark,
    background: [Color(0xFF1F1712), Color(0xFF2E221A), Color(0xFF3D2C1E)],
    ink: Color(0xFFF4E3C3),
    card: Color(0x24FFE2B0),
    well: Color(0x33FFDFA8),
    palette: [
      Color(0xFFB5573C),
      Color(0xFFC98339),
      Color(0xFFD9B150),
      Color(0xFF6F9A7E),
      Color(0xFF5F8CA0),
      Color(0xFF94708F),
    ],
  ),
  haunted(
    title: 'Haunted',
    blurb: 'Pumpkins and friendly ghosts',
    finish: Finish.haunted,
    brightness: Brightness.dark,
    background: [Color(0xFF150D26), Color(0xFF271640), Color(0xFF43224F)],
    ink: Color(0xFFF6EBFF),
    card: Color(0x24E7D4FF),
    well: Color(0x2EE7D4FF),
    palette: [
      Color(0xFFEE5260),
      Color(0xFFFF8A1F),
      Color(0xFFF4D35E),
      Color(0xFF7ED348),
      Color(0xFF4FC1C9),
      Color(0xFFA974F0),
    ],
  ),
  chalk(
    title: 'Chalkboard',
    blurb: 'Scribbled on the board',
    finish: Finish.chalked,
    brightness: Brightness.dark,
    background: [Color(0xFF2B453B), Color(0xFF264036), Color(0xFF20372E)],
    ink: Color(0xFFF5F2E6),
    card: Color(0x21F5F2E6),
    well: Color(0x29F5F2E6),
    palette: [
      Color(0xFFFF9AA2),
      Color(0xFFFFBE7D),
      Color(0xFFFFE27A),
      Color(0xFFA8E6A1),
      Color(0xFF8FD3FF),
      Color(0xFFD0A8FF),
    ],
  ),
  candle(
    title: 'Candlelight',
    blurb: 'Dim and cozy',
    finish: Finish.waxy,
    brightness: Brightness.dark,
    background: [Color(0xFF1A0F0B), Color(0xFF2A1710), Color(0xFF3A2012)],
    ink: Color(0xFFFFE9CF),
    card: Color(0x1FFFE2BF),
    well: Color(0x29FFD9AE),
    palette: [
      Color(0xFFD9705A),
      Color(0xFFE08A3E),
      Color(0xFFF0B85A),
      Color(0xFF9BA36A),
      Color(0xFF7F95A8),
      Color(0xFFA97C9C),
    ],
  ),
  mono(
    title: 'Mono',
    blurb: 'Plain black and white',
    finish: Finish.plain,
    brightness: Brightness.light,
    background: [Color(0xFFF7F7F7), Color(0xFFF7F7F7), Color(0xFFF7F7F7)],
    ink: Color(0xFF1C1C1C),
    card: Color(0xFFFFFFFF),
    well: Color(0x1F1C1C1C),
    palette: [
      Color(0xFF2B2B2B),
      Color(0xFFB4B4B4),
      Color(0xFF6E6E6E),
      Color(0xFFCCCCCC),
      Color(0xFF8C8C8C),
      Color(0xFF3C3C3C),
    ],
  );

  const Look({
    required this.title,
    required this.blurb,
    required this.finish,
    required this.brightness,
    required this.background,
    required this.ink,
    required this.card,
    required this.well,
    required this.palette,
  });

  final String title;
  final String blurb;
  final Finish finish;
  final Brightness brightness;
  final List<Color> background;

  /// Text and outlines.
  final Color ink;

  /// Card and sheet surfaces.
  final Color card;

  /// Tracks, sockets and other recessed areas.
  final Color well;
  final List<Color> palette;

  bool get dark => brightness == Brightness.dark;

  /// Readable text on top of a shape painted in [color].
  Color on(Color color) {
    // Glow's shapes are dark inside, whatever their color. Candy's pink looks
    // better with white text than its brightness suggests.
    final cutoff = switch (finish) {
      Finish.glow || Finish.chalked => 1.0,
      Finish.haunted => .45,
      Finish.glossy || Finish.soft || Finish.chunky => .35,
      _ => .24,
    };
    if (color.computeLuminance() <= cutoff) return Colors.white;
    return finish == Finish.plain ? ink : const Color(0xFF2A2440);
  }

  Color color(int i) => palette[i % palette.length];

  Gradient get backdrop => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: background,
  );

  ThemeData get theme => ThemeData(
    fontFamily: 'Fredoka',
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: palette[5],
      brightness: brightness,
    ),
    scaffoldBackgroundColor: background.first,
  );

  /// Paints [path] as a solid object made of this look's material.
  ///
  /// Set [light] for shapes drawn in large numbers each frame: it skips blurs and clips.
  void solid(
    Canvas canvas,
    Path path,
    Color color, {
    double lift = 6,
    bool light = false,
  }) {
    final box = path.getBounds();
    if (box.isEmpty) return;
    final fill = Paint()..isAntiAlias = true;
    switch (finish) {
      case Finish.glossy:
        if (lift > 0) {
          final shadow = Paint()
            ..color = shade(color, -.35).withValues(alpha: .38);
          if (!light) {
            shadow.maskFilter = MaskFilter.blur(BlurStyle.normal, lift * .7);
          }
          canvas.drawPath(path.shift(Offset(0, lift)), shadow);
        }
        fill.shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [shade(color, .28), color, shade(color, -.14)],
          stops: const [0, .55, 1],
        ).createShader(box);
        canvas.drawPath(path, fill);
        // Clipping is slow, so shapes drawn in bulk get a smaller shine that
        // already fits inside them.
        final shine = light
            ? Rect.fromLTWH(
                box.left + box.width * .2,
                box.top + box.height * .08,
                box.width * .6,
                box.height * .36,
              )
            : Rect.fromLTWH(
                box.left + box.width * .1,
                box.top + box.height * .05,
                box.width * .8,
                box.height * .4,
              );
        if (!light) {
          canvas.save();
          canvas.clipPath(path);
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            shine,
            Radius.circular(shine.shortestSide / 2),
          ),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x99FFFFFF), Color(0x0DFFFFFF)],
            ).createShader(shine),
        );
        if (!light) canvas.restore();
      case Finish.glow:
        final line = Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..color = color;
        if (!light) {
          canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 9
              ..color = color.withValues(alpha: .55)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
          );
        }
        canvas.drawPath(
          path,
          fill..color = Color.lerp(background[1], color, .24)!,
        );
        canvas.drawPath(path, line..strokeWidth = light ? 2 : 3);
      case Finish.soft:
        if (lift > 0) {
          final shadow = Paint()..color = ink.withValues(alpha: .13);
          if (!light) {
            shadow.maskFilter = MaskFilter.blur(BlurStyle.normal, lift);
          }
          canvas.drawPath(path.shift(Offset(0, lift * .7)), shadow);
        }
        fill.shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [shade(color, .12), color],
        ).createShader(box);
        canvas.drawPath(path, fill);
      case Finish.chunky:
        final line = Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = light ? 2 : 3
          ..color = ink;
        if (lift > 0) {
          final side = path.shift(Offset(0, lift));
          canvas.drawPath(side, Paint()..color = shade(color, -.3));
          canvas.drawPath(side, line);
        }
        canvas.drawPath(path, fill..color = color);
        canvas.drawPath(path, line);
      case Finish.carved:
        if (lift > 0) {
          final shadow = Paint()
            ..color = const Color(0xFF41281A).withValues(alpha: .4);
          if (!light) {
            shadow.maskFilter = MaskFilter.blur(BlurStyle.normal, lift * .5);
          }
          canvas.drawPath(path.shift(Offset(0, lift * .8)), shadow);
        }
        fill.shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [shade(color, .16), color, shade(color, -.16)],
        ).createShader(box);
        canvas.drawPath(path, fill);
        if (!light) {
          canvas.save();
          canvas.clipPath(path);
          _grain(canvas, box, shade(color, -.35).withValues(alpha: .3));
          canvas.restore();
        }
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = light ? 1.5 : 2.5
            ..color = shade(color, -.38),
        );
      case Finish.planet:
        if (!light) {
          canvas.drawPath(
            path,
            Paint()
              ..color = color.withValues(alpha: .35)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
          );
        }
        final colors = [shade(color, .4), color, shade(color, -.6)];
        // Round things get a shadowed side. Long ones would go mostly black.
        final round = box.longestSide < box.shortestSide * 1.7;
        fill.shader = round
            ? RadialGradient(
                center: const Alignment(-.45, -.5),
                radius: box.longestSide / box.shortestSide * .95,
                colors: colors,
                stops: const [0, .45, 1],
              ).createShader(box)
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [colors[0], color, shade(color, -.4)],
              ).createShader(box);
        canvas.drawPath(path, fill);
      case Finish.glass:
        if (lift > 0) {
          final shadow = Paint()..color = ink.withValues(alpha: .2);
          if (!light) {
            shadow.maskFilter = MaskFilter.blur(BlurStyle.normal, lift);
          }
          canvas.drawPath(path.shift(Offset(0, lift * .8)), shadow);
        }
        fill.shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            shade(color, .3).withValues(alpha: .78),
            color.withValues(alpha: .86),
            shade(color, .22).withValues(alpha: .92),
          ],
          stops: const [0, .6, 1],
        ).createShader(box);
        canvas.drawPath(path, fill);
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = light ? 1.5 : 2.5
            ..color = const Color(0xB3FFFFFF),
        );
        final glint = Rect.fromLTWH(
          box.left + box.width * .22,
          box.top + box.height * .13,
          box.width * .26,
          min(box.height * .13, box.width * .13),
        );
        canvas.drawOval(glint, Paint()..color = const Color(0xCCFFFFFF));
      case Finish.cutout:
        if (lift > 0) {
          canvas.drawPath(
            path.shift(Offset(lift * .35, lift * .6)),
            Paint()..color = ink.withValues(alpha: .2),
          );
        }
        canvas.drawPath(path, fill..color = color);
        final pencil = Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round;
        if (!light) {
          canvas.save();
          canvas.clipPath(path);
          pencil
            ..strokeWidth = 2
            ..color = shade(color, -.35).withValues(alpha: .22);
          // Shaded in with the side of a pencil, from the lower right.
          final reach = box.width + box.height;
          for (var d = reach * .62; d < reach; d += 8) {
            canvas.drawLine(
              Offset(box.left + d, box.top),
              Offset(box.left + d - box.height, box.bottom),
              pencil,
            );
          }
          canvas.restore();
        }
        // Two loose outlines, as if sketched quickly.
        canvas.drawPath(
          path,
          pencil
            ..strokeWidth = light ? 1.4 : 2
            ..color = ink.withValues(alpha: .8),
        );
        if (!light) {
          canvas.drawPath(
            path.shift(const Offset(1.4, -1.2)),
            pencil
              ..strokeWidth = 1.2
              ..color = ink.withValues(alpha: .4),
          );
        }
      case Finish.plain:
        canvas.drawPath(path, fill..color = color);
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = light ? 1.5 : 2.5
            ..color = ink,
        );
      case Finish.waxy:
        // Lit from inside, like wax around a flame.
        if (!light) {
          canvas.drawPath(
            path,
            Paint()
              ..color = const Color(0xFFFFA64D).withValues(alpha: .22)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
          );
        }
        fill.shader = RadialGradient(
          center: const Alignment(0, -.35),
          radius: .5 * (box.width + box.height) / box.shortestSide,
          colors: [
            Color.lerp(color, const Color(0xFFFFE3A8), .38)!,
            color,
            shade(color, -.42),
          ],
          stops: const [0, .5, 1],
        ).createShader(box);
        canvas.drawPath(path, fill);
      case Finish.leaf:
        _dropShadow(canvas, path, lift, light);
        fill.shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [shade(color, .24), color, shade(color, -.12)],
        ).createShader(box);
        canvas.drawPath(path, fill);
        if (!light) {
          canvas.save();
          canvas.clipPath(path);
          _veins(canvas, box, Colors.white.withValues(alpha: .25));
          canvas.restore();
        }
        _edge(canvas, path, shade(color, -.28), light ? 1.2 : 2);
      case Finish.frost:
        _dropShadow(canvas, path, lift, light);
        fill.shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [shade(color, .62), shade(color, .12), shade(color, .4)],
          stops: const [0, .55, 1],
        ).createShader(box);
        canvas.drawPath(path, fill);
        if (!light) {
          canvas.save();
          canvas.clipPath(path);
          // Flat faces, as if cut from a block.
          final face = Paint()..color = const Color(0x38FFFFFF);
          Offset at(double x, double y) =>
              Offset(box.left + box.width * x, box.top + box.height * y);
          for (final corners in [
            [at(0, 0), at(.62, 0), at(.28, 1), at(0, 1)],
            [at(.62, 0), at(1, .34), at(.46, .5)],
            [at(1, 1), at(.55, 1), at(.46, .5), at(1, .62)],
          ]) {
            canvas.drawPath(Path()..addPolygon(corners, true), face);
          }
          canvas.restore();
        }
        _edge(canvas, path, const Color(0xE6FFFFFF), light ? 1.5 : 3);
        _edge(canvas, path, shade(color, -.3).withValues(alpha: .5), 1);
      case Finish.metal:
        _dropShadow(canvas, path, lift, light);
        fill.shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            shade(color, .42),
            shade(color, -.12),
            shade(color, .22),
            shade(color, -.38),
          ],
          stops: const [0, .36, .58, 1],
        ).createShader(box);
        canvas.drawPath(path, fill);
        if (!light) {
          // A raised rim, with the path's own outline drawn twice.
          canvas.save();
          canvas.clipPath(path);
          _edge(canvas, path, shade(color, -.45), 11);
          _edge(canvas, path, shade(color, .3), 7);
          canvas.restore();
        }
        _edge(canvas, path, const Color(0xFF120B07), light ? 1.2 : 2);
      case Finish.stitched:
        _dropShadow(canvas, path, lift, light);
        canvas.drawPath(path, fill..color = color);
        if (light) return;
        canvas.save();
        canvas.clipPath(path);
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 16
            ..color = shade(color, -.3).withValues(alpha: .3)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
        );
        canvas.restore();
        _stitches(canvas, path, box, shade(color, .6));
      case Finish.halftone:
        if (lift > 0) {
          canvas.drawPath(
            path.shift(Offset(lift * .6, lift * .8)),
            Paint()..color = ink,
          );
        }
        canvas.drawPath(path, fill..color = color);
        if (!light) {
          canvas.save();
          canvas.clipPath(path);
          // Printed shading: dots that grow toward the lower right.
          final dot = Paint()..color = shade(color, -.28);
          final gap = max(9.0, box.shortestSide / 16);
          var odd = false;
          for (var y = box.top; y < box.bottom + gap; y += gap * .86) {
            odd = !odd;
            for (
              var x = box.left + (odd ? gap / 2 : 0);
              x < box.right + gap;
              x += gap
            ) {
              final across = (x - box.left) / box.width;
              final down = (y - box.top) / box.height;
              final grow = (across + down - .85) / 1.15;
              if (grow <= .05) continue;
              canvas.drawCircle(Offset(x, y), gap * .56 * min(1, grow), dot);
            }
          }
          canvas.drawOval(
            Rect.fromLTWH(
              box.left + box.width * .08,
              box.top + box.height * .07,
              min(box.width * .16, 44),
              min(box.height * .09, 15),
            ),
            Paint()..color = const Color(0xE6FFFFFF),
          );
          canvas.restore();
        }
        _edge(canvas, path, ink, light ? 2.2 : 3.6);
      case Finish.iced:
        _dropShadow(canvas, path, lift, light);
        canvas.drawPath(path, fill..color = color);
        if (!light) {
          canvas.save();
          canvas.clipPath(path);
          final rim = (box.shortestSide * .16).clamp(5.0, 22.0);
          _edge(canvas, path, shade(color, -.14), rim + 5);
          _edge(canvas, path, const Color(0xFFD9A066), rim);
          _sprinkles(canvas, box, rim);
          canvas.restore();
        }
        _edge(canvas, path, const Color(0xFFA86F3D), light ? 2 : 2.4);
      case Finish.chalked:
        // Filled with the board's own color first, so that shapes can overlap.
        canvas.drawPath(
          path,
          fill..color = Color.lerp(background[1], color, .3)!,
        );
        if (!light) {
          canvas.save();
          canvas.clipPath(path);
          final stroke = Paint()
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round
            ..color = color.withValues(alpha: .38);
          final reach = box.width + box.height;
          var i = 0;
          for (var d = 4.0; d < reach; d += 8, i++) {
            // Uneven, as quick shading is.
            final slip = sin(i * 2.4) * 3;
            canvas.drawLine(
              Offset(box.left + d + slip, box.top),
              Offset(box.left + d - box.height - slip, box.bottom),
              stroke,
            );
          }
          canvas.restore();
          _edge(
            canvas,
            path.shift(const Offset(1.6, 1.2)),
            color.withValues(alpha: .4),
            2,
          );
        }
        _edge(canvas, path, shade(color, .18), light ? 2 : 3.2);
      case Finish.haunted:
        // Lit from below, like a face over a torch.
        if (!light) {
          canvas.drawPath(
            path.shift(const Offset(0, 5)),
            Paint()
              ..color = color.withValues(alpha: .42)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
          );
        }
        fill.shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(color, background[1], .42)!,
            Color.lerp(color, background[1], .06)!,
            shade(color, .34),
          ],
          stops: const [0, .58, 1],
        ).createShader(box);
        canvas.drawPath(path, fill);
        if (!light) {
          canvas.save();
          canvas.clipPath(path);
          // Ribs, like a pumpkin's.
          final rib = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = background[0].withValues(alpha: .26);
          final tall = box.height > box.width * 1.6;
          for (final part in const [.0, .42, .78]) {
            canvas.drawOval(
              Rect.fromCenter(
                center: box.center,
                width: box.width * (tall ? 1.1 : part),
                height: box.height * (tall ? part : 1.1),
              ),
              rib,
            );
          }
          canvas.restore();
        }
        _edge(canvas, path, background[0], light ? 1.4 : 2.4);
      case Finish.striped:
        _dropShadow(canvas, path, lift, light);
        fill.shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [shade(color, .2), color, shade(color, -.12)],
        ).createShader(box);
        canvas.drawPath(path, fill);
        if (!light) {
          canvas.save();
          canvas.clipPath(path);
          _stripes(canvas, box, shade(color, -.62).withValues(alpha: .5));
          canvas.restore();
        }
        _edge(canvas, path, shade(color, -.55), light ? 1.4 : 2.4);
    }
  }

  void _dropShadow(Canvas canvas, Path path, double lift, bool light) {
    if (lift <= 0) return;
    final shadow = Paint()
      ..color = (dark ? Colors.black : ink).withValues(alpha: dark ? .45 : .24);
    if (!light) {
      shadow.maskFilter = MaskFilter.blur(BlurStyle.normal, lift * .7);
    }
    canvas.drawPath(path.shift(Offset(0, lift * .8)), shadow);
  }

  static void _edge(Canvas canvas, Path path, Color color, double width) =>
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width
          ..color = color,
      );

  /// A leaf's middle rib, with smaller ones branching off it.
  static void _veins(Canvas canvas, Rect box, Color color) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2
      ..color = color;
    final tall = box.height >= box.width;
    final along = tall ? box.height : box.width;
    final across = tall ? box.width : box.height;
    Offset at(double a, double b) => tall
        ? Offset(box.center.dx + b, box.bottom - a)
        : Offset(box.left + a, box.center.dy + b);
    canvas.drawLine(at(0, 0), at(along, 0), paint);
    paint.strokeWidth = 1.4;
    final gap = max(12.0, across * .26);
    for (var a = gap * .4; a < along; a += gap) {
      for (final side in const [-1, 1]) {
        canvas.drawLine(
          at(a, 0),
          at(a + across * .38, side * across * .5),
          paint,
        );
      }
    }
  }

  /// Thread running just inside the edge. Shrinking the outline toward its
  /// middle is close enough for simple shapes; detailed ones go without.
  static void _stitches(Canvas canvas, Path path, Rect box, Color color) {
    if (box.shortestSide < 26) return;
    const inset = 6.0;
    final squeeze = Matrix4.identity()
      ..translateByDouble(box.center.dx, box.center.dy, 0, 1)
      ..scaleByDouble(
        1 - 2 * inset / box.width,
        1 - 2 * inset / box.height,
        1,
        1,
      )
      ..translateByDouble(-box.center.dx, -box.center.dy, 0, 1);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2
      ..color = color;
    for (final line in path.transform(squeeze.storage).computeMetrics()) {
      final count = (line.length / 11).round().clamp(1, 60);
      final stride = line.length / count;
      for (var i = 0; i < count; i++) {
        canvas.drawPath(
          line.extractPath(i * stride, i * stride + stride * .55),
          paint,
        );
      }
    }
  }

  /// Sugar strands, scattered the same way every time so they don't flicker.
  static void _sprinkles(Canvas canvas, Rect box, double rim) {
    final random = Random(5);
    final inside = box.deflate(rim * .8);
    if (inside.shortestSide < 16) return;
    final count = (inside.width * inside.height / 1300).round().clamp(3, 30);
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.4;
    const colors = [
      Color(0xFFFFFFFF),
      Color(0xFFFF5C8A),
      Color(0xFFFFE27A),
      Color(0xFF5CC8F2),
    ];
    for (var i = 0; i < count; i++) {
      final at =
          inside.topLeft +
          Offset(
            random.nextDouble() * inside.width,
            random.nextDouble() * inside.height,
          );
      final way = Offset.fromDirection(random.nextDouble() * pi, 3.4);
      canvas.drawLine(at - way, at + way, paint..color = colors[i % 4]);
    }
  }

  /// A tiger's stripes: wedges reaching in from both sides.
  static void _stripes(Canvas canvas, Rect box, Color color) {
    final tall = box.height >= box.width;
    final along = tall ? box.height : box.width;
    final across = tall ? box.width : box.height;
    final gap = (across * .19).clamp(11.0, 44.0);
    final paint = Paint()..color = color;
    Offset at(double a, double b) =>
        box.topLeft + (tall ? Offset(b, a) : Offset(a, b));
    for (var i = 0; i * gap < along; i++) {
      final from = (i + .35) * gap;
      final left = i.isEven;
      final reach = across * (.4 + .14 * sin(i * 2.1));
      double side(double d) => left ? d : across - d;
      final root = at(from, side(-2));
      final tip = at(from + gap * .5, side(reach));
      final back = at(from + gap * .46, side(-2));
      final one = at(from + gap * .02, side(reach * .5));
      final two = at(from + gap * .62, side(reach * .5));
      canvas.drawPath(
        Path()
          ..moveTo(root.dx, root.dy)
          ..quadraticBezierTo(one.dx, one.dy, tip.dx, tip.dy)
          ..quadraticBezierTo(two.dx, two.dy, back.dx, back.dy),
        paint,
      );
    }
  }

  /// Wavy lines along the length of a piece of wood.
  static void _grain(Canvas canvas, Rect box, Color color) {
    final tall = box.height > box.width;
    final across = tall ? box.width : box.height;
    final along = tall ? box.height : box.width;
    final gap = max(7.0, across / 12);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = color;
    Offset place(double a, double b) =>
        box.topLeft + (tall ? Offset(b, a) : Offset(a, b));
    for (var i = 0; i * gap < across; i++) {
      final at = (i + .5) * gap;
      final bow = gap * 1.1 * sin(i * 2.3);
      final start = place(0, at);
      final one = place(along * .35, at + bow);
      final two = place(along * .65, at - bow);
      final end = place(along, at + bow * .4);
      canvas.drawPath(
        Path()
          ..moveTo(start.dx, start.dy)
          ..cubicTo(one.dx, one.dy, two.dx, two.dy, end.dx, end.dy),
        line,
      );
    }
  }

  /// Paints the scene behind everything.
  void paintBackdrop(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(box, Paint()..shader = backdrop.createShader(box));
    final random = Random(7);
    Offset anywhere() => Offset(
      random.nextDouble() * size.width,
      random.nextDouble() * size.height,
    );
    final paint = Paint();
    switch (finish) {
      case Finish.carved:
        // Planks.
        const plank = 150.0;
        for (var y = 0.0; y < size.height; y += plank) {
          final board = Rect.fromLTWH(0, y, size.width, plank);
          canvas.save();
          canvas.clipRect(board);
          _grain(canvas, board, ink.withValues(alpha: .07));
          canvas.restore();
          canvas.drawRect(
            Rect.fromLTWH(0, y, size.width, 2),
            paint..color = ink.withValues(alpha: .16),
          );
        }
      case Finish.planet:
        for (var i = 0; i < 110; i++) {
          canvas.drawCircle(
            anywhere(),
            .5 + random.nextDouble() * 1.3,
            paint
              ..color = Colors.white.withValues(
                alpha: .2 + random.nextDouble() * .6,
              ),
          );
        }
      case Finish.glass:
        for (var i = 0; i < 26; i++) {
          canvas.drawCircle(
            anywhere(),
            4 + random.nextDouble() * 16,
            paint
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = Colors.white.withValues(alpha: .35),
          );
        }
      case Finish.cutout:
        paint
          ..strokeWidth = 1
          ..color = palette[4].withValues(alpha: .2);
        for (var x = 26.0; x < size.width; x += 26) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
        }
        for (var y = 26.0; y < size.height; y += 26) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      case Finish.waxy:
        // Candles out of focus in a dark room.
        for (var i = 0; i < 16; i++) {
          final at = anywhere();
          final radius = 24 + random.nextDouble() * 70;
          final around = Rect.fromCircle(center: at, radius: radius);
          canvas.drawCircle(
            at,
            radius,
            Paint()
              ..shader = RadialGradient(
                colors: [
                  const Color(0xFFFFB35C).withValues(alpha: .16),
                  const Color(0x00FFB35C),
                ],
              ).createShader(around),
          );
        }
      case Finish.leaf:
        for (var i = 0; i < 22; i++) {
          final length = 30 + random.nextDouble() * 50;
          canvas.save();
          final at = anywhere();
          canvas.translate(at.dx, at.dy);
          canvas.rotate(random.nextDouble() * 2 * pi);
          canvas.drawPath(
            Path()
              ..quadraticBezierTo(length * .5, -length * .36, length, 0)
              ..quadraticBezierTo(length * .5, length * .36, 0, 0),
            paint..color = palette[3].withValues(alpha: .13),
          );
          canvas.restore();
        }
      case Finish.frost:
        paint
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.6
          ..color = Colors.white.withValues(alpha: .75);
        for (var i = 0; i < 20; i++) {
          final at = anywhere();
          final reach = 8 + random.nextDouble() * 18;
          final turn = random.nextDouble();
          for (var arm = 0; arm < 6; arm++) {
            final way = Offset.fromDirection(turn + arm * pi / 3, reach);
            canvas.drawLine(at, at + way, paint);
            for (final side in const [-.6, .6]) {
              final twig = Offset.fromDirection(
                way.direction + side,
                reach * .3,
              );
              canvas.drawLine(at + way * .6, at + way * .6 + twig, paint);
            }
          }
        }
      case Finish.metal:
        // Riveted plates.
        const plate = 170.0;
        final rivet = ink.withValues(alpha: .13);
        paint.color = Colors.black.withValues(alpha: .3);
        for (var y = 0.0; y < size.height; y += plate) {
          canvas.drawRect(Rect.fromLTWH(0, y, size.width, 2), paint);
          for (var x = 17.0; x < size.width; x += 34) {
            canvas.drawCircle(Offset(x, y + 14), 3, Paint()..color = rivet);
          }
        }
      case Finish.stitched:
        // Quilting.
        paint
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2
          ..color = ink.withValues(alpha: .1);
        for (var d = -size.height; d < size.width; d += 84) {
          for (var t = 0.0; t < size.height; t += 12) {
            canvas.drawLine(Offset(d + t, t), Offset(d + t + 6, t + 6), paint);
            final x = size.width - d - t;
            canvas.drawLine(Offset(x, t), Offset(x - 6, t + 6), paint);
          }
        }
      case Finish.halftone:
        // Rows of dots that fade out down the page.
        paint.color = Colors.white.withValues(alpha: .5);
        const gap = 20.0;
        for (var row = 0; row * gap < size.height; row++) {
          final radius = 7.5 * (1 - row * gap / size.height) + .5;
          for (var x = row.isEven ? 0.0 : gap / 2; x < size.width; x += gap) {
            canvas.drawCircle(Offset(x, row * gap), radius, paint);
          }
        }
      case Finish.iced:
        // A gingham tablecloth.
        const check = 34.0;
        paint.color = palette[0].withValues(alpha: .09);
        for (var x = 0.0; x < size.width; x += check * 2) {
          canvas.drawRect(Rect.fromLTWH(x, 0, check, size.height), paint);
        }
        for (var y = 0.0; y < size.height; y += check * 2) {
          canvas.drawRect(Rect.fromLTWH(0, y, size.width, check), paint);
        }
      case Finish.chalked:
        // Smudges left by the rubber.
        for (var i = 0; i < 12; i++) {
          final at = anywhere();
          final around = Rect.fromCircle(
            center: Offset.zero,
            radius: 60 + random.nextDouble() * 90,
          );
          canvas.save();
          canvas.translate(at.dx, at.dy);
          canvas.rotate(-.5);
          canvas.scale(1.7, .6);
          canvas.drawCircle(
            Offset.zero,
            around.width / 2,
            Paint()
              ..shader = RadialGradient(
                colors: [ink.withValues(alpha: .07), ink.withValues(alpha: 0)],
              ).createShader(around),
          );
          canvas.restore();
        }
      case Finish.haunted:
        final moon = Offset(size.width * .8, size.height * .16);
        final reach = size.shortestSide * .17;
        final halo = Rect.fromCircle(center: moon, radius: reach * 2.4);
        canvas.drawCircle(
          moon,
          reach * 2.4,
          Paint()
            ..shader = RadialGradient(
              colors: [const Color(0x40FFF0C2), const Color(0x00FFF0C2)],
            ).createShader(halo),
        );
        canvas.drawCircle(moon, reach, paint..color = const Color(0x8CFFE9B0));
        paint.color = const Color(0x8C0B0616);
        for (var i = 0; i < 9; i++) {
          final at = anywhere();
          final wing = 13 + random.nextDouble() * 15;
          final bat = Path()..moveTo(at.dx, at.dy);
          for (final side in const [1, -1]) {
            bat
              ..moveTo(at.dx, at.dy + wing * .3)
              ..lineTo(at.dx, at.dy - wing * .16)
              ..quadraticBezierTo(
                at.dx + side * wing * .6,
                at.dy - wing * .7,
                at.dx + side * wing * 1.5,
                at.dy - wing * .2,
              )
              ..quadraticBezierTo(
                at.dx + side * wing,
                at.dy - wing * .16,
                at.dx + side * wing * .85,
                at.dy + wing * .25,
              )
              ..quadraticBezierTo(
                at.dx + side * wing * .4,
                at.dy - wing * .06,
                at.dx,
                at.dy + wing * .3,
              );
          }
          canvas.drawPath(bat, paint);
        }
      case Finish.striped:
        // Big fronds, one over another.
        for (var i = 0; i < 16; i++) {
          final at = anywhere();
          final length = 90 + random.nextDouble() * 110;
          canvas.save();
          canvas.translate(at.dx, at.dy);
          canvas.rotate(random.nextDouble() * 2 * pi);
          final green = Color.lerp(background[0], palette[3], .22)!;
          paint
            ..strokeCap = StrokeCap.round
            ..color = green.withValues(alpha: .55);
          canvas.drawLine(
            Offset.zero,
            Offset(length, 0),
            paint..strokeWidth = 4,
          );
          for (var a = length * .12; a < length; a += length * .11) {
            final out = length * .42 * sin(pi * (a / length * .8 + .16));
            paint.strokeWidth = length * .062;
            for (final side in const [-1, 1]) {
              canvas.drawLine(
                Offset(a, 0),
                Offset(a + out * .55, side * out),
                paint,
              );
            }
          }
          canvas.restore();
        }
      default:
    }
  }

  /// Paints [path] as a recessed area, such as a track or an empty socket.
  void recess(Canvas canvas, Path path) {
    canvas.drawPath(path, Paint()..color = well);
    if (finish == Finish.chunky) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = ink,
      );
    }
  }

  void circle(
    Canvas canvas,
    Offset center,
    double radius,
    Color color, {
    double lift = 6,
    bool light = false,
  }) => solid(canvas, disc(center, radius), color, lift: lift, light: light);

  void label(
    Canvas canvas,
    String text,
    Offset center,
    double fontSize, {
    Color? color,
    double maxWidth = double.infinity,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Fredoka',
          fontWeight: FontWeight.w600,
          fontSize: fontSize,
          color: color ?? ink,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    painter.paint(canvas, center - painter.size.center(Offset.zero));
    painter.dispose();
  }
}

/// Lightens ([amount] > 0) or darkens ([amount] < 0) a color.
Color shade(Color color, double amount) => Color.lerp(
  color,
  amount > 0 ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
  amount.abs(),
)!;

Path disc(Offset center, double radius) =>
    Path()..addOval(Rect.fromCircle(center: center, radius: radius));

Path pill(Rect rect, [double? radius]) => Path()
  ..addRRect(
    RRect.fromRectAndRadius(
      rect,
      Radius.circular(radius ?? rect.shortestSide / 2),
    ),
  );
