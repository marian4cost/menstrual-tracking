import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/theme/app_theme.dart';
import 'presentation/providers/cycle_providers.dart';
import 'presentation/screens/analytics_screen.dart';
import 'presentation/screens/calendar_screen.dart';
import 'presentation/screens/home_screen.dart';
import 'presentation/screens/onboarding_screen.dart';
import 'presentation/screens/settings_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  runApp(const ProviderScope(child: LumeApp()));
}

class LumeApp extends StatelessWidget {
  const LumeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Lume',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    locale: const Locale('pt', 'BR'),
    supportedLocales: const [Locale('pt', 'BR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const _AppGate(),
  );
}

class _AppGate extends ConsumerWidget {
  const _AppGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(cycleDataProvider)
      .when(
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (_, _) => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('O Lume não conseguiu ler seu diário.'),
                  TextButton(
                    onPressed: () => ref.invalidate(cycleDataProvider),
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (data) => data.profile == null
            ? const OnboardingScreen()
            : const _MainScaffold(),
      );
}

class _MainScaffold extends StatefulWidget {
  const _MainScaffold();

  @override
  State<_MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<_MainScaffold>
    with SingleTickerProviderStateMixin {
  final _calendar = GlobalKey<CalendarScreenState>();
  late final _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );
  int _tab = 0;

  void _selectTab(int tab) {
    if (tab == _tab) return;
    HapticFeedback.selectionClick();
    setState(() => _tab = tab);
    if (!MediaQuery.disableAnimationsOf(context)) _entrance.forward(from: 0);
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 54,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircleAvatar(
            radius: 16,
            backgroundColor: AppTheme.plum,
            child: Icon(Icons.brightness_3, color: AppTheme.peach, size: 17),
          ),
          const SizedBox(width: 9),
          Text('Lume', style: Theme.of(context).textTheme.titleLarge),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Configurações e sobre',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
          ),
          icon: const Icon(Icons.tune),
        ),
        const SizedBox(width: 7),
      ],
    ),
    body: SafeArea(
      top: false,
      bottom: false,
      child: FadeTransition(
        opacity: _entrance.drive(Tween(begin: .68, end: 1.0)),
        child: IndexedStack(
          index: _tab,
          children: [
            HomeScreen(
              onEditPeriod: (date) {
                _calendar.currentState?.startPeriodEdit(date);
                _selectTab(1);
              },
              onOpenAnalytics: () => _selectTab(2),
            ),
            CalendarScreen(key: _calendar),
            const AnalyticsScreen(),
          ],
        ),
      ),
    ),
    bottomNavigationBar: _FloatingNavigation(
      currentTab: _tab,
      onSelect: _selectTab,
    ),
  );
}

class _FloatingNavigation extends StatelessWidget {
  const _FloatingNavigation({required this.currentTab, required this.onSelect});

  final int currentTab;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.fromLTRB(16, 3, 16, 10),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [AppTheme.softShadow],
      ),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: const BorderSide(color: AppTheme.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: NavigationBar(
          animationDuration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          selectedIndex: currentTab,
          onDestinationSelected: onSelect,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today),
              label: 'Hoje',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: 'Calendário',
            ),
            NavigationDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights),
              label: 'Análises',
            ),
          ],
        ),
      ),
    ),
  );
}
