import 'package:flutter/widgets.dart';

import '../theme/tino_theme.dart';

/// Tamanho do valor em destaque.
enum TinoAmountSize {
  /// Total da compra: número 44/700, "R$" 20/600 (46%) alinhado ao topo.
  hero,

  /// Valor de cartão e folha: número 30/700, "R$" 14/600 alinhado ao topo.
  sheet,
}

/// Valor em reais com o "R$" menor ao lado, como nas telas da planta.
/// [amount] já vem formatado sem o símbolo ("25,50"); a formatação é regra
/// do domínio. Lido como "R$ 25,50".
class TinoAmount extends StatelessWidget {
  const TinoAmount(
    this.amount, {
    super.key,
    this.size = TinoAmountSize.hero,
    this.color,
  });

  final String amount;
  final TinoAmountSize size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? context.tino.textPrimary;
    final hero = size == TinoAmountSize.hero;
    final number = (hero ? TinoType.numeroHeroi : TinoType.numeroFolha)
        .withColor(ink);
    final symbol = TinoTypeStyle(
      hero ? 20 : 14,
      hero ? 20 : 16,
      FontWeight.w600,
      0,
      tinoNumberFamily,
    ).withColor(ink);
    return Semantics(
      label: 'R\$ $amount',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: hero ? 4 : 3),
            child: Text('R\$', style: symbol),
          ),
          SizedBox(width: hero ? TinoSpace.s4 : 3),
          Flexible(
            child: Text(
              amount,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: number,
            ),
          ),
        ],
      ),
    );
  }
}
