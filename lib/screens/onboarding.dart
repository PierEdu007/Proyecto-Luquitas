import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  int _page = 0;
  final Map<int, TextEditingController> _balanceControllers = {};
  final _apiKeyController = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final store = context.read<LuquitasStore>();
    for (final acc in store.accounts) {
      _balanceControllers[acc.id!] = TextEditingController(
        text: acc.initialBalance == 0
            ? ''
            : acc.initialBalance.toStringAsFixed(2),
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _apiKeyController.dispose();
    for (final c in _balanceControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    final store = context.read<LuquitasStore>();
    final balances = <int, double>{};
    _balanceControllers.forEach((id, controller) {
      final v = double.tryParse(controller.text.replaceAll(',', '.')) ?? 0;
      balances[id] = v;
    });
    await store.completeOnboarding(
      initialBalances: balances,
      geminiKey: _apiKeyController.text,
    );
    if (mounted) setState(() => _saving = false);
  }

  void _next() {
    if (_page < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = context.watch<LuquitasStore>();

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: context.pageGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (_page > 0)
                      TextButton.icon(
                        onPressed: () => _pageController.previousPage(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOut,
                        ),
                        icon: const Icon(Icons.chevron_left, size: 20),
                        label: const Text('Atrás'),
                      )
                    else
                      const SizedBox(width: 80),
                    Text(
                      _page == 1 ? 'Moneda: PEN (S/)' : '',
                      style: theme.textTheme.labelMedium
                          ?.copyWith(color: scheme.primary),
                    ),
                    TextButton(
                      onPressed: _saving ? null : _finish,
                      child: const Text('Omitir'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (i) => setState(() => _page = i),
                  children: [
                    _WelcomePage(theme: theme),
                    _AccountsPage(
                      theme: theme,
                      store: store,
                      controllers: _balanceControllers,
                    ),
                    _AiPage(theme: theme, controller: _apiKeyController),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(3, (i) {
                        final active = i == _page;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: active ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: active
                                ? scheme.primary
                                : scheme.outlineVariant,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    PrimaryGradientButton(
                      label: _page == 2
                          ? 'Empezar a usar Luquitas'
                          : _page == 1
                              ? 'Siguiente'
                              : 'Continuar',
                      icon: _page == 2 ? Icons.auto_awesome : null,
                      loading: _saving,
                      onPressed: _next,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({required this.theme});
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 128,
            height: 128,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: context.primaryGradient,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.12),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.all(4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset('assets/logo.png', fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            'Cada sol, bajo control.',
            textAlign: TextAlign.center,
            style: theme.textTheme.displayMedium,
          ),
          const SizedBox(height: 12),
          Text(
            'Tu dinero vive solo en tu celular. Registra ingresos, gastos y transferencias sin internet ni cuentas en la nube.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 28),
          GroupedList(
            children: [
              _HighlightRow(
                icon: Icons.cloud_off,
                color: const Color(0xFF004219),
                text: 'Funciona 100 % sin internet',
              ),
              _HighlightRow(
                icon: Icons.lock,
                color: const Color(0xFF006E0E),
                text: 'Privacidad local, sin rastreadores',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HighlightRow extends StatelessWidget {
  const _HighlightRow({
    required this.icon,
    required this.color,
    required this.text,
  });
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 16),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _AccountsPage extends StatelessWidget {
  const _AccountsPage({
    required this.theme,
    required this.store,
    required this.controllers,
  });

  final ThemeData theme;
  final LuquitasStore store;
  final Map<int, TextEditingController> controllers;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      children: [
        Text('Tus cuentas', style: theme.textTheme.displayMedium),
        const SizedBox(height: 8),
        Text(
          'Creamos tus 5 cuentas en soles. Puedes ingresar su saldo inicial ahora o dejarlo para después.',
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        GroupedList(
          children: [
            for (final acc in store.accounts)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(acc.name, style: theme.textTheme.titleMedium),
                    ),
                    Text('S/ ',
                        style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                    SizedBox(
                      width: 110,
                      child: TextField(
                        controller: controllers[acc.id],
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        textAlign: TextAlign.right,
                        decoration: const InputDecoration(
                          hintText: '0.00',
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _AiPage extends StatelessWidget {
  const _AiPage({required this.theme, required this.controller});
  final ThemeData theme;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = theme.colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: context.goldGradient,
          ),
          child: Icon(Icons.auto_awesome,
              size: 34, color: scheme.onSecondaryContainer),
        ),
        const SizedBox(height: 20),
        Text('IA bajo demanda', style: theme.textTheme.displayMedium),
        const SizedBox(height: 8),
        Text(
          'Para leer capturas de Yape o Plin y generar resúmenes, Luquitas usa tu clave gratuita de Google Gemini solo cuando tengas internet y lo pidas.',
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('API Key de Gemini (opcional)',
                  style: theme.textTheme.labelMedium),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                obscureText: true,
                decoration: const InputDecoration(
                  hintText: 'Pega tu clave aquí o agrégala luego en Ajustes',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Se guarda cifrada en el almacenamiento seguro del teléfono.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
