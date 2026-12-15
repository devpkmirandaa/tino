import 'package:flutter/material.dart';

/// Paleta oficial (design/tokens/tokens.json, v3). Fixa nos dois temas.
/// Em widgets, use os tokens semânticos de [TinoColorScheme].
abstract final class TinoColors {
  static const verdeTino = Color(0xFF1F6A4F);
  static const verdeTinoClaro = Color(0xFF9CDBBE);
  static const indigo = Color(0xFF445DAD);
  static const indigoClaro = Color(0xFFA1B4F8);
  static const neutroClaro = Color(0xFFF3F8F6);
  static const neutroEscuro = Color(0xFF111E19);

  /// Fundo e topo do scanner, sempre escuros nos dois temas.
  static const scannerCanvas = Color(0xFF0D100F);

  /// Texto, ícones e moldura sobre a câmera.
  static const scannerInk = Color(0xFFEBF0EE);
}

/// Tokens semânticos de cor por tema (design/tokens/tokens.json, v3).
@immutable
class TinoColorScheme extends ThemeExtension<TinoColorScheme> {
  const TinoColorScheme({
    required this.brightness,
    required this.canvas,
    required this.surface,
    required this.surfaceSoft,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.action,
    required this.onAction,
    required this.actionPressed,
    required this.actionSoft,
    required this.actionSoftText,
    required this.heroBg,
    required this.heroInk,
    required this.info,
    required this.infoSoft,
    required this.infoSoftText,
    required this.warning,
    required this.warningText,
    required this.warningSoft,
    required this.danger,
    required this.dangerText,
    required this.dangerSoft,
    required this.track,
    required this.scrim,
    required this.scrimOpacity,
  });

  final Brightness brightness;
  final Color canvas;
  final Color surface;

  /// Um tom acima da surface: botões secundários, chips em repouso.
  final Color surfaceSoft;

  /// Divisória decorativa de 1 px (abaixo de 3:1).
  final Color border;

  /// Contorno de campo focado e de controles.
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;

  /// A única cor de ação.
  final Color action;
  final Color onAction;
  final Color actionPressed;

  /// Fundo verde suave: pílula da aba ativa, confirmação, sucesso.
  final Color actionSoft;
  final Color actionSoftText;

  /// Bloco verde da Boas-vindas e o que vai sobre ele.
  final Color heroBg;
  final Color heroInk;

  /// Informação (ícone, texto curto). Nunca botão.
  final Color info;

  /// Fundo da lista em uso e de avisos neutros.
  final Color infoSoft;
  final Color infoSoftText;

  /// Só barra e ícone de atenção, nunca texto nem bloco.
  final Color warning;
  final Color warningText;
  final Color warningSoft;

  /// Excedido e excluir.
  final Color danger;
  final Color dangerText;
  final Color dangerSoft;

  /// Trilha da barra de orçamento e de progresso.
  final Color track;

  /// Véu atrás de folhas e janelas, opaco. A opacidade do token fica em
  /// [scrimOpacity].
  final Color scrim;
  final double scrimOpacity;

  static const light = TinoColorScheme(
    brightness: Brightness.light,
    canvas: TinoColors.neutroClaro,
    surface: Color(0xFFFFFFFF),
    surfaceSoft: Color(0xFFE7EFEC),
    border: Color(0xFFD0DAD6),
    borderStrong: Color(0xFF6B7470),
    textPrimary: TinoColors.neutroEscuro,
    textSecondary: Color(0xFF505F59),
    action: TinoColors.verdeTino,
    onAction: Color(0xFFFFFFFF),
    actionPressed: Color(0xFF0B523B),
    actionSoft: Color(0xFFD3F0E2),
    actionSoftText: Color(0xFF0B4F38),
    heroBg: TinoColors.verdeTino,
    heroInk: TinoColors.neutroClaro,
    info: TinoColors.indigo,
    infoSoft: Color(0xFFE2EBFF),
    infoSoftText: Color(0xFF2C4188),
    warning: Color(0xFFB07A20),
    warningText: Color(0xFF754B10),
    warningSoft: Color(0xFFFBEDD1),
    danger: Color(0xFFC03A51),
    dangerText: Color(0xFFA4273F),
    dangerSoft: Color(0xFFFFE7E8),
    track: Color(0xFFE7EFEC),
    scrim: Color(0xFF0A110F),
    scrimOpacity: 0.4,
  );

  static const dark = TinoColorScheme(
    brightness: Brightness.dark,
    canvas: Color(0xFF0D100F),
    surface: Color(0xFF181B19),
    surfaceSoft: Color(0xFF222524),
    border: Color(0xFF313433),
    borderStrong: Color(0xFF8C908E),
    textPrimary: Color(0xFFEBF0EE),
    textSecondary: Color(0xFFA2A6A4),
    action: TinoColors.verdeTinoClaro,
    onAction: Color(0xFF141615),
    actionPressed: Color(0xFF84C0A6),
    actionSoft: Color(0xFF133529),
    actionSoftText: Color(0xFFA6E0C6),
    heroBg: Color(0xFF133529),
    heroInk: Color(0xFFA6E0C6),
    info: TinoColors.indigoClaro,
    infoSoft: Color(0xFF222A44),
    infoSoftText: Color(0xFFBBCBFF),
    warning: Color(0xFFE6B55D),
    warningText: Color(0xFFF2C777),
    warningSoft: Color(0xFF3C2A0E),
    danger: Color(0xFFF37986),
    dangerText: Color(0xFFFF9DA5),
    dangerSoft: Color(0xFF441D22),
    track: Color(0xFF262928),
    scrim: Color(0xFF000000),
    scrimOpacity: 0.6,
  );

  static TinoColorScheme of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  @override
  TinoColorScheme copyWith() => this;

  /// Troca de tema sem interpolar cores (as duas paletas são fixas).
  @override
  TinoColorScheme lerp(TinoColorScheme? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

extension TinoThemeContext on BuildContext {
  /// Tokens de cor do tema atual.
  TinoColorScheme get tino =>
      Theme.of(this).extension<TinoColorScheme>() ?? TinoColorScheme.light;
}
