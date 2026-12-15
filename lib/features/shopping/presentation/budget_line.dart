import 'package:flutter/material.dart';

import '../../../core/theme/tino_theme.dart';

/// Linha do orçamento (Folha-finalizar e Resumo-compra): "R$ X abaixo do
/// orçamento" 15/600 `action-soft-text` com check em `action`; acima,
/// alerta e texto em `danger-text`. O texto vem de `finishBudgetLine`.
class BudgetLine extends StatelessWidget {
  const BudgetLine(this.line, {super.key});
  final ({String text, bool over}) line;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final color = line.over ? c.dangerText : c.actionSoftText;
    return Row(
      children: [
        Icon(
          line.over ? TinoIcons.circleAlert : TinoIcons.circleCheck,
          fill: 1,
          size: TinoSize.iconCompact,
          color: line.over ? c.dangerText : c.action,
        ),
        const SizedBox(width: TinoSpace.s8),
        Expanded(
          child: Text(
            line.text,
            style: TinoType.corpo.withColor(color).weight(FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
