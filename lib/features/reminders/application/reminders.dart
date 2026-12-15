import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/data/settings_preferences.dart';
import '../../shopping/application/shopping_controller.dart';
import '../data/tino_notifications.dart';
import '../domain/forgotten_purchase.dart';

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => TinoNotifications(),
);

/// Relógio do agendamento; fixo nos testes.
final reminderClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Toque pendente numa notificação, até o Comprar tratar.
final notificationActionProvider =
    NotifierProvider<PendingNotificationAction, NotificationAction?>(
      PendingNotificationAction.new,
    );

class PendingNotificationAction extends Notifier<NotificationAction?> {
  @override
  NotificationAction? build() => null;

  void set(NotificationAction? action) => state = action;
}

/// Espera as mudanças assentarem antes de reagendar.
const reminderSettle = Duration(seconds: 1);

/// Compra esquecida: com Lembretes ligado e itens no carrinho, agenda o aviso
/// para [forgottenAfter] depois da última mudança; sem itens (compra
/// concluída ou limpa) ou com a chave desligada, cancela.
final forgottenPurchaseReminderProvider = Provider<void>((ref) {
  final scheduler = ref.watch(reminderSchedulerProvider);
  final clock = ref.watch(reminderClockProvider);
  Timer? settle;
  ref.onDispose(() => settle?.cancel());

  /// Com [loading], só cancela o que ficou obsoleto (chave desligada ou
  /// carrinho vazio); não reagenda um aviso que o sistema já guarda.
  var changed = false;
  void sync({bool loading = false}) {
    settle?.cancel();
    // Uma mudança de verdade ainda pendente não vira só carregamento.
    changed = changed || !loading;
    settle = Timer(reminderSettle, () async {
      final loading = !changed;
      changed = false;
      final reminders = ref.read(remindersProvider);
      final shopping = ref.read(shoppingProvider);
      // Ainda carregando um dos dois: o outro carregamento decide.
      if (loading && (!reminders.hasValue || !shopping.hasValue)) return;
      final on = reminders.value ?? false;
      final cart = shopping.value?.cart;
      final text = cart == null ? null : forgottenPurchaseText(cart);
      if (!on || text == null) return scheduler.cancel();
      if (loading) return;
      await scheduler.schedule(
        at: clock().add(forgottenAfter),
        title: text.title,
        body: text.body,
      );
    });
  }

  // Abrir o app carrega a compra e a chave do disco: isso não é mudança e
  // não adia o aviso já agendado (o sistema guarda o agendamento), mas
  // limpa um aviso que não vale mais.
  ref.listen(remindersProvider, (previous, next) {
    sync(loading: previous?.value == null);
  });
  ref.listen(shoppingProvider, (previous, next) {
    final before = previous?.value?.cart;
    if (before == null) return sync(loading: true);
    if (!identical(before, next.value?.cart)) sync();
  });
});
