import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../../shopping/application/shopping_controller.dart';
import '../application/lists_providers.dart';
import 'list_card.dart';
import 'lists_sheets.dart';

/// Listas (design/telas/Listas.dc.html e Listas-vazia): a lista em uso no
/// topo, em `info-soft` com o progresso; as outras num bloco só; "Nova
/// lista" no rodapé, no alcance do polegar.
class ListsPage extends ConsumerWidget {
  const ListsPage({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final name = await showListNameSheet(
      context,
      title: 'Nova lista',
      action: 'Criar lista',
    );
    if (name == null) return;
    final id = await ref.read(listsActionsProvider).createList(name);
    if (context.mounted) context.go('/listas/$id');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.tino;
    final lists = ref.watch(listsProvider);
    final active = ref.watch(shoppingProvider).value?.listId;
    final now = DateTime.now();
    void open(int id) => context.go('/listas/$id');

    final header = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TinoSize.touchTarget),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          header: true,
          child: Text(
            'Listas',
            style: TinoType.tituloTela.withColor(c.textPrimary),
          ),
        ),
      ),
    );

    final Widget body = switch (lists) {
      AsyncData(:final value) when value.isEmpty => const _Empty(),
      AsyncData(:final value) => ListView(
        padding: const EdgeInsets.fromLTRB(
          TinoSpace.s16,
          TinoSpace.s24,
          TinoSpace.s16,
          TinoSpace.s12,
        ),
        children: [
          for (final list in value)
            if (list.id == active) ...[
              ActiveListCard(
                key: ValueKey('list-card-${list.id}'),
                list: list,
                onPressed: () => open(list.id),
              ),
              const SizedBox(height: TinoSpace.s24),
            ],
          if (value.any((l) => l.id != active))
            ListsBlock(
              lists: [
                for (final l in value)
                  if (l.id != active) l,
              ],
              now: now,
              onOpen: open,
            ),
        ],
      ),
      AsyncError() => Padding(
        padding: const EdgeInsets.all(TinoSpace.s16),
        child: Text(
          'Não deu pra abrir as listas.',
          style: TinoType.corpo.withColor(c.textPrimary),
        ),
      ),
      _ => const SizedBox.shrink(),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            TinoSpace.s16,
            TinoSpace.s8,
            TinoSpace.s16,
            0,
          ),
          child: header,
        ),
        Expanded(child: body),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TinoSpace.s16,
            vertical: TinoSpace.s12,
          ),
          child: TinoButton.primary(
            key: const ValueKey('new-list'),
            label: 'Nova lista',
            icon: TinoIcons.plus,
            size: TinoButtonSize.scan,
            expand: true,
            onPressed: () => _create(context, ref),
          ),
        ),
      ],
    );
  }
}

/// Estado vazio (Listas-vazia): ensina uma coisa; o botão é o do rodapé.
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final c = context.tino;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: TinoSpace.s40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(TinoIcons.listChecks, size: 40, color: c.textSecondary),
            const SizedBox(height: TinoSpace.s8),
            Text(
              'Nenhuma lista ainda',
              textAlign: TextAlign.center,
              style: TinoType.tituloSecao.withColor(c.textPrimary),
            ),
            const SizedBox(height: TinoSpace.s8),
            Text(
              'Cada item escaneado sai da lista.',
              textAlign: TextAlign.center,
              style: TinoType.corpo.withColor(c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
