import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/scope.dart';
import '../core/settings.dart';

Future<void> showSettings(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (_) => const _SettingsSheet(),
);

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final settings = scope.settings;

    Widget toggle(
      String title,
      String subtitle,
      bool value,
      ValueChanged<bool> onChanged,
    ) => SwitchListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      value: value,
      onChanged: (on) {
        onChanged(on);
        scope.feel.play(Sfx.clack, buzz: Buzz.medium);
      },
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Text('Looks', style: Theme.of(context).textTheme.titleLarge),
          ),
          RadioGroup<Look>(
            groupValue: settings.look,
            onChanged: (look) {
              if (look == null) return;
              settings.look = look;
              scope.feel.play(Sfx.pop, buzz: Buzz.medium);
            },
            child: Column(
              children: [
                for (final look in Look.values)
                  RadioListTile<Look>(
                    value: look,
                    title: Text(look.title),
                    subtitle: Text(look.blurb),
                    secondary: CustomPaint(
                      size: const Size(96, 34),
                      painter: _SwatchPainter(look),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 24),
          toggle(
            'Sound',
            'Pops, clicks and chimes',
            settings.sound,
            (on) => settings.sound = on,
          ),
          if (settings.sound)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final pack in [null, ...Look.values])
                    ChoiceChip(
                      label: Text(
                        pack == null ? 'Match look' : '${pack.title} sounds',
                      ),
                      selected: settings.soundPack == pack,
                      onSelected: (_) {
                        settings.soundPack = pack;
                        scope.feel.play(Sfx.chime, buzz: Buzz.medium);
                      },
                    ),
                ],
              ),
            ),
          const ListTile(
            title: Text('Vibration'),
            subtitle: Text(
              'Also needs touch vibration on in your phone settings',
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final level in BuzzLevel.values)
                  ChoiceChip(
                    label: Text(level.title),
                    selected: settings.buzz == level,
                    onSelected: (_) {
                      settings.buzz = level;
                      scope.feel.play(Sfx.clack, buzz: Buzz.heavy);
                    },
                  ),
              ],
            ),
          ),
          toggle(
            'Calm motion',
            'Less blur, drifting and twinkling',
            settings.calm,
            (on) => settings.calm = on,
          ),
        ],
      ),
    );
  }
}

class _SwatchPainter extends CustomPainter {
  const _SwatchPainter(this.look);

  final Look look;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawPath(
      pill(box, 12),
      Paint()..shader = look.backdrop.createShader(box),
    );
    for (var i = 0; i < 4; i++) {
      look.circle(
        canvas,
        Offset(size.width * (i + .75) / 4.5, size.height / 2 - 1),
        8,
        look.color(const [0, 2, 3, 4][i]),
        lift: 2,
        light: true,
      );
    }
  }

  @override
  bool shouldRepaint(_SwatchPainter old) => old.look != look;
}
