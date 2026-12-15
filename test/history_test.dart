import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tino/core/database/tino_database.dart';
import 'package:tino/features/history/domain/history_summary.dart';
import 'package:tino/features/lists/data/lists_repository.dart';
import 'package:tino/features/shopping/application/shopping_controller.dart';
import 'package:tino/features/shopping/data/shopping_repository.dart';
import 'package:tino/features/shopping/domain/cart.dart';
import 'package:tino/features/shopping/domain/finished_purchase.dart';
import 'package:tino/features/shopping/domain/money.dart';

import 'support/memory_database.dart';

FinishedPurchase purchase(
  int id,
  DateTime at, {
  List<int> prices = const [1000],
  Money? budget,
  String? listName,
  String? place,
}) => FinishedPurchase(
  id: id,
  finishedAt: at,
  cart: Cart([
    for (final (i, cents) in prices.indexed)
      UnitItem(id: '$id-$i', name: 'Item $i', price: Money(cents)),
  ]),
  budget: budget,
  listName: listName,
  place: place,
);

void main() {
  final now = DateTime(2026, 11, 8, 15);

  group('barras dos últimos 6 meses', () {
    test('soma valor e conta compras de cada mês, do mais antigo ao atual', () {
      final r = lastMonths([
        purchase(1, DateTime(2026, 11, 2), prices: [1000, 550]),
        purchase(2, DateTime(2026, 10, 28), prices: [18740]),
        purchase(3, DateTime(2026, 10, 21), prices: [6490]),
        purchase(4, DateTime(2025, 10, 21), prices: [999]),
        purchase(5, DateTime(2026, 5, 31), prices: [100]),
      ], now);
      expect([for (final m in r) m.month], [6, 7, 8, 9, 10, 11]);
      expect(r.last.total, const Money(1550));
      expect(r.last.count, 1);
      expect(r[4].total, const Money(25230));
      expect(r[4].count, 2);
      expect(r.first.count, 0);
      expect(monthHeader(r[4]), 'Outubro · 2 compras');
      expect(monthShort(r.last.month), 'nov');
    });

    test('virada de ano: janeiro vem depois de dezembro', () {
      final r = lastMonths([
        purchase(1, DateTime(2026, 12, 30)),
      ], DateTime(2027, 1, 5));
      expect([for (final m in r) (m.year, m.month)].sublist(4), [
        (2026, 12),
        (2027, 1),
      ]);
      expect(r[4].count, 1);
      expect(r.last.total, Money.zero);
    });

    test('altura proporcional ao mês de maior gasto', () {
      final r = lastMonths([
        purchase(1, DateTime(2026, 11, 2), prices: [2000]),
        purchase(2, DateTime(2026, 10, 2), prices: [4000]),
      ], now);
      expect(barHeights(r), [0, 0, 0, 0, 1, 0.5]);
      expect(barHeights(lastMonths(const [], now)), List.filled(6, 0));
    });

    test('compras de antes das barras continuam alcançáveis, por mês', () {
      // Só compras antigas: as barras ficam zeradas e a lista vem daqui.
      final old = [
        purchase(1, DateTime(2026, 3, 10)),
        purchase(2, DateTime(2025, 12, 24)),
        purchase(3, DateTime(2026, 3, 28)),
        purchase(4, DateTime(2026, 5, 31, 23)),
      ];
      expect(barHeights(lastMonths(old, now)), List.filled(6, 0));
      final groups = olderMonths(old, now);
      expect(
        [for (final g in groups) g.label],
        ['Maio', 'Março', 'Dezembro de 2025'],
      );
      expect([for (final p in groups[1].purchases) p.id], [3, 1]);
      // O primeiro mês das barras (junho) não se repete aqui.
      expect(olderMonths([purchase(5, DateTime(2026, 6, 1))], now), isEmpty);
    });

    test('compras do mês, mais recente primeiro', () {
      final list = purchasesIn(
        [
          purchase(1, DateTime(2026, 10, 21)),
          purchase(2, DateTime(2026, 11, 8, 10)),
          purchase(4, DateTime(2026, 10, 28)),
          purchase(3, DateTime(2025, 10, 3)),
        ],
        2026,
        10,
      );
      expect([for (final p in list) p.id], [4, 1]);
    });

    test('contagem de compras', () {
      expect(purchaseCount(0), 'Nenhuma compra');
      expect(purchaseCount(1), '1 compra');
      expect(purchaseCount(2), '2 compras');
    });
  });

  group('lista do Histórico', () {
    test('Hoje, Ontem ou dia do mês, por dia de calendário', () {
      expect(purchaseDay(DateTime(2026, 11, 8, 0, 5), now), 'Hoje');
      expect(purchaseDay(DateTime(2026, 11, 7, 23, 59), now), 'Ontem');
      expect(purchaseDay(DateTime(2026, 10, 28), now), '28 de outubro');
      expect(purchaseDay(DateTime(2025, 3, 1), now), '1 de março de 2025');
      // Virada de mês: 1º de dezembro, ontem é 30 de novembro.
      expect(
        purchaseDay(DateTime(2026, 11, 30, 20), DateTime(2026, 12, 1, 8)),
        'Ontem',
      );
    });

    test('apoio: orçamento quando não há lista, antes do mercado', () {
      final at = DateTime(2026, 11, 2);
      expect(
        purchaseLine(
          purchase(2, at, budget: const Money(1000), place: 'Mercado'),
        ),
        '1 item · dentro do orçamento',
      );
      expect(
        purchaseLine(purchase(3, at, budget: const Money(999))),
        '1 item · passou do orçamento',
      );
    });

    test('apoio: lista, senão mercado, senão só os itens', () {
      final at = DateTime(2026, 11, 2);
      expect(
        purchaseLine(
          purchase(
            1,
            at,
            prices: [1, 2],
            listName: 'Compra do mês',
            place: 'Mercado do bairro',
          ),
        ),
        '2 itens · Compra do mês',
      );
      expect(
        purchaseLine(purchase(2, at, place: 'Mercado do bairro')),
        '1 item · Mercado do bairro',
      );
      expect(
        purchaseLine(purchase(5, at, prices: List.filled(9, 1))),
        '9 itens',
      );
    });
  });

  group('Resumo da compra', () {
    test('título, subtítulo e linha do total', () {
      final p = purchase(
        1,
        DateTime(2026, 11, 8, 18),
        prices: List.filled(18, 100),
        listName: 'Compra do mês',
        place: 'Mercado do bairro',
      );
      expect(dayMonth(p.finishedAt, now), '8 de novembro');
      expect(summarySubtitle(p), 'Domingo · Mercado do bairro');
      expect(summaryTotalLine(p), 'Total · 18 itens · Compra do mês');
      final plain = purchase(2, DateTime(2026, 11, 3));
      expect(summarySubtitle(plain), 'Terça');
      expect(summaryTotalLine(plain), 'Total · 1 item');
      expect(dayMonth(DateTime(2025, 12, 24), now), '24 de dezembro de 2025');
    });
  });

  group('nome da lista guardado ao concluir', () {
    test('renomear ou apagar a lista depois não muda o Histórico', () async {
      final c = ProviderContainer(overrides: [memoryDatabase]);
      addTearDown(c.dispose);
      final lists = c.read(listsRepositoryProvider);
      final listId = await lists.createList('Compra do mês');
      await c.read(shoppingProvider.future);
      final shopping = c.read(shoppingProvider.notifier)
        ..setList(listId)
        ..add(UnitItem(id: 'a', name: 'Arroz', price: const Money(2490)));
      await shopping.finish();

      final repo = c.read(shoppingRepositoryProvider);
      final id = (await repo.history()).single.id;
      // A compra nova fica marcada para o M3c do Histórico.
      expect(c.read(freshPurchaseProvider), id);

      await lists.renameList(listId, 'Outro nome');
      expect((await repo.history()).single.listName, 'Compra do mês');
      await lists.deleteList(listId);
      expect((await repo.history()).single.listName, 'Compra do mês');
    });

    test('compra antiga sem nome guardado usa o nome atual', () async {
      final c = ProviderContainer(overrides: [memoryDatabase]);
      addTearDown(c.dispose);
      final db = c.read(databaseProvider);
      final listId = await c
          .read(listsRepositoryProvider)
          .createList('Churrasco');
      final when = DateTime(2026, 10, 1, 12);
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              startedAt: when,
              finishedAt: Value(when),
              listId: Value(listId),
            ),
          );
      final repo = c.read(shoppingRepositoryProvider);
      expect((await repo.history()).single.listName, 'Churrasco');
    });

    test('sem compra ativa, concluir não devolve compra', () async {
      final c = ProviderContainer(overrides: [memoryDatabase]);
      addTearDown(c.dispose);
      expect(await c.read(shoppingRepositoryProvider).finishActive(), isNull);
    });
  });
}
