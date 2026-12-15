import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/motion/tino_haptics.dart';
import '../../../core/motion/tino_springs.dart';
import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../../lists/presentation/linked_list_card.dart';
import '../application/shopping_controller.dart';
import '../domain/budget.dart';
import '../domain/finished_purchase.dart';
import '../domain/money.dart';
import 'cart_removal.dart';
import 'purchase_saved.dart';

/// Finalizar compra (design/telas/Folha-finalizar.dc.html): folha que abre
/// pelo botão redondo de Finalizar. Total, quanto sobrou do orçamento, o que
/// ficou fora da lista e o mercado (opcional). "Concluir" faz o M11, fecha
/// a folha e o Comprar mostra o aviso "Compra guardada no Histórico".
Future<void> showFinishSheet(BuildContext context) => showTinoSheet<void>(
  context,
  barrierLabel: 'Fechar finalizar compra',
  blocks: const [_FinishBody()],
);

enum _Phase { idle, saving, done }

class _FinishBody extends ConsumerStatefulWidget {
  const _FinishBody();

  @override
  ConsumerState<_FinishBody> createState() => _FinishBodyState();
}

class _FinishBodyState extends ConsumerState<_FinishBody> {
  // Retrato da compra ao abrir: concluir esvazia o carrinho antes de fechar.
  late final ShoppingSession _session =
      ref.read(shoppingProvider).value ?? const ShoppingSession();
  final _place = TextEditingController();
  var _phase = _Phase.idle;
  var _failed = false;

  /// M11: 400 ms depois do check, a folha fecha.
  static const _leaveDelay = Duration(milliseconds: 400);

  /// M4 ao abrir: o total conta de zero até o valor da compra.
  var _shownCents = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _shownCents = _session.cart.total.cents);
    });
  }

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    setState(() {
      _phase = _Phase.saving;
      _failed = false;
    });
    final int? id;
    // Lidos antes da espera: a folha pode fechar e o ref deixa de valer.
    final removal = ref.read(cartRemovalProvider.notifier);
    final saved = ref.read(purchaseSavedProvider.notifier);
    // Concluir fecha a janela do desfazer antes de gravar: se algo falhar
    // depois que o carrinho esvazia (ex.: desmarcar a lista), o item não
    // volta para a compra nova.
    removal.dismiss();
    try {
      id = await ref.read(shoppingProvider.notifier).finish(place: _place.text);
    } catch (_) {
      if (mounted) {
        setState(() {
          _phase = _Phase.idle;
          _failed = true;
        });
      }
      return;
    }
    // Gravou: o aviso fica pronto mesmo que a folha feche antes dos 400 ms.
    if (id != null) saved.show(id);
    if (!mounted) return;
    // Concluir vibra sempre (não depende das chaves de leitura).
    TinoHaptics.success();
    setState(() => _phase = _Phase.done);
    await Future<void>.delayed(_leaveDelay);
    // Se a pessoa já fechou a folha nesse meio-tempo, ela ainda pode estar
    // saindo (montada): só fecha se for a rota atual, senão fecharia a de
    // baixo.
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final cart = _session.cart;
    final count = cart.items.length;
    final line = finishBudgetLine(cart.total, _session.budget);
    final listId = _session.listId;
    final left = listId == null
        ? null
        : leftOutSummary(watchActiveList(ref, listId)?.pending ?? const []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TinoSheetTitle('Finalizar compra'),
        const SizedBox(height: TinoSpace.s20),
        Text(
          'Total · ${count == 1 ? '1 item' : '$count itens'}',
          style: TinoType.secundario.withColor(c.textSecondary),
        ),
        const SizedBox(height: TinoSpace.s4),
        // Mesmo desenho do TinoAmount hero ("R$" 20/600 no topo, número
        // 44/700), com o número contando (M4).
        Semantics(
          label: cart.total.format(),
          excludeSemantics: true,
          child: Row(
            key: const ValueKey('finish-total'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: TinoSpace.s4),
                child: Text(
                  'R\$',
                  style: const TinoTypeStyle(
                    20,
                    20,
                    FontWeight.w600,
                    0,
                    tinoNumberFamily,
                  ).withColor(c.textPrimary),
                ),
              ),
              const SizedBox(width: TinoSpace.s4),
              // Valor grande encolhe para caber, em vez de cortar.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: TinoMoneyCounter(
                    cents: _shownCents,
                    format: (v) => Money(v).formatAmount(),
                    style: TinoType.numeroHeroi.withColor(c.textPrimary),
                    accent: c.action,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (line != null) ...[
          const SizedBox(height: TinoSpace.s8),
          _BudgetLine(line),
        ],
        if (left != null) ...[
          const SizedBox(height: TinoSpace.s20),
          _LeftOut(left),
        ],
        const SizedBox(height: TinoSpace.s20),
        TinoInput(
          key: const ValueKey('finish-place'),
          label: 'Mercado',
          hint: 'Opcional',
          controller: _place,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: TinoSpace.s20),
        if (_failed) ...[
          Text(
            'Não deu pra finalizar. Tente de novo.',
            key: const ValueKey('finish-failed'),
            textAlign: TextAlign.center,
            style: TinoType.secundario.withColor(c.dangerText),
          ),
          const SizedBox(height: TinoSpace.s8),
        ],
        _ConcludeButton(
          phase: _phase,
          onPressed: _phase == _Phase.idle ? _finish : null,
        ),
      ],
    );
  }
}

