import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/gemini_service.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'analysis_view.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onGoToMovements});

  final VoidCallback onGoToMovements;

  Future<void> _onAnalyze(BuildContext context) async {
    final store = context.read<LuquitasStore>();
    if (store.apiKey == null) {
      showLuquitasSnack(
        context,
        'Configura tu API key de Gemini en Ajustes para usar la IA.',
      );
      return;
    }
    if (!store.online) {
      showLuquitasSnack(
        context,
        'Sin internet: el análisis con IA no está disponible.',
      );
      return;
    }
    try {
      final analysis = await store.generateAnalysis();
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => AnalysisView(analysis: analysis)),
      );
    } on GeminiException catch (e) {
      if (context.mounted) showLuquitasSnack(context, e.message);
    } catch (e) {
      if (context.mounted) showLuquitasSnack(context, 'No se pudo generar el análisis.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = context.watch<LuquitasStore>();
    final savings = store.savingsRate;

    return RefreshIndicator(
      onRefresh: store.reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      'assets/logo.png',
                      width: 28,
                      height: 28,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('Luquitas', style: theme.textTheme.titleMedium),
                ],
              ),
              ConnectionBadge(online: store.online),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Inicio', style: theme.textTheme.displayMedium),
              SizedBox(
                width: 150,
                child: SegmentedPills<DashboardPeriod>(
                  options: const [
                    (DashboardPeriod.thisMonth, 'Este mes'),
                    (DashboardPeriod.last3Months, '3M'),
                  ],
                  selected: store.period,
                  onChanged: (p) {
                    store.period = p;
                    store.poke();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Hero balance
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: context.primaryGradient,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.15),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Balance · ${store.periodLabel}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        Text(
                          money(store.periodBalance),
                          style: theme.textTheme.displayMedium?.copyWith(
                            color: scheme.onPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    if (savings != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Ahorro ${savings.toStringAsFixed(0)} %',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Divider(height: 1, color: Colors.white.withOpacity(0.18)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Ingresos',
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onPrimaryContainer)),
                          Text(
                            '+ ${money(store.periodIncome)}',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: scheme.onPrimary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          _variationText(context, store, true),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Gastos',
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onPrimaryContainer)),
                          Text(
                            '− ${money(store.periodExpense)}',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: scheme.onPrimary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          _variationText(context, store, false),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                PrimaryGradientButton(
                  label: store.busy ? 'Analizando…' : 'Analizar con IA',
                  icon: Icons.auto_awesome,
                  gold: true,
                  loading: store.busy,
                  onPressed: () => _onAnalyze(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Mis cuentas
          SectionHeader(
            title: 'Mis cuentas',
            trailing: money(store.totalBalance),
          ),
          const SizedBox(height: 10),
          GroupedList(
            children: [
              for (final acc in store.activeAccounts)
                GroupRow(
                  icon: acc.icon,
                  title: acc.name,
                  trailingText: money(store.balanceOfAccount(acc.id!)),
                  onTap: () {
                    store.movementFilter.accountId = acc.id;
                    store.movementFilter.kind = null;
                    store.movementFilter.query = '';
                    onGoToMovements();
                  },
                ),
            ],
          ),
          const SizedBox(height: 24),

          // Ingresos vs Gastos (6 meses)
          _IncomeExpenseChart(store: store),
          const SizedBox(height: 24),

          // Presupuestos
          _BudgetsCard(store: store),
          const SizedBox(height: 24),

          // Distribución por categoría
          _CategoryDonut(store: store),
          const SizedBox(height: 24),

          // Top comercios
          _TopMerchantsCard(store: store),
        ],
      ),
    );
  }

  Widget _variationText(BuildContext context, LuquitasStore store, bool income) {
    final v = store.variationVsPrevious(
      income ? store.periodIncome : store.periodExpense,
      income,
    );
    if (v == null) return const SizedBox(height: 16);
    final up = v >= 0;
    final good = income ? up : !up;
    final color = good ? const Color(0xFF7BF58A) : const Color(0xFFFFD166);
    return Text(
      '${up ? '▲' : '▼'} ${v.abs().toStringAsFixed(0)} % vs. anterior',
      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
    );
  }
}

class _IncomeExpenseChart extends StatelessWidget {
  const _IncomeExpenseChart({required this.store});
  final LuquitasStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = store.last6Months();
    final maxVal = data.fold<double>(
      1,
      (m, e) => e.income > m ? e.income : (e.expense > m ? e.expense : m),
    );
    final now = DateTime.now();
    final current = data.indexWhere(
      (e) => e.month.year == now.year && e.month.month == now.month,
    );

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Ingresos vs. Gastos', style: theme.textTheme.titleMedium),
              Row(
                children: [
                  _legendDot(theme.colorScheme.primaryContainer, 'Ing.'),
                  const SizedBox(width: 12),
                  _legendDot(Brand.gold, 'Gas.'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 128,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < data.length; i++)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _bar(context, data[i].income / maxVal * 72,
                                context.primaryGradient),
                            const SizedBox(width: 4),
                            _bar(context, data[i].expense / maxVal * 72,
                                context.goldGradient),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          monthShort(data[i].month),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: i == current
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                            fontWeight: i == current
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _bar(BuildContext context, double height, Gradient gradient) {
    return Container(
      width: 10,
      height: height < 3 ? 3 : height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: gradient,
      ),
    );
  }
}

class _BudgetsCard extends StatelessWidget {
  const _BudgetsCard({required this.store});
  final LuquitasStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final withBudget = store
        .categoriesOf('gasto')
        .where((c) => c.budget != null)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: 'Presupuestos'),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.all(20),
          child: withBudget.isEmpty
              ? Text(
                  'Aún no defines presupuestos. Hazlo en Categorías.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                )
              : Column(
                  children: [
                    for (var i = 0; i < withBudget.length; i++) ...[
                      _budgetRow(context, withBudget[i].id!),
                      if (i != withBudget.length - 1)
                        const SizedBox(height: 16),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _budgetRow(BuildContext context, int categoryId) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cat = store.categoryById(categoryId)!;
    final spent = store.spentInCategoryThisMonth(categoryId);
    final limit = cat.budget!;
    final pct = limit == 0 ? 0.0 : spent / limit * 100;
    final color = pct >= 100
        ? scheme.error
        : pct >= 80
            ? Brand.warning
            : const Color(0xFF006E0E);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(cat.name, style: theme.textTheme.bodyMedium),
            Text(
              '${pct.toStringAsFixed(0)} %',
              style: theme.textTheme.labelMedium?.copyWith(
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: (pct / 100).clamp(0, 1),
            minHeight: 8,
            backgroundColor: scheme.surfaceContainer,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${money(spent)} de ${money(limit)}',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _CategoryDonut extends StatelessWidget {
  const _CategoryDonut({required this.store});
  final LuquitasStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final totals = store.expenseByCategory(store.periodTransactions);
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = entries.fold<double>(0, (s, e) => s + e.value);

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Gastos por categoría', style: theme.textTheme.titleMedium),
          const SizedBox(height: 16),
          if (entries.isEmpty)
            Text(
              'Sin gastos en el periodo.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 140,
                  height: 140,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 42,
                      sections: [
                        for (final e in entries)
                          PieChartSectionData(
                            value: e.value,
                            color: e.key == -1
                                ? scheme.outline
                                : store.categoryById(e.key)?.color ??
                                    scheme.outline,
                            radius: 26,
                            showTitle: total == 0
                                ? false
                                : e.value / total > 0.12,
                            title:
                                '${(e.value / total * 100).toStringAsFixed(0)}%',
                            titleStyle: theme.textTheme.labelSmall
                                ?.copyWith(color: Colors.white),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [
                      for (final e in entries.take(6))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: e.key == -1
                                      ? scheme.outline
                                      : store.categoryById(e.key)?.color ??
                                          scheme.outline,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  store.categoryName(e.key),
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(color: scheme.onSurface),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                money(e.value),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurface,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _TopMerchantsCard extends StatelessWidget {
  const _TopMerchantsCard({required this.store});
  final LuquitasStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = store.topMerchants(store.periodTransactions);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: 'Top comercios'),
        const SizedBox(height: 10),
        GroupedList(
          children: top.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'Sin gastos registrados en el periodo.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ]
              : [
                  for (final m in top)
                    GroupRow(
                      icon: Icons.storefront,
                      title: m.commerce,
                      subtitle: '${m.count} ${m.count == 1 ? 'compra' : 'compras'}',
                      trailingText: '− ${money(m.amount)}',
                      trailingColor: theme.colorScheme.error,
                      showChevron: false,
                    ),
                ],
        ),
      ],
    );
  }
}

