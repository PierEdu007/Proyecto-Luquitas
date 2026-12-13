import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/gemini_service.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'categories_accounts.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _editApiKey(BuildContext context) async {
    final store = context.read<LuquitasStore>();
    final ctrl = TextEditingController(text: store.apiKey ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('API Key de Gemini'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pega tu clave gratuita de Google AI Studio. Se guarda cifrada en el almacenamiento seguro del teléfono y solo se usa cuando pides IA con internet.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: ctrl,
              obscureText: true,
              decoration: const InputDecoration(
                hintText: 'AIza…',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (saved == true) {
      final key = ctrl.text.trim();
      if (key.isEmpty) {
        await store.clearApiKey();
      } else {
        await store.setApiKey(key);
      }
      if (context.mounted) showLuquitasSnack(context, 'API key actualizada.');
    }
    ctrl.dispose();
  }

  Future<void> _testConnection(BuildContext context) async {
    final store = context.read<LuquitasStore>();
    try {
      final ok = await store.testGeminiConnection();
      if (!context.mounted) return;
      showLuquitasSnack(
        context,
        ok ? 'Conexión con Gemini correcta.' : 'Gemini respondió, pero sin el texto esperado.',
      );
    } on GeminiException catch (e) {
      if (context.mounted) showLuquitasSnack(context, e.message);
    } catch (_) {
      if (context.mounted) {
        showLuquitasSnack(context, 'No se pudo contactar a Gemini. Revisa tu internet.');
      }
    }
  }

  Future<void> _wipe(BuildContext context) async {
    final first = await showIOSConfirmDialog(
      context,
      title: 'Borrar todos los datos',
      message:
          'Se eliminarán movimientos, capturas, análisis, reglas recurrentes y la API key. Esta acción no se puede deshacer.',
      confirmLabel: 'Continuar',
      destructive: false,
    );
    if (!first || !context.mounted) return;
    final second = await showIOSConfirmDialog(
      context,
      title: '¿Seguro, seguro?',
      message:
          'Tu Luquitas volverá al estado inicial con las 5 cuentas y categorías por defecto.',
      confirmLabel: 'Sí, borrar todo',
    );
    if (second && context.mounted) {
      await context.read<LuquitasStore>().wipeAllData();
      if (context.mounted) {
        showLuquitasSnack(context, 'Datos borrados. Luquitas volvió a empezar.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = context.watch<LuquitasStore>();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset('assets/logo.png',
                      width: 28, height: 28, fit: BoxFit.cover),
                ),
                const SizedBox(width: 8),
                Text('Luquitas', style: theme.textTheme.titleMedium),
              ],
            ),
            Text('v1.1', style: theme.textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: 8),
        Text('Ajustes', style: theme.textTheme.displayMedium),
        const SizedBox(height: 16),

        // Identidad
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: context.primaryGradient,
          ),
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset('assets/logo.png',
                    width: 52, height: 52, fit: BoxFit.cover),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Luquitas',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(color: scheme.onPrimary),
                  ),
                  Text(
                    'Datos locales · Sin nube ni cuentas',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: scheme.onPrimaryContainer),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // General
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('General', style: theme.textTheme.labelMedium),
        ),
        const SizedBox(height: 8),
        GroupedList(
          children: [
            GroupRow(
              icon: Icons.paid,
              title: 'Moneda principal',
              trailingText: 'PEN (S/)',
              showChevron: false,
            ),
            GroupRow(
              icon: Icons.category,
              title: 'Categorías',
              trailingText: '${store.categories.length}',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CategoriesScreen()),
              ),
            ),
            GroupRow(
              icon: Icons.account_balance_wallet,
              title: 'Cuentas',
              trailingText: '${store.accounts.length}',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AccountsScreen()),
              ),
            ),
            GroupRow(
              icon: Icons.repeat,
              title: 'Recurrentes',
              trailingText: '${store.rules.length}',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RecurringScreen()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Apariencia (modo oscuro derivado del diseño)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('Apariencia', style: theme.textTheme.labelMedium),
        ),
        const SizedBox(height: 8),
        GroupedList(
          children: [
            for (final (mode, label, icon) in const [
              (ThemeMode.light, 'Claro', Icons.light_mode),
              (ThemeMode.dark, 'Oscuro', Icons.dark_mode),
              (ThemeMode.system, 'Automático (sistema)', Icons.brightness_auto),
            ])
              GroupRow(
                icon: icon,
                title: label,
                showChevron: false,
                trailingText: store.themeMode == mode ? '✓' : null,
                onTap: () => store.setThemeMode(mode),
              ),
          ],
        ),
        const SizedBox(height: 20),

        // Gemini IA
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('Gemini IA', style: theme.textTheme.labelMedium),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(24),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Column(
              children: [
                GroupRow(
                  icon: Icons.vpn_key,
                  title: 'API Key',
                  trailingText: store.maskedApiKey,
                  showChevron: false,
                  onTap: () => _editApiKey(context),
                ),
                Divider(
                    height: 1,
                    color: scheme.surfaceContainer,
                    indent: 20,
                    endIndent: 20),
                GroupRow(
                  icon: Icons.psychology,
                  title: 'Modelos (captura / análisis)',
                  trailingText: '3.8 Flash / 3.5 Lite',
                  trailingColor: scheme.primary,
                  showChevron: false,
                ),
                Divider(
                    height: 1,
                    color: scheme.surfaceContainer,
                    indent: 20,
                    endIndent: 20),
                InkWell(
                  onTap: () => _testConnection(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 16),
                    child: Row(
                      children: [
                        Text(
                          'Probar conexión',
                          style: theme.textTheme.labelLarge
                              ?.copyWith(color: scheme.primary),
                        ),
                        const Spacer(),
                        Icon(Icons.chevron_right,
                            size: 20, color: scheme.onSurfaceVariant),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Sin internet la IA no está disponible; el resto de Luquitas funciona igual. En el plan gratuito, Google puede usar el contenido enviado para mejorar sus productos: por eso solo se envía la captura que eliges y totales agregados.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 20),

        // Danger
        Material(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(24),
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => _wipe(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'Borrar todos los datos',
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: scheme.error),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
