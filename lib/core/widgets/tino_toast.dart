import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../motion/tino_springs.dart';
import '../theme/tino_theme.dart';
import 'tino_pressable.dart';

/// Aviso no pé da tela (Casa-momento-tirado e -concluida): fundo
/// `text-primary`, texto `canvas` 15/500, raio 16, altura mín. 48 e uma ação
/// em `action-soft` 15/700 ("Desfazer", "Ver").
class TinoToast extends StatelessWidget {
  const TinoToast({
    super.key,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.actionIcon,
    this.actionKey,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;
  final IconData? actionIcon;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Semantics(
      container: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: TinoSize.touchTarget),
        padding: const EdgeInsets.fromLTRB(
          TinoSpace.s16,
          TinoSpace.s4,
          TinoSpace.s4,
          TinoSpace.s4,
        ),
        decoration: BoxDecoration(
          color: c.textPrimary,
          borderRadius: BorderRadius.circular(TinoRadius.control),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(message, style: TinoType.corpo.withColor(c.canvas)),
            ),
            const SizedBox(width: TinoSpace.s12),
            TinoPressable(
              key: actionKey,
              onPressed: onAction,
              semanticLabel: actionLabel,
              excludeSemantics: true,
              builder: (context, _) => Container(
                constraints: const BoxConstraints(
                  minHeight: TinoSize.touchTarget,
                ),
                padding: const EdgeInsets.symmetric(horizontal: TinoSpace.s12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (actionIcon != null) ...[
                      Icon(
                        actionIcon,
                        size: TinoSize.iconCompact,
                        color: c.actionSoft,
                      ),
                      const SizedBox(width: TinoSpace.s4),
                    ],
                    Text(
                      actionLabel,
                      style: TinoType.corpo
                          .withColor(c.actionSoft)
                          .weight(FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mostra [toast] subindo de baixo (y 80 → 0, mola `confirmacao`) e o tira
/// descendo quando vira nulo, mantendo o último na tela até sair. Anuncia
/// [announcement] ao leitor de tela quando um aviso novo aparece.
/// Movimento reduzido: só opacidade.
class TinoToastPresenter extends StatefulWidget {
  const TinoToastPresenter({super.key, required this.toast, this.announcement});

  final Widget? toast;
  final String? announcement;

  @override
  State<TinoToastPresenter> createState() => _TinoToastPresenterState();
}

class _TinoToastPresenterState extends State<TinoToastPresenter>
    with SingleTickerProviderStateMixin {
  late final _y = AnimationController.unbounded(vsync: this, value: 0);
  Widget? _shown;

  @override
  void initState() {
    super.initState();
    _shown = widget.toast;
    if (_shown != null) _y.value = 1;
  }

  @override
  void didUpdateWidget(TinoToastPresenter old) {
    super.didUpdateWidget(old);
    final next = widget.toast;
    final reduced = TinoMotion.reduced(context);
    if (next == null) {
      if (_shown == null) return;
      final hide = reduced
          ? _y.animateTo(0, duration: TinoMotion.reducedFade)
          : _y.animateWith(
              TinoMotion.spring(TinoSprings.confirmacao, _y.value, 0),
            );
      hide.whenComplete(() {
        if (mounted && widget.toast == null) setState(() => _shown = null);
      });
      return;
    }
    final isNew = old.toast == null || old.toast!.key != next.key;
    _shown = next;
    if (!isNew) return;
    if (reduced) {
      _y.animateTo(1, duration: TinoMotion.reducedFade);
    } else {
      _y.animateWith(TinoMotion.spring(TinoSprings.confirmacao, _y.value, 1));
    }
    final text = widget.announcement;
    if (text != null) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        text,
        Directionality.of(context),
      );
    }
  }

  @override
  void dispose() {
    _y.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (shown == null) return const SizedBox.shrink();
    final reduced = TinoMotion.reduced(context);
    return AnimatedBuilder(
      animation: _y,
      child: shown,
      builder: (context, child) {
        final o = Opacity(opacity: _y.value.clamp(0.0, 1.0), child: child);
        return reduced
            ? o
            : Transform.translate(
                offset: Offset(0, 80 * (1 - _y.value)),
                child: o,
              );
      },
    );
  }
}
