// import 'dart:io';
import 'package:path/path.dart' as p;

import '../../core/database/entity.dart';

import "collection.dart";


class Album extends Collection {
  final String artist;
  final int year;
  final String ?coverPath;

  const Album({
    required super.id,
    required super.name,
    required super.genre,
    required super.duration,
    required super.trackCount,
    required this.artist,
    required this.year,
    
    this.coverPath,
  });

  static String tableName = 'album';
  static AlbumModel model() => AlbumModel();

  @override
  String get table => tableName;

   @override
  Map<String, dynamic> toMap({ Map<String, dynamic> overwrites = const {} }) {

    final cover = overwrites['coverPath'] as String? ?? coverPath;

    return
    {
      'name': name, 
      'artist': artist, 
      'genre': genre, 
      'year': year, 
      'cover_path': cover
    };
  }

  factory Album.fromJson(Map<String, dynamic> json, { String? baseUrl }) {
    String coverPath = json['cover_path'] as String? ?? '';

    if (baseUrl != null && coverPath.isNotEmpty) {
        coverPath = '$baseUrl$coverPath';
    }

    return Album(
      id: json['id'] as int? ?? 0,
      name: json['name'] as String? ?? 'Unknown',
      artist: json['artist'] as String? ?? 'Unknown Artist',
      genre: json['genre'] as String? ?? '',
      year: json['year'] as int? ?? 0,
      duration: json['total_duration'] as int? ?? 0,
      trackCount: json['track_count'] as int? ?? 0,
      coverPath: coverPath
    );
  }

  factory Album.fromSqlite(Map<String, dynamic> row, { String? thumbPath }) {

    String cover = row['cover_path'] ?? '';

    if (thumbPath != null && cover.isNotEmpty && !p.isAbsolute(cover)) cover = p.join(thumbPath, cover);

    return Album(
      id: row['id'],
      name: row['name'],
      artist: row['artist'],
      genre: row['genre'],
      year: row['year'],
      duration: row['total_duration'] as int? ?? 0,
      coverPath: cover,
      //coverPath: coverPath.isNotEmpty && !coverPath.startsWith('/') ? p.join(thumbDir.path, coverPath) : coverPath,
      trackCount: row['track_count'] as int? ?? 0
    );
  }

 
}

class AlbumModel extends Model<Album> {
  @override
  String get table => Album.tableName;

  @override
  Album fromSql(Map<String, dynamic> row) => Album.fromSqlite(row);
}
