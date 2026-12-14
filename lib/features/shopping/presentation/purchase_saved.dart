import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/tino_widgets.dart';

/// Compra recém-finalizada cujo aviso "Compra guardada no Histórico" está
/// na tela do Comprar (Casa-momento-concluida), ou nulo.
final purchaseSavedProvider = NotifierProvider<PurchaseSaved, int?>(
  PurchaseSaved.new,
);

class PurchaseSaved extends Notifier<int?> {
  /// Quanto tempo o aviso fica na tela.
  static const window = Duration(seconds: 4);

  Timer? _timer;

  @override
  int? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void show(int purchaseId) {
    _timer?.cancel();
    state = purchaseId;
    _timer = Timer(window, dismiss);
  }

  void dismiss() {
    _timer?.cancel();
    state = null;
  }
}

/// Aviso "Compra guardada no Histórico · Ver"; Ver abre o resumo da compra.
class PurchaseSavedToast extends ConsumerWidget {
  const PurchaseSavedToast({super.key});

  static const message = 'Compra guardada no Histórico';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(purchaseSavedProvider);
    return TinoToastPresenter(
      announcement: id == null ? null : '$message.',
      toast: id == null
          ? null
          : TinoToast(
              key: ValueKey('purchase-saved-$id'),
              message: message,
              actionLabel: 'Ver',
              actionKey: const ValueKey('purchase-saved-see'),
              onAction: () {
                ref.read(purchaseSavedProvider.notifier).dismiss();
                context.go('/historico/$id');
              },
            ),
    );
  }
}
