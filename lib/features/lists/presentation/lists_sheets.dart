import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../../shopping/application/shopping_controller.dart';
import '../application/lists_providers.dart';
import '../domain/category_suggester.dart';
import '../domain/shopping_list.dart';
import 'list_removal.dart';

/// Título das folhas da Lista (nome, opções): o mesmo das folhas da planta,
/// 17/700 e sem X (fecha arrastando ou tocando fora).
class SheetHeader extends StatelessWidget {
  const SheetHeader(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => TinoSheetTitle(title);
}

/// Nome de uma lista (nova ou renomear); devolve nulo se cancelado.
Future<String?> showListNameSheet(
  BuildContext context, {
  required String title,
  String initial = '',
  String action = 'Salvar',
}) {
  final name = TextEditingController(text: initial);
  void save(BuildContext sheet) {
    final text = name.text.trim();
    if (text.isNotEmpty) Navigator.pop(sheet, text);
  }

  return showTinoSheet<String>(
    context,
    barrierLabel: 'Fechar ${title.toLowerCase()}',
    onDisposed: name.dispose,
    blocks: [
      SheetHeader(title),
      Builder(
        builder: (sheet) => TinoInput(
          key: const ValueKey('list-name'),
          label: 'Nome da lista',
          hint: 'Ex.: Compra do mês',
          controller: name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => save(sheet),
        ),
      ),
      ListenableBuilder(
        listenable: name,
        builder: (sheet, _) => TinoButton.primary(
          key: const ValueKey('list-name-save'),
          label: action,
          expand: true,
          onPressed: name.text.trim().isEmpty ? null : () => save(sheet),
        ),
      ),
    ],
  );
}

/// "Mais opções" (⋯) da Lista: renomear, apagar e "Usar nesta compra" ou,
/// se já estiver na compra, "Tirar da compra" (design/telas/Lista.dc.html).
Future<void> showListOptionsSheet(
  BuildContext context,
  WidgetRef ref, {
  required ShoppingListInfo list,
}) async {
  final session = ref.read(shoppingProvider).value;
  final linked = session?.listId == list.id;
  // Sem a compra carregada não dá pra ligar a lista a ela.
  final canLink = session != null && !linked;
  final choice = await showTinoSheet<_ListOption>(
    context,
    barrierLabel: 'Fechar opções da lista',
    blocks: [
      SheetHeader(list.name),
      Builder(
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TinoButton.text(
              key: const ValueKey('list-rename'),
              label: 'Renomear',
              icon: TinoIcons.pencil,
              expand: true,
              muted: true,
              onPressed: () => Navigator.pop(sheet, _ListOption.rename),
            ),
            if (canLink)
              TinoButton.text(
                key: const ValueKey('list-link'),
                label: 'Usar nesta compra',
                icon: TinoIcons.link,
                expand: true,
                muted: true,
                onPressed: () => Navigator.pop(sheet, _ListOption.link),
              ),
            if (linked)
              TinoButton.text(
                key: const ValueKey('list-unlink'),
                label: 'Tirar da compra',
                icon: TinoIcons.unlink,
                expand: true,
                muted: true,
                onPressed: () => Navigator.pop(sheet, _ListOption.unlink),
              ),
            TinoButton.text(
              key: const ValueKey('list-delete'),
              label: 'Apagar lista',
              icon: TinoIcons.trash2,
              expand: true,
              muted: true,
              onPressed: () => Navigator.pop(sheet, _ListOption.delete),
            ),
          ],
        ),
      ),
    ],
  );
  if (!context.mounted) return;
  switch (choice) {
    case _ListOption.rename:
      final name = await showListNameSheet(
        context,
        title: 'Renomear lista',
        initial: list.name,
      );
      if (name != null) {
        await ref.read(listsActionsProvider).renameList(list.id, name);
      }
    case _ListOption.link:
      // A compra pode ter falhado enquanto a folha estava aberta.
      if (ref.read(shoppingProvider).hasValue) {
        ref.read(shoppingProvider.notifier).setList(list.id);
      }
    case _ListOption.unlink:
      ref.read(shoppingProvider.notifier).setList(null);
    case _ListOption.delete:
      await _deleteList(context, ref, list);
    case null:
      break;
  }
}

enum _ListOption { rename, link, unlink, delete }

