import 'package:flutter/widgets.dart';

import '../motion/tino_haptics.dart';
import '../motion/tino_springs.dart';
import '../theme/tino_theme.dart';

/// Barra de progresso (M9): pílula de 12 (6 em [compact]), trilho `track`,
/// preenchimento [color] (padrão `action`). [marks] desenha traços de 2 × 20
/// em `text-secondary` nas frações dadas; o primeiro fica a 50%.
///
/// A largura anima com a mola `cartao` quando [value] muda, nunca na
/// primeira montagem. Quando [over] passa a verdadeiro, treme uma vez
/// (x 0 → 6 → −6 → 0 com `toque`), dispara o háptico de aviso (se
/// [haptics]) e mostra [overLabel] ("Passou R$ X", formatado pela tela).
class TinoProgressBar extends StatefulWidget {
  const TinoProgressBar({
    super.key,
    required this.value,
    this.over = false,
    this.overLabel,
    this.compact = false,
    this.haptics = true,
    this.semanticLabel,
    this.semanticValue,
    this.color,
    this.trackColor,
    this.marks = const [],
  });

  /// De 0 a 1.
  final double value;
  final bool over;
  final String? overLabel;
  final bool compact;
  final bool haptics;
  final String? semanticLabel;

  /// Valor lido pelo leitor de tela; sem ele, o percentual de [value].
  final String? semanticValue;
  final Color? color;

  /// Trilho; padrão `track` (no cartão da lista em uso, `surface`).
  final Color? trackColor;
  final List<double> marks;

  /// Deslocamentos do tremor, em px.
  static const shake = [6.0, -6.0, 0.0];

  @override
  State<TinoProgressBar> createState() => _TinoProgressBarState();
}

class _TinoProgressBarState extends State<TinoProgressBar>
    with TickerProviderStateMixin {
  late final AnimationController _fill = AnimationController.unbounded(
    vsync: this,
    value: _clamped(widget.value),
  );
  late final AnimationController _shake = AnimationController.unbounded(
    vsync: this,
  );

  static double _clamped(double v) => v.clamp(0.0, 1.0);

  @override
  void didUpdateWidget(TinoProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduced = TinoMotion.reduced(context);
    final target = _clamped(widget.value);
    if (target != _clamped(oldWidget.value)) {
      if (reduced) {
        _fill.value = target;
      } else {
        _fill.animateWith(
          TinoMotion.spring(
            TinoSprings.cartao,
            _fill.value,
            target,
            _fill.velocity,
          ),
        );
      }
    }
    if (widget.over && !oldWidget.over) {
      if (widget.haptics) TinoHaptics.warning();
      if (!reduced) _runShake();
    }
  }

  Future<void> _runShake() async {
    try {
      for (final x in TinoProgressBar.shake) {
        await _shake
            .animateWith(
              TinoMotion.spring(TinoSprings.toque, _shake.value, x, 0),
            )
            .orCancel;
      }
    } on TickerCanceled {
      // Desmontado no meio do tremor.
    }
  }

  @override
  void dispose() {
    _fill.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final height = widget.compact ? 6.0 : TinoSize.barHeight;
    final label = widget.overLabel;
    final fill = widget.color ?? (widget.over ? c.textPrimary : c.action);
    // Montado a cada quadro: a largura lê o valor atual da mola.
    Widget track() => ClipRRect(
      borderRadius: BorderRadius.circular(TinoRadius.pill),
      child: Container(
        height: height,
        color: widget.trackColor ?? c.track,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          key: const ValueKey('tino-progress-fill'),
          // A mola passa um pouco do ponto; o trilho recorta.
          widthFactor: _fill.value.clamp(0.0, 1.0),
          heightFactor: 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(TinoRadius.pill),
            ),
          ),
        ),
      ),
    );
    const markHeight = 20.0;
    final bar = AnimatedBuilder(
      animation: Listenable.merge([_fill, _shake]),
      builder: (context, _) => Transform.translate(
        offset: Offset(_shake.value, 0),
        child: widget.marks.isEmpty
            ? track()
            : SizedBox(
                height: markHeight,
                child: LayoutBuilder(
                  builder: (context, box) => Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: (markHeight - height) / 2,
                        child: track(),
                      ),
                      for (final (i, m) in widget.marks.indexed)
                        Positioned(
                          left: box.maxWidth * m,
                          top: 0,
                          child: Opacity(
                            opacity: i == 0 ? 0.5 : 1,
                            child: Container(
                              width: 2,
                              height: markHeight,
                              decoration: BoxDecoration(
                                color: c.textSecondary,
                                borderRadius: BorderRadius.circular(1),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
    return Semantics(
      label: widget.semanticLabel,
      value:
          widget.semanticValue ?? '${(_clamped(widget.value) * 100).round()}%',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(child: bar),
          if (widget.over && label != null) ...[
            const SizedBox(height: TinoSpace.s8),
            Text(label, style: TinoType.label.withColor(c.textPrimary)),
          ],
        ],
      ),
    );
  }
}
