import 'package:flutter/widgets.dart';

import '../motion/tino_springs.dart';
import '../theme/tino_theme.dart';
import 'tino_card.dart';
import 'tino_pressable.dart';

/// Linha de item: altura mín. 64, padding 12/16, nome `corpo` 15/500, apoio
/// `secundario` 13/500 `text-secondary`, preço `preco` (Inter 15/600) à
/// direita. Com [onPressed],
/// pressionar M1 (0,96 + fundo `surface-soft`).
class TinoItemRow extends StatelessWidget {
  const TinoItemRow({
    super.key,
    required this.title,
    this.subtitle,
    this.price,
    this.leading,
    this.onPressed,
    this.titleMuted = false,
    this.highlight = 0,
  });

  final String title;

  /// Realce de linha nova (Casa-momento-entrou), de 0 a 1: fundo vai para
  /// `action-soft` e os textos para `action-soft-text`.
  final double highlight;

  /// Título em `text-secondary` (ex.: "Sem nome", que não é nome de verdade).
  final bool titleMuted;
  final String? subtitle;

  /// Já formatado (ex.: "R$ 7,98"). A formatação é regra do domínio.
  final String? price;
  final Widget? leading;
  final VoidCallback? onPressed;

  static const minHeight = 64.0;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final h = highlight.clamp(0.0, 1.0);
    Color ink(Color base) => Color.lerp(base, c.actionSoftText, h)!;
    Widget row(bool pressed) => AnimatedContainer(
      // Durante o realce a cor muda a cada quadro: sem atraso.
      duration: h > 0 ? Duration.zero : tinoSurfacePressDuration,
      curve: TinoCurves.easeOut,
      constraints: const BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.symmetric(
        horizontal: TinoSpace.s16,
        vertical: TinoSpace.s12,
      ),
      color: pressed ? c.surfaceSoft : Color.lerp(c.surface, c.actionSoft, h),
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: TinoSpace.s12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TinoType.corpo.withColor(
                    ink(titleMuted ? c.textSecondary : c.textPrimary),
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TinoType.secundario.withColor(ink(c.textSecondary)),
                  ),
              ],
            ),
          ),
          if (price != null) ...[
            const SizedBox(width: TinoSpace.s12),
            Text(
              price!,
              textAlign: TextAlign.right,
              style: TinoType.preco.withColor(ink(c.textPrimary)),
            ),
          ],
        ],
      ),
    );
    if (onPressed == null) return Semantics(container: true, child: row(false));
    return TinoPressable(
      onPressed: onPressed,
      scale: TinoPressScale.surface,
      builder: (context, pressed) => row(pressed),
    );
  }
}
