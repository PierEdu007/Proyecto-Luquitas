import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart' as xl;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models.dart';

enum ExportFormat { excel, csv, pdf }

String _stamp(DateTime d) =>
    '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}_${d.hour.toString().padLeft(2, '0')}${d.minute.toString().padLeft(2, '0')}';

/// Monto compatible con la fuente core del PDF (Helvetica/WinAnsi).
String _pdfMoney(double v) =>
    money(v).replaceAll('−', '-').replaceAll('↔', '<->');

class ExportData {
  ExportData({
    required this.transactions,
    required this.categoryName,
    required this.accountName,
    required this.categoryTotals,
    required this.monthlyTotals,
    required this.budgets,
    required this.incomeTotal,
    required this.expenseTotal,
  });

  final List<Tx> transactions;
  final String Function(int? id) categoryName;
  final String Function(int id) accountName;
  final Map<String, double> categoryTotals; // clave: nombre categoría
  final Map<String, (double, double)> monthlyTotals; // clave: AAAA-MM -> (ing, gas)
  final List<({String name, double spent, double limit})> budgets;
  final double incomeTotal;
  final double expenseTotal;
}

Future<File> buildExportFile(ExportFormat format, ExportData data) async {
  final dir = await getTemporaryDirectory();
  final outDir = Directory('${dir.path}/luquitas_export');
  if (!outDir.existsSync()) outDir.createSync(recursive: true);
  final stamp = _stamp(DateTime.now());
  switch (format) {
    case ExportFormat.csv:
      final f = File('${outDir.path}/luquitas_$stamp.csv');
      await f.writeAsString('\ufeff${_buildCsv(data)}', encoding: utf8);
      return f;
    case ExportFormat.excel:
      final f = File('${outDir.path}/luquitas_$stamp.xlsx');
      await f.writeAsBytes(_buildExcel(data));
      return f;
    case ExportFormat.pdf:
      final f = File('${outDir.path}/luquitas_$stamp.pdf');
      await f.writeAsBytes(await _buildPdf(data));
      return f;
  }
}

String _csvEscape(Object? v) {
  final s = (v ?? '').toString().replaceAll('"', '""');
  return '"$s"';
}

String _buildCsv(ExportData d) {
  final rows = <String>[];
  rows.add(
    'fecha,tipo,monto,moneda,categoria,cuenta,cuenta_destino,comercio,nota,metodo_pago,origen',
  );
  for (final t in d.transactions) {
    rows.add([
      isoDate(t.date),
      t.kind.value,
      t.amount.toStringAsFixed(2),
      t.currency,
      d.categoryName(t.categoryId),
      d.accountName(t.accountId),
      t.destinationAccountId == null ? '' : d.accountName(t.destinationAccountId!),
      t.commerce,
      t.note,
      t.method,
      t.origin,
    ].map(_csvEscape).join(','));
  }
  return rows.join('\n');
}

