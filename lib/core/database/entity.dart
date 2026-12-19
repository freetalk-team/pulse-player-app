abstract class Entity {

  final int id;

  const Entity({
    required this.id
  });

  String get table;

  Map<String, dynamic> toMap({ Map<String, dynamic> overwrites = const {} });
  //Map<String, dynamic> toUpdate();
}

abstract class Model<T> {
  String get table;
  String get view => '${table}s';
  String get fts => '${table}_fts';
  String get rowid => 'id';

  T fromSql(Map<String, dynamic> row);
}