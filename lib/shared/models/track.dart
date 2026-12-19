import 'package:path/path.dart' as p;

import '../../core/utils.dart';
import '../../core/database/entity.dart';
import '../../core/storage.dart';

class Track extends Entity {
  final String hash;
  final String title;
  final String artist;
  final String genre;
  final int duration;
  final String path;
  final String type; // 'audio' or 'video'
  final String mime;
  final int rating;
  final int size;
  final String ?tag;
  final String ?thumbPath;
  final String ?album;

  const Track({
    required super.id,
    required this.hash,
    required this.title,
    required this.artist,
    required this.genre,
    required this.duration,
    required this.path,
    required this.type,
    required this.mime,
    required this.rating,
    required this.size,
    this.album,
    this.thumbPath,
    this.tag
  });

  bool get isRemote => isUrl(path);

  static String tableName = 'track';
  static TrackModel model() => TrackModel();

  @override
  String get table => tableName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Track && other.id == id;

  @override
  int get hashCode => id;

  factory Track.fromJson(Map<String, dynamic> json, { String? baseUrl }) {

    String path = json['path'] as String? ?? '';
    String thumbPath = json['thumb_path'] as String? ?? '';

    if (baseUrl != null) {
      path = '$baseUrl$path';

      if (thumbPath.isNotEmpty) {
        thumbPath = '$baseUrl$thumbPath';
      }
    }

    return Track(
      //id: json['id'] as int? ?? 0,
      id: path.hashCode,
      hash: json['hash'] as String,
      title: json['title'] as String? ?? '',
      artist: json['artist'] as String? ?? '',
      genre: json['genre'] as String? ?? '',
      duration: json['duration'] as int? ?? 0,
      rating: json['rating'] as int? ?? 0,
      size: json['size'] as int? ?? 0,
      path: path,
      type: json['type'] as String? ?? 'audio',
      mime: json['mime'] as String? ?? '',
      thumbPath: thumbPath,
      tag: json['tag'] as String? ?? '',
    );
  }

  factory Track.fromSqlite(Map<String, dynamic> row, { String? mediaPath, String? thumbPath }) {

    String path = row['path'];
    String thumb = row['thumb_path'] ?? '';

    final type = row['type'];

    if (!p.isAbsolute(path)) {
      path = mediaPath != null 
        ? p.join(mediaPath, path) 
        : p.join(Storage.instance.mediaDir, path);
    }

    if (thumbPath != null && thumb.isNotEmpty && !p.isAbsolute(thumb)) thumb = p.join(thumbPath, thumb);

    return Track(
      id: row['id'],
      hash: row['hash'],
      title: row['title'],
      artist: row['artist'],
      genre: row['genre'],
      duration: row['duration'] as int? ?? 0,
      rating: row['rating'] as int? ?? 0,
      size: row['size'] as int? ?? 0,
      type: type,
      path: path,
      mime: p.extension(path).isEmpty 
          ? (type == 'video' ? '.mp4' : '.mp3') 
          : p.extension(path),
      // Use the saved sandbox path for the image layout source element context
      thumbPath: thumb,
      album: row['album'] as String? ?? ''
      //tag: row['tag'],

    );
  }

  @override
  Map<String, dynamic> toMap({ Map<String, dynamic> overwrites = const {} }) => {
      'id': id,
      'hash': hash,
      'title': title,
      'artist': artist,
      'genre': genre,
      'duration': duration,
      'path': overwrites['path'] as String? ??path,
      'type': type,
      'mime': mime,
      'rating': rating,
      'size': size,
      'thumb_path': overwrites['thumbPath'] as String? ?? thumbPath,
      'tag': tag
  };

}

class TrackModel extends Model<Track> {
  @override
  String get table => Track.tableName;

  @override
  Track fromSql(Map<String, dynamic> row) => Track.fromSqlite(row);
}

typedef TrackList = List<Track>;