import 'budget.dart';
import 'cart.dart';
import 'money.dart';

/// Compra finalizada, somente leitura.
final class FinishedPurchase {
  const FinishedPurchase({
    required this.id,
    required this.finishedAt,
    required this.cart,
    this.budget,
    this.place,
    this.listName,
  });

  final int id;
  final DateTime finishedAt;
  final Cart cart;
  final Money? budget;

  /// "Onde foi a compra?", se a pessoa disse.
  final String? place;

  /// Lista usada, com o nome que tinha ao concluir.
  final String? listName;

  BudgetStatus get status => budgetStatus(cart.total, budget);
}

/// Mercado digitado ao finalizar: sem espaços nas pontas; vazio vira nulo.
String? cleanPlace(String? text) {
  final t = text?.trim().replaceAll(RegExp(r'\s+'), ' ');
  return t == null || t.isEmpty ? null : t;
}

/// Selo do Finalizar: quanto sobrou ou passou do orçamento (nulo sem
/// orçamento). [over] pede o selo invertido.
({String text, bool over})? budgetSeal(Money total, Money? budget) {
  if (budget == null) return null;
  if (total > budget) {
    return (
      text: 'Passou ${(total - budget).format()} do orçamento',
      over: true,
    );
  }
  return (
    text: 'Sobraram ${(budget - total).format()} do orçamento',
    over: false,
  );
}

/// Itens da lista que ficaram fora, no Finalizar (Folha-finalizar):
/// "4 itens da lista ficaram fora" e "Arroz, café, leite e detergente.
/// Continuam na lista." Nulo se a lista foi toda pega.
({String title, String detail})? leftOutSummary(List<String> names) {
  if (names.isEmpty) return null;
  final title = names.length == 1
      ? '1 item da lista ficou fora'
      : '${names.length} itens da lista ficaram fora';
  final joined = names.length == 1
      ? names.single
      : '${names.sublist(0, names.length - 1).join(', ')} e ${names.last}';
  final rest = names.length == 1 ? 'Continua na lista.' : 'Continuam na lista.';
  return (title: title, detail: '$joined. $rest');
}
