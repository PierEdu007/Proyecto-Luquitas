import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../db.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

// ---------------- Categorías ----------------
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  String _type = 'gasto';

  Future<void> _editCategory([Category? existing]) async {
    final result = await Navigator.of(context).push<Category>(
      MaterialPageRoute(
        builder: (_) =>
            CategoryFormScreen(existing: existing, presetType: _type),
      ),
    );
    if (result != null && mounted) {
      await context.read<LuquitasStore>().saveCategory(result);
      if (mounted) {
        showLuquitasSnack(context, 'Categoría guardada.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = context.watch<LuquitasStore>();
    final cats = store.categories.where((c) => c.type == _type).toList();
    final withBudget = cats.where((c) => c.budget != null).toList();
    final withoutBudget = cats.where((c) => c.budget == null).toList();

    Widget row(Category c) {
      final spent = _type == 'gasto' && c.budget != null
          ? store.spentInCategoryThisMonth(c.id!)
          : null;
      final pct = (spent != null && c.budget! > 0)
          ? spent / c.budget! * 100
          : null;
      final pctColor = pct == null
          ? null
          : pct >= 100
              ? scheme.error
              : pct >= 80
                  ? Brand.warning
                  : const Color(0xFF006E0E);
      return GroupRow(
        icon: categoryIcon(c.iconKey),
        iconGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.color, c.color.withOpacity(0.75)],
        ),
        title: c.name,
        subtitle: spent == null
            ? (c.active ? null : 'Archivada')
            : '${money(spent)} / ${money(c.budget!)} · ${pct!.toStringAsFixed(0)} %',
        trailingColor: pctColor,
        onTap: () => _editCategory(c),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 104,
        leading: TextButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.chevron_left, size: 20),
          label: const Text('Ajustes'),
        ),
        title: const Text('Categorías'),
        actions: [
          IconButton(
            tooltip: 'Nueva categoría',
            icon: const Icon(Icons.add),
            color: scheme.primary,
            onPressed: () => _editCategory(),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: context.pageGradient),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            SegmentedPills<String>(
              options: [
                ('gasto', 'Gastos (${store.categories.where((c) => c.type == 'gasto').length})'),
                ('ingreso', 'Ingresos (${store.categories.where((c) => c.type == 'ingreso').length})'),
              ],
              selected: _type,
              onChanged: (t) => setState(() => _type = t),
            ),
            const SizedBox(height: 20),
            if (_type == 'gasto' && withBudget.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text('Con presupuesto mensual',
                    style: theme.textTheme.labelMedium),
              ),
              const SizedBox(height: 8),
              GroupedList(children: [for (final c in withBudget) row(c)]),
              const SizedBox(height: 20),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                _type == 'gasto' ? 'Sin presupuesto' : 'Categorías de ingreso',
                style: theme.textTheme.labelMedium,
              ),
            ),
            const SizedBox(height: 8),
            GroupedList(children: [for (final c in withoutBudget) row(c)]),
            const SizedBox(height: 16),
            Text(
              'Toca una categoría para editar su presupuesto, icono o color. Las categorías con movimientos se archivan, no se borran.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class CategoryFormScreen extends StatefulWidget {
  const CategoryFormScreen({super.key, this.existing, required this.presetType});

  final Category? existing;
  final String presetType;

  @override
  State<CategoryFormScreen> createState() => _CategoryFormScreenState();
}

class _CategoryFormScreenState extends State<CategoryFormScreen> {
  final _nameCtrl = TextEditingController();
  final _budgetCtrl = TextEditingController();
  String _iconKey = 'other';
  Color _color = const Color(0xFF0A5C27);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _nameCtrl.text = ex.name;
      _iconKey = ex.iconKey;
      _color = ex.color;
      if (ex.budget != null) _budgetCtrl.text = ex.budget!.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _budgetCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      showLuquitasSnack(context, 'Escribe un nombre para la categoría.');
      return;
    }
    final budgetText = _budgetCtrl.text.trim().replaceAll(',', '.');
    final budget = budgetText.isEmpty ? null : double.tryParse(budgetText);
    if (widget.presetType == 'gasto' && budgetText.isNotEmpty && (budget == null || budget < 0)) {
      showLuquitasSnack(context, 'El presupuesto debe ser un monto válido.');
      return;
    }
    final cat = widget.existing ??
        Category(
          name: name,
          type: widget.presetType,
          iconKey: _iconKey,
          colorValue: _color.value,
        );
    cat.name = name;
    cat.iconKey = _iconKey;
    cat.colorValue = _color.value;
    cat.budget = widget.presetType == 'gasto' ? budget : null;
    Navigator.pop(context, cat);
  }

  Future<void> _archive() async {
    final ex = widget.existing;
    if (ex?.id == null) return;
    final ok = await showIOSConfirmDialog(
      context,
      title: 'Archivar categoría',
      message:
          '¿Archivar "${ex!.name}"? Sus movimientos se conservan, pero ya no se ofrecerá al registrar.',
      confirmLabel: 'Archivar',
    );
    if (ok == true && mounted) {
      // ignore: unnecessary_non_null_assertion
      await context.read<LuquitasStore>().archiveCategory(ex!.id!);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isExpense = (widget.existing?.type ?? widget.presetType) == 'gasto';
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Nueva categoría' : 'Editar categoría'),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: context.pageGradient),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            GroupedList(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 110,
                        child: Text('Nombre', style: theme.textTheme.bodyMedium),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _nameCtrl,
                          textAlign: TextAlign.right,
                          style: theme.textTheme.bodyMedium,
                          decoration: const InputDecoration(
                            hintText: 'Ej. Mascotas',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isExpense)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 110,
                          child: Text('Presupuesto\nmensual S/',
                              style: theme.textTheme.bodyMedium),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _budgetCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            textAlign: TextAlign.right,
                            style: theme.textTheme.bodyMedium,
                            decoration: const InputDecoration(
                              hintText: 'Sin presupuesto',
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(vertical: 10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            SectionHeader(title: 'Icono'),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: categoryIconKeys.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemBuilder: (context, i) {
                final key = categoryIconKeys[i];
                final selected = key == _iconKey;
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() => _iconKey = key),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(16),
                      border: selected
                          ? Border.all(
                              color: Theme.of(context).colorScheme.primary,
                              width: 2)
                          : null,
                    ),
                    child: Icon(
                      categoryIcon(key),
                      color: selected
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            SectionHeader(title: 'Color'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in categoryPalette)
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: _color == c
                            ? Border.all(color: Colors.white, width: 3)
                            : null,
                        boxShadow: _color == c
                            ? [
                                BoxShadow(
                                  color: c.withOpacity(0.5),
                                  blurRadius: 8,
                                ),
                              ]
                            : null,
                      ),
                      child: _color == c
                          ? const Icon(Icons.check, color: Colors.white, size: 18)
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                CategoryAvatar(iconKey: _iconKey, color: _color, size: 44),
                const SizedBox(width: 12),
                Text(
                  _nameCtrl.text.isEmpty ? 'Vista previa' : _nameCtrl.text,
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 28),
            PrimaryGradientButton(
              label: 'Guardar categoría',
              loading: _saving,
              onPressed: () {
                setState(() => _saving = true);
                _save();
              },
            ),
            if (widget.existing != null && widget.existing!.active) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _archive,
                icon: Icon(Icons.archive_outlined,
                    color: Theme.of(context).colorScheme.error),
                label: Text('Archivar categoría',
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------- Cuentas ----------------
class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  Future<void> _edit(BuildContext context, [Account? existing]) async {
    final result = await Navigator.of(context).push<Account>(
      MaterialPageRoute(builder: (_) => AccountFormScreen(existing: existing)),
    );
    if (result != null && context.mounted) {
      await context.read<LuquitasStore>().saveAccount(result);
      if (context.mounted) showLuquitasSnack(context, 'Cuenta guardada.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = context.watch<LuquitasStore>();

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 104,
        leading: TextButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.chevron_left, size: 20),
          label: const Text('Ajustes'),
        ),
        title: const Text('Mis cuentas'),
        actions: [
          IconButton(
            tooltip: 'Agregar cuenta',
            icon: const Icon(Icons.add),
            color: scheme.primary,
            onPressed: () => _edit(context),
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
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Saldo total · Moneda principal (PEN)',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onPrimaryContainer)),
                  Text(
                    money(store.totalBalance),
                    style: theme.textTheme.displayMedium
                        ?.copyWith(color: scheme.onPrimary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text('Cuentas activas (${store.activeAccounts.length})',
                  style: theme.textTheme.labelMedium),
            ),
            const SizedBox(height: 8),
            GroupedList(
              children: [
                for (final acc in store.accounts)
                  GroupRow(
                    icon: acc.icon,
                    title: acc.name,
                    subtitle: acc.active ? acc.typeLabel : 'Archivada',
                    trailingText: money(store.balanceOfAccount(acc.id!)),
                    onTap: () => _edit(context, acc),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            PrimaryGradientButton(
              label: 'Agregar cuenta',
              icon: Icons.add,
              onPressed: () => _edit(context),
            ),
          ],
        ),
      ),
    );
  }
}

class AccountFormScreen extends StatefulWidget {
  const AccountFormScreen({super.key, this.existing});

  final Account? existing;

  @override
  State<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends State<AccountFormScreen> {
  final _nameCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController();
  String _type = 'banco';

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _nameCtrl.text = ex.name;
      _type = ex.type;
      _balanceCtrl.text = ex.initialBalance.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      showLuquitasSnack(context, 'Escribe un nombre para la cuenta.');
      return;
    }
    final balance =
        double.tryParse(_balanceCtrl.text.replaceAll(',', '.')) ?? 0;
    final acc = widget.existing ??
        Account(name: name, type: _type, initialBalance: balance);
    acc.name = name;
    acc.type = _type;
    acc.initialBalance = balance;
    acc.currency = 'PEN';
    Navigator.pop(context, acc);
  }

  Future<void> _archive() async {
    final ex = widget.existing;
    if (ex?.id == null) return;
    final ok = await showIOSConfirmDialog(
      context,
      title: 'Archivar cuenta',
      message:
          '¿Archivar "${ex!.name}"? Su saldo e historial se conservan, pero no se ofrecerá al registrar.',
      confirmLabel: 'Archivar',
    );
    if (ok == true && mounted) {
      // ignore: unnecessary_non_null_assertion
      await context.read<LuquitasStore>().archiveAccount(ex!.id!);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Nueva cuenta' : 'Editar cuenta'),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: context.pageGradient),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            GroupedList(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 105,
                        child: Text('Nombre', style: theme.textTheme.bodyMedium),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _nameCtrl,
                          textAlign: TextAlign.right,
                          style: theme.textTheme.bodyMedium,
                          decoration: const InputDecoration(
                            hintText: 'Ej. Banco',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 105,
                        child: Text('Saldo inicial\n(S/)',
                            style: theme.textTheme.bodyMedium),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _balanceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textAlign: TextAlign.right,
                          style: theme.textTheme.bodyMedium,
                          decoration: const InputDecoration(
                            hintText: '0.00',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SectionHeader(title: 'Tipo de cuenta'),
            const SizedBox(height: 10),
            GroupedList(
              children: [
                for (final (type, label, icon) in const [
                  ('efectivo', 'Efectivo (dinero físico)', Icons.wallet),
                  ('banco', 'Banco (cuenta bancaria)', Icons.account_balance),
                  ('billetera', 'Billetera digital (Yape, Plin…)', Icons.qr_code_2),
                  ('tarjeta', 'Tarjeta', Icons.credit_card),
                ])
                  GroupRow(
                    icon: icon,
                    title: label,
                    showChevron: false,
                    trailingText: _type == type ? '✓' : null,
                    onTap: () => setState(() => _type = type),
                  ),
              ],
            ),
            const SizedBox(height: 28),
            PrimaryGradientButton(label: 'Guardar cuenta', onPressed: _save),
            if (widget.existing != null && widget.existing!.active) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _archive,
                icon: Icon(Icons.archive_outlined,
                    color: Theme.of(context).colorScheme.error),
                label: Text('Archivar cuenta',
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------- Recurrentes ----------------
class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = context.watch<LuquitasStore>();

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 104,
        leading: TextButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.chevron_left, size: 20),
          label: const Text('Ajustes'),
        ),
        title: const Text('Recurrentes'),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: context.pageGradient),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Text(
              'Movimientos que se generan solos al abrir la app. Desactivar una regla detiene sus ocurrencias futuras.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            if (store.rules.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text(
                  'Aún no hay movimientos recurrentes. Marca "Repetir" al registrar un gasto o ingreso.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              )
            else
              GroupedList(
                children: [
                  for (final r in store.rules)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.commerce.isEmpty
                                      ? store.categoryName(r.categoryId)
                                      : r.commerce,
                                  style: theme.textTheme.titleMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${r.period.label} · ${r.kind == TxKind.income ? '+' : '−'} ${money(r.amount)} · ${r.active ? 'Próximo: ${shortDate(r.nextDate)}' : 'Pausada'}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          CupertinoSwitch(
                            value: r.active,
                            activeTrackColor: const Color(0xFF34C759),
                            onChanged: (v) =>
                                store.setRuleActive(r.id!, v),
                          ),
                          IconButton(
                            icon: Icon(Icons.delete_outline,
                                color: scheme.error),
                            tooltip: 'Eliminar regla',
                            onPressed: () async {
                              final ok = await showIOSConfirmDialog(
                                context,
                                title: 'Eliminar regla recurrente',
                                message:
                                    'Se eliminará la regla. Las ocurrencias ya generadas permanecen en tu historial.',
                              );
                              if (ok) {
                                await store.deleteRule(r.id!);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
