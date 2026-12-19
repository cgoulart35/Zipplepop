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

  /// Describes the toy to screen readers.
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
    if (!step(min(dt, 1 / 30))) _ticker.stop();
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
          onPointerDown: (e) => down(e.pointer, e.localPosition),
          onPointerMove: (e) =>
              move(e.pointer, e.localPosition, e.localDelta, e.timeStamp),
          onPointerUp: (e) => up(e.pointer),
          onPointerCancel: (e) => up(e.pointer),
          child: RepaintBoundary(
            child: CustomPaint(
              size: size,
              painter: _ScenePainter(draw, _frame),
            ),
          ),
        ),
      );
    },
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
