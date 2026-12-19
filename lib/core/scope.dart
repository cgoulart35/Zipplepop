import 'package:material_ui/material_ui.dart';

import 'feel.dart';
import 'look.dart';
import 'settings.dart';

/// Gives widgets access to settings, the current look and feedback, and
/// rebuilds them when a setting changes.
class Scope extends InheritedNotifier<Settings> {
  const Scope({
    super.key,
    required Settings settings,
    required this.feel,
    required super.child,
  }) : super(notifier: settings);

  final Feel feel;

  Settings get settings => notifier!;
  Look get look => settings.look;

  static Scope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Scope>()!;

  static bool calmOf(BuildContext context) =>
      of(context).settings.calm || MediaQuery.disableAnimationsOf(context);
}
