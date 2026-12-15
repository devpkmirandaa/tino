import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../core/motion/tino_springs.dart';
import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_wordmark.dart';
import '../../shopping/domain/money.dart';

/// Bloco verde da Boas-vindas (design/telas/Boas-vindas-animacao.dc.html):
/// a conta do Tino. Em laço de 6,6 s, cada preço sobe com a mola, um a cada
/// 0,6 s, e o total rola dígito por dígito a cada soma: 3,00 → 21,90 →
/// 29,39 → 42,38. Com movimento reduzido, aparece pronto, sem animar.
class WelcomeHero extends StatefulWidget {
  const WelcomeHero({super.key});

  /// Preços da conta, em centavos.
  static const prices = [300, 1890, 749, 1299];

  /// Opacidade de cada linha já assentada (as mais antigas mais apagadas).
  static const opacities = [0.32, 0.48, 0.64, 0.82];

  @override
  State<WelcomeHero> createState() => _WelcomeHeroState();
}

class _WelcomeHeroState extends State<WelcomeHero>
    with SingleTickerProviderStateMixin {
  static const _loop = Duration(milliseconds: 6600);

  /// Primeiro preço entra aqui; os outros, a cada [_every].
  static const _first = 0.4;
  static const _every = 0.6;

  /// Tudo some antes de recomeçar.
  static const _fadeOutAt = 5.9;
  static const _fadeOut = 0.5;

  /// Cada preço sobe desta distância (px).
  static const _rise = 16.0;

  /// A planta pede a "mola viva"; a mais próxima da escala é a
  /// `confirmacao` (quique visível, uma vez).
  static final _spring = SpringSimulation(TinoSprings.confirmacao, 0, 1, 0);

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
            child: _reduced ?? false
                ? _Bill(ink: c.heroInk, seconds: null)
                : AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) => _Bill(
                      ink: c.heroInk,
                      seconds: _controller.value * _loop.inMilliseconds / 1000,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Os preços e o total; [seconds] é o ponto do laço (nulo: pronto).
class _Bill extends StatelessWidget {
  const _Bill({required this.ink, required this.seconds});
  final Color ink;
  final double? seconds;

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

  /// 0 a 1 da entrada do preço [i] (mola, pode passar de 1).
  double _entry(int i) {
    final t = seconds;
    if (t == null) return 1;
    final start = _WelcomeHeroState._first + _WelcomeHeroState._every * i;
    if (t < start) return 0;
    return _WelcomeHeroState._spring.x(t - start);
  }

  /// Opacidade geral: some no fim do laço e volta no começo.
  double get _fade {
    final t = seconds;
    if (t == null) return 1;
    const at = _WelcomeHeroState._fadeOutAt;
    const length = _WelcomeHeroState._fadeOut;
    if (t >= at) return (1 - (t - at) / length).clamp(0.0, 1.0);
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    const prices = WelcomeHero.prices;
    var total = 0;
    final lines = <Widget>[];
    for (final (i, cents) in prices.indexed) {
      final p = _entry(i);
      if (p > 0) total += cents;
      lines.add(
        Opacity(
          opacity: (p.clamp(0.0, 1.0) * WelcomeHero.opacities[i]),
          child: Transform.translate(
            offset: Offset(0, (1 - p) * _WelcomeHeroState._rise),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '+',
                    style: TextStyle(color: ink.withValues(alpha: 0.6)),
                  ),
                  const TextSpan(text: '  '),
                  TextSpan(text: Money(cents).formatAmount()),
                ],
              ),
              style: _priceStyle.withColor(ink),
            ),
          ),
        ),
      );
      if (i < prices.length - 1) {
        lines.add(const SizedBox(height: 6));
      }
    }
    return Opacity(
      opacity: _fade,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ...lines,
          Container(
            height: 2,
            margin: const EdgeInsets.fromLTRB(0, 10, 0, 6),
            decoration: BoxDecoration(
              color: ink.withValues(alpha: 0.24),
              borderRadius: BorderRadius.circular(1),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('R\$', style: _currencyStyle.withColor(ink)),
              ),
              const SizedBox(width: 6),
              _RollingNumber(
                Money(total).formatAmount(),
                style: _totalStyle.withColor(ink),
                animate: seconds != null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Número que rola dígito por dígito: cada dígito que muda sobe e dá lugar
/// ao novo. Casas contadas da direita, pra vírgula e centavos ficarem fixos.
class _RollingNumber extends StatelessWidget {
  const _RollingNumber(this.text, {required this.style, required this.animate});
  final String text;
  final TextStyle style;
  final bool animate;

  static const _roll = Duration(milliseconds: 350);

  @override
  Widget build(BuildContext context) {
    final chars = text.split('');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, ch) in chars.indexed)
          ClipRect(
            child: AnimatedSwitcher(
              // Casa pela direita: "3,00" e "21,90" mantêm os centavos.
              key: ValueKey('casa-${chars.length - i}'),
              duration: animate ? _roll : Duration.zero,
              switchInCurve: TinoCurves.easeOut,
              switchOutCurve: TinoCurves.easeOut,
              transitionBuilder: (child, animation) {
                final entering = child.key == ValueKey(ch);
                final slide = Tween<Offset>(
                  begin: Offset(0, entering ? 1 : -1),
                  end: Offset.zero,
                ).animate(animation);
                return SlideTransition(position: slide, child: child);
              },
              child: Text(ch, key: ValueKey(ch), style: style),
            ),
          ),
      ],
    );
  }
}
