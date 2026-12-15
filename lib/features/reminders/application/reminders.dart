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

  void sync() {
    settle?.cancel();
    settle = Timer(reminderSettle, () async {
      final on = ref.read(remindersProvider).value ?? false;
      final cart = ref.read(shoppingProvider).value?.cart;
      final text = cart == null ? null : forgottenPurchaseText(cart);
      if (!on || text == null) return scheduler.cancel();
      await scheduler.schedule(
        at: clock().add(forgottenAfter),
        title: text.title,
        body: text.body,
      );
    });
  }

  // Abrir o app carrega a compra e a chave do disco: isso não é mudança e
  // não adia o aviso já agendado (o sistema guarda o agendamento).
  ref.listen(remindersProvider, (previous, next) {
    if (previous?.value != null) sync();
  });
  ref.listen(shoppingProvider, (previous, next) {
    final before = previous?.value?.cart;
    if (before != null && !identical(before, next.value?.cart)) sync();
  });
});
