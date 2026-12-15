import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../application/lists_providers.dart';
import '../domain/shopping_list.dart';

/// Organizar lista (design/telas/Lista-organizar.dc.html): "Por categoria"
/// ou "Manual", ordem das categorias pela alça e "Pronto", que grava tudo.
/// Fechar arrastando descarta. Renomear e apagar ficam no ⋯ da Lista.
Future<void> showOrganizeSheet(
  BuildContext context, {
  required ShoppingListInfo list,
  required List<ListItem> items,
}) {
  final draft = _OrganizeDraft(list, items);
  return showTinoSheet<void>(
    context,
    barrierLabel: 'Fechar organizar lista',
    onDisposed: draft.dispose,
    blocks: [
      const TinoSheetTitle('Organizar'),
      _OrderBlock(draft),
      _CategoriesBlock(draft),
      _DoneButton(draft),
    ],
  );
}

class _OrganizeDraft extends ChangeNotifier {
  _OrganizeDraft(this.list, this.items)
    : order = list.order,
      categories = presentCategories(items, list.categoryOrder);

  final ShoppingListInfo list;
  final List<ListItem> items;
  ListOrder order;
  List<ItemCategory> categories;

  void setOrder(ListOrder value) {
    order = value;
    notifyListeners();
  }

  /// [to] já descontado o item retirado (`onReorderItem`).
  void move(int from, int to) {
    final next = [...categories];
    next.insert(to, next.removeAt(from));
    categories = next;
    notifyListeners();
  }
}

/// Por categoria · Manual, no segmentado da planta.
class _OrderBlock extends StatelessWidget {
  const _OrderBlock(this.draft);
  final _OrganizeDraft draft;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) => Semantics(
      label: 'Ordem dos itens',
      child: TinoSegmented<ListOrder>(
        key: const ValueKey('organize-order'),
        segments: [
          for (final o in ListOrder.values) (value: o, label: o.label),
        ],
        selected: draft.order,
        onChanged: draft.setOrder,
      ),
    ),
  );
}

/// "Ordem das categorias" num bloco `surface-soft` de raio 24, linhas de
/// 56 com a alça (toque 48). Só em "Por categoria" e com itens na lista.
/// Arrasta só pela alça, pra não brigar com o arrastar da folha.
class _CategoriesBlock extends StatelessWidget {
  const _CategoriesBlock(this.draft);
  final _OrganizeDraft draft;

  static const _rowHeight = 56.0;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) {
        if (draft.order != ListOrder.category || draft.categories.isEmpty) {
          return const SizedBox.shrink();
        }
        final cats = draft.categories;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: TinoSpace.s4),
              child: Text(
                'Ordem das categorias',
                style: TinoType.rotulo.withColor(c.textSecondary),
              ),
            ),
            const SizedBox(height: TinoSpace.s8),
            ClipRRect(
              borderRadius: BorderRadius.circular(TinoRadius.card),
              child: ColoredBox(
                color: c.surfaceSoft,
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: cats.length,
                  onReorderItem: draft.move,
                  // Sem sombra no item arrastado: o app é plano.
                  proxyDecorator: (child, _, _) =>
                      ColoredBox(color: c.border, child: child),
                  itemBuilder: (context, i) {
                    final cat = cats[i];
                    return ColoredBox(
                      key: ValueKey('organize-category-${cat.name}'),
                      color: c.surfaceSoft,
                      child: Column(
                        children: [
                          if (i > 0)
                            Divider(
                              height: 1,
                              thickness: 1,
                              indent: TinoSpace.s16,
                              color: c.border,
                            ),
                          Container(
                            constraints: const BoxConstraints(
                              minHeight: _rowHeight,
                            ),
                            padding: const EdgeInsets.only(
                              left: TinoSpace.s16,
                              right: TinoSpace.s4,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    cat.label,
                                    style: TinoType.corpo.withColor(
                                      c.textPrimary,
                                    ),
                                  ),
                                ),
                                ReorderableDragStartListener(
                                  index: i,
                                  child: Semantics(
                                    label: 'Mover ${cat.label}',
                                    button: true,
                                    child: SizedBox.square(
                                      dimension: TinoSize.touchTarget,
                                      child: Icon(
                                        TinoIcons.gripVertical,
                                        size: TinoSize.icon,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DoneButton extends ConsumerWidget {
  const _DoneButton(this.draft);
  final _OrganizeDraft draft;

  Future<void> _save(BuildContext context, WidgetRef ref) async {
    final list = draft.list;
    final categoryOrder = mergeCategoryOrder(
      draft.categories,
      list.categoryOrder,
    );
    // Ao passar para manual, começa na ordem que a pessoa via.
    final manualIds =
        draft.order == ListOrder.manual && list.order != ListOrder.manual
        ? [
            for (final s in arrangeList(
              draft.items,
              ListOrder.category,
              categoryOrder: categoryOrder,
            ))
              for (final i in s.items) i.id,
          ]
        : null;
    await ref
        .read(listsActionsProvider)
        .organize(
          list.id,
          order: draft.order,
          categoryOrder: categoryOrder,
          manualIds: manualIds,
        );
    if (context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => TinoButton.primary(
    key: const ValueKey('organize-done'),
    label: 'Pronto',
    expand: true,
    onPressed: () => _save(context, ref),
  );
}
