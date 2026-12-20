import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'look.dart';

/// How strong vibrations are. Above 1 they also last longer.
enum BuzzLevel {
  off('Off', 0),
  soft('Soft', .45),
  medium('Medium', .75),
  strong('Strong', 1),
  max('Max', 1.6);

  const BuzzLevel(this.title, this.strength);

  final String title;
  final double strength;
}

/// Steady sounds that can play behind the toys.
enum Hum {
  // Weather and water, animals, cozy things, places and machines, music, then
  // plain noise from the brightest to the deepest.
  rain('Rain'),
  thunder('Thunder'),
  waves('Waves'),
  stream('Stream'),
  underwater('Underwater'),
  wind('Wind in the trees'),
  birds('Morning birds'),
  crickets('Night crickets'),
  frogs('Frog pond'),
  cowbells('Cowbells on a hillside'),
  purr('Purring cat'),
  heart('Heartbeat'),
  fire('Campfire'),
  cafe('Cozy café'),
  barber('Barber shop'),
  ship('Creaking ship'),
  carriage('Horse and carriage'),
  train('Steam train'),
  forge('Blacksmith'),
  sewing('Sewing machine'),
  clock('Ticking clock'),
  fan('Fan'),
  chimes('Wind chimes'),
  guitar('Slow guitar'),
  lofi('Lo-fi beat'),
  drift('Drifting notes'),
  white('White noise'),
  pink('Pink noise'),
  green('Green noise'),
  brown('Brown noise');

  const Hum(this.title);

  final String title;
}

/// Player preferences. Stored only on this device.
class Settings extends ChangeNotifier {
  Settings(this._prefs)
    : _look = Look.values.asNameMap()[_prefs.getString('look')] ?? Look.candy,
      _sound = _prefs.getBool('sound') ?? true,
      _soundPack = Look.values.asNameMap()[_prefs.getString('soundPack')],
      _buzz =
          BuzzLevel.values.asNameMap()[_prefs.getString('buzz')] ??
          BuzzLevel.strong,
      _favorites = {...?_prefs.getStringList('favorites')},
      _hidden = {...?_prefs.getStringList('hidden')},
      _hum = Hum.values.asNameMap()[_prefs.getString('hum')],
      _humVolume = (_prefs.getDouble('humVolume') ?? .5).clamp(0, 1),
      _pocketSound = _prefs.getBool('pocketSound') ?? false,
      _calm = _prefs.getBool('calm') ?? false;

  static Future<Settings> load() async => Settings(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {
          'look',
          'sound',
          'soundPack',
          'buzz',
          'calm',
          'favorites',
          'hidden',
          'pocketSound',
          'hum',
          'humVolume',
        },
      ),
    ),
  );

  final SharedPreferencesWithCache _prefs;
  Look _look;
  bool _sound;
  Look? _soundPack;
  BuzzLevel _buzz;
  bool _calm;
  bool _pocketSound;
  Hum? _hum;
  double _humVolume;
  final Set<String> _favorites;
  final Set<String> _hidden;

  Look get look => _look;
  bool get sound => _sound;
  BuzzLevel get buzz => _buzz;

  /// The sounds picked by hand, or null to match the look.
  Look? get soundPack => _soundPack;

  /// The sounds to play.
  Look get sounds => _soundPack ?? _look;

  /// Reduces decorative motion. The system "reduce motion" setting also does.
  bool get calm => _calm;

  /// The background sound, or null for none.
  Hum? get hum => _hum;
  double get humVolume => _humVolume;

  /// Whether pocket mode makes sounds as well as vibrating.
  bool get pocketSound => _pocketSound;

  /// Favorite toys in the player's order.
  Iterable<String> get favorites => _favorites;

  bool isFavorite(String toy) => _favorites.contains(toy);
  bool isHidden(String toy) => _hidden.contains(toy);

  /// A toy can be a favorite or hidden, but not both.
  void setFavorite(String toy, bool on) {
    on ? _favorites.add(toy) : _favorites.remove(toy);
    if (on) _hidden.remove(toy);
    _saveToys();
  }

  void setHidden(String toy, bool on) {
    on ? _hidden.add(toy) : _hidden.remove(toy);
    if (on) _favorites.remove(toy);
    _saveToys();
  }

  /// Puts a favorite where [target] is now, shifting the ones in between.
  void moveFavorite(String toy, String target) {
    final order = [..._favorites];
    final to = order.indexOf(target);
    if (toy == target || to < 0 || !order.remove(toy)) return;
    order.insert(to, toy);
    _favorites
      ..clear()
      ..addAll(order);
    _saveToys();
  }

  void _saveToys() {
    _prefs.setStringList('favorites', [..._favorites]);
    _prefs.setStringList('hidden', [..._hidden]);
    notifyListeners();
  }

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

  set hum(Hum? value) {
    _hum = value;
    value == null ? _prefs.remove('hum') : _prefs.setString('hum', value.name);
    notifyListeners();
  }

  set humVolume(double value) {
    _humVolume = value;
    _prefs.setDouble('humVolume', value);
    notifyListeners();
  }

  set pocketSound(bool value) {
    _pocketSound = value;
    _prefs.setBool('pocketSound', value);
    notifyListeners();
  }

  set calm(bool value) {
    _calm = value;
    _prefs.setBool('calm', value);
    notifyListeners();
  }
}