Future<void> _deleteList(
  BuildContext context,
  WidgetRef ref,
  ShoppingListInfo list,
) async {
  final ok = await showTinoSheet<bool>(
    context,
    barrierLabel: 'Fechar apagar lista',
    blocks: [
      const SheetHeader('Apagar lista?'),
      Text(
        '"${list.name}" e os itens dela saem do aparelho. Não dá pra '
        'desfazer.',
        style: TinoType.corpo.withColor(context.tino.textSecondary),
      ),
      Builder(
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TinoButton.primary(
              key: const ValueKey('delete-list-confirm'),
              label: 'Apagar lista',
              expand: true,
              onPressed: () => Navigator.pop(sheet, true),
            ),
            const SizedBox(height: TinoSpace.s4),
            TinoButton.text(
              label: 'Cancelar',
              expand: true,
              onPressed: () => Navigator.pop(sheet, false),
            ),
          ],
        ),
      ),
    ],
  );
  if (ok != true || !context.mounted) return;
  // Lista em uso na compra: a compra segue sem lista.
  if (ref.read(shoppingProvider).value?.listId == list.id) {
    ref.read(shoppingProvider.notifier).setList(null);
  }
  GoRouter.of(context).go('/listas');
  await ref.read(listsActionsProvider).deleteList(list.id);
}

/// Editar item (design/telas/Lista-editar-item.dc.html): nome, detalhe
/// (peso, marca), quantidade e categoria. A lixeira exclui com Desfazer.
Future<void> showListItemSheet(
  BuildContext context, {
  required int listId,
  required ListItem item,
}) {
  final draft = _ItemDraft(item);
  return showTinoSheet<void>(
    context,
    barrierLabel: 'Fechar editar item',
    onDisposed: draft.dispose,
    blocks: [
      const TinoSheetTitle('Editar item'),
      TinoInput(
        key: const ValueKey('list-item-name'),
        label: 'Nome',
        controller: draft.name,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.next,
      ),
      _DetailBlock(draft),
      _CategoryRow(draft),
      _ItemActions(listId: listId, draft: draft),
    ],
  );
}

class _ItemDraft extends ChangeNotifier {
  _ItemDraft(this.item) : quantity = item.quantity, category = item.category {
    name.addListener(notifyListeners);
  }

  final ListItem item;
  late final name = TextEditingController(text: item.name);
  late final detail = TextEditingController(text: item.detail ?? '');
  int quantity;
  ItemCategory category;

  void setQuantity(int value) {
    quantity = value;
    notifyListeners();
  }

  void setCategory(ItemCategory value) {
    category = value;
    notifyListeners();
  }

  @override
  void dispose() {
    name.dispose();
    detail.dispose();
    super.dispose();
  }
}

