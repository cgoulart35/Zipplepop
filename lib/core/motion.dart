import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// A 3D sensor reading, with x to the right and y up the screen.
typedef Vec3 = ({double x, double y, double z});

const _display = MethodChannel('zipplepop/display');

/// Turns a reading from device axes into screen axes, given the number of
/// quarter turns the display is rotated (Android's `Display.getRotation`).
@visibleForTesting
Vec3 toScreen(double x, double y, double z, int quarterTurns) =>
    switch (quarterTurns % 4) {
      1 => (x: y, y: -x, z: z),
      2 => (x: -x, y: -y, z: z),
      3 => (x: -y, y: x, z: z),
      _ => (x: x, y: y, z: z),
    };

/// Tilt-compensated heading in radians clockwise from magnetic north, or null
/// when it cannot be worked out (free fall, or no usable magnetic field).
double? headingFrom(Vec3 gravity, Vec3 field) {
  final (x: ax, y: ay, z: az) = gravity;
  final (x: mx, y: my, z: mz) = field;
  final ex = my * az - mz * ay;
  final ey = mz * ax - mx * az;
  final ez = mx * ay - my * ax;
  final east = sqrt(ex * ex + ey * ey + ez * ez);
  final g = sqrt(ax * ax + ay * ay + az * az);
  if (east < 1 || g < 1) return null;
  final northY = (az * ex - ax * ez) / (g * east);
  return atan2(ey / east, northY);
}

/// Listens to the motion sensors while a toy is on screen.
///
/// Readings are used to move the toy and are never stored or sent anywhere.
class Motion {
  Motion({required this.onGravity, this.onField});

  final void Function(Vec3) onGravity;
  final void Function(Vec3)? onField;
  final _subscriptions = <StreamSubscription<Object>>[];
  Timer? _rotationTimer;
  int _rotation = 0;

  static bool get _lockUpright =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  void start() {
    if (_subscriptions.isNotEmpty) return;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _readRotation();
      _rotationTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _readRotation(),
      );
    }
    // iOS has no rotation lookup yet, so keep its sensor toys upright.
    if (_lockUpright) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
    _subscriptions.add(
      accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
          .listen(
            (e) => onGravity(toScreen(e.x, e.y, e.z, _rotation)),
            onError: _missing,
          ),
    );
    if (onField case final onField?) {
      _subscriptions.add(
        magnetometerEventStream(samplingPeriod: SensorInterval.gameInterval)
            .listen(
              (e) => onField(toScreen(e.x, e.y, e.z, _rotation)),
              onError: _missing,
            ),
      );
    }
  }

  void stop() {
    _rotationTimer?.cancel();
    if (_lockUpright) SystemChrome.setPreferredOrientations([]);
    for (final subscription in _subscriptions) {
      // Cancelling a sensor the device lacks reports an error; that is fine.
      subscription.cancel().ignore();
    }
    _subscriptions.clear();
  }

  // Every sensor toy also works by touch, so a missing sensor is not an error.
  void _missing(Object error) => debugPrint('Sensor unavailable: $error');

  Future<void> _readRotation() async {
    try {
      _rotation = await _display.invokeMethod<int>('rotation') ?? 0;
    } on PlatformException catch (error) {
      debugPrint('Rotation unavailable: $error');
    } on MissingPluginException {
      _rotationTimer?.cancel();
    }
  }
}
