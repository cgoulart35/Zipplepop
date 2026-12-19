import 'package:material_ui/material_ui.dart';

import '../core/settings.dart';
import 'blob.dart';
import 'bubbles.dart';
import 'chimes.dart';
import 'compass.dart';
import 'cord.dart';
import 'cradle.dart';
import 'gears.dart';
import 'glitter.dart';
import 'keys.dart';
import 'liquid.dart';
import 'marbles.dart';
import 'orb.dart';
import 'safe.dart';
import 'sand.dart';
import 'sequins.dart';
import 'spinner.dart';
import 'switchboard.dart';
import 'textures.dart';
import 'wheels.dart';
import 'zipper.dart';

/// Every toy, in the order shown on the home screen.
///
/// To add one: create its file in this folder, then add it here.
enum Toy {
  bubbles('Bubbles', 'Pop them all', Icons.bubble_chart_rounded, Bubbles.new),
  zipper('Zipper', 'Zip and unzip', Icons.unfold_more_rounded, Zipper.new),
  switchboard(
    'Switches',
    'Click, flip, turn',
    Icons.toggle_on_rounded,
    Switchboard.new,
  ),
  spinner('Spinner', 'Flick and hold', Icons.cyclone_rounded, Spinner.new),
  blob('Blob', 'Poke and stretch', Icons.sentiment_satisfied_rounded, Blob.new),
  wheels('Wheels', 'Heavy momentum', Icons.view_week_rounded, Wheels.new),
  marbles('Marbles', 'Tilt to roll', Icons.scatter_plot_rounded, Marbles.new),
  compass('Compass', 'Turn around', Icons.explore_rounded, Compass.new),
  glitter('Glitter', 'Shake it up', Icons.auto_awesome_rounded, Glitter.new),
  cradle('Cradle', 'Swing and clack', Icons.workspaces_rounded, Cradle.new),
  textures(
    'Textures',
    'Feel with a finger',
    Icons.texture_rounded,
    Textures.new,
  ),
  gears('Gears', 'All turn together', Icons.settings_rounded, Gears.new),
  keys('Keys', 'Click and thock', Icons.keyboard_alt_rounded, Keys.new),
  liquid('Liquid', 'Tilt and slosh', Icons.water_drop_rounded, Liquid.new),
  cord(
    'Pull cord',
    'Yank and whirr',
    Icons.vertical_align_bottom_rounded,
    Cord.new,
  ),
  sequins('Sequins', 'Stroke to flip', Icons.grain_rounded, Sequins.new),
  safe('Safe', 'Crack it by feel', Icons.lock_rounded, Safe.new),
  sand('Sand', 'Rake and ripple', Icons.waves_rounded, Sand.new),
  chimes('Chimes', 'Brush or sway', Icons.music_note_rounded, Chimes.new),
  orb('Orb', 'Hold and breathe', Icons.self_improvement_rounded, Orb.new);

  const Toy(this.title, this.hint, this.icon, this.build);

  final String title;
  final String hint;
  final IconData icon;
  final Widget Function({Key? key}) build;

  /// Toys to show, favorites first.
  static List<Toy> shown(Settings settings) => [
    ...values.where((toy) => settings.isFavorite(toy.name)),
    ...values.where(
      (toy) => !settings.isFavorite(toy.name) && !settings.isHidden(toy.name),
    ),
  ];

  /// The toy after this one among those shown.
  Toy next(Settings settings) {
    final toys = shown(settings);
    if (toys.isEmpty) return this;
    return toys[(toys.indexOf(this) + 1) % toys.length];
  }
}
