import 'package:material_ui/material_ui.dart';

import '../core/look.dart';
import '../core/scope.dart';

/// The current look's scenery, filling the space behind [child].
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      // Painted once and then reused, since it never moves.
      RepaintBoundary(
        child: CustomPaint(painter: _BackdropPainter(Scope.of(context).look)),
      ),
      child,
    ],
  );
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter(this.look);

  final Look look;

  @override
  void paint(Canvas canvas, Size size) => look.paintBackdrop(canvas, size);

  @override
  bool shouldRepaint(_BackdropPainter old) => old.look != look;
}
