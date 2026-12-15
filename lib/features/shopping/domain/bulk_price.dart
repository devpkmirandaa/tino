import 'money.dart';

/// Preço escolhido em etiquetas com varejo e atacado.
enum PriceMode { retail, bulk }

/// Preço que vale para [quantity] (Scanner-momento-atacado): com a
/// quantidade no mínimo do atacado ou acima, o Tino marca o atacado
/// sozinho; abaixo, volta pro varejo. [manual] é o toque da pessoa no outro
/// preço e vence a regra. Sem mínimo lido, fica no varejo.
PriceMode priceModeFor({
  required int quantity,
  required int? bulkMin,
  PriceMode? manual,
}) =>
    manual ??
    (bulkMin != null && quantity >= bulkMin
        ? PriceMode.bulk
        : PriceMode.retail);

/// Quanto o atacado economiza em [quantity] unidades frente ao varejo.
/// Nulo se não economiza.
Money? bulkSavings(Money retail, Money bulk, int quantity) {
  final saved = (retail - bulk) * quantity;
  return saved.cents > 0 ? saved : null;
}
