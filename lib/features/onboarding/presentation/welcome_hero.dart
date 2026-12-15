import 'package:flutter/material.dart';

import '../../../core/motion/tino_springs.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_wordmark.dart';
import '../../shopping/domain/money.dart';

/// Bloco verde da Boas-vindas (design/telas/Boas-vindas-animacao.dc.html):
/// a conta do Tino, num laço de 6,6 s com os tempos da planta. Cada preço
/// sobe 24 px a cada 0,6 s; o total gira como odômetro, casa por casa, numa
/// fita contínua (3,00 → 21,90 → 29,39 → 42,38); tudo some junto antes de
/// recomeçar, e a volta a zero acontece invisível. Com movimento reduzido,
/// aparece pronto.
class WelcomeHero extends StatefulWidget {
  const WelcomeHero({super.key});

  @override
  State<WelcomeHero> createState() => _WelcomeHeroState();
}

class _WelcomeHeroState extends State<WelcomeHero>
    with SingleTickerProviderStateMixin {
  static const _loop = Duration(milliseconds: 6600);

  late final _controller = AnimationController(vsync: this, duration: _loop);
  bool? _reduced;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = TinoMotion.reduced(context);
    if (reduced == _reduced) return;
    _reduced = reduced;
    if (reduced) {
      _controller.stop();
    } else {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(
        TinoSpace.s24,
        top + TinoSpace.s24,
        TinoSpace.s24,
        TinoSpace.s32,
      ),
      decoration: BoxDecoration(
        color: c.heroBg,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(TinoRadius.panel),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TinoWordmark(height: 18, color: c.heroInk),
          const Spacer(),
          Semantics(
            label: 'Exemplo: preços somando até R\$ 42,38',
            excludeSemantics: true,
            child: RepaintBoundary(
              child: _reduced ?? false
                  ? _Bill(ink: c.heroInk, t: _Bill.ready)
                  : AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) => _Bill(
                        ink: c.heroInk,
                        t: _controller.value * _loop.inMilliseconds / 1000,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Curva da planta amostrada (o `linear()` do CSS): interpola entre pontos
/// igualmente espaçados. Pode passar de 1.
class _SampledCurve extends Curve {
  const _SampledCurve(this.samples);
  final List<double> samples;

  @override
  double transformInternal(double t) {
    final x = t * (samples.length - 1);
    final i = x.floor().clamp(0, samples.length - 2);
    return samples[i] + (samples[i + 1] - samples[i]) * (x - i);
  }
}

/// A conta no instante [t] (segundos dentro do laço).
class _Bill extends StatelessWidget {
  const _Bill({required this.ink, required this.t});
  final Color ink;
  final double t;

  /// Instante em que tudo já assentou (movimento reduzido).
  static const ready = 5.0;

  /// "Mola viva" da planta: passa 1% do ponto e acomoda.
  static const _spring = _SampledCurve([
    0.0000, 0.0244, 0.0857, 0.1692, 0.2641, 0.3623, 0.4582, 0.5482, 0.6301, //
    0.7027, 0.7657, 0.8192, 0.8638, 0.9004, 0.9298, 0.9530, 0.9710, 0.9845,
    0.9944, 1.0013, 1.0060, 1.0089, 1.0105, 1.0111, 1.0110, 1.0104, 1.0095,
    1.0085, 1.0074, 1.0063, 1.0053, 1.0044, 1.0035, 1.0028, 1.0022, 1.0016,
    1.0012, 1.0009, 1.0006, 1.0004, 1,
  ]);

  /// Traço do total abrindo da direita, sem passar do ponto.
  static const _draw = _SampledCurve([
    0.0000, 0.0157, 0.0556, 0.1110, 0.1754, 0.2442, 0.3139, 0.3821, 0.4474, //
    0.5087, 0.5654, 0.6173, 0.6643, 0.7066, 0.7444, 0.7780, 0.8077, 0.8339,
    0.8568, 0.8768, 0.8942, 0.9093, 0.9224, 0.9337, 0.9434, 0.9518, 0.9590,
    0.9652, 0.9705, 0.9750, 0.9788, 0.9821, 0.9849, 0.9872, 0.9892, 0.9909,
    0.9924, 0.9936, 0.9946, 0.9955, 1,
  ]);

  /// Preços da conta e a opacidade de cada linha assentada.
  static const _prices = [300, 1890, 749, 1299];
  static const _opacities = [0.32, 0.48, 0.64, 0.82];

  /// Posição de cada casa do total na fita (dezena, unidade, décimo,
  /// centésimo) depois de cada soma: 0,00 · 3,00 · 21,90 · 29,39 · 42,38.
  /// A fita só anda pra frente: 3 → 11 é passar por 9 e 0 até o 1.
  static const _tape = [
    [0, 0, 2, 2, 4],
    [0, 3, 11, 19, 22],
    [0, 0, 9, 13, 13],
    [0, 0, 0, 9, 18],
  ];

  static const _priceStyle = TinoTypeStyle(
    22,
    28,
    FontWeight.w600,
    0,
    tinoNumberFamily,
  );
  static const _currencyStyle = TinoTypeStyle(
    26,
    26,
    FontWeight.w600,
    0,
    tinoNumberFamily,
  );
  static const _totalStyle = TinoTypeStyle(
    64,
    64,
    FontWeight.w700,
    -0.03,
    tinoNumberFamily,
  );

  /// 0 a 1 entre [start] e [end] (s) pela [curve].
  double _seg(double start, double end, Curve curve) {
    if (t <= start) return 0;
    if (t >= end) return 1;
    return curve.transform((t - start) / (end - start));
  }

  /// Tudo some entre 5,7 e 6,0 s; o resto do laço fica vazio.
  double get _fadeOut => 1 - _seg(5.7, 6.0, Curves.ease);

  /// Posição da casa [col] na fita: cada soma gira 0,6 s, começando 0,62 s
  /// depois do início, com as casas da direita 30 ms atrasadas.
  double _position(int col) {
    final tape = _tape[col];
    double edge(int j) => j == 0 ? 0.62 : 0.62 + 0.6 * j + 0.03 * col;
    for (var j = 0; j < tape.length - 1; j++) {
      if (t < edge(j + 1)) {
        return tape[j] +
            (tape[j + 1] - tape[j]) * _seg(edge(j), edge(j + 1), _spring);
      }
    }
    return tape.last.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final fade = _fadeOut;
    final total = _totalStyle.withColor(ink);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (i, cents) in _prices.indexed) ...[
          if (i > 0) const SizedBox(height: 6),
          _line(i, cents, fade),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 12),
          child: Transform(
            alignment: Alignment.centerRight,
            transform: Matrix4.diagonal3Values(_seg(0.35, 0.95, _draw), 1, 1),
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                color: ink.withValues(alpha: 0.24 * fade),
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
        ),
        Opacity(
          opacity: _seg(0.3, 0.6, Curves.ease) * fade,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('R\$', style: _currencyStyle.withColor(ink)),
              ),
              const SizedBox(width: 6),
              // A dezena nasce estreita e abre quando o total passa de 9.
              ClipRect(
                child: Align(
                  alignment: Alignment.centerRight,
                  widthFactor: _seg(1.22, 1.82, _spring),
                  child: _Wheel(_position(0), style: total, blankZero: true),
                ),
              ),
              _Wheel(_position(1), style: total),
              Text(',', style: total),
              _Wheel(_position(2), style: total),
              _Wheel(_position(3), style: total),
            ],
          ),
        ),
      ],
    );
  }

  Widget _line(int i, int cents, double fade) {
    final start = 0.5 + 0.6 * i;
    final p = _seg(start, start + 0.6, _spring);
    return Opacity(
      opacity: p.clamp(0.0, 1.0) * _opacities[i] * fade,
      child: Transform.translate(
        offset: Offset(0, (1 - p) * 24),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '+',
                style: TextStyle(color: ink.withValues(alpha: 0.6)),
              ),
              const WidgetSpan(child: SizedBox(width: 8)),
              TextSpan(text: Money(cents).formatAmount()),
            ],
          ),
          style: _priceStyle.withColor(ink),
        ),
      ),
    );
  }
}

/// Uma casa do odômetro: a fita de dígitos vista por uma janela de uma linha.
/// [position] em dígitos (fracionário no meio do giro).
class _Wheel extends StatelessWidget {
  const _Wheel(this.position, {required this.style, this.blankZero = false});
  final double position;
  final TextStyle style;

  /// Casa da dezena: a posição 0 é vazia, não "0".
  final bool blankZero;

  String _glyph(int k) {
    if (blankZero && k <= 0) return '';
    return '${k % 10}';
  }

  @override
  Widget build(BuildContext context) {
    final height = style.fontSize! * style.height!;
    final n = position.floor();
    return ClipRect(
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            for (final k in [n, n + 1])
              Transform.translate(
                offset: Offset(0, (k - position) * height),
                child: Text(_glyph(k), style: style),
              ),
          ],
        ),
      ),
    );
  }
}
