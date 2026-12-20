import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// How a look renders solid shapes. This is what makes the looks feel like
/// different materials rather than recolored copies of each other.
enum Finish { glossy, glow, soft, chunky, carved, planet, glass, cutout, plain }

/// A complete visual style ("look") the player can pick.
enum Look {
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
      Finish.glow => 1.0,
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
