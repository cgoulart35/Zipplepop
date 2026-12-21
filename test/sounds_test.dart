import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zipplepop/core/feel.dart';
import 'package:zipplepop/core/look.dart';
import 'package:zipplepop/core/settings.dart';

/// The look's own version of [sfx], or the chime it plays instead of a fanfare.
File soundOf(Look look, Sfx sfx) {
  final own = File(soundFile(look, sfx));
  if (own.existsSync() || sfx != Sfx.fanfare) return own;
  return File(soundFile(look, Sfx.chime));
}

/// How loud a sound is at its loudest moment (decibels), how bright (hertz),
/// and how loud it seems from a phone over its loudest 400 ms (decibels), as
/// tool/make_sounds.py measures it.
({double peak, double brightness, double heard}) measure(Look look, Sfx sfx) {
  final bytes = ByteData.sublistView(soundOf(look, sfx).readAsBytesSync());
  final samples = [
    for (var i = 44; i + 1 < bytes.lengthInBytes; i += 2)
      bytes.getInt16(i, Endian.little) / 32768,
  ];
  const width = 2205;
  var loudest = 0.0;
  for (var i = 0; i == 0 || i + width ~/ 2 < samples.length; i += width ~/ 2) {
    final power = samples.skip(i).take(width).fold(0.0, (a, s) => a + s * s);
    loudest = max(loudest, power / width);
  }
  var change = 0.0;
  var total = 0.0;
  for (var i = 1; i < samples.length; i++) {
    change += pow(samples[i] - samples[i - 1], 2);
    total += samples[i] * samples[i];
  }
  // A phone's speaker plays little below 450 Hz.
  final keep = exp(-2 * pi * 450 / 44100);
  var phone = samples;
  for (var pass = 0; pass < 2; pass++) {
    final out = <double>[];
    var last = 0.0, before = 0.0;
    for (final s in phone) {
      last = keep * (last + s - before);
      before = s;
      out.add(last);
    }
    phone = out;
  }
  const ear = 17640;
  final sums = [0.0];
  for (final s in phone) {
    sums.add(sums.last + s * s);
  }
  while (sums.length <= ear) {
    sums.add(sums.last);
  }
  var most = 0.0;
  for (var i = 0; i + ear < sums.length; i++) {
    most = max(most, sums[i + ear] - sums[i]);
  }
  return (
    peak: 10 * log(loudest) / ln10,
    brightness: 44100 / pi * asin(min(1, sqrt(change / total) / 2)),
    heard: 10 * log(most / ear + 1e-12) / ln10,
  );
}

double median(List<double> values) =>
    (values.toList()..sort())[values.length ~/ 2];

void main() {
  for (final sfx in Sfx.values) {
    test('${sfx.name} suits every look', () {
      final calm = measure(Look.pastel, sfx);
      final peaks = <double>[], heard = <double>[];
      for (final look in Look.values) {
        if (look == Look.pastel) continue;
        final sound = measure(look, sfx);
        // Mono and Candlelight are meant to be gentle too, but Pastel is
        // "soft and calm", so it is the quietest.
        if (look == Look.mono || look == Look.candle) {
          expect(calm.peak, lessThan(sound.peak - 1.5), reason: look.name);
          continue;
        }
        peaks.add(sound.peak);
        heard.add(sound.heard);
        const bright = {Look.candy, Look.neon, Look.retro};
        if (!bright.contains(look)) continue;
        expect(calm.brightness, lessThan(sound.brightness * 1.2));
      }
      expect(calm.peak, lessThan(median(peaks) - 3));
      // Changing looks shouldn't change the volume. A sound that rings or
      // booms on is turned down until it seems no louder than the rest, so
      // its peak may be a little lower, but never higher.
      expect(peaks.reduce(max) - median(peaks), lessThan(1));
      expect(median(peaks) - peaks.reduce(min), lessThan(6));
      expect(heard.reduce(max) - median(heard), lessThan(3.5));
    });
  }

  test('only some looks have a fanfare, and the rest use their chime', () {
    final own = {
      for (final look in Look.values)
        if (File(soundFile(look, Sfx.fanfare)).existsSync()) look,
    };
    expect(own, {
      Look.pirate,
      Look.west,
      Look.castle,
      Look.clay,
      Look.stadium,
      Look.farm,
    });
  });

  for (final hum in Hum.values) {
    test('${hum.name} ships as a full-length copy of its master', () {
      final master = ByteData.sublistView(
        File('tool/hum/${hum.name}.wav').readAsBytesSync(),
      );
      final shipped = File('assets/sounds/hum/${hum.name}.ogg')
          .readAsBytesSync();
      // The last Ogg page says how many samples there are in all.
      final last = String.fromCharCodes(shipped).lastIndexOf('OggS');
      final length = ByteData.sublistView(
        shipped,
        last + 6,
        last + 14,
      ).getInt64(0, Endian.little);
      expect(length, (master.lengthInBytes - 44) ~/ 2);
    });

    test('${hum.name} loops without a click', () {
      final bytes = ByteData.sublistView(
        File('tool/hum/${hum.name}.wav').readAsBytesSync(),
      );
      int sample(int i) => bytes.getInt16(44 + i * 2, Endian.little);
      final count = (bytes.lengthInBytes - 44) ~/ 2;
      var change = 0;
      for (var i = 1; i < count; i++) {
        change += (sample(i) - sample(i - 1)).abs();
      }
      final seam = (sample(0) - sample(count - 1)).abs();
      expect(seam, lessThan(change / count * 4));
    });

    test('${hum.name} never gets loud suddenly', () {
      final bytes = ByteData.sublistView(
        File('tool/hum/${hum.name}.wav').readAsBytesSync(),
      );
      final count = (bytes.lengthInBytes - 44) ~/ 2;
      // Average loudness of each tenth of a second.
      const width = 2205;
      final levels = [
        for (var i = 0; i + width <= count; i += width)
          sqrt(
            Iterable.generate(width, (n) {
                  final s = bytes.getInt16(44 + (i + n) * 2, Endian.little);
                  return s / 32768 * (s / 32768);
                }).reduce((a, b) => a + b) /
                width,
          ),
      ];
      expect(levels.reduce(max), lessThan(.25));
      // Thunder has to crack, but no louder than anything else gets.
      final most = hum == Hum.thunder ? .2 : .11;
      for (var i = 0; i < levels.length; i++) {
        final next = levels[(i + 1) % levels.length];
        expect(next - levels[i], lessThan(most), reason: 'at ${i / 10} s');
      }
    });
  }
}
