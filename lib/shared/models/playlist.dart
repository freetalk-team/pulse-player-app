import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;

import '../../core/database/entity.dart';
import '../../core/storage.dart';

import "collection.dart";

class Playlist extends Collection {
  final List<String> coverPath;

  const Playlist({
    required super.id,
    required super.name,
    required super.genre,
    required super.duration,
    required super.trackCount,
    required this.coverPath,
  });

  static String tableName = 'Playlist';
  static PlaylistModel model() => PlaylistModel();

  @override
  String get table => tableName;

  @override
  Map<String, dynamic> toMap({ Map<String, dynamic> overwrites = const {} }) {

    return {
      'name': name, 
      'genre': genre, 
    };
  }

  factory Playlist.fromJson(Map<String, dynamic> json, { String? baseUrl }) {
    
    final coverPathString = json['cover_path'] as String? ?? '';
    final List<String> paths = coverPathString
        .split(',')
        .toSet()
        .map((s) => '$baseUrl${s.trim()}')
        .where((s) => s.isNotEmpty)
        .take(4) // Cap at max 4 paths
        .toList();


    return Playlist(
      id: json['id'] as int? ?? 0,
      name: json['name'] as String? ?? 'Unknown',
      duration: json['total_duration'] as int? ?? 0,
      genre: json['genre'] as String? ?? '',
      trackCount: json['track_count'] as int? ?? 0,
      coverPath: paths,
    );
  }

  factory Playlist.fromSqlite(Map<String, dynamic> row, { String? thumbPath }) {

    thumbPath ??= Storage.instance.thumbDir;

    final coverPathString = row['cover_path'] as String? ?? '';
    final List<String> paths = coverPathString
        .split(',')
        .toSet()
        .map((s) => p.isAbsolute(s) ? s.trim() : p.join(thumbPath!, s.trim()))
        .where((s) => s.isNotEmpty)
        .take(4) // Cap at max 4 paths
        .toList();

    return Playlist(
      id: row['id'],
      name: row['name'],
      genre: row['genre'],
      duration: row['total_duration'] as int? ?? 0,
      trackCount: row['track_count'] as int? ?? 0,
      coverPath: paths,
    );
  }

  
}

class PlaylistModel extends Model<Playlist> {
  @override
  String get table => Playlist.tableName;

  @override
  Playlist fromSql(Map<String, dynamic> row) => Playlist.fromSqlite(row);
}