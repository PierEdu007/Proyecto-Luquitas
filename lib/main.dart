import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'store.dart';
import 'theme.dart';
import 'screens/captures.dart';
import 'screens/home.dart';
import 'screens/movements.dart';
import 'screens/onboarding.dart';
import 'screens/settings.dart';
import 'screens/transaction_form.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => LuquitasStore()..init(),
      child: const LuquitasApp(),
    ),
  );
}

/// Física iOS: rebote elástico al final del scroll y sin brillo overscroll
/// de Android, además de ocultar las barras de scroll por defecto.
class _IOSScrollBehavior extends ScrollBehavior {
  const _IOSScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}

class LuquitasApp extends StatelessWidget {
  const LuquitasApp({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LuquitasStore>();
    return MaterialApp(
      title: 'Luquitas',
      debugShowCheckedModeBanner: false,
      theme: luquitasLightTheme(),
      darkTheme: luquitasDarkTheme(),
      themeMode: store.themeMode,
      scrollBehavior: const _IOSScrollBehavior(),
      home: const _RootGate(),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LuquitasStore>();

    if (store.loading) {
      return Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: context.pageGradient),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.asset('assets/logo.png',
                      width: 96, height: 96, fit: BoxFit.cover),
                ),
                const SizedBox(height: 24),
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  store.errorMessage == null
                      ? 'Cargando Luquitas…'
                      : 'Error: ${store.errorMessage}',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!store.onboarded) {
      return const OnboardingScreen();
    }

    return const _Shell();
  }
}

class _Shell extends StatefulWidget {
  const _Shell();

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int _index = 0;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (i == _index) return;
    HapticFeedback.selectionClick();
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        i,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      setState(() => _index = i);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Separación respecto de la barra de estado/notificaciones de Android:
    // el contenido nunca debe quedar debajo de los iconos del sistema.
    final topInset = MediaQuery.of(context).padding.top;
    final pages = [
      KeyedSubtree(
        key: const PageStorageKey('tab-inicio'),
        child: HomeScreen(onGoToMovements: () => _go(1)),
      ),
      const KeyedSubtree(
        key: PageStorageKey('tab-movimientos'),
        child: MovementsScreen(),
      ),
      const KeyedSubtree(
        key: PageStorageKey('tab-capturas'),
        child: CapturesScreen(),
      ),
      const KeyedSubtree(
        key: PageStorageKey('tab-ajustes'),
        child: SettingsScreen(),
      ),
    ];

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: context.pageGradient),
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.only(top: topInset + 10, bottom: 92),
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (i) {
                    if (i != _index) setState(() => _index = i);
                  },
                  children: pages,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _BottomBar(
                index: _index,
                onTap: _go,
                onAdd: () async {
                  final changed = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => const TransactionFormScreen(),
                    ),
                  );
                  if (changed == true) _go(1);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.index,
    required this.onTap,
    required this.onAdd,
  });

  final int index;
  final ValueChanged<int> onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = const [
      (Icons.home, Icons.home_outlined, 'Inicio'),
      (Icons.receipt_long, Icons.receipt_long_outlined, 'Movimientos'),
      (Icons.document_scanner, Icons.document_scanner_outlined, 'Capturas'),
      (Icons.settings, Icons.settings_outlined, 'Ajustes'),
    ];

    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.surfaceContainer)),
      ),
      child: ClipRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            color: scheme.surfaceContainerLowest.withOpacity(0.82),
            child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: Row(
            children: [
              Expanded(child: _tab(context, 0, items[0])),
              Expanded(child: _tab(context, 1, items[1])),
              // Botón central de registro (degradado verde)
              Expanded(
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: context.primaryGradient,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.18),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          HapticFeedback.mediumImpact();
                          onAdd();
                        },
                        child: const SizedBox(
                          width: 52,
                          height: 52,
                          child: Icon(Icons.add,
                              color: Colors.white, size: 28),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(child: _tab(context, 2, items[2])),
              Expanded(child: _tab(context, 3, items[3])),
            ],
          ),
        ),
      ),
      ),
      ),
      ),
    );

    // (theme se usa vía _tab)
  }

  Widget _tab(BuildContext context, int i, (IconData, IconData, String) item) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = index == i;
    final color =
        selected ? scheme.primary : scheme.onSurfaceVariant;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => onTap(i),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(selected ? item.$1 : item.$2, size: 25, color: color),
            const SizedBox(height: 2),
            Text(
              item.$3,
              style: theme.textTheme.labelMedium?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