/// "R$ X abaixo do orçamento" com check em `action`; acima, alerta em
/// `danger-text`.
class _BudgetLine extends StatelessWidget {
  const _BudgetLine(this.line);
  final ({String text, bool over}) line;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final color = line.over ? c.dangerText : c.actionSoftText;
    return Row(
      key: ValueKey(line.over ? 'finish-seal-over' : 'finish-seal'),
      children: [
        Icon(
          line.over ? TinoIcons.circleAlert : TinoIcons.circleCheck,
          fill: 1,
          size: TinoSize.iconCompact,
          color: line.over ? c.dangerText : c.action,
        ),
        const SizedBox(width: TinoSpace.s8),
        Expanded(
          child: Text(
            line.text,
            style: TinoType.corpo.withColor(color).weight(FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// Itens da lista que ficaram fora, num bloco `surface-soft` (raio 16).
class _LeftOut extends StatelessWidget {
  const _LeftOut(this.summary);
  final ({String title, String detail}) summary;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Container(
      key: const ValueKey('finish-left-out'),
      padding: const EdgeInsets.all(TinoSpace.s16),
      decoration: BoxDecoration(
        color: c.surfaceSoft,
        borderRadius: BorderRadius.circular(TinoRadius.cardCompact),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            summary.title,
            style: TinoType.corpo
                .withColor(c.textPrimary)
                .weight(FontWeight.w600),
          ),
          const SizedBox(height: TinoSpace.s4),
          Text(
            summary.detail,
            style: TinoType.secundario.withColor(c.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// "Concluir" (pílula de 56) com M11: o rótulo some em 120 ms e o check
/// entra com escala 0,3 → 1 (`confirmacao`).
class _ConcludeButton extends StatefulWidget {
  const _ConcludeButton({required this.phase, required this.onPressed});
  final _Phase phase;
  final VoidCallback? onPressed;

  @override
  State<_ConcludeButton> createState() => _ConcludeButtonState();
}

class _ConcludeButtonState extends State<_ConcludeButton>
    with SingleTickerProviderStateMixin {
  late final _check = AnimationController.unbounded(vsync: this, value: 0);

  static const _labelFade = Duration(milliseconds: 120);

  @override
  void didUpdateWidget(_ConcludeButton old) {
    super.didUpdateWidget(old);
    if (widget.phase == _Phase.done && old.phase != _Phase.done) {
      if (TinoMotion.reduced(context)) {
        _check.value = 1;
      } else {
        _check.animateWith(TinoMotion.spring(TinoSprings.confirmacao, 0.3, 1));
      }
    }
  }

  @override
  void dispose() {
    _check.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final done = widget.phase == _Phase.done;
    final busy = widget.phase != _Phase.idle;
    return Semantics(
      button: true,
      label: done ? 'Compra guardada' : 'Concluir',
      excludeSemantics: true,
      child: TinoPressable(
        key: const ValueKey('finish-conclude'),
        onPressed: widget.onPressed,
        excludeSemantics: true,
        builder: (context, pressed) => Container(
          height: TinoSize.buttonHeight,
          decoration: BoxDecoration(
            // Durante a gravação e no check, o botão fica cheio.
            color: pressed && !busy ? c.actionPressed : c.action,
            borderRadius: BorderRadius.circular(TinoRadius.pill),
          ),
          alignment: Alignment.center,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedOpacity(
                opacity: done ? 0 : 1,
                duration: _labelFade,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      TinoIcons.check,
                      size: TinoSize.icon,
                      color: c.onAction,
                    ),
                    const SizedBox(width: TinoSpace.s8),
                    Text(
                      'Concluir',
                      style: TinoType.botao.withColor(c.onAction),
                    ),
                  ],
                ),
              ),
              if (done)
                AnimatedBuilder(
                  animation: _check,
                  builder: (context, child) =>
                      Transform.scale(scale: _check.value, child: child),
                  child: Icon(
                    TinoIcons.check,
                    size: TinoSize.icon,
                    color: c.onAction,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
