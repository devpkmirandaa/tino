import '../../shopping/domain/finished_purchase.dart';
import '../../shopping/domain/money.dart';

/// Textos e contas do Histórico (design/telas/Historico.dc.html) e do Resumo
/// da compra (design/telas/Resumo-compra.dc.html).

const _months = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

const _weekdays = [
  'Segunda',
  'Terça',
  'Quarta',
  'Quinta',
  'Sexta',
  'Sábado',
  'Domingo',
];

String _capitalized(String s) => '${s[0].toUpperCase()}${s.substring(1)}';

/// "Novembro".
String monthName(int month) => _capitalized(_months[month - 1]);

/// "nov": rótulo da barra do mês.
String monthShort(int month) => _months[month - 1].substring(0, 3);

/// Total e número de compras de um mês.
typedef MonthTotal = ({int year, int month, Money total, int count});

/// Os últimos [count] meses até o de [now], do mais antigo ao atual, com
/// total e compras de cada um (mês sem compra vem zerado). Barras do
/// Histórico.
List<MonthTotal> lastMonths(
  Iterable<FinishedPurchase> purchases,
  DateTime now, {
  int count = 6,
}) => [
  for (var back = count - 1; back >= 0; back--)
    _monthTotal(purchases, DateTime(now.year, now.month - back)),
];

MonthTotal _monthTotal(Iterable<FinishedPurchase> purchases, DateTime month) {
  var total = Money.zero;
  var count = 0;
  for (final p in purchases) {
    if (p.finishedAt.year == month.year && p.finishedAt.month == month.month) {
      total += p.cart.total;
      count++;
    }
  }
  return (year: month.year, month: month.month, total: total, count: count);
}

/// Altura de cada barra, de 0 a 1, proporcional ao mês de maior gasto.
List<double> barHeights(List<MonthTotal> months) {
  final max = months.fold(0, (m, t) => t.total.cents > m ? t.total.cents : m);
  return [for (final t in months) max == 0 ? 0 : t.total.cents / max];
}

/// "Novembro · 4 compras", acima do total do mês.
String monthHeader(MonthTotal m) =>
    '${monthName(m.month)} · ${purchaseCount(m.count)}';

/// Compras do mês, da mais recente para a mais antiga.
List<FinishedPurchase> purchasesIn(
  Iterable<FinishedPurchase> purchases,
  int year,
  int month,
) =>
    [
      for (final p in purchases)
        if (p.finishedAt.year == year && p.finishedAt.month == month) p,
    ]..sort((a, b) {
      final c = b.finishedAt.compareTo(a.finishedAt);
      return c != 0 ? c : b.id.compareTo(a.id);
    });

/// Bloco de um mês fora das barras.
typedef MonthGroup = ({String label, List<FinishedPurchase> purchases});

/// Compras de antes dos últimos [count] meses (as barras não alcançam),
/// por mês, da mais recente para a mais antiga. Mês de outro ano leva o
/// ano: "Março de 2025".
List<MonthGroup> olderMonths(
  Iterable<FinishedPurchase> purchases,
  DateTime now, {
  int count = 6,
}) {
  final start = DateTime(now.year, now.month - (count - 1));
  final older =
      [
        for (final p in purchases)
          if (p.finishedAt.isBefore(start)) p,
      ]..sort((a, b) {
        final c = b.finishedAt.compareTo(a.finishedAt);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
  final groups = <MonthGroup>[];
  (int, int)? key;
  for (final p in older) {
    final at = p.finishedAt;
    if (key != (at.year, at.month)) {
      key = (at.year, at.month);
      final label = at.year == now.year
          ? monthName(at.month)
          : '${monthName(at.month)} de ${at.year}';
      groups.add((label: label, purchases: []));
    }
    groups.last.purchases.add(p);
  }
  return groups;
}

/// "Nenhuma compra", "1 compra", "3 compras".
String purchaseCount(int n) => switch (n) {
  0 => 'Nenhuma compra',
  1 => '1 compra',
  _ => '$n compras',
};

/// "1 item", "18 itens".
String itemCount(int n) => n == 1 ? '1 item' : '$n itens';

/// "4 de novembro", com o ano quando não é o atual.
String dayMonth(DateTime at, DateTime now) {
  final base = '${at.day} de ${_months[at.month - 1]}';
  return at.year == now.year ? base : '$base de ${at.year}';
}

/// Data da linha: "Hoje", "Ontem" ou "28 de outubro" (dias de calendário).
String purchaseDay(DateTime at, DateTime now) {
  final day = DateTime(at.year, at.month, at.day);
  final today = DateTime(now.year, now.month, now.day);
  if (day == today) return 'Hoje';
  if (day == DateTime(now.year, now.month, now.day - 1)) return 'Ontem';
  return dayMonth(at, now);
}

/// Apoio da linha (Historico): "N itens · lista"; sem lista, o orçamento
/// ("dentro do orçamento" ou "passou do orçamento"); sem os dois, o
/// mercado; sem nada, só "N itens".
String purchaseLine(FinishedPurchase p) {
  final budget = switch (p.budget) {
    null => null,
    final b when p.cart.total > b => 'passou do orçamento',
    _ => 'dentro do orçamento',
  };
  return [
    itemCount(p.cart.items.length),
    ?(p.listName ?? budget ?? p.place),
  ].join(' · ');
}

/// Subtítulo do Resumo: "Domingo · Mercado do bairro" (sem mercado, só o
/// dia da semana).
String summarySubtitle(FinishedPurchase p) =>
    [_weekdays[p.finishedAt.weekday - 1], ?p.place].join(' · ');

/// Acima do total do Resumo: "Total · 18 itens · Compra do mês".
String summaryTotalLine(FinishedPurchase p) =>
    ['Total', itemCount(p.cart.items.length), ?p.listName].join(' · ');
