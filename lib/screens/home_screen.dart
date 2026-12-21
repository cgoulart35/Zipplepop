import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/scope.dart';
import '../toys/catalog.dart';
import 'backdrop.dart';
import 'pocket_screen.dart';
import 'settings_sheet.dart';
import 'toy_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// While editing, every toy is shown with buttons to star or hide it.
  bool _editing = false;

  /// What's typed in the search box, or null when not searching.
  String? _query;
  final _search = TextEditingController();

  void _setEditing(bool on) {
    Scope.of(context).feel.play(Sfx.click, buzz: Buzz.medium);
    setState(() => _editing = on);
  }

  void _setSearching(bool on) {
    Scope.of(context).feel.play(Sfx.click, buzz: Buzz.medium);
    _search.clear();
    setState(() => _query = on ? '' : null);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Every word typed must appear in the toy's name or what it does.
  static bool _matches(Toy toy, String query) {
    final text = '${toy.title} ${toy.hint}'.toLowerCase();
    return query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .every(text.contains);
  }

  Widget _searchBox(Look look) => TextField(
    controller: _search,
    autofocus: true,
    textInputAction: TextInputAction.search,
    onChanged: (text) => setState(() => _query = text),
    cursorColor: look.ink,
    style: TextStyle(
      color: look.ink,
      fontSize: 20,
      fontWeight: FontWeight.w600,
    ),
    decoration: InputDecoration(
      hintText: 'Find a toy',
      hintStyle: TextStyle(color: look.ink.withValues(alpha: .6)),
      prefixIcon: Icon(Icons.search_rounded, color: look.ink),
      filled: true,
      fillColor: look.ink.withValues(alpha: .08),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide.none,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final look = scope.look;
    final settings = scope.settings;
    final shown = Toy.shown(settings);
    final favorites = [
      for (final toy in shown)
        if (settings.isFavorite(toy.name)) toy,
    ];
    final others = [
      for (final toy in shown)
        if (!settings.isFavorite(toy.name)) toy,
    ];
    final query = _query;
    final found = query == null
        ? const <Toy>[]
        : [
            for (final toy in shown)
              if (_matches(toy, query)) toy,
          ];

    Widget heading(String text, {String? note}) => SliverPadding(
      padding: const EdgeInsets.fromLTRB(22, 12, 20, 0),
      sliver: SliverToBoxAdapter(
        child: Semantics(
          header: true,
          child: Text.rich(
            TextSpan(
              text: text,
              children: [
                if (note != null)
                  TextSpan(
                    text: '   $note',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
              ],
            ),
            style: TextStyle(
              color: look.ink,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );

    Widget grid(List<Toy> toys, {bool movable = false}) => SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 220,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          // Leaves room for larger system text sizes.
          mainAxisExtent: 126 + 54 * MediaQuery.textScalerOf(context).scale(1),
        ),
        itemCount: toys.length,
        itemBuilder: (context, i) => movable
            ? _MovableCard(
                key: ValueKey(toys[i]),
                toy: toys[i],
                before: i > 0 ? toys[i - 1] : null,
                after: i + 1 < toys.length ? toys[i + 1] : null,
              )
            : _ToyCard(
                key: ValueKey(toys[i]),
                toy: toys[i],
                editing: _editing,
                onLongPress: () => _setEditing(true),
              ),
      ),
    );

    Widget button(String tooltip, IconData icon, VoidCallback onPressed) =>
        IconButton(
          tooltip: tooltip,
          iconSize: 30,
          color: look.ink,
          onPressed: onPressed,
          icon: Icon(icon),
        );

    return PopScope(
      // Back leaves editing before it leaves the app.
      canPop: !_editing && query == null,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        if (_editing) {
          _setEditing(false);
        } else {
          _setSearching(false);
        }
      },
      child: Scaffold(
        body: Backdrop(
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
                      sliver: SliverToBoxAdapter(
                        child: Row(
                          children: [
                            if (query != null)
                              Expanded(child: _searchBox(look))
                            else
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    _editing ? 'Star or hide' : 'Zipplepop',
                                    style: TextStyle(
                                      color: look.ink,
                                      fontSize: 34,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            if (_editing)
                              button(
                                'Done',
                                Icons.check_rounded,
                                () => _setEditing(false),
                              )
                            else if (query != null)
                              button(
                                'Stop searching',
                                Icons.close_rounded,
                                () => _setSearching(false),
                              )
                            else ...[
                              button(
                                'Find a toy',
                                Icons.search_rounded,
                                () => _setSearching(true),
                              ),
                              button(
                                'Pocket mode',
                                Icons.touch_app_rounded,
                                () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const PocketIntro(),
                                  ),
                                ),
                              ),
                              button(
                                'Choose favorites and hide toys',
                                Icons.star_outline_rounded,
                                () => _setEditing(true),
                              ),
                              button(
                                'Looks and settings',
                                Icons.palette_rounded,
                                () => showSettings(context),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (_editing)
                      grid(Toy.values)
                    else if (query != null) ...[
                      grid(found),
                      if (found.isEmpty && query.trim().isNotEmpty)
                        heading(
                          'No toy matches that.',
                          note:
                              Toy.values.any(
                                (toy) =>
                                    settings.isHidden(toy.name) &&
                                    _matches(toy, query),
                              )
                              ? 'Hidden toys are left out.'
                              : null,
                        ),
                    ] else ...[
                      if (favorites.isNotEmpty) ...[
                        heading(
                          'Favorites',
                          note: favorites.length > 1
                              ? 'Hold and drag to reorder'
                              : null,
                        ),
                        grid(favorites, movable: favorites.length > 1),
                        if (others.isNotEmpty) heading('More toys'),
                      ],
                      if (others.isNotEmpty) grid(others),
                      if (shown.isEmpty)
                        heading(
                          'Every toy is hidden. Tap the star to pick some.',
                        ),
                    ],
                    SliverPadding(
                      padding: EdgeInsets.only(
                        bottom: 18 + MediaQuery.paddingOf(context).bottom,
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

/// A favorite that can be held and dragged onto another to take its place.
class _MovableCard extends StatelessWidget {
  const _MovableCard({
    super.key,
    required this.toy,
    required this.before,
    required this.after,
  });

  final Toy toy;
  final Toy? before;
  final Toy? after;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    void move(Toy from, Toy to) {
      scope.settings.moveFavorite(from.name, to.name);
      scope.feel.play(Sfx.clack, buzz: Buzz.heavy);
    }

    final card = _ToyCard(toy: toy, editing: false);
    return Semantics(
      // Dragging is hard with a screen reader, so it gets plain actions.
      customSemanticsActions: {
        if (before case final before?)
          const CustomSemanticsAction(label: 'Move earlier'): () =>
              move(toy, before),
        if (after case final after?)
          const CustomSemanticsAction(label: 'Move later'): () =>
              move(toy, after),
      },
      child: LayoutBuilder(
        builder: (context, constraints) => DragTarget<Toy>(
          onWillAcceptWithDetails: (details) {
            if (details.data == toy) return false;
            scope.feel.play(Sfx.tick, buzz: Buzz.medium);
            return true;
          },
          onAcceptWithDetails: (details) => move(details.data, toy),
          builder: (context, coming, _) => LongPressDraggable<Toy>(
            data: toy,
            onDragStarted: () => scope.feel.play(Sfx.pop, buzz: Buzz.heavy),
            hapticFeedbackOnStart: false,
            feedback: Material(
              type: MaterialType.transparency,
              child: SizedBox.fromSize(
                size: constraints.biggest,
                child: Opacity(
                  opacity: .9,
                  child: Transform.scale(scale: 1.05, child: card),
                ),
              ),
            ),
            childWhenDragging: Opacity(opacity: .3, child: card),
            child: AnimatedScale(
              scale: coming.isEmpty ? 1 : .88,
              duration: const Duration(milliseconds: 130),
              child: card,
            ),
          ),
        ),
      ),
    );
  }
}

class _ToyCard extends StatefulWidget {
  const _ToyCard({
    super.key,
    required this.toy,
    required this.editing,
    this.onLongPress,
  });

  final Toy toy;
  final bool editing;
  final VoidCallback? onLongPress;

  @override
  State<_ToyCard> createState() => _ToyCardState();
}

class _ToyCardState extends State<_ToyCard> {
  bool _pressed = false;

  void _open() {
    Scope.of(context).feel.play(Sfx.pop, buzz: Buzz.medium);
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => ToyScreen(toy: widget.toy)));
  }

  @override
  Widget build(BuildContext context) {
    final look = Scope.of(context).look;
    final toy = widget.toy;
    final color = look.color(toy.index);
    final onColor = look.on(color);

    Widget line(String text, double fontSize, FontWeight weight) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: onColor,
        fontSize: fontSize,
        fontWeight: weight,
        height: 1.2,
      ),
    );

    final card = CustomPaint(
      painter: _CardPainter(look, color),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            if (widget.editing)
              _EditButtons(toy: toy, color: onColor)
            else
              Icon(toy.icon, size: 72, color: onColor),
            line(toy.title, 20, FontWeight.w600),
            if (!widget.editing) line(toy.hint, 14, FontWeight.w400),
          ],
        ),
      ),
    );
    if (widget.editing) {
      final hidden = Scope.of(context).settings.isHidden(toy.name);
      return Opacity(opacity: hidden ? .45 : 1, child: card);
    }
    return Semantics(
      button: true,
      label: '${toy.title}. ${toy.hint}',
      excludeSemantics: true,
      onTap: _open,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: _open,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _pressed && !Scope.calmOf(context) ? .94 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: card,
        ),
      ),
    );
  }
}

class _EditButtons extends StatelessWidget {
  const _EditButtons({required this.toy, required this.color});

  final Toy toy;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final settings = scope.settings;
    final favorite = settings.isFavorite(toy.name);
    final hidden = settings.isHidden(toy.name);

    Widget button(String tooltip, IconData icon, VoidCallback change) =>
        IconButton(
          tooltip: tooltip,
          iconSize: 38,
          color: color,
          onPressed: () {
            change();
            scope.feel.play(Sfx.clack, buzz: Buzz.medium);
          },
          icon: Icon(icon),
        );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        button(
          favorite
              ? 'Remove ${toy.title} from favorites'
              : 'Add ${toy.title} to favorites',
          favorite ? Icons.star_rounded : Icons.star_outline_rounded,
          () => settings.setFavorite(toy.name, !favorite),
        ),
        button(
          hidden ? 'Show ${toy.title}' : 'Hide ${toy.title}',
          hidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
          () => settings.setHidden(toy.name, !hidden),
        ),
      ],
    );
  }
}

class _CardPainter extends CustomPainter {
  const _CardPainter(this.look, this.color);

  final Look look;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => look.solid(
    canvas,
    pill(Rect.fromLTWH(0, 0, size.width, size.height - 6), 28),
    color,
  );

  @override
  bool shouldRepaint(_CardPainter old) =>
      old.look != look || old.color != color;
}
