import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/scope.dart';
import '../toys/catalog.dart';

/// Shows one toy with as little around it as possible.
class ToyScreen extends StatefulWidget {
  const ToyScreen({super.key, required this.toy});

  final Toy toy;

  @override
  State<ToyScreen> createState() => _ToyScreenState();
}

class _ToyScreenState extends State<ToyScreen> {
  late Toy _toy = widget.toy;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final look = scope.look;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: look.backdrop),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back to all toys',
                      iconSize: 28,
                      color: look.ink,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    Expanded(
                      child: Text(
                        _toy.title,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: look.ink,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next toy: ${_toy.next.title}',
                      iconSize: 28,
                      color: look.ink,
                      onPressed: () {
                        scope.feel.play(Sfx.click);
                        setState(() => _toy = _toy.next);
                      },
                      icon: const Icon(Icons.skip_next_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(child: _toy.build(key: ValueKey(_toy))),
            ],
          ),
        ),
      ),
    );
  }
}
