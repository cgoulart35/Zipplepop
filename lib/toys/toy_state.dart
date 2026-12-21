import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/motion.dart';
import '../core/scope.dart';

/// Base for toys drawn on a canvas: handles sizing, multi-touch, the frame
/// loop and sensors, so each toy only contains its own behavior.
abstract class ToyState<T extends StatefulWidget> extends State<T>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _frame = _Frame();
  final random = Random();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  Motion? _motion;

  late Look look;
  late Feel feel;

  /// True when the player prefers less motion.
  bool calm = false;
  Size size = Size.zero;

  /// When the latest touch event happened, by the touch's own clock.
  Duration touchTime = Duration.zero;

  /// How quickly bouncing and wobbling should die down: [rate] normally, and
  /// much sooner when the player prefers less motion.
  double settle(double rate) => calm ? rate * 3 : rate;

  bool _touched = false;

  /// Says how to play. Shown until the first touch, and read by screen readers.
  String get semanticLabel;

  /// Override to receive sensor readings while the toy is visible.
  Motion? createMotion() => null;

  /// Called when the available space changes, before the next [draw].
  void layout() {}

  /// Advances the simulation. Return false once everything is at rest, so the
  /// frame loop can stop and save battery until the next [wake].
  bool step(double dt) => false;

  void draw(Canvas canvas);
  void down(int pointer, Offset at) {}
  void move(int pointer, Offset at, Offset delta, Duration time) {}
  void up(int pointer) {}

  /// Redraws, and restarts the frame loop if it had stopped.
  void wake() {
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
    _frame.bump();
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    // The first frame after waking takes no time, so nothing can have moved.
    // It isn't stepped: a toy would think whatever it had just set going had
    // already arrived, and a drawer starting to open would count as shut.
    if (dt > 0 && !step(min(dt, 1 / 30))) _ticker.stop();
    _frame.bump();
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _motion = createMotion()?..start();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = Scope.of(context);
    look = scope.look;
    feel = scope.feel;
    calm = Scope.calmOf(context);
    _frame.bump();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    state == AppLifecycleState.resumed ? _motion?.start() : _motion?.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _motion?.stop();
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.biggest != size && !constraints.biggest.isEmpty) {
        size = constraints.biggest;
        layout();
      }
      return Semantics(
        label: semanticLabel,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (!_touched) setState(() => _touched = true);
            touchTime = e.timeStamp;
            down(e.pointer, e.localPosition);
          },
          onPointerMove: (e) {
            touchTime = e.timeStamp;
            move(e.pointer, e.localPosition, e.localDelta, e.timeStamp);
          },
          onPointerUp: (e) {
            touchTime = e.timeStamp;
            up(e.pointer);
          },
          onPointerCancel: (e) {
            touchTime = e.timeStamp;
            up(e.pointer);
          },
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  size: size,
                  painter: _ScenePainter(draw, _frame),
                ),
              ),
              _Hint(text: semanticLabel, look: look, visible: !_touched),
            ],
          ),
        ),
      );
    },
  );
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text, required this.look, required this.visible});

  final String text;
  final Look look;
  final bool visible;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 250),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: look.background.first.withValues(alpha: .92),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: look.ink,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    ),
  );
}

class _Frame extends ChangeNotifier {
  void bump() => notifyListeners();
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.scene, Listenable frame) : super(repaint: frame);

  final void Function(Canvas) scene;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    scene(canvas);
  }

  @override
  bool shouldRepaint(_ScenePainter oldDelegate) => true;
}

/// Tracks how fast a finger is dragging, so a toy can keep going on release.
class Fling {
  double velocity = 0;
  Duration? _last;

  void reset() {
    velocity = 0;
    _last = null;
  }

  void add(double delta, Duration time) {
    final last = _last;
    _last = time;
    if (last == null) return;
    final dt = (time - last).inMicroseconds / 1e6;
    if (dt <= 0) return;
    // Trust the newest movement more the longer it has been since the last.
    final weight = 1 - exp(-dt / .03);
    velocity += (delta / dt - velocity) * weight;
  }
}

/// Wraps an angle to the range -pi..pi.
double wrapAngle(double angle) => atan2(sin(angle), cos(angle));

/// A shiny ball that looks the same in every look, so it stands out.
void steelBall(Canvas canvas, Offset at, double radius) {
  final box = Rect.fromCircle(center: at, radius: radius);
  canvas.drawOval(
    box.shift(const Offset(0, 3)),
    Paint()..color = Colors.black.withValues(alpha: .3),
  );
  canvas.drawOval(
    box,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.4, -.5),
        radius: 1.1,
        colors: [Colors.white, Color(0xFFC9D0DC), Color(0xFF6F7888)],
        stops: [0, .45, 1],
      ).createShader(box),
  );
}
