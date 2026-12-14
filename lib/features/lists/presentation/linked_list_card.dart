import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../../shopping/application/shopping_controller.dart';
import '../application/lists_providers.dart';
import '../domain/shopping_list.dart';
import 'list_card.dart';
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

/// Seletor "Usar uma lista": folha com as listas que ainda têm o que pegar,
/// nos mesmos cartões da aba Listas (design/telas/Listas.dc.html).
Future<void> chooseShoppingList(BuildContext context, WidgetRef ref) async {
  final c = context.tino;
  final open = [
    for (final l
        in await ref
            .read(listsProvider.future)
            .catchError((_) => const <ShoppingListInfo>[]))
      if (l.doneCount < l.itemCount) l,
  ];
  if (!context.mounted) return;
  final now = DateTime.now();
  final id = await showTinoSheet<int>(
    context,
    barrierLabel: 'Fechar usar uma lista',
    blocks: [
      const SheetHeader('Usar qual lista?'),
      if (open.isEmpty)
        Builder(
          builder: (sheet) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Nenhuma lista com itens pra pegar.',
                style: TinoType.secundario.withColor(c.textSecondary),
              ),
              const SizedBox(height: TinoSpace.s16),
              TinoButton.primary(
                key: const ValueKey('choose-list-see'),
                label: 'Ver listas',
                icon: TinoIcons.listChecks,
                expand: true,
                onPressed: () {
                  Navigator.pop(sheet);
                  context.go('/listas');
                },
              ),
            ],
          ),
        )
      else ...[
        for (final l in open)
          Builder(
            builder: (sheet) => ListCard(
              key: ValueKey('choose-list-${l.id}'),
              list: l,
              inUse: false,
              now: now,
              onPressed: () => Navigator.pop(sheet, l.id),
            ),
          ),
        Text(
          'Com uma lista ativa, cada item escaneado sai dela sozinho.',
          textAlign: TextAlign.center,
          style: TinoType.caption.withColor(c.textSecondary),
        ),
      ],
    ],
  );
  if (id != null) ref.read(shoppingProvider.notifier).setList(id);
}
