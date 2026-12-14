import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/tino_theme.dart';

/// Três abas (design/telas/canvas.json): Comprar (inicial), Listas
/// e Histórico. Ajustes fica na engrenagem do Comprar.
class TinoShell extends StatelessWidget {
  const TinoShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    (label: 'Comprar', icon: TinoIcons.shoppingCart),
    (label: 'Listas', icon: TinoIcons.listChecks),
    (label: 'Histórico', icon: TinoIcons.history),
  ];

  /// Altura da barra, incluindo a área segura de baixo.
  static const barHeight = 76.0;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return PopScope(
      canPop: navigationShell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && navigationShell.currentIndex != 0) {
          navigationShell.goBranch(0);
        }
      },
      child: Scaffold(
        body: SafeArea(bottom: false, child: navigationShell),
        bottomNavigationBar: Container(
          constraints: BoxConstraints(
            minHeight:
                barHeight - TinoSpace.s16 + _max(bottomInset, TinoSpace.s16),
          ),
          padding: EdgeInsets.fromLTRB(
            TinoSpace.s8,
            TinoSpace.s8,
            TinoSpace.s8,
            _max(bottomInset, TinoSpace.s16),
          ),
          color: c.surface,
          child: Semantics(
            container: true,
            label: 'Navegação principal',
            child: Row(
              children: [
                for (var index = 0; index < _destinations.length; index++)
                  Expanded(
                    child: _NavigationItem(
                      label: _destinations[index].label,
                      icon: _destinations[index].icon,
                      selected: navigationShell.currentIndex == index,
                      onTap: () => navigationShell.goBranch(
                        index,
                        initialLocation: index == navigationShell.currentIndex,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static double _max(double a, double b) => a > b ? a : b;
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    // Ativo: pílula action-soft, ícone preenchido e rótulo 700 em
    // text-primary. Inativo: contorno e rótulo 600 em text-secondary.
    final labelColor = selected ? c.textPrimary : c.textSecondary;
    final pill = selected ? c.actionSoft : c.actionSoft.withValues(alpha: 0);
    final weight = selected ? FontWeight.w700 : FontWeight.w600;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250);
    return Semantics(
      key: ValueKey('destination-$label'),
      label: label,
      button: true,
      selected: selected,
      onTap: onTap,
      child: GestureDetector(
        key: ValueKey('nav-$label'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        excludeFromSemantics: true,
        child: ExcludeSemantics(
          // Área de toque ocupa a faixa da barra (76 − 8 − 16 = 52) e
          // cresce com texto ampliado; o conteúdo fica centralizado.
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: TinoShell.barHeight - TinoSpace.s8 - TinoSpace.s16,
            ),
            child: Center(
              heightFactor: 1,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Cor e preenchimento trocam em tempo-medio (250 ms).
                  AnimatedContainer(
                    duration: duration,
                    width: 56,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: pill,
                      borderRadius: BorderRadius.circular(TinoRadius.pill),
                    ),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: selected ? 1 : 0),
                      duration: duration,
                      builder: (context, fill, _) => Icon(
                        icon,
                        size: TinoSize.icon,
                        fill: fill,
                        color: Color.lerp(
                          c.textSecondary,
                          c.actionSoftText,
                          fill,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: TinoSpace.s4),
                  AnimatedDefaultTextStyle(
                    duration: duration,
                    style: TinoType.rotulo.withColor(labelColor).weight(weight),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
