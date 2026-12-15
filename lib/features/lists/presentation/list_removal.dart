import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/motion/tino_haptics.dart';
import '../../../core/theme/tino_theme.dart';
import '../../../core/widgets/tino_widgets.dart';
import '../application/lists_providers.dart';
import '../domain/shopping_list.dart';

/// Item excluído da lista, para desfazer.
typedef RemovedListItem = ({int listId, ListItem item});

final listRemovalProvider = NotifierProvider<ListRemoval, RemovedListItem?>(
  ListRemoval.new,
);

/// Excluir item da lista com Desfazer (Lista-momento-excluido): apaga na
/// hora, vibra médio e deixa o aviso por 4 s.
class ListRemoval extends Notifier<RemovedListItem?> {
  static const undoWindow = Duration(seconds: 4);

  Timer? _timer;

  @override
  RemovedListItem? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  Future<void> remove(int listId, ListItem item) async {
    _timer?.cancel();
    state = (listId: listId, item: item);
    _timer = Timer(undoWindow, dismiss);
    TinoHaptics.medium();
    await ref.read(listsActionsProvider).deleteItem(listId, item.id);
  }

  /// Põe o item de volta, com os mesmos dados e na mesma posição.
  Future<void> undo() async {
    final removed = state;
    if (removed == null) return;
    dismiss();
    await ref
        .read(listsActionsProvider)
        .restoreItem(removed.listId, removed.item);
  }

  void dismiss() {
    _timer?.cancel();
    state = null;
  }
}

/// Aviso "Café saiu da lista · Desfazer", acima do campo de adicionar.
class ListUndoToast extends ConsumerWidget {
  const ListUndoToast({super.key, required this.listId});
  final int listId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final removed = ref.watch(listRemovalProvider);
    final shown = removed != null && removed.listId == listId;
    final message = shown ? '${removed.item.name} saiu da lista' : '';
    return TinoToastPresenter(
      announcement: shown ? '$message.' : null,
      toast: shown
          ? Padding(
              key: ValueKey('list-undo-${removed.item.id}'),
              padding: const EdgeInsets.fromLTRB(
                TinoSpace.s16,
                0,
                TinoSpace.s16,
                TinoSpace.s12,
              ),
              child: TinoToast(
                message: message,
                actionLabel: 'Desfazer',
                actionIcon: TinoIcons.undo2,
                actionKey: const ValueKey('list-undo'),
                onAction: ref.read(listRemovalProvider.notifier).undo,
              ),
            )
          : null,
    );
  }
}
