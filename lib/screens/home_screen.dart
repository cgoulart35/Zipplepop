import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/scope.dart';
import '../toys/catalog.dart';
import 'settings_sheet.dart';
import 'toy_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Scope.of(context).look;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: look.backdrop),
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Zipplepop',
                              style: TextStyle(
                                color: look.ink,
                                fontSize: 34,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Looks and settings',
                            iconSize: 30,
                            color: look.ink,
                            onPressed: () => showSettings(context),
                            icon: const Icon(Icons.palette_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      8,
                      16,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 220,
                        mainAxisSpacing: 16,
                        crossAxisSpacing: 16,
                        // Leaves room for larger system text sizes.
                        mainAxisExtent: 126 + 54 * textScale,
                      ),
                      itemCount: Toy.values.length,
                      itemBuilder: (context, i) => _ToyCard(toy: Toy.values[i]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToyCard extends StatefulWidget {
  const _ToyCard({required this.toy});

  final Toy toy;

  @override
  State<_ToyCard> createState() => _ToyCardState();
}

class _ToyCardState extends State<_ToyCard> {
  bool _pressed = false;

  void _open() {
    Scope.of(context).feel.play(Sfx.pop, buzz: Buzz.medium);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        // Snapshots of the moving screen crash some graphics drivers.
        allowSnapshotting: false,
        builder: (_) => ToyScreen(toy: widget.toy),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final look = Scope.of(context).look;
    final toy = widget.toy;
    final color = look.color(toy.index);
    final onColor = color.computeLuminance() > .35 && look.finish != Finish.glow
        ? const Color(0xFF2A2440)
        : Colors.white;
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
        child: AnimatedScale(
          scale: _pressed ? .94 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: CustomPaint(
            painter: _CardPainter(look, color),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Icon(toy.icon, size: 72, color: onColor),
                  Text(
                    toy.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: onColor,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                  Text(
                    toy.hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: onColor, fontSize: 14, height: 1.2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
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
