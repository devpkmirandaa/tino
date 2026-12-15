import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../application/shopping_controller.dart';
import '../domain/cart.dart';
import '../domain/item_edit.dart';
import 'cart_removal.dart';

/// Editar item (design/telas/Scanner-editar.dc.html e Scanner-editar-quilo):
/// corrige nome, cobrança, preço e quantidade ou peso de um item que já está
/// no carrinho. O total muda na hora; Pronto fecha, e arrastar pra baixo ou
/// tocar fora também fecha e guarda. A lixeira tira o item: no Comprar, com
/// desfazer (M8); no scanner, [onRemove] desfaz a leitura.
Future<void> showItemDetailSheet(
  BuildContext context,
  CartItem item, {
  VoidCallback? onRemove,
}) async {
  final draft = _Draft(item);
  final ref = ProviderScope.containerOf(context, listen: false);
  final removed = await showTinoSheet<bool>(
    context,
    barrierLabel: 'Fechar e guardar',
    onDisposed: draft.dispose,
    blocks: [
      _NameBlock(draft),
      _ModeBlock(draft),
      _AmountBlock(draft),
      _TotalBlock(draft),
      _ActionsBlock(draft),
    ],
  );
  if (removed == true) {
    if (onRemove != null) {
      onRemove();
    } else {
      ref.read(cartRemovalProvider.notifier).remove(item.id);
    }
    return;
  }
  // Fechar de qualquer jeito guarda; com preço ou peso inválido, descarta.
  final result = draft.result;
  if (result != null && editOf(result) != editOf(item)) {
    ref.read(shoppingProvider.notifier).replace(result);
  }
}

/// Estado da folha, dividido entre os blocos da cascata.
class _Draft extends ChangeNotifier {
  _Draft(this.original) {
    final edit = editOf(original);
    byWeight = edit.byWeight;
    quantity = edit.quantity;
    name = TextEditingController(text: edit.name)..addListener(notifyListeners);
    price = TextEditingController(text: edit.price)
      ..addListener(notifyListeners);
    weight = TextEditingController(text: edit.weight)
      ..addListener(notifyListeners);
  }

  final CartItem original;
  late bool byWeight;
  late int quantity;
  late final TextEditingController name;
  late final TextEditingController price;
  late final TextEditingController weight;

  /// Peso: por quilo, é o que falta preencher depois de pesar.
  final weightFocus = FocusNode();

  CartItem? get result => applyEdit(original, (
    name: name.text,
    byWeight: byWeight,
    price: price.text,
    quantity: quantity,
    weight: weight.text,
  ));

  void setByWeight(bool value) {
    if (value == byWeight) return;
    byWeight = value;
    notifyListeners();
  }

  void setQuantity(int value) {
    quantity = value;
    notifyListeners();
  }

  @override
  void dispose() {
    name.dispose();
    price.dispose();
    weight.dispose();
    weightFocus.dispose();
    super.dispose();
  }
}

class _NameBlock extends StatelessWidget {
  const _NameBlock(this.draft);
  final _Draft draft;

  @override
  Widget build(BuildContext context) {
    final tag = draft.original.tagText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TinoInput(
          key: const ValueKey('item-detail-name'),
          label: 'Nome',
          hint: 'Sem nome',
          controller: draft.name,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
        ),
        if (tag != null && tag.isNotEmpty) ...[
          const SizedBox(height: TinoSpace.s8),
          Semantics(
            label: 'Na etiqueta: $tag',
            excludeSemantics: true,
            child: Text(
              tag,
              style: TinoType.secundario.withColor(context.tino.textSecondary),
            ),
          ),
        ],
      ],
    );
  }
}

class _ModeBlock extends StatelessWidget {
  const _ModeBlock(this.draft);
  final _Draft draft;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) => TinoSegmented<bool>(
      key: const ValueKey('item-detail-mode'),
      segments: const [
        (value: false, label: 'Por unidade'),
        (value: true, label: 'Por quilo'),
      ],
      selected: draft.byWeight,
      onChanged: (byWeight) {
        draft.setByWeight(byWeight);
        // Por quilo, o peso já abre com o teclado numérico.
        if (byWeight) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => draft.weightFocus.requestFocus(),
          );
        }
      },
    ),
  );
}

class _AmountBlock extends StatelessWidget {
  const _AmountBlock(this.draft);
  final _Draft draft;

  static const _decimal = TextInputType.numberWithOptions(decimal: true);

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TinoInput(
              key: const ValueKey('item-detail-price'),
              label: 'Preço',
              controller: draft.price,
              keyboardType: _decimal,
              money: true,
              prefix: 'R\$',
              suffix: draft.byWeight ? '/kg' : null,
            ),
          ),
          const SizedBox(width: TinoSpace.s12),
          if (draft.byWeight)
            Expanded(
              child: TinoInput(
                key: const ValueKey('item-detail-weight'),
                label: 'Peso',
                controller: draft.weight,
                focusNode: draft.weightFocus,
                autofocus: draft.original is WeightItem,
                keyboardType: _decimal,
                money: true,
                hint: '0,350',
                suffix: 'kg',
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quantidade',
                  style: TinoType.rotulo.withColor(c.textSecondary),
                ),
                const SizedBox(height: TinoSpace.s8),
                TinoQuantityStepper(
                  key: const ValueKey('item-detail-quantity'),
                  value: draft.quantity,
                  compact: true,
                  onChanged: draft.setQuantity,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Conta à esquerda ("2 × R$ 3,00") e total do item em 30 à direita.
class _TotalBlock extends StatelessWidget {
  const _TotalBlock(this.draft);
  final _Draft draft;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) {
        final result = draft.result;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                result == null ? '' : itemBreakdown(result),
                style: TinoType.numeroApoio.withColor(c.textSecondary),
              ),
            ),
            const SizedBox(width: TinoSpace.s12),
            TinoAmount(
              result?.total.formatAmount() ?? '—',
              key: const ValueKey('item-detail-subtotal'),
              size: TinoAmountSize.sheet,
            ),
          ],
        );
      },
    );
  }
}

class _ActionsBlock extends StatelessWidget {
  const _ActionsBlock(this.draft);
  final _Draft draft;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) => Row(
      children: [
        TinoRoundButton(
          key: const ValueKey('item-detail-remove'),
          icon: TinoIcons.trash2,
          semanticLabel: 'Tirar do carrinho',
          danger: true,
          onPressed: () => Navigator.pop(context, true),
        ),
        const SizedBox(width: TinoSpace.s12),
        Expanded(
          child: TinoButton.primary(
            key: const ValueKey('item-detail-save'),
            label: 'Pronto',
            expand: true,
            onPressed: draft.result == null
                ? null
                : () => Navigator.pop(context),
          ),
        ),
      ],
    ),
  );
}
