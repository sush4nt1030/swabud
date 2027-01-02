import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/app_state.dart';
import 'ui/explore.dart';
import 'ui/home.dart';
import 'ui/me.dart';
import 'ui/nav.dart';
import 'ui/onboarding.dart';
import 'ui/saved.dart';
import 'ui/theme.dart';
import 'ui/tools.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  app.reminders.onOpen = openSlug;
  await app.init();
  // Coming back to the app fetches fresh listings if the last update is old.
  AppLifecycleListener(onResume: () {
    app.data.refreshIfStale();
    if (app.account.signedIn) app.saved.sync();
  });
  runApp(const SwabudApp());
}

class SwabudApp extends StatelessWidget {
  const SwabudApp({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app.settings,
        builder: (context, _) => MaterialApp(
          title: 'SWABUD',
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          scaffoldMessengerKey: messengerKey,
          theme: buildTheme(false),
          darkTheme: buildTheme(true),
          themeMode: switch (app.settings.theme) {
            'light' => ThemeMode.light,
            'system' => ThemeMode.system,
            _ => ThemeMode.dark,
          },
          home: app.settings.onboarded ? const Shell() : const OnboardingScreen(),
        ),
      );
}

class Shell extends StatelessWidget {
  const Shell({super.key});
  static const _screens = [HomeScreen(), ExploreScreen(), SavedScreen(), ToolsScreen(), MeScreen()];

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: currentTab,
        builder: (context, i, _) => PopScope(
          canPop: i == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) currentTab.value = 0;
          },
          child: Scaffold(
            body: IndexedStack(index: i, children: _screens),
            bottomNavigationBar: DecoratedBox(
              decoration: BoxDecoration(border: Border(top: BorderSide(color: context.sw.line))),
              child: NavigationBar(
                selectedIndex: i,
                onDestinationSelected: (n) {
                  if (n != i) tapFeedback();
                  currentTab.value = n;
                },
                destinations: [
                  const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
                  const NavigationDestination(
                      icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore_rounded), label: 'Explore'),
                  ListenableBuilder(
                    listenable: app.saved,
                    builder: (context, _) {
                      final n = app.saved.items.length;
                      return NavigationDestination(
                        icon: Badge(
                            isLabelVisible: n > 0,
                            label: Text('$n'),
                            backgroundColor: context.sw.crimson,
                            textColor: Colors.white,
                            child: const Icon(Icons.bookmark_border_rounded)),
                        selectedIcon: const Icon(Icons.bookmark_rounded),
                        label: 'Saved',
                      );
                    },
                  ),
                  const NavigationDestination(
                      icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'Tools'),
                  ListenableBuilder(
                    listenable: app.account,
                    builder: (context, _) => NavigationDestination(
                      icon: app.account.signedIn ? const Avatar(size: 26) : const Icon(Icons.person_outline_rounded),
                      selectedIcon: app.account.signedIn ? const Avatar(size: 28) : const Icon(Icons.person_rounded),
                      label: 'Me',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
