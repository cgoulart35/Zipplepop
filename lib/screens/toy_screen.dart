import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/scope.dart';
import '../toys/catalog.dart';
import 'backdrop.dart';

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
    final settings = scope.settings;
    final next = _toy.next(settings);
    final previous = _toy.previous(settings);
    void open(Toy toy) {
      scope.feel.play(Sfx.click);
      setState(() => _toy = toy);
    }

    final favorite = settings.isFavorite(_toy.name);
    return Scaffold(
      body: Backdrop(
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
                      // Not an arrow, which would look like the one beside it.
                      icon: const Icon(Icons.apps_rounded),
                    ),
                    IconButton(
                      tooltip: 'Previous toy: ${previous.title}',
                      iconSize: 28,
                      color: look.ink,
                      onPressed: () => open(previous),
                      icon: const Icon(Icons.skip_previous_rounded),
                    ),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _toy.title,
                          style: TextStyle(
                            color: look.ink,
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: favorite
                          ? 'Remove from favorites'
                          : 'Add to favorites',
                      iconSize: 28,
                      color: look.ink,
                      onPressed: () {
                        settings.setFavorite(_toy.name, !favorite);
                        scope.feel.play(Sfx.pop, buzz: Buzz.medium);
                      },
                      icon: Icon(
                        favorite
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next toy: ${next.title}',
                      iconSize: 28,
                      color: look.ink,
                      onPressed: () => open(next),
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
