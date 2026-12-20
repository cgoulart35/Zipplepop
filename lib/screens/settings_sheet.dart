import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/install.dart';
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

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet();

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late final _version = sideloadedVersion();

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

    String packTitle(Look? pack) =>
        pack == null ? 'Match look' : '${pack.title} sounds';
    String humTitle(Hum? hum) => hum?.title ?? 'None';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Section(
            title: 'Look',
            choice: settings.look.title,
            child: RadioGroup<Look>(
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
                      visualDensity: VisualDensity.compact,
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
          ),
          toggle(
            'Sound',
            'Pops, clicks and chimes',
            settings.sound,
            (on) => settings.sound = on,
          ),
          if (settings.sound)
            _Section(
              title: 'Sound style',
              choice: packTitle(settings.soundPack),
              child: _Choices(
                values: [null, ...Look.values],
                selected: settings.soundPack,
                label: packTitle,
                onSelected: (pack) {
                  settings.soundPack = pack;
                  scope.feel.play(Sfx.chime, buzz: Buzz.medium);
                },
              ),
            ),
          _Section(
            title: 'Background sound',
            choice: humTitle(settings.hum),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Choices(
                  values: [null, ...Hum.values],
                  selected: settings.hum,
                  label: humTitle,
                  onSelected: (hum) {
                    settings.hum = hum;
                    scope.feel.play(Sfx.click, buzz: Buzz.medium);
                  },
                ),
                if (settings.hum != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        const Icon(Icons.volume_down_rounded),
                        Expanded(
                          child: Slider(
                            value: settings.humVolume,
                            min: .1,
                            label: 'Background volume',
                            semanticFormatterCallback: (value) =>
                                'Background volume ${(value * 100).round()}%',
                            onChanged: (value) => settings.humVolume = value,
                          ),
                        ),
                        const Icon(Icons.volume_up_rounded),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          _Section(
            title: 'Vibration',
            choice: settings.buzz.title,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Choices(
                  values: BuzzLevel.values,
                  selected: settings.buzz,
                  label: (level) => level.title,
                  onSelected: (level) {
                    settings.buzz = level;
                    scope.feel.play(Sfx.clack, buzz: Buzz.heavy);
                  },
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(
                    'Feel nothing? Check vibration in your phone settings',
                  ),
                ),
              ],
            ),
          ),
          toggle(
            'Calm motion',
            'Less bounce, wobble, blur and drifting',
            settings.calm,
            (on) => settings.calm = on,
          ),
          FutureBuilder(
            future: _version,
            builder: (context, snapshot) => switch (snapshot.data) {
              null => const SizedBox.shrink(),
              final version => ListTile(
                title: const Text('Check for updates'),
                subtitle: Text('You have $version. Opens GitHub'),
                trailing: const Icon(Icons.open_in_new_rounded),
                onTap: () {
                  scope.feel.play(Sfx.click, buzz: Buzz.medium);
                  openReleases().ignore();
                },
              ),
            },
          ),
        ],
      ),
    );
  }
}

/// A folded group of choices that shows the current one until it's opened.
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.choice,
    required this.child,
  });

  final String title;
  final String choice;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    key: PageStorageKey(title),
    title: Text(title),
    subtitle: Text(choice),
    shape: const Border(),
    children: [child],
  );
}

class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final value in values)
          ChoiceChip(
            label: Text(label(value)),
            selected: value == selected,
            onSelected: (_) => onSelected(value),
          ),
      ],
    ),
  );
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
