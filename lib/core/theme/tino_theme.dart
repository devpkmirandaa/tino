import 'package:flutter/material.dart';

import 'tino_colors.dart';
import 'tino_typography.dart';

export 'tino_colors.dart';
export 'tino_icons.dart';
export 'tino_typography.dart';

// Fonte da verdade de todos os valores: design/tokens/tokens.json (v3).

/// Múltiplos de 4 (e 2 para ajuste fino).
abstract final class TinoSpace {
  static const s2 = 2.0;
  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s32 = 32.0;
  static const s40 = 40.0;
  static const s48 = 48.0;
  static const s64 = 64.0;
}

abstract final class TinoRadius {
  /// Etiquetas e selos (radius-pequeno).
  static const chip = 8.0;

  /// Itens dentro de cartão (radius-medio).
  static const medio = 12.0;

  /// Campos de texto (radius-campo).
  static const control = 16.0;

  /// Cartão compacto. O v3 não tem: usa o raio do campo.
  static const cardCompact = 16.0;

  /// Cartões e grupos de lista (radius-cartao).
  static const card = 24.0;

  /// Topo das folhas (radius-folha).
  static const panel = 28.0;

  /// Botões, pílulas, barra de orçamento.
  static const pill = 999.0;
}

abstract final class TinoSize {
  static const touchTarget = 48.0;
  static const buttonHeight = 56.0;
  static const inputHeight = 52.0;
  static const itemRow = 64.0;
  static const barHeight = 12.0;
  static const icon = 24.0;
  static const iconCompact = 20.0;
  static const iconEmpty = 40.0;
  static const borderWidth = 1.0;
}

/// Tema claro. Mantido para os pontos de entrada atuais do app.
ThemeData buildTinoLightTheme() => buildTinoTheme(Brightness.light);

