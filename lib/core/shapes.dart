import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

/// Small pictures that fit in a circle of radius 1, for stamps and punches.
enum Emblem {
  star,
  heart,
  flower,
  moon,
  drop,
  paw,
  crown;

  Path get path => _paths[index];

  /// This picture at [center], [radius] big and turned by [angle].
  Path at(Offset center, double radius, [double angle = 0]) {
    final c = cos(angle) * radius, s = sin(angle) * radius;
    return path.transform(
      Float64List.fromList([
        ...[c, s, 0, 0],
        ...[-s, c, 0, 0],
        ...[0, 0, 1, 0],
        ...[center.dx, center.dy, 0, 1],
      ]),
    );
  }

  static final _paths = [for (final emblem in values) emblem._build()];

  Path _build() {
    Path circles(Iterable<(double, double, double)> all) => all.fold(
      Path(),
      (path, c) => Path.combine(
        PathOperation.union,
        path,
        Path()
          ..addOval(Rect.fromCircle(center: Offset(c.$1, c.$2), radius: c.$3)),
      ),
    );
    switch (this) {
      case star:
        return Path()..addPolygon([
          for (var i = 0; i < 10; i++)
            Offset.fromDirection(i * pi / 5 - pi / 2, i.isEven ? 1 : .5),
        ], true);
      case heart:
        return Path()
          ..moveTo(0, .92)
          ..cubicTo(-1.5, -.1, -.85, -1.15, 0, -.45)
          ..cubicTo(.85, -1.15, 1.5, -.1, 0, .92)
          ..close();
      case flower:
        return circles([
          (0, 0, .42),
          for (var i = 0; i < 5; i++)
            (
              .58 * cos(i * 2 * pi / 5 - pi / 2),
              .58 * sin(i * 2 * pi / 5 - pi / 2),
              .4,
            ),
        ]);
      case moon:
        return Path.combine(
          PathOperation.difference,
          circles([(-.05, 0, .95)]),
          circles([(.42, -.18, .76)]),
        );
      case drop:
        return Path()
          ..moveTo(0, -1)
          ..cubicTo(.3, -.4, .72, -.05, .72, .32)
          ..cubicTo(.72, 1.2, -.72, 1.2, -.72, .32)
          ..cubicTo(-.72, -.05, -.3, -.4, 0, -1)
          ..close();
      case paw:
        return circles([
          (0, .38, .46),
          (-.28, .52, .3),
          (.28, .52, .3),
          (-.7, -.06, .23),
          (-.27, -.5, .25),
          (.27, -.5, .25),
          (.7, -.06, .23),
        ]);
      case crown:
        return Path()..addPolygon(const [
          Offset(-.82, .66),
          Offset(-.95, -.5),
          Offset(-.42, .02),
          Offset(0, -.8),
          Offset(.42, .02),
          Offset(.95, -.5),
          Offset(.82, .66),
        ], true);
    }
  }
}
