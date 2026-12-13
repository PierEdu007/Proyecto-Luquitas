import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/gemini_service.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class CapturesScreen extends StatelessWidget {
  const CapturesScreen({super.key});

  Future<void> _pick(BuildContext context, ImageSource source) async {
    final store = context.read<LuquitasStore>();
    try {
      await store.pickCapture(source);
    } catch (e) {
      if (context.mounted) showLuquitasSnack(context, 'No se pudo agregar la captura.');
    }
  }

  Future<void> _process(BuildContext context, int id) async {
    final store = context.read<LuquitasStore>();
    try {
      await store.processCapture(id);
    } on GeminiException catch (e) {
      if (context.mounted) showLuquitasSnack(context, e.message);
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
            ConnectionBadge(online: store.online),
          ],
        ),
        const SizedBox(height: 8),
        Text('Capturas', style: theme.textTheme.displayMedium),
        const SizedBox(height: 16),
        if (!store.online) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_off, color: Brand.warning),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Sin internet: guarda tus capturas y procésalas cuando vuelva la conexión. Todo queda en tu celular.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurface),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Row(
          children: [
            Expanded(
              child: _CaptureActionButton(
                icon: Icons.photo_camera,
                label: 'Tomar foto',
                primary: true,
                onTap: () => _pick(context, ImageSource.camera),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _CaptureActionButton(
                icon: Icons.photo_library,
                label: 'Galería',
                primary: false,
                onTap: () => _pick(context, ImageSource.gallery),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        if (store.extractedCaptures.isNotEmpty) ...[
          SectionHeader(
            title: 'Por confirmar',
            trailing: store.extractedCaptures.first.confidence == null
                ? 'IA'
                : 'IA · ${(store.extractedCaptures.first.confidence! * 100).round()} %',
          ),
          const SizedBox(height: 10),
          for (final c in store.extractedCaptures) ...[
            _ExtractedCard(capture: c, store: store),
            const SizedBox(height: 12),
          ],
        ],

        SectionHeader(title: 'Pendientes'),
        const SizedBox(height: 10),
        if (store.pendingCaptures.isEmpty && store.extractedCaptures.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              'No hay capturas pendientes. Sube una captura de tu banco, Yape o Plin y la IA leerá el monto, la fecha y el comercio.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          )
        else
          GroupedList(
            children: [
              for (final c in store.pendingCaptures)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(
                          File(c.path),
                          width: 42,
                          height: 42,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 42,
                            height: 42,
                            color: scheme.surfaceContainer,
                            child: const Icon(Icons.image_not_supported, size: 18),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Captura #${c.id ?? ''} · ${shortDate(c.createdAt)}',
                              style: theme.textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              c.status == 'error'
                                  ? (c.error ?? 'Error al procesar')
                                  : c.status == 'procesando'
                                      ? 'Procesando con IA…'
                                      : 'Guardada localmente',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: c.status == 'error' ? scheme.error : null,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (c.status == 'procesando')
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            gradient: context.goldGradient,
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => _process(context, c.id!),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.auto_awesome, size: 16),
                                  SizedBox(width: 5),
                                  Text('Procesar'),
                                ],
                              ),
                            ),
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

class _CaptureActionButton extends StatelessWidget {
  const _CaptureActionButton({
    required this.icon,
    required this.label,
    required this.primary,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: primary ? null : scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(24),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: primary ? context.primaryGradient : null,
          color: primary ? null : scheme.surfaceContainerLowest,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Column(
              children: [
                Icon(
                  icon,
                  size: 30,
                  color: primary ? scheme.onPrimary : scheme.primary,
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: primary ? scheme.onPrimary : scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExtractedCard extends StatelessWidget {
  const _ExtractedCard({required this.capture, required this.store});

  final CaptureItem capture;
  final LuquitasStore store;

  Map<String, dynamic> get _data {
    try {
      return jsonDecode(capture.extractedJson ?? '{}') as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final data = _data;
    final amount = (data['monto'] as num?)?.toDouble();
    final commerce = data['comercio']?.toString() ?? 'Sin comercio';
    final category = data['categoria_sugerida']?.toString() ?? 'Otros';
    final date = DateTime.tryParse(data['fecha']?.toString() ?? '');

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(File(capture.path),
                    width: 44, height: 44, fit: BoxFit.cover),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(commerce,
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    Text(
                      '$category${date != null ? ' · ${shortDate(date)}' : ''}',
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Text(
                amount == null ? '—' : money(amount),
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: scheme.error,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    await store.discardCapture(capture.id!);
                    if (context.mounted) {
                      showLuquitasSnack(context, 'Captura descartada.');
                    }
                  },
                  child: const Text('Descartar'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryGradientButton(
                  label: 'Revisar y guardar',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ConfirmCaptureScreen(capture: capture),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pantalla de confirmación editable (§6.9): nada se guarda sin pasar por aquí.
class ConfirmCaptureScreen extends StatefulWidget {
  const ConfirmCaptureScreen({super.key, required this.capture});

  final CaptureItem capture;

  @override
  State<ConfirmCaptureScreen> createState() => _ConfirmCaptureScreenState();
}

class _ConfirmCaptureScreenState extends State<ConfirmCaptureScreen> {
  TxKind _kind = TxKind.expense;
  final _amountCtrl = TextEditingController();
  final _commerceCtrl = TextEditingController();
  int? _categoryId;
  int? _accountId;
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final store = context.read<LuquitasStore>();
    Map<String, dynamic> data = {};
    try {
      data = jsonDecode(widget.capture.extractedJson ?? '{}') as Map<String, dynamic>;
    } catch (_) {}
    final amount = (data['monto'] as num?)?.toDouble();
    if (amount != null) _amountCtrl.text = amount.toStringAsFixed(2);
    _commerceCtrl.text = data['comercio']?.toString() ?? '';
    _kind = data['tipo']?.toString() == 'ingreso' ? TxKind.income : TxKind.expense;
    _date = DateTime.tryParse(data['fecha']?.toString() ?? '') ?? DateTime.now();
    final suggested = data['categoria_sugerida']?.toString();
    final typeStr = _kind == TxKind.income ? 'ingreso' : 'gasto';
    final cats = store.categoriesOf(typeStr);
    Category? match;
    for (final c in cats) {
      if (c.name.toLowerCase() == suggested?.toLowerCase()) match = c;
    }
    _categoryId = match?.id ??
        (cats.isEmpty ? null : cats.firstWhere((c) => c.name == 'Otros', orElse: () => cats.first).id);
    _accountId =
        store.activeAccounts.isEmpty ? null : store.activeAccounts.first.id;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _commerceCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      showLuquitasSnack(context, 'Ingresa un monto válido.');
      return;
    }
    if (_categoryId == null || _accountId == null) {
      showLuquitasSnack(context, 'Elige categoría y cuenta.');
      return;
    }
    setState(() => _saving = true);
    final store = context.read<LuquitasStore>();
    final tx = Tx(
      kind: _kind,
      amount: amount,
      date: _date,
      categoryId: _categoryId,
      accountId: _accountId!,
      commerce: _commerceCtrl.text.trim(),
    );
    await store.confirmCapture(widget.capture, tx);
    if (!mounted) return;
    Navigator.of(context).pop();
    showLuquitasSnack(context, 'Movimiento guardado desde la captura.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = context.watch<LuquitasStore>();
    final confidence = widget.capture.confidence;

    return Scaffold(
      appBar: AppBar(title: const Text('Confirmar captura')),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: context.pageGradient),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.file(
                File(widget.capture.path),
                height: 220,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 120,
                  color: scheme.surfaceContainer,
                  alignment: Alignment.center,
                  child: const Icon(Icons.image_not_supported, size: 36),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              confidence == null
                  ? 'Datos leídos por IA. Revísalos y corrige lo que haga falta.'
                  : 'Datos leídos por IA (confianza ${(confidence * 100).round()} %). Revísalos y corrige lo que haga falta.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            SegmentedPills<TxKind>(
              options: const [
                (TxKind.expense, 'Gasto'),
                (TxKind.income, 'Ingreso'),
              ],
              selected: _kind,
              onChanged: (k) {
                setState(() {
                  _kind = k;
                  final cats = store.categoriesOf(
                      k == TxKind.income ? 'ingreso' : 'gasto');
                  if (cats.isNotEmpty) _categoryId = cats.first.id;
                });
              },
            ),
            const SizedBox(height: 20),
            GroupedList(
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 105,
                        child: Text('Monto (S/)',
                            style: theme.textTheme.bodyMedium),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _amountCtrl,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          textAlign: TextAlign.right,
                          style: theme.textTheme.titleMedium,
                          decoration: const InputDecoration(
                            hintText: '0.00',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _PickerRow(
                  label: 'Categoría',
                  value: store.categoryName(_categoryId),
                  onTap: () async {
                    final cats = store.categoriesOf(
                        _kind == TxKind.income ? 'ingreso' : 'gasto');
                    final chosen = await showModalBottomSheet<int>(
                      context: context,
                      builder: (_) => SafeArea(
                        child: GroupedList(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          children: [
                            for (final c in cats)
                              GroupRow(
                                icon: categoryIcon(c.iconKey),
                                title: c.name,
                                showChevron: false,
                                onTap: () => Navigator.pop(context, c.id),
                              ),
                          ],
                        ),
                      ),
                    );
                    if (chosen != null) setState(() => _categoryId = chosen);
                  },
                ),
                _PickerRow(
                  label: 'Cuenta',
                  value: store.accountName(_accountId),
                  onTap: () async {
                    final chosen = await showModalBottomSheet<int>(
                      context: context,
                      builder: (_) => SafeArea(
                        child: GroupedList(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          children: [
                            for (final a in store.activeAccounts)
                              GroupRow(
                                icon: a.icon,
                                title: a.name,
                                showChevron: false,
                                onTap: () => Navigator.pop(context, a.id),
                              ),
                          ],
                        ),
                      ),
                    );
                    if (chosen != null) setState(() => _accountId = chosen);
                  },
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 105,
                        child: Text('Comercio',
                            style: theme.textTheme.bodyMedium),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _commerceCtrl,
                          textAlign: TextAlign.right,
                          style: theme.textTheme.bodyMedium,
                          decoration: const InputDecoration(
                            hintText: 'Comercio o descripción',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding:
                                EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _PickerRow(
                  label: 'Fecha',
                  value: shortDate(_date),
                  onTap: () async {
                    final picked = await showIOSDatePicker(context, _date);
                    if (picked != null) setState(() => _date = picked);
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),
            PrimaryGradientButton(
              label: 'Guardar movimiento',
              loading: _saving,
              onPressed: _save,
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _saving
                  ? null
                  : () async {
                      await store.discardCapture(widget.capture.id!);
                      if (mounted) Navigator.of(context).pop();
                    },
              child: Text('Descartar captura',
                  style: TextStyle(color: scheme.error)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Text(label, style: theme.textTheme.bodyMedium),
            const Spacer(),
            Flexible(
              child: Text(
                value,
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.primary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right,
                size: 20, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
