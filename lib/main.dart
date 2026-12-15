import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'data/store.dart';
import 'screens/body_screen.dart';
import 'screens/food_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/today_screen.dart';
import 'screens/twin_screen.dart';
import 'screens/workout_screen.dart';
import 'theme.dart';
import 'widgets/tour.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'tr_TR';
  await initializeDateFormatting('tr_TR');
  final store = TwinStore();
  await store.load();
  runApp(DijitalIkizApp(store: store));
}

class DijitalIkizApp extends StatelessWidget {
  final TwinStore store;
  const DijitalIkizApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Koçum',
      debugShowCheckedModeBanner: false,
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(minScaleFactor: 0.9, maxScaleFactor: 1.15),
        ),
        child: ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: child,
            ),
          ),
        ),
      ),
      home: ListenableBuilder(
        listenable: store,
        builder: (context, _) => store.profile == null
            ? ProfileScreen(store: store, firstRun: true)
            : Shell(store: store),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  final TwinStore store;
  const Shell({super.key, required this.store});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  int _tourStep = 0;

  void _goStep(int i) => setState(() {
    _tourStep = i;
    _tab = tourSteps[i].tab ?? 0;
  });

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final pages = [
      TodayScreen(store: s, openTwin: () => setState(() => _tab = 4)),
      BodyScreen(store: s),
      WorkoutScreen(store: s),
      FoodScreen(store: s),
      TwinScreen(store: s),
    ];
    final scaffold = Scaffold(
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            label: 'Bugün',
          ),
          NavigationDestination(
            icon: Icon(Icons.monitor_weight_outlined),
            label: 'Kilo',
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center),
            label: 'Spor',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_outlined),
            label: 'Beslenme',
          ),
          NavigationDestination(icon: Icon(Icons.auto_graph), label: 'Tahmin'),
        ],
      ),
    );
    if (s.tourDone) return scaffold;
    return Stack(
      children: [
        scaffold,
        TourOverlay(
          step: _tourStep,
          tabCount: pages.length,
          barHeight: 80 + MediaQuery.paddingOf(context).bottom,
          onNext: () => _tourStep == tourSteps.length - 1
              ? _endTour()
              : _goStep(_tourStep + 1),
          onBack: () => _goStep(_tourStep - 1),
          onSkip: _endTour,
        ),
      ],
    );
  }

  void _endTour() {
    setState(() => _tab = 0);
    widget.store.finishTour();
  }
}
