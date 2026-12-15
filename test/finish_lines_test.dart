import 'package:flutter_test/flutter_test.dart';
import 'package:tino/features/shopping/domain/budget.dart';
import 'package:tino/features/shopping/domain/finished_purchase.dart';
import 'package:tino/features/shopping/domain/money.dart';

void main() {
  group('Finalizar', () {
    const budget = Money(15000);

    test('linha do orçamento: abaixo, exato, acima e sem', () {
      expect(finishBudgetLine(const Money(2550), budget), (
        text: 'R\$ 124,50 abaixo do orçamento',
        over: false,
      ));
      expect(finishBudgetLine(budget, budget), (
        text: 'Bem no orçamento',
        over: false,
      ));
      expect(finishBudgetLine(const Money(15840), budget), (
        text: 'R\$ 8,40 acima do orçamento',
        over: true,
      ));
      expect(finishBudgetLine(const Money(2550), null), isNull);
    });

    test('itens da lista que ficaram fora', () {
      expect(leftOutSummary(['Arroz', 'café', 'leite', 'detergente']), (
        title: '4 itens da lista ficaram fora',
        detail: 'Arroz, café, leite e detergente. Continuam na lista.',
      ));
      expect(leftOutSummary(['Arroz', 'café']), (
        title: '2 itens da lista ficaram fora',
        detail: 'Arroz e café. Continuam na lista.',
      ));
      expect(leftOutSummary(['Arroz']), (
        title: '1 item da lista ficou fora',
        detail: 'Arroz. Continua na lista.',
      ));
      expect(leftOutSummary([]), isNull);
    });
  });
}
