import 'package:material_ui/material_ui.dart';

import 'blob.dart';
import 'bubbles.dart';
import 'compass.dart';
import 'cradle.dart';
import 'glitter.dart';
import 'marbles.dart';
import 'spinner.dart';
import 'switchboard.dart';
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
  cradle('Cradle', 'Swing and clack', Icons.workspaces_rounded, Cradle.new);

  const Toy(this.title, this.hint, this.icon, this.build);

  final String title;
  final String hint;
  final IconData icon;
  final Widget Function({Key? key}) build;

  Toy get next => values[(index + 1) % values.length];
}
