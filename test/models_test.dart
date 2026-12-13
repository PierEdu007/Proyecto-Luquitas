import 'package:flutter_test/flutter_test.dart';
import 'package:luquitas/models.dart';

void main() {
  group('RecurrencePeriod.nextAfter', () {
    test('mensual con ancla 31 cae al ultimo dia de febrero', () {
      final result =
          RecurrencePeriod.monthly.nextAfter(DateTime(2026, 1, 31), 31);
      expect(result, DateTime(2026, 2, 28));
    });

    test('mensual con ancla 31 vuelve al 31 en marzo', () {
      final result =
          RecurrencePeriod.monthly.nextAfter(DateTime(2026, 2, 28), 31);
      expect(result, DateTime(2026, 3, 31));
    });

    test('semanal suma 7 dias', () {
      final result =
          RecurrencePeriod.weekly.nextAfter(DateTime(2026, 12, 13), 13);
      expect(result, DateTime(2026, 12, 20));
    });

    test('quincenal suma 14 dias y cruza de anio', () {
      final result =
          RecurrencePeriod.biweekly.nextAfter(DateTime(2026, 12, 25), 25);
      expect(result, DateTime(2027, 1, 8));
    });
  });

  group('money', () {
    test('formatea miles y centimos', () {
      expect(money(2340.5), 'S/ 2,340.50');
      expect(money(45.5), 'S/ 45.50');
    });

    test('con signo en ingreso/gasto', () {
      expect(money(3200, signed: true, kind: TxKind.income), '+ S/ 3,200.00');
      expect(money(12, signed: true, kind: TxKind.expense), '− S/ 12.00');
    });

    test('transferencia usa simbolo neutro', () {
      expect(money(200, kind: TxKind.transfer), '↔ S/ 200.00');
    });
  });
}
