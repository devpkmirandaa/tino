import 'package:flutter_test/flutter_test.dart';
import 'package:tino/features/shopping/domain/budget.dart';
import 'package:tino/features/shopping/domain/home_summary.dart';
import 'package:tino/features/shopping/domain/money.dart';

void main() {
  group('formatAmount', () {
    test('sem o símbolo, com milhar e centavos', () {
      expect(const Money(2550).formatAmount(), '25,50');
      expect(const Money(123456).formatAmount(), '1.234,56');
      expect(const Money(-840).formatAmount(), '-8,40');
      expect(const Money(-840).format(), '-R\$ 8,40');
    });
  });

  group('orçamento na pílula do scanner', () {
    const budget = Money(15000);

    test('faltam, no limite, passou e sem orçamento', () {
      expect(scannerBudgetNote(const Money(2550), budget), 'faltam R\$ 124,50');
      expect(scannerBudgetNote(budget, budget), 'no limite');
      expect(scannerBudgetNote(const Money(15840), budget), 'passou R\$ 8,40');
      expect(scannerBudgetNote(const Money(2550), null), isNull);
    });
  });

  group('barra do orçamento', () {
    const budget = Money(15000);

    test('escala até 110%', () {
      expect(
        budgetBarFraction(const Money(2550), budget),
        closeTo(0.1545, 1e-3),
      );
      expect(budgetBarFraction(budget, budget), closeTo(100 / 110, 1e-9));
      expect(
        budgetBarFraction(const Money(15840), budget),
        closeTo(0.96, 1e-3),
      );
      expect(budgetBarFraction(const Money(99999), budget), 1.0);
      expect(budgetBarFraction(Money.zero, budget), 0.0);
    });

    test('marcas de 90% e 100%', () {
      expect(budgetBarNearMark, closeTo(0.818, 1e-3));
      expect(budgetBarLimitMark, closeTo(0.909, 1e-3));
    });

    test('frase de cada estado', () {
      expect(
        budgetLine(const Money(2550), budget),
        'Faltam R\$ 124,50 do orçamento',
      );
      expect(
        budgetLine(const Money(13740), budget),
        'R\$ 12,60 pra chegar no limite',
      );
      expect(budgetLine(budget, budget), 'Você chegou no limite');
      expect(
        budgetLine(const Money(15840), budget),
        'R\$ 8,40 acima do orçamento',
      );
    });
  });

  group('o que falta da lista', () {
    test('lista sem itens não é "tudo no carrinho"', () {
      expect(pendingSummary(0, []), 'lista sem itens');
    });

    test('nenhum, um, dois e mais', () {
      expect(pendingSummary(3, []), 'tudo no carrinho');
      expect(pendingSummary(3, ['arroz']), 'faltam arroz');
      expect(pendingSummary(3, ['arroz', 'café']), 'faltam arroz e café');
      expect(
        pendingSummary(6, ['arroz', 'café', 'leite', 'ovos']),
        'faltam arroz, café e mais 2',
      );
    });
  });

  group('última compra', () {
    final now = DateTime(2026, 12, 14, 9);

    test('hoje, ontem e há N dias, por dia de calendário', () {
      expect(lastPurchaseAgo(DateTime(2026, 12, 14, 8), now), 'a última hoje');
      expect(
        lastPurchaseAgo(DateTime(2026, 12, 13, 23, 59), now),
        'a última ontem',
      );
      expect(
        lastPurchaseAgo(DateTime(2026, 12, 10, 20), now),
        'a última há 4 dias',
      );
      expect(
        lastPurchaseAgo(DateTime(2026, 11, 30), now),
        'a última há 14 dias',
      );
    });
  });
}
