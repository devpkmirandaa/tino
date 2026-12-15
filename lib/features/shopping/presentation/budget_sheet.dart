import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../../settings/data/settings_preferences.dart';
import '../application/shopping_controller.dart';
import '../domain/decimal_input.dart';
import '../domain/money.dart';

/// Atalhos de valor da folha Orçamento (Folha-orcamento), em reais.
const budgetShortcuts = [100, 150, 200, 300];

/// Orçamento (design/telas/Folha-orcamento.dc.html e
/// Folha-orcamento-mudar.dc.html): campo em foco com o teclado numérico,
/// atalhos logo acima do botão e, se já houver orçamento, "Tirar orçamento".
/// Durante a compra, o apoio mostra quanto já está no carrinho.
Future<void> showBudgetSheet(BuildContext context) {
  final container = ProviderScope.containerOf(context, listen: false);
  final session = container.read(shoppingProvider).value;
  final current = session?.budget;
  final cart = session?.cart;
  final value = TextEditingController(
    text: current == null ? '' : plainScaled(current.cents, 2),
  );
  return showTinoSheet<void>(
    context,
    barrierLabel: 'Fechar orçamento',
    onDisposed: value.dispose,
    blocks: [
      TinoSheetTitle(
        'Orçamento',
        subtitle: cart == null || cart.items.isEmpty
            ? 'Pra próxima compra'
            : '${cart.total.format()} já no carrinho',
      ),
      _ValueBlock(value),
      // Fora da planta: o aviso de 90% fica aqui até ir para Ajustes.
      const _AlertBlock(),
      _ActionsBlock(value, canRemove: current != null),
    ],
  );
}

/// Valor digitado em centavos; nulo se vazio, inválido ou zero.
int? _cents(TextEditingController value) {
  final cents = parseScaled(value.text, 2);
  return cents == null || cents < 1 ? null : cents;
}

class _ValueBlock extends StatelessWidget {
  const _ValueBlock(this.value);
  final TextEditingController value;

  /// Campo do valor em 64 de altura, número 30/700 (Folha-orcamento).
  static const _height = 64.0;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Valor do orçamento',
    child: TinoInput(
      key: const ValueKey('budget-value'),
      controller: value,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.done,
      money: true,
      valueStyle: TinoType.numeroFolha,
      height: _height,
      prefix: 'R\$',
    ),
  );
}

class _AlertBlock extends ConsumerWidget {
  const _AlertBlock();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tino;
    final on = ref.watch(nearBudgetAlertProvider).value ?? true;
    void toggle(bool v) => ref.read(nearBudgetAlertProvider.notifier).set(v);
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => toggle(!on),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Avisar quando passar de 90%',
                style: TinoType.corpo.withColor(c.textPrimary),
              ),
            ),
            const SizedBox(width: TinoSpace.s12),
            TinoSwitch(
              key: const ValueKey('budget-alert'),
              value: on,
              onChanged: toggle,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionsBlock extends ConsumerWidget {
  const _ActionsBlock(this.value, {required this.canRemove});
  final TextEditingController value;
  final bool canRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListenableBuilder(
    listenable: value,
    builder: (context, _) {
      final cents = _cents(value);
      final shopping = ref.read(shoppingProvider.notifier);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final (i, reais) in budgetShortcuts.indexed) ...[
                if (i > 0) const SizedBox(width: TinoSpace.s8),
                Expanded(
                  child: _Shortcut(
                    reais: reais,
                    selected: cents == reais * 100,
                    onPressed: () {
                      final text = plainScaled(reais * 100, 2);
                      value.value = TextEditingValue(
                        text: text,
                        selection: TextSelection.collapsed(offset: text.length),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: TinoSpace.s12),
          TinoButton.primary(
            key: const ValueKey('budget-use'),
            label: cents == null ? 'Usar' : 'Usar ${Money(cents).format()}',
            expand: true,
            onPressed: cents == null
                ? null
                : () {
                    shopping.setBudget(Money(cents));
                    Navigator.pop(context);
                  },
          ),
          if (canRemove)
            TinoButton.text(
              key: const ValueKey('budget-none'),
              label: 'Tirar orçamento',
              muted: true,
              expand: true,
              onPressed: () {
                shopping.setBudget(null);
                Navigator.pop(context);
              },
            ),
        ],
      );
    },
  );
}

/// Atalho de valor: pílula 48, 15/700 tabular; o escolhido fica em
/// `action-soft`.
class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.reais,
    required this.selected,
    required this.onPressed,
  });
  final int reais;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final label = 'R\$ $reais';
    return Semantics(
      selected: selected,
      child: TinoPressable(
        key: ValueKey('budget-shortcut-$reais'),
        onPressed: onPressed,
        semanticLabel: label,
        excludeSemantics: true,
        builder: (context, pressed) => Container(
          height: TinoSize.touchTarget,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? c.actionSoft
                : pressed
                ? c.border
                : c.surfaceSoft,
            borderRadius: BorderRadius.circular(TinoRadius.pill),
          ),
          child: Text(
            label,
            style: TinoType.preco
                .withColor(selected ? c.actionSoftText : c.textPrimary)
                .money,
          ),
        ),
      ),
    );
  }
}
