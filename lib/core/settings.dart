import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'look.dart';

/// Player preferences. Stored only on this device.
class Settings extends ChangeNotifier {
  Settings(this._prefs)
    : _look = Look.values.asNameMap()[_prefs.getString('look')] ?? Look.candy,
      _sound = _prefs.getBool('sound') ?? true,
      _haptics = _prefs.getBool('haptics') ?? true,
      _calm = _prefs.getBool('calm') ?? false;

  static Future<Settings> load() async => Settings(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {'look', 'sound', 'haptics', 'calm'},
      ),
    ),
  );

  final SharedPreferencesWithCache _prefs;
  Look _look;
  bool _sound;
  bool _haptics;
  bool _calm;

  Look get look => _look;
  bool get sound => _sound;
  bool get haptics => _haptics;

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

  set haptics(bool value) {
    _haptics = value;
    _prefs.setBool('haptics', value);
    notifyListeners();
  }

  set calm(bool value) {
    _calm = value;
    _prefs.setBool('calm', value);
    notifyListeners();
  }
}
