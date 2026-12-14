/// Textos do Comprar (design/telas/Casa-*.dc.html) que dependem de contas.
library;

/// O que falta da lista de [total] itens: "faltam arroz", "faltam arroz e
/// café", "faltam arroz, café e mais 2". Sem nada faltando: "tudo no
/// carrinho"; lista sem itens: "lista sem itens".
String pendingSummary(int total, List<String> pending) => switch (pending) {
  _ when total == 0 => 'lista sem itens',
  [] => 'tudo no carrinho',
  [final a] => 'faltam $a',
  [final a, final b] => 'faltam $a e $b',
  [final a, final b, ...final rest] => 'faltam $a, $b e mais ${rest.length}',
};

/// Quando foi a última compra, em dias de calendário: "a última hoje",
/// "a última ontem", "a última há 4 dias".
String lastPurchaseAgo(DateTime last, DateTime now) {
  // Datas em UTC para a troca de horário de verão não comer um dia.
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(last.year, last.month, last.day)).inDays;
  return switch (days) {
    <= 0 => 'a última hoje',
    1 => 'a última ontem',
    _ => 'a última há $days dias',
  };
}
