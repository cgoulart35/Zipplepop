import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/scope.dart';
import '../core/settings.dart';
import 'backdrop.dart';

/// Explains pocket mode before starting it, since there is nothing to read
/// once the screen goes dark.
class PocketIntro extends StatelessWidget {
  const PocketIntro({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final look = scope.look;
    final settings = scope.settings;

    Widget line(IconData icon, String title, String text) => ListTile(
      leading: Icon(icon, color: look.ink, size: 30),
      title: Text(title),
      subtitle: Text(text),
    );

    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListTileTheme(
                data: ListTileThemeData(
                  textColor: look.ink,
                  titleTextStyle: TextStyle(
                    fontFamily: 'Fredoka',
                    color: look.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: 'Back to all toys',
                        iconSize: 28,
                        color: look.ink,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: Text(
                              'Pocket mode',
                              style: TextStyle(
                                color: look.ink,
                                fontSize: 32,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          line(
                            Icons.touch_app_rounded,
                            'The whole screen is one fidget',
                            'It goes dark. Use it by feel, hand in pocket.',
                          ),
                          line(
                            Icons.gesture_rounded,
                            'Tap, slide, circle or hold',
                            'Clicks, ridges, a ratchet and a slow heartbeat.',
                          ),
                          line(
                            Icons.logout_rounded,
                            'To leave',
                            'Hold two fingers still for two seconds.',
                          ),
                          if (Theme.of(context).platform ==
                              TargetPlatform.android)
                            line(
                              Icons.fullscreen_rounded,
                              'The first time',
                              'Android shows a full screen notice. Tap Got it. '
                                  'Swiping down will not leave pocket mode.',
                            ),
                          SwitchListTile(
                            title: const Text('Sound too'),
                            value: settings.pocketSound,
                            onChanged: (on) {
                              settings.pocketSound = on;
                              scope.feel.play(Sfx.clack, buzz: Buzz.medium);
                            },
                          ),
                          if (settings.buzz == BuzzLevel.off)
                            line(
                              Icons.warning_rounded,
                              'Vibration is off',
                              'Turn it on in settings, or there is nothing to feel.',
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(60),
                          textStyle: const TextStyle(
                            fontFamily: 'Fredoka',
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pushReplacement(
                          PageRouteBuilder<void>(
                            pageBuilder: (_, _, _) => const PocketScreen(),
                          ),
                        ),
                        child: const Text('Start'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Finger {
  _Finger(this.start) : at = start, corner = start;

  final Offset start;
  Offset at;

  /// Where the direction of travel was last measured.
  Offset corner;
  double? heading;

  /// How far it has turned in one direction without reversing.
  double turned = 0;
  double travel = 0;
}

/// A black screen played by feel. Nothing here draws while it is being used.
class PocketScreen extends StatefulWidget {
  const PocketScreen({super.key});

  /// How long two fingers must be held to leave.
  static const leaveSteps = 8;
  static const leaveStep = Duration(milliseconds: 250);

  @override
  State<PocketScreen> createState() => _PocketScreenState();
}

class _PocketScreenState extends State<PocketScreen> {
  static const _display = MethodChannel('zipplepop/display');

  Feel? _feel;

  final _fingers = <int, _Finger>{};
  Timer? _heartbeat;
  Timer? _echo;
  Timer? _leaving;
  Timer? _hintTimer;
  bool _hint = true;
  int _held = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_setDark(true));
    _hintTimer = Timer(
      const Duration(seconds: 8),
      () => setState(() => _hint = false),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_feel != null) return;
    final scope = Scope.of(context);
    _feel = scope.feel..hush(!scope.settings.pocketSound);
  }

  @override
  void dispose() {
    _feel?.hush(false);
    _heartbeat?.cancel();
    _echo?.cancel();
    _leaving?.cancel();
    _hintTimer?.cancel();
    unawaited(_setDark(false));
    super.dispose();
  }

  Future<void> _setDark(bool on) async {
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      ),
    );
    try {
      await _display.invokeMethod<void>('pocket', on);
    } on MissingPluginException {
      // Only Android can dim the screen and keep it awake so far.
    }
  }

  void _play(Sfx sfx, Buzz buzz, {double pitch = 1}) {
    final scope = Scope.of(context);
    scope.feel.play(
      sfx,
      buzz: buzz,
      pitch: pitch,
      silent: !scope.settings.pocketSound,
    );
  }

  void _down(PointerDownEvent event) {
    _fingers[event.pointer] = _Finger(event.localPosition);
    _play(Sfx.clack, Buzz.heavy);
    _restartHeartbeat();
    _cancelLeaving();
    if (_fingers.length == 2) _startLeaving();
  }

  void _move(PointerMoveEvent event) {
    final finger = _fingers[event.pointer];
    if (finger == null) return;
    final at = event.localPosition;
    finger.travel += (at - finger.at).distance;
    finger.at = at;
    if (_leaving != null && (at - finger.start).distance > 45) {
      _cancelLeaving();
    }

    final step = at - finger.corner;
    if (step.distance > 12) {
      final heading = step.direction;
      if (finger.heading case final before?) {
        final turn = atan2(sin(heading - before), cos(heading - before));
        // Doubling back or wiggling starts the count again.
        finger.turned = turn * finger.turned >= 0 && turn.abs() < 2
            ? finger.turned + turn
            : 0;
      }
      finger
        ..heading = heading
        ..corner = at;
    }

    // Circles feel like a heavy ratchet, straight slides like fine ridges.
    final circling = finger.turned.abs() > 4.5;
    if (finger.travel < (circling ? 42 : 20)) return;
    finger.travel = 0;
    _restartHeartbeat();
    circling
        ? _play(Sfx.clack, Buzz.heavy, pitch: 1.2)
        : _play(Sfx.tick, Buzz.light, pitch: .9);
  }

  void _up(PointerEvent event) {
    _fingers.remove(event.pointer);
    _cancelLeaving();
    if (_fingers.isEmpty) {
      _heartbeat?.cancel();
      _echo?.cancel();
      _play(Sfx.click, Buzz.light);
    }
  }

  /// While a finger rests, a slow double beat like a heart.
  void _restartHeartbeat() {
    _heartbeat?.cancel();
    _echo?.cancel();
    _heartbeat = Timer.periodic(const Duration(milliseconds: 1300), (_) {
      if (_leaving != null) return;
      _play(Sfx.thud, Buzz.heavy);
      _echo = Timer(
        const Duration(milliseconds: 260),
        () => _play(Sfx.thud, Buzz.medium, pitch: .85),
      );
    });
  }

  void _startLeaving() {
    _leaving = Timer.periodic(PocketScreen.leaveStep, (_) {
      setState(() => _held++);
      if (_held < PocketScreen.leaveSteps) {
        return _play(Sfx.tick, Buzz.medium, pitch: 1 + _held * .1);
      }
      _leave();
    });
  }

  void _cancelLeaving() {
    _leaving?.cancel();
    _leaving = null;
    if (_held > 0) setState(() => _held = 0);
  }

  void _leave() {
    _leaving?.cancel();
    _heartbeat?.cancel();
    _echo?.cancel();
    _play(Sfx.chime, Buzz.heavy);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // A pocket can easily swipe back by accident.
    canPop: false,
    child: Semantics(
      label: 'Pocket mode',
      button: true,
      onTapHint: 'leave pocket mode',
      onTap: _leave,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: ColoredBox(
          color: Colors.black,
          child: Center(
            child: ExcludeSemantics(
              child: _held > 0
                  ? SizedBox.square(
                      dimension: 120,
                      child: CircularProgressIndicator(
                        value: _held / PocketScreen.leaveSteps,
                        strokeWidth: 8,
                        color: const Color(0xFF8A7FA8),
                      ),
                    )
                  : AnimatedOpacity(
                      opacity: _hint ? 1 : 0,
                      duration: const Duration(milliseconds: 600),
                      child: const Padding(
                        padding: EdgeInsets.all(40),
                        child: Text(
                          'Hold two fingers still for two seconds to leave',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Fredoka',
                            color: Color(0xFFB8AED0),
                            fontSize: 22,
                            fontWeight: FontWeight.w400,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    ),
  );
}
