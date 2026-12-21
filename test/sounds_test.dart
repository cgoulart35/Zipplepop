import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zipplepop/core/feel.dart';
import 'package:zipplepop/core/look.dart';
import 'package:zipplepop/core/settings.dart';

/// How loud a sound is at its loudest moment (decibels), and how bright (hertz).
(double, double) measure(Look look, Sfx sfx) {
  final file = File('assets/sounds/${look.name}/${sfx.name}.wav');
  final bytes = ByteData.sublistView(file.readAsBytesSync());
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
  return (
    10 * log(loudest) / ln10,
    44100 / pi * asin(min(1, sqrt(change / total) / 2)),
  );
}

void main() {
  for (final sfx in Sfx.values) {
    test('${sfx.name} suits every look', () {
      final (calmVolume, calmBrightness) = measure(Look.pastel, sfx);
      final volumes = <double>[];
      for (final look in Look.values) {
        if (look == Look.pastel) continue;
        final (volume, brightness) = measure(look, sfx);
        // Pastel is "soft and calm", so it is always the quietest.
        expect(calmVolume, lessThan(volume - 1.5), reason: look.name);
        // Mono and Candlelight are meant to be gentle too.
        if (look == Look.mono || look == Look.candle) continue;
        volumes.add(volume);
        const bright = {Look.candy, Look.neon, Look.retro};
        if (!bright.contains(look)) continue;
        expect(calmBrightness, lessThan(brightness * 1.2), reason: look.name);
      }
      // Changing looks shouldn't change the volume.
      expect(volumes.reduce(max) - volumes.reduce(min), lessThan(2));
    });
  }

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