/// Tema completo a partir dos tokens de [TinoColorScheme].
///
/// Claro ou escuro conforme a aparência escolhida em Ajustes.
ThemeData buildTinoTheme(Brightness brightness) {
  final c = TinoColorScheme.of(brightness);
  final defaults = brightness == Brightness.dark
      ? const ColorScheme.dark()
      : const ColorScheme.light();
  final scheme = defaults.copyWith(
    primary: c.action,
    onPrimary: c.onAction,
    primaryContainer: c.actionSoft,
    onPrimaryContainer: c.actionSoftText,
    error: c.danger,
    onError: c.surface,
    errorContainer: c.dangerSoft,
    onErrorContainer: c.dangerText,
    secondary: c.action,
    onSecondary: c.onAction,
    secondaryContainer: c.surfaceSoft,
    onSecondaryContainer: c.textPrimary,
    surface: c.surface,
    onSurface: c.textPrimary,
    onSurfaceVariant: c.textSecondary,
    outline: c.borderStrong,
    outlineVariant: c.border,
    surfaceContainerLow: c.surfaceSoft,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: tinoFontFamily,
    scaffoldBackgroundColor: c.canvas,
    extensions: [c],
  );
  final primary = c.textPrimary;
  final secondary = c.textSecondary;
  final label = TinoType.botao.withColor(primary);
  // Botões são pílula na planta v3.
  const control = StadiumBorder();
  const buttonSize = Size(TinoSize.touchTarget, TinoSize.touchTarget);
  const buttonPadding = EdgeInsets.symmetric(
    horizontal: TinoSpace.s16,
    vertical: TinoSpace.s12,
  );
  OutlineInputBorder inputBorder(
    Color color, [
    double width = TinoSize.borderWidth,
  ]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(TinoRadius.control),
    borderSide: BorderSide(color: color, width: width),
  );

  return base.copyWith(
    textTheme: _withWeightAxis(
      base.textTheme.copyWith(
        displaySmall: TinoType.numeroHeroi.withColor(primary),
        headlineLarge: TinoType.tituloTela.withColor(primary),
        titleLarge: TinoType.tituloSecao.withColor(primary),
        titleMedium: TinoType.tituloSecao.withColor(primary),
        bodyLarge: TinoType.corpo.withColor(primary),
        bodyMedium: TinoType.secundario.withColor(secondary),
        labelLarge: label,
        labelSmall: TinoType.rotulo.withColor(secondary),
        bodySmall: TinoType.secundario.withColor(secondary),
      ),
    ),
    // Material Symbols Rounded, peso 400, contorno; o ativo pede fill: 1.
    // No escuro o grau −25 afina o traço, como na planta.
    iconTheme: IconThemeData(
      size: TinoSize.icon,
      color: c.action,
      fill: 0,
      weight: 400,
      grade: brightness == Brightness.dark ? -25 : 0,
      opticalSize: TinoSize.icon,
    ),
    dividerTheme: DividerThemeData(
      color: c.border,
      thickness: TinoSize.borderWidth,
      space: TinoSize.borderWidth,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            backgroundColor: c.action,
            foregroundColor: c.onAction,
            minimumSize: buttonSize,
            padding: buttonPadding,
            shape: control,
            textStyle: label,
          ).copyWith(
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            backgroundColor: WidgetStateProperty.resolveWith(
              (s) =>
                  s.contains(WidgetState.pressed) ? c.actionPressed : c.action,
            ),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.action,
        minimumSize: buttonSize,
        padding: buttonPadding,
        side: BorderSide(color: c.action),
        shape: control,
        textStyle: label,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.action,
        minimumSize: buttonSize,
        padding: buttonPadding,
        shape: control,
        textStyle: label,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        minimumSize: buttonSize,
        backgroundColor: c.surface,
        foregroundColor: c.textSecondary,
        selectedBackgroundColor: c.surfaceSoft,
        selectedForegroundColor: c.action,
        side: BorderSide(color: c.borderStrong),
        shape: control,
        textStyle: label,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      constraints: const BoxConstraints(minHeight: TinoSize.inputHeight),
      // 14 vertical centraliza o texto de 24 px na altura de 52.
      contentPadding: const EdgeInsets.symmetric(
        horizontal: TinoSpace.s16,
        vertical: 14,
      ),
      labelStyle: TinoType.secundario.withColor(secondary),
      border: inputBorder(c.borderStrong),
      enabledBorder: inputBorder(c.borderStrong),
      focusedBorder: inputBorder(c.action, 2),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.action,
      linearTrackColor: c.track,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: c.border,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(TinoRadius.panel),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TinoRadius.panel),
      ),
      titleTextStyle: TinoType.secao.withColor(primary),
      contentTextStyle: TinoType.corpo.withColor(primary),
    ),
  );
}

/// Estilos do Material que o Tino não redefine também levam o eixo `wght`.
TextTheme _withWeightAxis(TextTheme theme) {
  // O peso dos estilos do Material vem da geometria M3, aplicada só no
  // Theme.of; mesclar aqui é o mesmo que o Flutter faz depois.
  final t = Typography.material2021().englishLike.merge(theme);
  TextStyle? axis(TextStyle? s) => s?.withWeightAxis;
  return t.copyWith(
    displayLarge: axis(t.displayLarge),
    displayMedium: axis(t.displayMedium),
    displaySmall: axis(t.displaySmall),
    headlineLarge: axis(t.headlineLarge),
    headlineMedium: axis(t.headlineMedium),
    headlineSmall: axis(t.headlineSmall),
    titleLarge: axis(t.titleLarge),
    titleMedium: axis(t.titleMedium),
    titleSmall: axis(t.titleSmall),
    bodyLarge: axis(t.bodyLarge),
    bodyMedium: axis(t.bodyMedium),
    bodySmall: axis(t.bodySmall),
    labelLarge: axis(t.labelLarge),
    labelMedium: axis(t.labelMedium),
    labelSmall: axis(t.labelSmall),
  );
}
