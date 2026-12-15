import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Marca compartilhada, com proporção e cores do SVG original.
class TinoWordmark extends StatelessWidget {
  const TinoWordmark({super.key, this.width = 88, this.color});

  /// Largura do desenho por unidade de altura (viewBox 36,03 × 13,92).
  static const aspectRatio = 36.03 / 13.92;

  final double width;

  /// Tinta do desenho; o `text-primary` do tema dá o positivo no claro e o
  /// negativo no escuro. Nulo, fica a tinta do arquivo (positivo).
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/branding/tino-wordmark.svg',
    width: width,
    height: width / aspectRatio,
    fit: BoxFit.contain,
    colorFilter: color == null
        ? null
        : ColorFilter.mode(color!, BlendMode.srcIn),
    semanticsLabel: 'Tino',
  );
}
