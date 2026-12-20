import 'package:material_ui/material_ui.dart';

/// How a look renders solid shapes. This is what makes the looks feel like
/// different materials rather than recolored copies of each other.
enum Finish { glossy, glow, soft, chunky }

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
