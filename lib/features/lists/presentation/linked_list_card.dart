import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../../shopping/application/shopping_controller.dart';
import '../application/lists_providers.dart';
import '../domain/shopping_list.dart';
import 'lists_sheets.dart';

/// Lista ligada à compra, como o Comprar mostra: nome, quantos itens já
/// estão no carrinho e o que falta, na ordem em que aparece na Lista.
typedef ActiveListSummary = ({
  int id,
  String name,
  int done,
  int total,
  List<String> pending,
});

/// Resumo da lista [listId], ou nulo enquanto a lista ou os itens carregam,
/// se der erro ou se ela sumiu: sem os itens confirmados, nada de contagem.
ActiveListSummary? watchActiveList(WidgetRef ref, int listId) {
  final info = ref.watch(listProvider(listId)).value;
  if (info == null) return null;
  final itemsState = ref.watch(listItemsProvider(listId));
  if (itemsState.hasError || !itemsState.hasValue) return null;
  final items = itemsState.requireValue;
  final pending = [
    for (final s in arrangeList(
      items,
      info.order,
      categoryOrder: info.categoryOrder,
    ))
      for (final i in s.items)
        if (!i.done) i.name,
  ];
  return (
    id: info.id,
    name: info.name,
    done: items.length - pending.length,
    total: items.length,
    pending: pending,
  );
}

/// Nome da lista [listId], ou nulo enquanto carrega. Serve para mostrar o
/// vínculo mesmo quando o resumo dos itens ainda não está confirmado.
String? watchListName(WidgetRef ref, int listId) =>
    ref.watch(listProvider(listId)).value?.name;

/// Abre a lista ligada à compra.
void openActiveList(BuildContext context, int listId) =>
    context.go('/listas/$listId');

/// Escolha da folha Lista: uma lista, nenhuma ou criar uma nova.
sealed class _ListChoice {
  const _ListChoice();
}

final class _Pick extends _ListChoice {
  const _Pick(this.id);
  final int? id;
}

final class _Create extends _ListChoice {
  const _Create();
}

/// Lista (design/telas/Folha-lista.dc.html e Folha-lista-vazia): escolhe a
/// lista da compra. Tocar numa lista escolhe e fecha; "Sem lista" fica por
/// último; "Nova lista" abre a criação e liga a lista nova à compra.
Future<void> chooseShoppingList(BuildContext context, WidgetRef ref) async {
  final lists = await ref
      .read(listsProvider.future)
      .catchError((_) => const <ShoppingListInfo>[]);
  if (!context.mounted) return;
  final current = ref.read(shoppingProvider).value?.listId;
  final now = DateTime.now();
  final choice = await showTinoSheet<_ListChoice>(
    context,
    barrierLabel: 'Fechar lista',
    blocks: [
      const TinoSheetTitle('Lista', subtitle: 'Pra próxima compra'),
      if (lists.isEmpty) ...[
        const _EmptyLists(),
        Builder(
          builder: (sheet) => TinoButton.primary(
            key: const ValueKey('choose-list-new'),
            label: 'Nova lista',
            icon: TinoIcons.plus,
            expand: true,
            onPressed: () => Navigator.pop(sheet, const _Create()),
          ),
        ),
      ] else ...[
        Builder(
          builder: (sheet) => _ListRadios(
            lists: lists,
            current: current,
            now: now,
            onPick: (id) => Navigator.pop(sheet, _Pick(id)),
          ),
        ),
        Builder(
          builder: (sheet) => TinoButton.outlined(
            key: const ValueKey('choose-list-new'),
            label: 'Nova lista',
            icon: TinoIcons.plus,
            tall: true,
            expand: true,
            onPressed: () => Navigator.pop(sheet, const _Create()),
          ),
        ),
      ],
    ],
  );
  if (!context.mounted) return;
  switch (choice) {
    case null:
      return;
    case _Pick(:final id):
      ref.read(shoppingProvider.notifier).setList(id);
    case _Create():
      final name = await showListNameSheet(
        context,
        title: 'Nova lista',
        action: 'Criar lista',
      );
      if (name == null || !context.mounted) return;
      final shopping = ref.read(shoppingProvider.notifier);
      final id = await ref.read(listsActionsProvider).createList(name);
      shopping.setList(id);
      if (context.mounted) context.go('/listas/$id');
  }
}

/// Estado vazio da folha Lista: ícone 40 e "Nenhuma lista ainda".
class _EmptyLists extends StatelessWidget {
  const _EmptyLists();

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Padding(
      padding: const EdgeInsets.only(top: TinoSpace.s24, bottom: TinoSpace.s8),
      child: Column(
        children: [
          Icon(TinoIcons.listChecks, size: 40, color: c.textSecondary),
          const SizedBox(height: TinoSpace.s8),
          Text(
            'Nenhuma lista ainda',
            style: TinoType.corpo
                .withColor(c.textPrimary)
                .weight(FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Listas em botões de rádio num cartão `surface-soft` (raio 24), com
/// "Sem lista" por último.
class _ListRadios extends StatelessWidget {
  const _ListRadios({
    required this.lists,
    required this.current,
    required this.now,
    required this.onPick,
  });
  final List<ShoppingListInfo> lists;
  final int? current;
  final DateTime now;
  final ValueChanged<int?> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final rows = [
      for (final l in lists)
        _ListRadio(
          key: ValueKey('choose-list-${l.id}'),
          title: l.name,
          detail: listSummary(l, inUse: false, now: now),
          selected: current == l.id,
          onPressed: () => onPick(l.id),
        ),
      _ListRadio(
        key: const ValueKey('choose-list-none'),
        title: 'Sem lista',
        selected: current == null,
        onPressed: () => onPick(null),
      ),
    ];
    return Semantics(
      label: 'Lista',
      container: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(TinoRadius.card),
        child: ColoredBox(
          color: c.surfaceSoft,
          child: Column(
            children: [
              for (final (i, row) in rows.indexed) ...[
                if (i > 0)
                  Divider(height: 1, thickness: 1, indent: 52, color: c.border),
                row,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ListRadio extends StatelessWidget {
  const _ListRadio({
    super.key,
    required this.title,
    required this.selected,
    required this.onPressed,
    this.detail,
  });
  final String title;
  final String? detail;
  final bool selected;
  final VoidCallback onPressed;

  /// Linha de 64 no mínimo (Folha-lista).
  static const _minHeight = 64.0;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    final detail = this.detail;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: TinoPressable(
        onPressed: onPressed,
        semanticLabel: detail == null ? title : '$title. $detail',
        excludeSemantics: true,
        builder: (context, pressed) => Container(
          constraints: const BoxConstraints(minHeight: _minHeight),
          color: pressed ? c.border : null,
          padding: const EdgeInsets.symmetric(
            horizontal: TinoSpace.s16,
            vertical: TinoSpace.s12,
          ),
          child: Row(
            children: [
              Icon(
                selected ? TinoIcons.radioOn : TinoIcons.radioOff,
                fill: selected ? 1 : 0,
                size: TinoSize.icon,
                color: selected ? c.action : c.textSecondary,
              ),
              const SizedBox(width: TinoSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TinoType.corpo
                          .withColor(c.textPrimary)
                          .weight(FontWeight.w600),
                    ),
                    if (detail != null)
                      Text(
                        detail,
                        style: TinoType.secundario.withColor(c.textSecondary),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
