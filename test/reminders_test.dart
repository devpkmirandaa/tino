import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tino/core/database/tino_database.dart';
import 'package:flutter_test/flutter_test.dart';
// Mock oficial do shared_preferences para testes (vem junto do pacote).
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:tino/features/reminders/application/reminders.dart';
import 'package:tino/features/reminders/data/tino_notifications.dart';
import 'package:tino/features/reminders/domain/forgotten_purchase.dart';
import 'package:tino/features/settings/data/settings_preferences.dart';
import 'package:tino/features/shopping/application/shopping_controller.dart';
import 'package:tino/features/shopping/domain/cart.dart';
import 'package:tino/features/shopping/domain/money.dart';

import 'support/memory_database.dart';

class _FakeScheduler implements ReminderScheduler {
  final log = <String>[];
  DateTime? at;
  String? body;

  @override
  Future<void> schedule({
    required DateTime at,
    required String title,
    required String body,
  }) async {
    this.at = at;
    this.body = body;
    log.add('schedule');
  }

  @override
  Future<void> cancel() async => log.add('cancel');

  @override
  Future<bool> allowed() async => true;

  @override
  Future<bool> request() async => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('texto da compra esquecida', () {
    test('total e itens; carrinho vazio não avisa', () {
      expect(forgottenPurchaseText(const Cart()), isNull);
      final text = forgottenPurchaseText(
        Cart([
          UnitItem(id: 'a', name: 'Arroz', price: const Money(2990)),
          UnitItem(
            id: 'b',
            name: 'Café',
            price: const Money(1890),
            quantity: 2,
          ),
        ]),
      );
      expect(text?.title, 'Compra aberta');
      expect(text?.body, 'R\$ 67,70 em 2 itens. Já passou no caixa?');
    });
  });

  group('agendamento', () {
    final now = DateTime(2026, 12, 15, 15, 32);
    late _FakeScheduler scheduler;
    late ProviderContainer c;

    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      scheduler = _FakeScheduler();
      c = ProviderContainer(
        overrides: [
          memoryDatabase,
          reminderSchedulerProvider.overrideWithValue(scheduler),
          reminderClockProvider.overrideWithValue(() => now),
        ],
      );
      c.listen(forgottenPurchaseReminderProvider, (_, _) {});
    });
    tearDown(() => c.dispose());

    Future<void> settle() => Future<void>.delayed(
      reminderSettle + const Duration(milliseconds: 100),
    );

    test('com Lembretes ligado, agenda 3 h depois da última mudança', () async {
      await c.read(remindersProvider.notifier).set(true);
      await c.read(shoppingProvider.future);
      final shopping = c.read(shoppingProvider.notifier)
        ..add(UnitItem(id: 'a', name: 'Arroz', price: const Money(2990)));
      await settle();
      expect(scheduler.log.last, 'schedule');
      expect(scheduler.at, DateTime(2026, 12, 15, 18, 32));
      expect(scheduler.body, 'R\$ 29,90 em 1 item. Já passou no caixa?');

      // Compra concluída: o carrinho esvazia e o aviso sai.
      shopping.clear();
      await settle();
      expect(scheduler.log.last, 'cancel');
      await shopping.flush();
    });

    test('reabrir o app não adia o aviso já agendado', () async {
      // Compra aberta e Lembretes ligado, guardados de uma sessão anterior.
      final db = TinoDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final before = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          reminderSchedulerProvider.overrideWithValue(scheduler),
          reminderClockProvider.overrideWithValue(() => now),
        ],
      );
      await before.read(remindersProvider.notifier).set(true);
      await before.read(shoppingProvider.future);
      final shopping = before.read(shoppingProvider.notifier)
        ..add(UnitItem(id: 'a', name: 'Arroz', price: const Money(2990)));
      await shopping.flush();
      before.dispose();

      // App reaberto uma hora depois: carregar não reagenda nem cancela.
      final reopened = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          reminderSchedulerProvider.overrideWithValue(scheduler),
          reminderClockProvider.overrideWithValue(
            () => now.add(const Duration(hours: 1)),
          ),
        ],
      );
      addTearDown(reopened.dispose);
      reopened.listen(forgottenPurchaseReminderProvider, (_, _) {});
      expect(await reopened.read(remindersProvider.future), isTrue);
      final session = await reopened.read(shoppingProvider.future);
      expect(session.cart.items, hasLength(1));
      await settle();
      expect(scheduler.log, isNot(contains('schedule')));
    });

    test('ao abrir, aviso obsoleto é cancelado', () async {
      // Lembretes desligado e carrinho vazio: um aviso que tenha ficado
      // no sistema sai assim que o app carrega.
      final own = _FakeScheduler();
      final db = TinoDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final reopened = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          reminderSchedulerProvider.overrideWithValue(own),
          reminderClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(reopened.dispose);
      reopened.listen(forgottenPurchaseReminderProvider, (_, _) {});
      await reopened.read(remindersProvider.future);
      await reopened.read(shoppingProvider.future);
      await settle();
      expect(own.log, ['cancel']);
    });

    test('desligado de fábrica: nada é agendado', () async {
      expect(await c.read(remindersProvider.future), isFalse);
      await c.read(shoppingProvider.future);
      final shopping = c.read(shoppingProvider.notifier)
        ..add(UnitItem(id: 'a', name: 'Arroz', price: const Money(2990)));
      await settle();
      expect(scheduler.log, isNot(contains('schedule')));

      // Desligar com aviso agendado cancela.
      await c.read(remindersProvider.notifier).set(true);
      await settle();
      expect(scheduler.log.last, 'schedule');
      await c.read(remindersProvider.notifier).set(false);
      await settle();
      expect(scheduler.log.last, 'cancel');
      await shopping.flush();
    });
  });
}
