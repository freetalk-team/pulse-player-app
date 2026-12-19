
import 'package:flutter/foundation.dart';

import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'entity.dart';
import 'cache.dart';


abstract class DatabaseBase {

  late final Database _db;

  Database get database => _db;

  static ConflictAlgorithm conflictIgnore = ConflictAlgorithm.ignore;
  static ConflictAlgorithm conflictReplace = ConflictAlgorithm.replace;

  Future<void> open(String path) async {
   
    debugPrint('[DB] path: $path');

    _db = await openDatabase(
      path,
      version: 1,
      onCreate: onCreate,
      onUpgrade: onUpgrade,
    );
  }

  void enableFfi() {
    sqfliteFfiInit();
      
    // Swap the global database factory bridge target safely
    databaseFactory = databaseFactoryFfi;

    debugPrint("SQLite FFI driver successfully registered for Desktop operations.");
  }

  Future<void> onCreate(Database db, int version);
  Future<void> onUpgrade(Database db, int oldVersion, int version);

  Future<Cache> getCache(String table) async {
    return Cache(table: '${table}_search_cache', db: _db);
  }

  Future<void> clearExpiredCache(String table, int days) async {
    await _db.rawDelete(
      '''
      DELETE FROM ${table}_search_cache
      WHERE last_updated < datetime('now', '-$days days')
      ''',
    );
  }

  Future<T?> get<T>(Model<T> model, int id) async {
    final rows = await _db.query(
      model.view,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    final item = model.fromSql(rows.first);

    return item;
  }

  Future<T?> find<T>(Model<T> model, Map<String, dynamic> where) async {

    final (where_, args_) = (where.keys.map((i) => '$i=?').join(','), where.values.toList());

    final rows = await _db.query(
      model.view,
      where: where_,
      whereArgs: args_,
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    final item = model.fromSql(rows.first);

    return item;
  }

  Future<List<T>> query<T>(Model<T> model, {
    String query = '', 
    String sort = 'rating',
    int offset = 0,
    int limit = 30,
    String? ftsTable,
    String? view,
    Map<String, dynamic>? where
  }) async 
  {
    List<Map<String, dynamic>> items;

    final table = view ?? model.view;

    if (query.isEmpty) {

      final (where_, args_) = where != null
        ? (where.keys.map((i) => '$i=?').join(','), where.values.toList())
        : (null, null);

      items =  await _db.query(
        table,
        orderBy: '$sort DESC',
        limit: limit,
        offset: offset,
        where: where_,
        whereArgs: args_
      );
    }
    else {

      final fts = ftsTable ?? model.fts;

      // Obeys standard SQLite FTS syntax matching your desktop architecture layout
      items = await _db.rawQuery('''
        SELECT t.* FROM $table t
        JOIN $fts f ON t.${model.rowid} = f.rowid
        WHERE $fts MATCH ?
        ORDER BY t.$sort DESC
        LIMIT ? OFFSET ?
      ''', ['$query*', limit, offset]);

    }

    debugPrint('[DB] query: table=${model.view}, q="$query", s="$sort", found=${items.length}');

    return items.map((i) => model.fromSql(i)).toList();
  }
  
  Future<int> insert<T extends Entity>(T item, { bool replace = true, Map<String, dynamic> overwrites = const {} }) async {
    final int id = await _db.insert(
      item.table,
      item.toMap(overwrites: overwrites),
      conflictAlgorithm: replace ? ConflictAlgorithm.replace : ConflictAlgorithm.ignore,
    );

    return id;
  }

  Future<void> replace<T extends Entity>(T item) async {

    await _db.insert(
      item.table,
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsert<T extends Entity>(T item, List<String> conflictColumns, { 
    bool updateAll = true,
    List<String>? updateIgnore,
    bool incrementRating = false, 
    bool updatePlayedAt = false 
  }) async {

    final values = item.toMap();
    final columns = values.keys.toList();
    final insertColumns = columns.join(', ');
    final placeholders = List.filled(columns.length, '?').join(', ');
    final ignore = updateIgnore ?? [];

    if (incrementRating) ignore.add('rating');

    final conflictClause = conflictColumns.join(', ');
    final updateColumns = columns
        .where((c) => !conflictColumns.contains(c) && !ignore.contains(c))
        .map((c) => '$c = excluded.$c').toList();
        //.join(', ');

    if (incrementRating) updateColumns.add('rating = rating + 1');
    if (updatePlayedAt) updateColumns.add("played_at = datetime('now', 'localtime')");

    final sql = '''
      INSERT INTO ${item.table} ($insertColumns)
      VALUES ($placeholders)
      ON CONFLICT($conflictClause)
      DO UPDATE SET
        ${updateColumns.join(', ')}
    ''';

    await _db.rawInsert(
      sql,
      columns.map((c) => values[c]).toList(),
    );
  }

  Future<void> update(String table, int id, values) async {
    await _db.update(table, values, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> delete<T extends Entity>(T item) async => _delete(item.table, item.id);
  Future<void> deleteById(String table, int id) async => _delete(table, id);

  Future<int> count(String table) async {
    return _count(_db, table);
  }

  
   Future<void> _delete(String table, dynamic id) async {
    await _db.delete(
      table,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> _count(Database db, String table) async => Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM $table')) ?? 0;

}

Future<void> dumpVersion(Database db) async {
  final result = await db.rawQuery('SELECT sqlite_version() AS version');
  debugPrint('[DB] version: $result');

  // final options = await _database!.rawQuery('PRAGMA compile_options');
  // for (final row in options) {
  //   print('[DB] compile opt: $row');
  // }

  final options = await db.rawQuery('PRAGMA compile_options;');
  debugPrint('[DB] compile opt count: ${options.length}');

  for (final row in options) {
    debugPrint('  => ${row.values.first}');
  }
}


typedef DB = Database;