import 'package:material_ui/material_ui.dart';

import '../core/settings.dart';
import 'abacus.dart';
import 'accordion.dart';
import 'balloon.dart';
import 'beams.dart';
import 'beatgrid.dart';
import 'belt.dart';
import 'blob.dart';
import 'bonsai.dart';
import 'bowl.dart';
import 'bowling.dart';
import 'bubbles.dart';
import 'bubblewand.dart';
import 'camera.dart';
import 'cards.dart';
import 'chimes.dart';
import 'chopper.dart';
import 'claw.dart';
import 'coil.dart';
import 'compass.dart';
import 'cord.dart';
import 'cradle.dart';
import 'dandelion.dart';
import 'dice.dart';
import 'digger.dart';
import 'dolls.dart';
import 'dominoes.dart';
import 'drums.dart';
import 'flipboard.dart';
import 'flytrap.dart';
import 'gears.dart';
import 'gearstick.dart';
import 'glitter.dart';
import 'gyroscope.dart';
import 'hammer.dart';
import 'hedgehog.dart';
import 'holepunch.dart';
import 'hoops.dart';
import 'icing.dart';
import 'keys.dart';
import 'kinetic.dart';
import 'koi.dart';
import 'lava.dart';
import 'level.dart';
import 'liquid.dart';
import 'loom.dart';
import 'loops.dart';
import 'magnet.dart';
import 'maraca.dart';
import 'marblerun.dart';
import 'marbles.dart';
import 'marbling.dart';
import 'maze.dart';
import 'mirrors.dart';
import 'musicbox.dart';
import 'orb.dart';
import 'padlock.dart';
import 'peeler.dart';
import 'pegs.dart';
import 'pen.dart';
import 'phone.dart';
import 'pinball.dart';
import 'pingpong.dart';
import 'pipes.dart';
import 'plane.dart';
import 'plugboard.dart';
import 'popcorn.dart';
import 'pottery.dart';
import 'railway.dart';
import 'rainstick.dart';
import 'ratchet.dart';
import 'record.dart';
import 'register.dart';
import 'rings.dart';
import 'robot.dart';
import 'roulette.dart';
import 'safe.dart';
import 'sand.dart';
import 'scratch.dart';
import 'sequins.dart';
import 'skipping.dart';
import 'slidetiles.dart';
import 'slime.dart';
import 'snapband.dart';
import 'spinner.dart';
import 'stones.dart';
import 'strings.dart';
import 'suitcase.dart';
import 'switchboard.dart';
import 'tape.dart';
import 'textures.dart';
import 'toaster.dart';
import 'top.dart';
import 'umbrella.dart';
import 'velcro.dart';
import 'vending.dart';
import 'waxseal.dart';
import 'wheels.dart';
import 'window.dart';
import 'yoyo.dart';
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
  sand('Sand', 'Rake and smooth', Icons.waves_rounded, Sand.new),
  chimes('Chimes', 'Brush or sway', Icons.music_note_rounded, Chimes.new),
  orb('Orb', 'Hold and breathe', Icons.self_improvement_rounded, Orb.new),
  dominoes(
    'Dominoes',
    'Knock them down',
    Icons.view_column_rounded,
    Dominoes.new,
  ),
  pegs('Pegs', 'Drop and plink', Icons.change_history_rounded, Pegs.new),
  velcro('Velcro', 'Rip and stick', Icons.layers_rounded, Velcro.new),
  magnet('Magnet', 'Needles follow', Icons.near_me_rounded, Magnet.new),
  coil('Coil', 'Stretch and boing', Icons.all_inclusive_rounded, Coil.new),
  strings('Strings', 'Strum along', Icons.queue_music_rounded, Strings.new),
  abacus('Abacus', 'Slide and clack', Icons.linear_scale_rounded, Abacus.new),
  mirrors(
    'Mirrors',
    'Draw patterns',
    Icons.filter_vintage_rounded,
    Mirrors.new,
  ),
  drums('Drums', 'Tap a beat', Icons.album_rounded, Drums.new),
  lava('Lava', 'Warm and stir', Icons.local_fire_department_rounded, Lava.new),
  slime('Slime', 'Stretch and squish', Icons.water_rounded, Slime.new),
  tape('Tape', 'Peel and snap', Icons.album_outlined, Tape.new),
  pen('Pen', 'Click click click', Icons.edit_rounded, Pen.new),
  ratchet('Ratchet', 'Grip and click', Icons.build_rounded, Ratchet.new),
  yoyo('Yo-yo', 'Throw and catch', Icons.swipe_down_rounded, Yoyo.new),
  bowl('Singing bowl', 'Circle the rim', Icons.ramen_dining_rounded, Bowl.new),
  rainstick(
    'Rainstick',
    'Tip and trickle',
    Icons.grain_outlined,
    Rainstick.new,
  ),
  marbleRun(
    'Marble run',
    'Roll and return',
    Icons.route_rounded,
    MarbleRun.new,
  ),
  scratch('Scratch', 'Scrape it clean', Icons.brush_rounded, Scratch.new),
  padlock('Padlock', 'Slide, turn, clunk', Icons.key_rounded, Padlock.new),
  top('Spinning top', 'Flick and wobble', Icons.toys_rounded, Top.new),
  kinetic(
    'Kinetic sand',
    'Slice and squash',
    Icons.content_cut_rounded,
    Kinetic.new,
  ),
  belt(
    'Seat belt',
    'Pull, click, release',
    Icons.airline_seat_recline_normal_rounded,
    Belt.new,
  ),
  roulette(
    'Roulette',
    'Rattle and settle',
    Icons.donut_large_rounded,
    Roulette.new,
  ),
  level('Spirit level', 'Find the flat', Icons.straighten_rounded, Level.new),
  window('Rainy window', 'Wipe the fog', Icons.window_rounded, RainyWindow.new),
  maraca(
    'Maraca',
    'Shake, shake, shake',
    Icons.celebration_rounded,
    Maraca.new,
  ),
  snapBand(
    'Snap bracelet',
    'Straighten and slap',
    Icons.watch_rounded,
    SnapBand.new,
  ),
  bubbleWand(
    'Bubble wand',
    'Blow and pop',
    Icons.bubble_chart_outlined,
    BubbleWand.new,
  ),
  musicBox('Music box', 'Crank a lullaby', Icons.piano_rounded, MusicBox.new),
  maze(
    'Circle maze',
    'Roll to the middle',
    Icons.track_changes_rounded,
    Maze.new,
  ),
  pingPong(
    'Ping pong',
    'Keep it going',
    Icons.sports_tennis_rounded,
    PingPong.new,
  ),
  pinball(
    'Pinball',
    'Flip and bump',
    Icons.sports_esports_rounded,
    Pinball.new,
  ),
  bowling(
    'Bowling',
    'Flick and crash',
    Icons.sports_score_rounded,
    Bowling.new,
  ),
  hoops('Hoops', 'Flick and swish', Icons.sports_basketball_rounded, Hoops.new),
  dice('Dice', 'Shake and tumble', Icons.casino_rounded, Dice.new),
  slideTiles(
    'Slide tiles',
    'Push and clack',
    Icons.grid_view_rounded,
    SlideTiles.new,
  ),
  koi('Koi pond', 'Feed the fish', Icons.set_meal_rounded, Koi.new),
  balloon('Balloon', 'Puff and whizz', Icons.air_rounded, Balloon.new),
  gyroscope(
    'Gyroscope',
    'Rings in rings',
    Icons.threesixty_rounded,
    Gyroscope.new,
  ),
  peeler('Apple peeler', 'One long curl', Icons.eco_rounded, Peeler.new),
  chopper(
    'Veggie chopper',
    'Chop chop chop',
    Icons.flatware_rounded,
    Chopper.new,
  ),
  toaster(
    'Toaster',
    'Push, wait, pop',
    Icons.breakfast_dining_rounded,
    Toaster.new,
  ),
  popcorn('Popcorn', 'Hold until it pops', Icons.theaters_rounded, Popcorn.new),
  icing('Cake icing', 'Turn and squeeze', Icons.cake_rounded, Icing.new),
  hammer(
    'Hammer and nails',
    'Tap, tap, thunk',
    Icons.hardware_rounded,
    Hammer.new,
  ),
  holePunch(
    'Hole punch',
    'Crunch out shapes',
    Icons.interests_rounded,
    HolePunch.new,
  ),
  waxSeal('Wax seal', 'Pour and press', Icons.approval_rounded, WaxSeal.new),
  suitcase(
    'Suitcase',
    'Pack, squash, click',
    Icons.luggage_rounded,
    Suitcase.new,
  ),
  bonsai('Bonsai', 'Grow and snip', Icons.park_rounded, Bonsai.new),
  rotaryPhone(
    'Rotary phone',
    'Dial and whirr',
    Icons.dialpad_rounded,
    RotaryPhone.new,
  ),
  register(
    'Cash register',
    'Ka-ching',
    Icons.point_of_sale_rounded,
    Register.new,
  ),
  vending(
    'Vending machine',
    'Twist and clunk',
    Icons.local_drink_rounded,
    Vending.new,
  ),
  camera(
    'Instant camera',
    'Snap and shake',
    Icons.photo_camera_rounded,
    InstantCamera.new,
  ),
  gearStick(
    'Gear stick',
    'Clunk through gears',
    Icons.swap_calls_rounded,
    GearStick.new,
  ),
  plugBoard(
    'Plug board',
    'Plug in and glow',
    Icons.cable_rounded,
    PlugBoard.new,
  ),
  record(
    'Record player',
    'Spin and scratch',
    Icons.radio_rounded,
    RecordPlayer.new,
  ),
  flipBoard(
    'Flip board',
    'Clatter to new words',
    Icons.view_agenda_rounded,
    FlipBoard.new,
  ),
  umbrella('Umbrella', 'Pop it open', Icons.beach_access_rounded, Umbrella.new),
  beams('Light beams', 'Bounce the light', Icons.flare_rounded, LightBeams.new),
  pottery('Pottery wheel', 'Shape the clay', Icons.coffee_rounded, Pottery.new),
  loom('Loom', 'Weave a cloth', Icons.checkroom_rounded, Loom.new),
  marbling(
    'Ink marbling',
    'Swirl and print',
    Icons.palette_rounded,
    Marbling.new,
  ),
  loops(
    'Loop drawer',
    'Roll round loops',
    Icons.blur_circular_rounded,
    LoopDrawer.new,
  ),
  beatGrid('Beat grid', 'Build a beat', Icons.apps_rounded, BeatGrid.new),
  accordion(
    'Accordion',
    'Squeeze a tune',
    Icons.calendar_view_week_rounded,
    Accordion.new,
  ),
  railway('Toy railway', 'Draw the track', Icons.train_rounded, Railway.new),
  pipes('Pipes', 'Let it flow', Icons.plumbing_rounded, Pipes.new),
  stoneStack(
    'Stone stack',
    'Balance pebbles',
    Icons.terrain_rounded,
    StoneStack.new,
  ),
  cards(
    'Card shuffler',
    'Riffle and deal',
    Icons.style_rounded,
    CardShuffler.new,
  ),
  claw(
    'Claw machine',
    'Grab a prize',
    Icons.back_hand_rounded,
    ClawMachine.new,
  ),
  digger('Digger', 'Scoop and dump', Icons.agriculture_rounded, Digger.new),
  rings(
    'Water rings',
    'Pump and float',
    Icons.donut_small_rounded,
    WaterRings.new,
  ),
  skipping(
    'Skipping stones',
    'Skip across',
    Icons.landscape_rounded,
    SkippingStones.new,
  ),
  plane('Paper plane', 'Fold and fly', Icons.send_rounded, PaperPlane.new),
  robot(
    'Wind-up robot',
    'Wind and walk',
    Icons.smart_toy_rounded,
    WindUpRobot.new,
  ),
  dolls(
    'Nesting dolls',
    'Open and open',
    Icons.emoji_people_rounded,
    NestingDolls.new,
  ),
  dandelion('Dandelion', 'Blow the seeds', Icons.spa_rounded, Dandelion.new),
  flytrap('Flytrap', 'Snap!', Icons.pest_control_rounded, Flytrap.new),
  hedgehog('Hedgehog', 'Stroke gently', Icons.pets_rounded, Hedgehog.new);

  const Toy(this.title, this.hint, this.icon, this.build);

  final String title;
  final String hint;
  final IconData icon;
  final Widget Function({Key? key}) build;

  /// Toys to show: favorites in the player's order, then the rest.
  static List<Toy> shown(Settings settings) => [
    for (final name in settings.favorites) ?values.asNameMap()[name],
    ...values.where(
      (toy) => !settings.isFavorite(toy.name) && !settings.isHidden(toy.name),
    ),
  ];

  /// The toy after this one among those shown.
  Toy next(Settings settings) => _step(settings, 1);

  /// The toy before this one among those shown.
  Toy previous(Settings settings) => _step(settings, -1);

  Toy _step(Settings settings, int by) {
    final toys = shown(settings);
    if (toys.isEmpty) return this;
    final at = toys.indexOf(this);
    // A hidden toy isn't in the list, so start from its edge.
    if (at < 0) return by > 0 ? toys.first : toys.last;
    return toys[(at + by) % toys.length];
  }
}
