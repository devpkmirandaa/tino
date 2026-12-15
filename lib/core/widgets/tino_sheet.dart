import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../motion/tino_springs.dart';
import '../theme/tino_theme.dart';
import 'tino_cascade_block.dart';
import 'tino_sheet_scope.dart';

/// Regras do M5 (design/motion/motion.md).
abstract final class TinoSheetMotion {
  /// Fecha ao soltar depois de descer mais que esta fração da altura...
  static const dismissFraction = 0.3;

  /// ...ou com velocidade pra baixo acima desta (px/s).
  static const dismissVelocity = 800.0;

  /// Arrastar pra cima: deslocamento × 0,3.
  static const upResistance = 0.3;

  /// Cascata do conteúdo: cada bloco sobe deste deslocamento (px).
  static const blockOffset = 24.0;
}

/// Abre uma folha (M5): sobe com a mola `folha`, `scrim` a 0,5, tela de trás
/// recua se houver um [TinoSheetScope] acima de [context], e os [blocks]
/// entram em cascata (y 24 → 0 + opacidade, 60 ms, mola `cartao`).
/// [onDisposed] roda quando a folha sai de vez (depois da animação de
/// fechar): hora de liberar controladores compartilhados entre os blocos.
Future<T?> showTinoSheet<T>(
  BuildContext context, {
  required List<Widget> blocks,
  String barrierLabel = 'Fechar',
  VoidCallback? onDisposed,
}) {
  final navigator = Navigator.of(context);
  return navigator.push(
    _TinoSheetRoute<T>(
      blocks: blocks,
      backdrop: TinoSheetScope.maybeProgressOf(context),
      barrierLabel: barrierLabel,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      onDisposed: onDisposed,
    ),
  );
}

class _TinoSheetRoute<T> extends PopupRoute<T> {
  _TinoSheetRoute({
    required this.blocks,
    required this.backdrop,
    required this.barrierLabel,
    required this.themes,
    this.onDisposed,
  });

  final VoidCallback? onDisposed;
  final List<Widget> blocks;
  final TinoSheetBackdrop? backdrop;
  final CapturedThemes themes;

  @override
  final String barrierLabel;

  /// Velocidade do dedo ao soltar, em fração da altura por segundo.
  double _releaseVelocity = 0;

  /// Deslocamento extra pra cima (px), com resistência.
  AnimationController get lift => _lift!;
  AnimationController? _lift;

  bool get reduced =>
      MediaQuery.maybeDisableAnimationsOf(navigator!.context) ?? false;

  @override
  Color? get barrierColor => null; // O scrim acompanha a folha, ver build.

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => TinoMotion.reducedFade;

  @override
  Simulation? createSimulation({required bool forward}) {
    if (reduced) return null;
    final value = controller!.value;
    final velocity = _releaseVelocity;
    _releaseVelocity = 0;
    return TinoMotion.spring(
      TinoSprings.folha,
      value,
      forward ? 1 : 0,
      velocity,
    );
  }

  @override
  void install() {
    super.install();
    _lift = AnimationController.unbounded(vsync: navigator!);
    animation!.addListener(_syncBackdrop);
  }

  void _syncBackdrop() {
    if (!reduced) backdrop?.update(animation!.value);
  }

  @override
  void dispose() {
    animation?.removeListener(_syncBackdrop);
    backdrop?.update(0);
    _lift?.dispose();
    super.dispose();
    onDisposed?.call();
  }

  /// A folha está fora do lugar (descendo ou erguida com resistência).
  bool get displaced => (controller?.value ?? 1) < 1 || (_lift?.value ?? 0) > 0;

  void dragUpdate(double deltaPx, double height) {
    if (!isCurrent || height <= 0) return;
    final c = controller!;
    if ((deltaPx < 0 && c.value >= 1) || lift.value > 0) {
      lift.value = (lift.value - deltaPx * TinoSheetMotion.upResistance).clamp(
        0.0,
        double.infinity,
      );
      return;
    }
    c.value = (c.value - deltaPx / height).clamp(0.0, 1.0);
  }

