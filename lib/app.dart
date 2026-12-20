import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/feel.dart';
import 'core/scope.dart';
import 'core/settings.dart';
import 'screens/home_screen.dart';

const _calmPages = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: _FadePages(),
    TargetPlatform.iOS: _FadePages(),
  },
);

/// Screens fade in place instead of sliding or growing.
class _FadePages extends PageTransitionsBuilder {
  const _FadePages();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(opacity: animation, child: child);
}

class ZipplepopApp extends StatelessWidget {
  const ZipplepopApp({super.key, required this.settings, required this.feel});

  final Settings settings;
  final Feel feel;

  @override
  Widget build(BuildContext context) => Scope(
    settings: settings,
    feel: feel,
    child: Builder(
      builder: (context) {
        final look = Scope.of(context).look;
        final dark = look.brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
              ),
          child: MaterialApp(
            title: 'Zipplepop',
            debugShowCheckedModeBanner: false,
            theme: Scope.calmOf(context)
                ? look.theme.copyWith(pageTransitionsTheme: _calmPages)
                : look.theme,
            home: const HomeScreen(),
          ),
        );
      },
    ),
  );
}