List<int> _buildExcel(ExportData d) {
  final excel = xl.Excel.createExcel();
  xl.Sheet sheetOf(String name) => excel[name];

  // Resumen
  final resumen = sheetOf('Resumen');
  resumen.appendRow([
    xl.TextCellValue('Luquitas — Resumen'),
    xl.TextCellValue(''),
  ]);
  resumen.appendRow([
    xl.TextCellValue('Ingresos'),
    xl.DoubleCellValue(d.incomeTotal),
  ]);
  resumen.appendRow([
    xl.TextCellValue('Gastos'),
    xl.DoubleCellValue(d.expenseTotal),
  ]);
  resumen.appendRow([
    xl.TextCellValue('Balance'),
    xl.DoubleCellValue(d.incomeTotal - d.expenseTotal),
  ]);
  resumen.appendRow([
    xl.TextCellValue('Movimientos exportados'),
    xl.IntCellValue(d.transactions.length),
  ]);

  // Movimientos
  final mov = sheetOf('Movimientos');
  mov.appendRow([
    'Fecha', 'Tipo', 'Monto', 'Moneda', 'Categoría', 'Cuenta',
    'Cuenta destino', 'Comercio', 'Nota', 'Método de pago', 'Origen',
  ].map(xl.TextCellValue.new).toList());
  for (final t in d.transactions) {
    mov.appendRow([
      xl.TextCellValue(isoDate(t.date)),
      xl.TextCellValue(t.kind.value),
      xl.DoubleCellValue(t.amount),
      xl.TextCellValue(t.currency),
      xl.TextCellValue(d.categoryName(t.categoryId)),
      xl.TextCellValue(d.accountName(t.accountId)),
      xl.TextCellValue(
        t.destinationAccountId == null ? '' : d.accountName(t.destinationAccountId!),
      ),
      xl.TextCellValue(t.commerce),
      xl.TextCellValue(t.note),
      xl.TextCellValue(t.method),
      xl.TextCellValue(t.origin),
    ]);
  }

  // Por categoría
  final cat = sheetOf('Por categoría');
  cat.appendRow(
    ['Categoría', 'Total'].map(xl.TextCellValue.new).toList(),
  );
  final sortedCats = d.categoryTotals.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  for (final e in sortedCats) {
    cat.appendRow([xl.TextCellValue(e.key), xl.DoubleCellValue(e.value)]);
  }

  // Por mes
  final mes = sheetOf('Por mes');
  mes.appendRow(
    ['Mes', 'Ingresos', 'Gastos', 'Balance'].map(xl.TextCellValue.new).toList(),
  );
  final sortedMonths = d.monthlyTotals.entries.toList()
    ..sort((a, b) => a.key.compareTo(b.key));
  for (final e in sortedMonths) {
    mes.appendRow([
      xl.TextCellValue(e.key),
      xl.DoubleCellValue(e.value.$1),
      xl.DoubleCellValue(e.value.$2),
      xl.DoubleCellValue(e.value.$1 - e.value.$2),
    ]);
  }

  // Presupuestos
  final pres = sheetOf('Presupuestos');
  pres.appendRow(
    ['Categoría', 'Gastado', 'Límite', '% usado'].map(xl.TextCellValue.new).toList(),
  );
  for (final b in d.budgets) {
    pres.appendRow([
      xl.TextCellValue(b.name),
      xl.DoubleCellValue(b.spent),
      xl.DoubleCellValue(b.limit),
      xl.DoubleCellValue(b.limit == 0 ? 0 : b.spent / b.limit * 100),
    ]);
  }

  final bytes = excel.save();
  if (bytes == null) throw Exception('No se pudo generar el Excel.');
  return bytes;
}

Future<List<int>> _buildPdf(ExportData d) async {
  final doc = pw.Document(title: 'Luquitas — Resumen');
  final balance = d.incomeTotal - d.expenseTotal;
  pw.TableRow row(List<String> cells, {bool header = false}) => pw.TableRow(
        children: cells
            .map(
              (c) => pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: pw.Text(
                  c,
                  style: pw.TextStyle(
                    fontWeight: header ? pw.FontWeight.bold : pw.FontWeight.normal,
                    fontSize: 9,
                  ),
                ),
              ),
            )
            .toList(),
      );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (context) => [
        pw.Text('Luquitas — Resumen de movimientos',
            style:
                pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        pw.Text(
          'Ingresos: ${_pdfMoney(d.incomeTotal)}   ·   Gastos: ${_pdfMoney(d.expenseTotal)}   ·   Balance: ${_pdfMoney(balance)}',
          style: const pw.TextStyle(fontSize: 11),
        ),
        pw.SizedBox(height: 16),
        pw.Text('Gasto por categoría',
            style:
                pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300),
          children: [
            row(['Categoría', 'Total'], header: true),
            for (final e in (d.categoryTotals.entries.toList()
                  ..sort((a, b) => b.value.compareTo(a.value))))
              row([e.key, _pdfMoney(e.value)]),
          ],
        ),
        pw.SizedBox(height: 16),
        pw.Text('Presupuestos del mes',
            style:
                pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300),
          children: [
            row(['Categoría', 'Gastado', 'Límite', '% usado'], header: true),
            for (final b in d.budgets)
              row([
                b.name,
                _pdfMoney(b.spent),
                _pdfMoney(b.limit),
                '${(b.limit == 0 ? 0 : b.spent / b.limit * 100).toStringAsFixed(0)} %',
              ]),
          ],
        ),
        pw.SizedBox(height: 16),
        pw.Text('Últimos movimientos',
            style:
                pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300),
          children: [
            row(['Fecha', 'Descripción', 'Categoría', 'Monto'], header: true),
            for (final t in d.transactions.take(40))
              row([
                isoDate(t.date),
                t.isTransfer
                    ? '${d.accountName(t.accountId)} → ${d.accountName(t.destinationAccountId ?? t.accountId)}'
                    : (t.commerce.isEmpty ? t.kind.label : t.commerce),
                d.categoryName(t.categoryId),
                '${t.isTransfer ? '<->' : t.isExpense ? '-' : '+'} ${_pdfMoney(t.amount)}',
              ]),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}

Future<void> shareFile(File file, {String? text}) async {
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path)], text: text ?? 'Datos de Luquitas'),
  );
}
