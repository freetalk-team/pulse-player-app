

import 'package:sqflite/sqflite.dart';

class SearchCache {
  final String query;
  final DateTime lastUpdated;
  final int offset;
  final bool more;

  const SearchCache({
    required this.query,
    required this.lastUpdated,
    required this.offset,
    required this.more
  });

  factory SearchCache.from(Map<String, dynamic> row) {
    return SearchCache(
      query: row['query'] as String, 
      lastUpdated: DateTime.parse(row['last_updated'] as String),
      offset: row['offset'] as int? ?? 0,
      more: (row['more'] as int) == 1 ? true : false
    );
  }

  SearchCache update({ bool more = false, int? offset }) {
    return SearchCache(
      query: query,
      lastUpdated: lastUpdated,
      offset: offset != null ? this.offset + offset : this.offset,
      more: more
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'query': query,
      'last_updated': lastUpdated.toIso8601String(),
      'offset': offset,
      'more': more ? 1 : 0
    };
  }
}

class Cache {
  final String table;
  final Database db;

  const Cache({
    required this.table,
    required this.db
  });

  Future<SearchCache?> find(String query) async {
    final rows = await db.query(
      table,
      where: 'query = ?',
      whereArgs: [query],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return SearchCache.from(rows.first);
  }

  Future<void> update(SearchCache entry) async {

    await db.insert(
      table,
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
