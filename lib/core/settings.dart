import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'look.dart';

/// How strong vibrations are, from 0 to 1.
enum BuzzLevel {
  off('Off', 0),
  soft('Soft', .4),
  medium('Medium', .7),
  strong('Strong', 1);

  const BuzzLevel(this.title, this.strength);

  final String title;
  final double strength;
}

/// Player preferences. Stored only on this device.
class Settings extends ChangeNotifier {
  Settings(this._prefs)
    : _look = Look.values.asNameMap()[_prefs.getString('look')] ?? Look.candy,
      _sound = _prefs.getBool('sound') ?? true,
      _soundPack = Look.values.asNameMap()[_prefs.getString('soundPack')],
      _buzz =
          BuzzLevel.values.asNameMap()[_prefs.getString('buzz')] ??
          BuzzLevel.medium,
      _calm = _prefs.getBool('calm') ?? false;

  static Future<Settings> load() async => Settings(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {'look', 'sound', 'soundPack', 'buzz', 'calm'},
      ),
    ),
  );

  final SharedPreferencesWithCache _prefs;
  Look _look;
  bool _sound;
  Look? _soundPack;
  BuzzLevel _buzz;
  bool _calm;

  Look get look => _look;
  bool get sound => _sound;
  BuzzLevel get buzz => _buzz;

  /// The sounds picked by hand, or null to match the look.
  Look? get soundPack => _soundPack;

  /// The sounds to play.
  Look get sounds => _soundPack ?? _look;

  /// Reduces decorative motion. The system "reduce motion" setting also does.
  bool get calm => _calm;

  set look(Look value) {
    _look = value;
    _prefs.setString('look', value.name);
    notifyListeners();
  }

  set sound(bool value) {
    _sound = value;
    _prefs.setBool('sound', value);
    notifyListeners();
  }

  set soundPack(Look? value) {
    _soundPack = value;
    value == null
        ? _prefs.remove('soundPack')
        : _prefs.setString('soundPack', value.name);
    notifyListeners();
  }

  set buzz(BuzzLevel value) {
    _buzz = value;
    _prefs.setString('buzz', value.name);
    notifyListeners();
  }

  set calm(bool value) {
    _calm = value;
    _prefs.setBool('calm', value);
    notifyListeners();
  }
}
