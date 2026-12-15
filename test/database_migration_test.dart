import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tino/core/database/tino_database.dart';

/// Monta um banco antigo a partir do esquema atual: cria as tabelas que
/// existiam, tira as colunas que vieram depois e marca a versão.
Future<NativeDatabase> _oldDatabase({
  required int version,
  required List<String> tables,
  required Map<String, List<String>> dropColumns,
}) async {
  final fresh = TinoDatabase(NativeDatabase.memory());
  final sql = {
    for (final row
        in await fresh
            .customSelect(
              "SELECT name, sql FROM sqlite_master WHERE type = 'table'",
            )
            .get())
      row.read<String>('name'): row.read<String>('sql'),
  };
  await fresh.close();
  return NativeDatabase.memory(
    setup: (raw) {
      for (final t in tables) {
        raw.execute(sql[t]!);
      }
      for (final MapEntry(key: table, value: columns) in dropColumns.entries) {
        for (final column in columns) {
          raw.execute('ALTER TABLE $table DROP COLUMN $column');
        }
      }
      raw.execute('PRAGMA user_version = $version');
    },
  );
}

Future<void> _usesDetail(TinoDatabase db) async {
  final list = await db.customInsert(
    "INSERT INTO shopping_lists (name, updated_at, created_at) "
    "VALUES ('Mês', 0, 0)",
  );
  await db.customInsert(
    'INSERT INTO list_items '
    '(list_id, name, category, position, created_at, detail) '
    "VALUES ($list, 'Arroz', 'mercearia', 0, 0, '5 kg')",
  );
  final row = await db
      .customSelect('SELECT detail FROM list_items')
      .getSingle();
  expect(row.read<String>('detail'), '5 kg');
}

void main() {
  test('v1 → v9: tabelas de lista nascem com o detalhe', () async {
    final db = TinoDatabase(
      await _oldDatabase(
        version: 1,
        tables: ['purchases', 'purchase_items'],
        dropColumns: {
          'purchases': ['list_id', 'place', 'list_name'],
          'purchase_items': ['tag_text'],
        },
      ),
    );
    addTearDown(db.close);
    await _usesDetail(db);
  });

  test('v8 → v9: o item da lista ganha o detalhe', () async {
    final db = TinoDatabase(
      await _oldDatabase(
        version: 8,
        tables: [
          'purchases',
          'purchase_items',
          'shopping_lists',
          'list_items',
          'category_hints',
          'list_pairs',
        ],
        dropColumns: {
          'list_items': ['detail'],
        },
      ),
    );
    addTearDown(db.close);
    await _usesDetail(db);
  });
}