/// Detalhe à esquerda e quantidade à direita, como Digitar.
class _DetailBlock extends StatelessWidget {
  const _DetailBlock(this.draft);
  final _ItemDraft draft;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) => Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TinoInput(
            key: const ValueKey('list-item-detail'),
            label: 'Detalhe',
            hint: 'Opcional',
            controller: draft.detail,
            textInputAction: TextInputAction.done,
          ),
        ),
        const SizedBox(width: TinoSpace.s12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quantidade',
              style: TinoType.rotulo.withColor(context.tino.textSecondary),
            ),
            const SizedBox(height: TinoSpace.s8),
            TinoQuantityStepper(
              key: const ValueKey('list-item-quantity'),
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

/// Linha "Categoria · Mercearia" (min. 56, raio 16) que abre a escolha.
class _CategoryRow extends StatelessWidget {
  const _CategoryRow(this.draft);
  final _ItemDraft draft;

  Future<void> _pick(BuildContext context) async {
    final chosen = await showTinoSheet<ItemCategory>(
      context,
      barrierLabel: 'Fechar categoria',
      blocks: [
        const TinoSheetTitle('Categoria'),
        Builder(
          builder: (sheet) => _CategoryChoices(
            selected: draft.category,
            onPick: (c) => Navigator.pop(sheet, c),
          ),
        ),
      ],
    );
    if (chosen != null) draft.setCategory(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) => TinoPressable(
        key: const ValueKey('list-item-category'),
        scale: TinoPressScale.surface,
        onPressed: () => _pick(context),
        semanticLabel: 'Categoria: ${draft.category.label}. Mudar',
        excludeSemantics: true,
        builder: (context, pressed) => Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.only(
            left: TinoSpace.s16,
            right: TinoSpace.s12,
            top: TinoSpace.s8,
            bottom: TinoSpace.s8,
          ),
          decoration: BoxDecoration(
            color: pressed ? c.border : c.surfaceSoft,
            borderRadius: BorderRadius.circular(TinoRadius.control),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Categoria',
                      style: TinoType.rotulo.withColor(c.textSecondary),
                    ),
                    Text(
                      draft.category.label,
                      style: TinoType.corpo
                          .withColor(c.textPrimary)
                          .weight(FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: TinoSpace.s12),
              Icon(
                TinoIcons.chevronRight,
                size: TinoSize.iconCompact,
                color: c.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Categorias em botões de rádio num bloco `surface-soft` (raio 24).
class _CategoryChoices extends StatelessWidget {
  const _CategoryChoices({required this.selected, required this.onPick});
  final ItemCategory selected;
  final ValueChanged<ItemCategory> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return ClipRRect(
      borderRadius: BorderRadius.circular(TinoRadius.card),
      child: ColoredBox(
        color: c.surfaceSoft,
        child: Column(
          children: [
            for (final (i, category) in ItemCategory.values.indexed) ...[
              if (i > 0)
                Divider(height: 1, thickness: 1, indent: 52, color: c.border),
              Semantics(
                inMutuallyExclusiveGroup: true,
                checked: category == selected,
                child: TinoPressable(
                  key: ValueKey('list-item-category-${category.name}'),
                  onPressed: () => onPick(category),
                  semanticLabel: category.label,
                  excludeSemantics: true,
                  builder: (context, pressed) => Container(
                    constraints: const BoxConstraints(
                      minHeight: TinoSize.buttonHeight,
                    ),
                    color: pressed ? c.border : null,
                    padding: const EdgeInsets.symmetric(
                      horizontal: TinoSpace.s16,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          category == selected
                              ? TinoIcons.radioOn
                              : TinoIcons.radioOff,
                          fill: category == selected ? 1 : 0,
                          size: TinoSize.icon,
                          color: category == selected
                              ? c.action
                              : c.textSecondary,
                        ),
                        const SizedBox(width: TinoSpace.s12),
                        Expanded(
                          child: Text(
                            category.label,
                            style: TinoType.corpo
                                .withColor(c.textPrimary)
                                .weight(FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ItemActions extends ConsumerWidget {
  const _ItemActions({required this.listId, required this.draft});
  final int listId;
  final _ItemDraft draft;

  Future<void> _save(BuildContext context, WidgetRef ref) async {
    final name = draft.name.text.trim();
    if (name.isEmpty) return;
    final actions = ref.read(listsActionsProvider);
    final suggested = suggestCategory(
      name,
      learned: ref.read(learnedCategoriesProvider).value ?? const {},
    );
    // Categoria diferente da sugerida: aprende para as próximas vezes.
    if (draft.category != suggested) {
      await actions.learnCategory(name, draft.category);
    }
    await actions.updateItem(
      listId,
      draft.item.id,
      name: name,
      category: draft.category,
      quantity: draft.quantity,
      detail: draft.detail.text,
    );
    if (context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Carrega as categorias aprendidas para comparar com a escolhida.
    ref.watch(learnedCategoriesProvider);
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) => Row(
        children: [
          TinoRoundButton(
            key: const ValueKey('list-item-remove'),
            icon: TinoIcons.trash2,
            semanticLabel: 'Excluir da lista',
            danger: true,
            onPressed: () {
              // Lido antes de fechar: a folha sai e o ref deixa de valer.
              final removal = ref.read(listRemovalProvider.notifier);
              Navigator.pop(context);
              removal.remove(listId, draft.item);
            },
          ),
          const SizedBox(width: TinoSpace.s12),
          Expanded(
            child: TinoButton.primary(
              key: const ValueKey('list-item-save'),
              label: 'Pronto',
              expand: true,
              onPressed: draft.name.text.trim().isEmpty
                  ? null
                  : () => _save(context, ref),
            ),
          ),
        ],
      ),
    );
  }
}
