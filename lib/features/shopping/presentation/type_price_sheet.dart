import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../application/shopping_controller.dart';
import '../domain/cart.dart';
import '../domain/decimal_input.dart';
import '../domain/item_edit.dart';
import '../domain/scan_add.dart';
import '../domain/tag_reader.dart';
import 'cart_entrance.dart';
import 'price_conflict.dart';

/// Digitar (design/telas/Folha-digitar.dc.html e Folha-digitar-quilo):
/// item novo pelo teclado numérico, no mesmo formulário da edição. Abre
/// pelo botão do teclado, pelo "Digitar" do scanner ou com o rascunho de
/// uma leitura ([draft]), que chega preenchido e com o foco no que falta.
/// Mesmo produto com outro preço: mesmo bloco e regra do scanner.
Future<void> showTypePriceSheet(BuildContext context, {TagReading? draft}) {
  final container = ProviderScope.containerOf(context, listen: false);
  final entry = _Entry(
    container.read(shoppingProvider.notifier).newId(),
    draft,
  );
  return showTinoSheet<void>(
    context,
    barrierLabel: 'Fechar ${entry.title.toLowerCase()}',
    onDisposed: entry.dispose,
    blocks: [
      TinoSheetTitle(entry.title),
      _NameBlock(entry),
      _ModeBlock(entry),
      _AmountBlock(entry),
      _TotalBlock(entry),
      _ActionBlock(entry),
    ],
  );
}

/// O que falta na leitura decide título e foco.
enum _Focus { price, weight, name }

class _Entry extends ChangeNotifier {
  _Entry(this.id, TagReading? draft)
    : tagText = draft?.tagText,
      byWeight = draft?.perKg ?? false,
      focus = switch (draft) {
        TagReading(perKg: true) => _Focus.weight,
        TagReading(name: null) => _Focus.name,
        _ => _Focus.price,
      },
      title = switch (draft) {
        TagReading(perKg: true) => 'Informar peso',
        TagReading(name: null) => 'Dar nome',
        _ => 'Digitar',
      } {
    final price = draft?.price;
    for (final c in [name, this.price, weight]) {
      c.addListener(_changed);
    }
    name.text = draft?.name ?? '';
    if (price != null) this.price.text = plainScaled(price.cents, 2);
  }

  final String id;
  final String? tagText;
  final String title;
  final _Focus focus;
  bool byWeight;
  int quantity = 1;
  final name = TextEditingController();
  final price = TextEditingController();
  final weight = TextEditingController();
  final weightFocus = FocusNode();

  /// Adição esperando a escolha: já tem esse produto com outro preço.
  ScanAdd? pending;

  CartItem? get result => buildItem(id, (
    name: name.text,
    byWeight: byWeight,
    price: price.text,
    quantity: quantity,
    weight: weight.text,
  ), tagText: tagText);

  void _changed() {
    pending = null;
    notifyListeners();
  }

  void setByWeight(bool value) {
    if (value == byWeight) return;
    byWeight = value;
    _changed();
    // Por quilo: o peso é o que falta, então ganha o foco (como na edição).
    if (value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (weightFocus.context != null) weightFocus.requestFocus();
      });
    }
  }

  void setQuantity(int value) {
    quantity = value;
    _changed();
  }

  void ask(ScanAdd scan) {
    pending = scan;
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

class _ModeBlock extends StatelessWidget {
  const _ModeBlock(this.entry);
  final _Entry entry;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: entry,
    builder: (context, _) => TinoSegmented<bool>(
      key: const ValueKey('type-price-mode'),
      segments: const [
        (value: false, label: 'Por unidade'),
        (value: true, label: 'Por quilo'),
      ],
      selected: entry.byWeight,
      onChanged: entry.setByWeight,
    ),
  );
}

class _AmountBlock extends StatelessWidget {
  const _AmountBlock(this.entry);
  final _Entry entry;

