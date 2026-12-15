import 'package:flutter/material.dart' show Colors;
import 'package:flutter/widgets.dart';

import '../motion/tino_springs.dart';
import '../theme/tino_theme.dart';
import 'tino_pressable.dart';

enum _Variant { primary, outlined, text }

/// Tamanho do botão primário. Na planta v3 todos têm 56 e são pílula; o
/// [scan] só usa o ícone de 24.
enum TinoButtonSize { regular, scan, large }

/// Botões base (planta em design/telas) com M1.
class TinoButton extends StatelessWidget {
  /// Pílula de 56, fundo `action`, texto `on-action` 16/700; pressionado
  /// `action-pressed`.
  const TinoButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.size = TinoButtonSize.regular,
    this.expand = false,
  }) : _variant = _Variant.primary,
       accent = false;

  /// Secundário: pílula de 48, fundo `surface-soft`, texto `botao`
  /// `text-primary` ou `action`. (A planta usa 15/700, fora da escala v3:
  /// aguarda aprovação.)
  /// [tall]: 56, ao lado do contador ("Desfazer", "Ler de novo" no scanner).
  const TinoButton.outlined({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.accent = false,
    this.expand = false,
    bool tall = false,
  }) : _variant = _Variant.outlined,
       size = tall ? TinoButtonSize.large : TinoButtonSize.regular;

  /// Altura 48, sem fundo, texto `action` 14/600. [muted]: texto
  /// `text-secondary`, para ação secundária ("Tirar do carrinho").
  const TinoButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = false,
    bool muted = false,
  }) : _variant = _Variant.text,
       size = TinoButtonSize.regular,
       accent = !muted;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final TinoButtonSize size;
  final bool expand;

  /// No contornado, texto em `action` em vez de `text-primary`.
  final bool accent;
  final _Variant _variant;

  static const _colorDuration = Duration(milliseconds: 100);

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final enabled = onPressed != null;
    final scan = size == TinoButtonSize.scan;
    final tall = _variant == _Variant.outlined && size == TinoButtonSize.large;
    final height = _variant == _Variant.primary || tall
        ? TinoSize.buttonHeight
        : TinoSize.touchTarget;
    const style = TinoType.botao;

    return TinoPressable(
      onPressed: onPressed,
      semanticLabel: label,
      excludeSemantics: true,
      builder: (context, pressed) {
        final (Color background, Color foreground) = switch (_variant) {
          _Variant.primary when !enabled => (c.surfaceSoft, c.textSecondary),
          _Variant.primary => (
            pressed ? c.actionPressed : c.action,
            c.onAction,
          ),
          _ when !enabled => (Colors.transparent, c.textSecondary),
          _Variant.outlined => (
            pressed ? c.border : c.surfaceSoft,
            accent ? c.action : c.textPrimary,
          ),
          _Variant.text => (
            Colors.transparent,
            accent ? c.action : c.textSecondary,
          ),
        };
        final content = Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: scan || tall ? TinoSize.icon : TinoSize.iconCompact,
                color: foreground,
              ),
              const SizedBox(width: TinoSpace.s8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style.withColor(foreground),
              ),
            ),
          ],
        );
        return AnimatedContainer(
          duration: _colorDuration,
          curve: TinoCurves.easeOut,
          constraints: BoxConstraints(
            minHeight: height,
            minWidth: TinoSize.touchTarget,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: switch (_variant) {
              _Variant.primary => TinoSpace.s24,
              _Variant.outlined => TinoSpace.s16,
              _Variant.text => TinoSpace.s12,
            },
          ),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(TinoRadius.pill),
          ),
          alignment: Alignment.center,
          child: content,
        );
      },
    );
  }
}

/// Botão só ícone, 48 × 48, sempre com rótulo de acessibilidade.
class TinoIconButton extends StatelessWidget {
  const TinoIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.accent = false,
    this.compact = false,
    this.muted = false,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;

  /// Ícone em `action` em vez de `text-primary`.
  final bool accent;

  /// Ícone em `text-secondary` (engrenagem de Ajustes, fechar).
  final bool muted;

  /// Ícone de 20 em vez de 24; a área de toque continua 48.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final color = onPressed == null || muted
        ? c.textSecondary
        : accent
        ? c.action
        : c.textPrimary;
    return TinoPressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      excludeSemantics: true,
      builder: (context, _) => SizedBox.square(
        dimension: TinoSize.touchTarget,
        child: Center(
          child: Icon(
            icon,
            size: compact ? TinoSize.iconCompact : TinoSize.icon,
            color: color,
          ),
        ),
      ),
    );
  }
}

/// Botão redondo de 56 da barra de ação: fundo `surface-soft`, ícone 24
/// `text-primary` (Digitar, Finalizar). Sempre com rótulo de acessibilidade.
/// [danger]: ícone `danger-text` (Tirar do carrinho). [active]: fundo
/// `action` e ícone `on-action` preenchido (lanterna ligada).
class TinoRoundButton extends StatelessWidget {
  const TinoRoundButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.danger = false,
    this.active = false,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final bool danger;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return TinoPressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      selected: active ? true : null,
      excludeSemantics: true,
      builder: (context, pressed) => AnimatedContainer(
        duration: TinoButton._colorDuration,
        width: TinoSize.buttonHeight,
        height: TinoSize.buttonHeight,
        decoration: BoxDecoration(
          color: switch ((active, pressed)) {
            (true, true) => c.actionPressed,
            (true, false) => c.action,
            (false, true) => c.border,
            (false, false) => c.surfaceSoft,
          },
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: TinoSize.icon,
          fill: active ? 1 : 0,
          color: onPressed == null
              ? c.textSecondary
              : danger
              ? c.dangerText
              : active
              ? c.onAction
              : c.textPrimary,
        ),
      ),
    );
  }
}
