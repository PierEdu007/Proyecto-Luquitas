import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/gemini_service.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AnalysisView extends StatelessWidget {
  const AnalysisView({super.key, required this.analysis});

  final Analysis analysis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = context.watch<LuquitasStore>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Análisis IA'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                store.online ? 'En línea' : 'Offline',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: context.pageGradient),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: context.primaryGradient,
              ),
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Resumen guardado · ${shortDate(analysis.createdAt)}',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: scheme.onPrimaryContainer),
                        ),
                        Text(
                          analysis.periodLabel,
                          style: theme.textTheme.headlineMedium
                              ?.copyWith(color: scheme.onPrimary),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: context.goldGradient,
                    ),
                    child: Icon(Icons.auto_awesome,
                        color: scheme.onSecondaryContainer, size: 20),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(24),
              ),
              padding: const EdgeInsets.all(20),
              child: _MarkdownLite(analysis.resumen),
            ),
            const SizedBox(height: 16),
            Text(
              'Análisis generado por IA. Úsalo como orientación, no como asesoría financiera profesional.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            PrimaryGradientButton(
              label: store.busy ? 'Actualizando…' : 'Actualizar análisis',
              icon: Icons.refresh,
              gold: true,
              loading: store.busy,
              onPressed: () async {
                if (store.apiKey == null) {
                  showLuquitasSnack(
                      context, 'Configura tu API key de Gemini en Ajustes.');
                  return;
                }
                if (!store.online) {
                  showLuquitasSnack(
                      context, 'Sin internet: no se puede actualizar.');
                  return;
                }
                try {
                  final fresh = await store.generateAnalysis();
                  if (!context.mounted) return;
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                        builder: (_) => AnalysisView(analysis: fresh)),
                  );
                } on GeminiException catch (e) {
                  if (context.mounted) showLuquitasSnack(context, e.message);
                }
              },
            ),
            if (store.analyses.length > 1) ...[
              const SizedBox(height: 24),
              SectionHeader(title: 'Análisis anteriores'),
              const SizedBox(height: 10),
              GroupedList(
                children: [
                  for (final a in store.analyses)
                    GroupRow(
                      icon: Icons.auto_awesome,
                      title: a.periodLabel,
                      subtitle: shortDate(a.createdAt),
                      showChevron:
                          a.id == analysis.id ? false : true,
                      trailingText: a.id == analysis.id ? 'Actual' : null,
                      onTap: a.id == analysis.id
                          ? null
                          : () => Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (_) => AnalysisView(analysis: a),
                                ),
                              ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Render mínimo de Markdown: encabezados ##, viñetas -/* y negritas **.
class _MarkdownLite extends StatelessWidget {
  const _MarkdownLite(this.source);

  final String source;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final lines = source.split('\n');
    final children = <Widget>[];

    TextSpan span(String text, {bool bold = false, Color? color}) {
      final parts = text.split('**');
      return TextSpan(
        children: [
          for (var i = 0; i < parts.length; i++)
            TextSpan(
              text: parts[i],
              style: TextStyle(
                fontWeight:
                    (bold || i.isOdd) ? FontWeight.w700 : FontWeight.normal,
                color: color,
              ),
            ),
        ],
      );
    }

    var firstSection = true;
    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('## ')) {
        if (!firstSection) {
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 8),
              child: Divider(height: 1, color: scheme.surfaceContainer),
            ),
          );
        }
        firstSection = false;
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: RichText(
              text: TextSpan(
                children: [
                  span(line.substring(3),
                      bold: true, color: scheme.primary),
                ],
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
        );
      } else if (line.startsWith('- ') || line.startsWith('* ')) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.only(top: 7, right: 10),
                  decoration: const BoxDecoration(
                    color: Color(0xFF48D145),
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      children: [span(line.substring(2))],
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else if (RegExp(r'^\d+\.\s').hasMatch(line)) {
        final content = line.replaceFirst(RegExp(r'^\d+\.\s'), '');
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: RichText(
              text: TextSpan(
                children: [span(content)],
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
        );
      } else {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: RichText(
              text: TextSpan(
                children: [span(line)],
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}
