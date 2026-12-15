import 'package:flutter/widgets.dart';

import '../theme/tino_theme.dart';
import 'tino_pressable.dart';

/// Contador de quantidade da planta v3 (Scanner-lido, Scanner-editar):
/// pílula `surface-soft` sem borda, − e + com ícone 24, número 17/700
/// tabular. Padrão com 56 de altura (botões 52 de largura); [compact] com
/// 52, ao lado de um campo (botões 48). Respeita [min] e [max].
class TinoQuantityStepper extends StatelessWidget {
  const TinoQuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 999,
    this.compact = false,
    this.semanticLabel = 'Quantidade',
  });

  final int value;
  final ValueChanged<int>? onChanged;
  final int min;
  final int max;
  final bool compact;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final change = onChanged;
    final height = compact ? TinoSize.inputHeight : TinoSize.buttonHeight;
    final buttonWidth = compact ? TinoSize.touchTarget : 52.0;
    Widget button(IconData icon, String label, VoidCallback? onPressed) =>
        TinoPressable(
          onPressed: onPressed,
          semanticLabel: label,
          excludeSemantics: true,
          builder: (context, _) => SizedBox(
            width: buttonWidth,
            height: height,
            child: Icon(
              icon,
              size: TinoSize.icon,
              color: onPressed == null ? c.textSecondary : c.textPrimary,
            ),
          ),
        );
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: c.surfaceSoft,
        borderRadius: BorderRadius.circular(TinoRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(
            TinoIcons.minus,
            'Diminuir quantidade',
            change == null || value <= min ? null : () => change(value - 1),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: compact ? 28 : 32),
            child: Semantics(
              label: semanticLabel,
              value: '$value',
              excludeSemantics: true,
              child: Text(
                '$value',
                textAlign: TextAlign.center,
                style: TinoType.tituloSecao.withColor(c.textPrimary).money,
              ),
            ),
          ),
          button(
            TinoIcons.plus,
            'Aumentar quantidade',
            change == null || value >= max ? null : () => change(value + 1),
          ),
        ],
      ),
    );
  }
}