  void dragEnd(double velocityPx, double height) {
    if (!isCurrent || height <= 0) return;
    lift.animateWith(TinoMotion.spring(TinoSprings.folha, lift.value, 0, 0));
    final c = controller!;
    final travelled = 1 - c.value;
    if (travelled > TinoSheetMotion.dismissFraction ||
        velocityPx > TinoSheetMotion.dismissVelocity) {
      _releaseVelocity = -velocityPx / height;
      navigator!.pop();
      return;
    }
    c.animateWith(
      TinoMotion.spring(TinoSprings.folha, c.value, 1, -velocityPx / height),
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(
    // Campos de texto pedem um Material acima; transparente, não muda nada
    // no visual (a folha desenha o próprio fundo).
    Material(
      type: MaterialType.transparency,
      child: _TinoSheetFrame(route: this),
    ),
  );
}

class _TinoSheetFrame extends StatefulWidget {
  const _TinoSheetFrame({required this.route});

  final _TinoSheetRoute<dynamic> route;

  @override
  State<_TinoSheetFrame> createState() => _TinoSheetFrameState();
}

class _TinoSheetFrameState extends State<_TinoSheetFrame> {
  final _sheet = GlobalKey();
  final _scroll = ScrollController();

  /// O gesto atual está movendo a folha (e não rolando o conteúdo).
  bool _movingSheet = false;

  double get _height => _sheet.currentContext?.size?.height ?? 0;

  ScrollPosition? get _position => _scroll.hasClients ? _scroll.position : null;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _dragStart(DragStartDetails _) {
    _movingSheet = false;
    // Segura uma rolagem em andamento, como um toque segura no iOS.
    final position = _position;
    if (position != null) position.jumpTo(position.pixels);
  }

  /// Puxar pra baixo com o conteúdo no topo (ou sem rolagem) move a folha;
  /// com a folha fora do lugar, o gesto continua nela. No resto, rola.
  void _dragUpdate(DragUpdateDetails d) {
    final route = widget.route;
    final dy = d.delta.dy;
    final position = _position;
    final scrollable =
        position != null && position.maxScrollExtent > position.minScrollExtent;
    final atTop =
        position == null || position.pixels <= position.minScrollExtent;
    _movingSheet =
        route.displaced || (dy > 0 && atTop) || (dy < 0 && !scrollable);
    if (_movingSheet || position == null) {
      route.dragUpdate(dy, _height);
      return;
    }
    position.jumpTo(
      (position.pixels - dy).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
  }

  void _dragEnd(double velocity) {
    final route = widget.route;
    final position = _position;
    if (_movingSheet || route.displaced || position == null) {
      route.dragEnd(velocity, _height);
    } else if (position is ScrollPositionWithSingleContext) {
      position.goBallistic(-velocity);
    }
    _movingSheet = false;
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final animation = route.animation!;
    final c = context.tino;
    final media = MediaQuery.of(context);
    final reduced = route.reduced;

    final sheet = Container(
      key: _sheet,
      // Com teclado aberto, a folha cabe acima dele (e rola se precisar).
      constraints: BoxConstraints(
        maxHeight: math.min(
          media.size.height * 0.9,
          media.size.height -
              media.viewInsets.bottom -
              media.padding.top -
              TinoSpace.s8,
        ),
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TinoRadius.panel),
        ),
      ),
      // Planta v3 (Folha-*.dc.html): alça 36 × 5 a 8 do topo, respiro 20
      // dos lados e 32 embaixo (ou a barra do sistema + 16), blocos a 20.
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: TinoSpace.s8),
            child: Center(
              child: Container(
                key: const ValueKey('tino-sheet-handle'),
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: c.border,
                  borderRadius: BorderRadius.circular(TinoRadius.pill),
                ),
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              key: const ValueKey('tino-sheet-scroll'),
              controller: _scroll,
              physics: const _SheetContentPhysics(),
              padding: EdgeInsets.fromLTRB(
                TinoSpace.s20,
                TinoSpace.s20,
                TinoSpace.s20,
                math.max(TinoSpace.s32, media.padding.bottom + TinoSpace.s16),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < route.blocks.length; i++) ...[
                    if (i > 0) const SizedBox(height: TinoSpace.s20),
                    TinoCascadeBlock(
                      index: i,
                      reduced: reduced,
                      offset: TinoSheetMotion.blockOffset,
                      child: route.blocks[i],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final draggable = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: _dragStart,
      onVerticalDragUpdate: _dragUpdate,
      onVerticalDragEnd: (d) => _dragEnd(d.velocity.pixelsPerSecond.dy),
      onVerticalDragCancel: () => _dragEnd(0),
      child: sheet,
    );

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, _) => ColoredBox(
                color: c.scrim.withValues(
                  alpha: c.scrimOpacity * animation.value.clamp(0.0, 1.0),
                ),
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            // Teclado: a folha acompanha o inset do sistema quadro a quadro.
            padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
            child: RepaintBoundary(
              child: reduced
                  ? FadeTransition(opacity: animation, child: draggable)
                  : AnimatedBuilder(
                      animation: Listenable.merge([animation, route.lift]),
                      child: draggable,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(0, -route.lift.value),
                        child: FractionalTranslation(
                          translation: Offset(0, 1 - animation.value),
                          child: child,
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Título da folha (Folha-*.dc.html): 17/700 e, se houver, uma linha de
/// apoio 13 em `text-secondary`. Sem X: a folha fecha arrastando ou tocando
/// fora.
class TinoSheetTitle extends StatelessWidget {
  const TinoSheetTitle(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: TinoType.tituloSecao.withColor(c.textPrimary),
          ),
        ),
        if (subtitle case final subtitle?) ...[
          const SizedBox(height: TinoSpace.s4),
          Text(subtitle, style: TinoType.secundario.withColor(c.textSecondary)),
        ],
      ],
    );
  }
}

/// Rolagem do conteúdo da folha: o arraste do dedo é tratado pela folha
/// (que decide entre mover a folha e rolar), então a rolagem não disputa o
/// gesto. A rolagem implícita continua ligada, pra o leitor de tela e o foco
/// do teclado levarem o conteúdo até o campo.
class _SheetContentPhysics extends ClampingScrollPhysics {
  const _SheetContentPhysics({super.parent});

  @override
  _SheetContentPhysics applyTo(ScrollPhysics? ancestor) =>
      _SheetContentPhysics(parent: buildParent(ancestor));

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => false;

  @override
  bool get allowImplicitScrolling => true;
}