  static const _decimal = TextInputType.numberWithOptions(decimal: true);

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return ListenableBuilder(
      listenable: entry,
      builder: (context, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TinoInput(
              key: const ValueKey('type-price-price'),
              label: 'Preço',
              controller: entry.price,
              keyboardType: _decimal,
              textInputAction: TextInputAction.next,
              autofocus: entry.focus == _Focus.price,
              money: true,
              hint: '0,00',
              prefix: 'R\$',
              suffix: entry.byWeight ? '/kg' : null,
            ),
          ),
          const SizedBox(width: TinoSpace.s12),
          if (entry.byWeight)
            Expanded(
              child: TinoInput(
                key: const ValueKey('type-price-weight'),
                label: 'Peso',
                controller: entry.weight,
                focusNode: entry.weightFocus,
                keyboardType: _decimal,
                textInputAction: TextInputAction.next,
                autofocus: entry.focus == _Focus.weight,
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
                  key: const ValueKey('type-price-quantity'),
                  value: entry.quantity,
                  compact: true,
                  onChanged: entry.setQuantity,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Por quilo (Folha-digitar-quilo): conta à esquerda e total em 30 à
/// direita. Por unidade a planta não mostra a conta.
class _TotalBlock extends StatelessWidget {
  const _TotalBlock(this.entry);
  final _Entry entry;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: entry,
    builder: (context, _) {
      if (!entry.byWeight) return const SizedBox.shrink();
      final result = entry.result;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              result == null ? '' : itemBreakdown(result),
              style: TinoType.numeroApoio.withColor(context.tino.textSecondary),
            ),
          ),
          const SizedBox(width: TinoSpace.s12),
          TinoAmount(
            result?.total.formatAmount() ?? '—',
            key: const ValueKey('type-price-total'),
            size: TinoAmountSize.sheet,
          ),
        ],
      );
    },
  );
}

class _NameBlock extends StatelessWidget {
  const _NameBlock(this.entry);
  final _Entry entry;

  @override
  Widget build(BuildContext context) => TinoInput(
    key: const ValueKey('type-price-name'),
    label: 'Nome',
    hint: 'Opcional',
    controller: entry.name,
    autofocus: entry.focus == _Focus.name,
    textCapitalization: TextCapitalization.sentences,
    textInputAction: TextInputAction.next,
  );
}

class _ActionBlock extends ConsumerWidget {
  const _ActionBlock(this.entry);
  final _Entry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListenableBuilder(
    listenable: entry,
    builder: (context, _) {
      final pending = entry.pending;
      final existing = pending?.conflict;
      if (pending != null && existing != null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PriceConflictBlock(
              name: existing.name,
              current: existing.price,
              next: pending.item.price,
              nextLabel: 'Digitado',
            ),
            const SizedBox(height: TinoSpace.s16),
            TinoButton.primary(
              key: const ValueKey('type-price-use-new'),
              label: 'Atualizar para ${pending.item.price.format()}',
              expand: true,
              onPressed: () => _finish(
                context,
                ref,
                pending.copyWith(choice: ConflictChoice.useNew).apply()!,
              ),
            ),
            const SizedBox(height: TinoSpace.s8),
            TinoButton.outlined(
              key: const ValueKey('type-price-keep'),
              label: 'Manter ${existing.price.format()}',
              expand: true,
              // O carrinho fica como está; o que foi digitado é descartado.
              onPressed: () => Navigator.pop(context),
            ),
            TinoButton.text(
              key: const ValueKey('type-price-separate'),
              label: 'Somar como outro',
              expand: true,
              onPressed: () => _finish(
                context,
                ref,
                pending.copyWith(choice: ConflictChoice.separate).apply()!,
              ),
            ),
          ],
        );
      }
      final item = entry.result;
      return TinoButton.primary(
        key: const ValueKey('type-price-add'),
        label: 'Adicionar',
        expand: true,
        onPressed: item == null ? null : () => _add(context, ref, item),
      );
    },
  );

  void _add(BuildContext context, WidgetRef ref, CartItem item) {
    final cart = ref.read(shoppingProvider).value?.cart;
    if (cart == null) return;
    if (item is UnitItem) {
      final scan = ScanAdd(before: cart, item: item);
      final result = scan.apply();
      if (result == null) return entry.ask(scan);
      return _finish(context, ref, result);
    }
    // Por peso nunca soma nem conflita: cada pesagem é uma linha.
    _finish(context, ref, (
      cart: cart.add(item).cart,
      lineId: item.id,
      unitPrice: (item as WeightItem).pricePerKg,
    ));
  }

  void _finish(BuildContext context, WidgetRef ref, ScanAddResult result) {
    ref.read(shoppingProvider.notifier).setCart(result.cart);
    final item = entry.result;
    // Linha nova entra no topo do Comprar com M3c; soma em linha existente não.
    if (result.lineId == entry.id) {
      final entrance = ref.read(cartEntranceProvider.notifier)
        ..mark(result.lineId)
        ..release();
      Timer(const Duration(seconds: 1), entrance.settle);
    }
    if (item != null) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        '${item.unnamed ? 'Item' : item.name}, ${item.total.format()}, '
        'adicionado',
        Directionality.of(context),
      );
    }
    Navigator.pop(context);
  }
}
