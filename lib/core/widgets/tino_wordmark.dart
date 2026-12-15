import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/tino_colors.dart';

/// Logotipo "tino" da planta (design/telas: Abertura, Boas-vindas, Sobre;
/// o mesmo do ícone do app), em `assets/branding/tino-logo.svg`.
class TinoWordmark extends StatelessWidget {
  const TinoWordmark({super.key, required this.height, this.color});

  /// Largura do desenho por unidade de altura (viewBox 338,02 × 94,27).
  static const aspectRatio = 338.02 / 94.27;

  final double height;

  /// Tinta; nulo, o `text-primary` do tema (positivo no claro, negativo no
  /// escuro).
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/branding/tino-logo.svg',
    width: height * aspectRatio,
    height: height,
    fit: BoxFit.contain,
    colorFilter: ColorFilter.mode(
      color ?? context.tino.textPrimary,
      BlendMode.srcIn,
    ),
    semanticsLabel: 'Tino',
  );
}
