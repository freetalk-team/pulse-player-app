import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../storage.dart';

import '../../shared/models/track.dart';
import '../../shared/models/album.dart';
import '../../shared/models/playlist.dart';
import '../../shared/models/radio_station.dart';

import 'base.dart';

export 'entity.dart';
export 'cache.dart';


class Database extends DatabaseBase {
  static final Database instance = Database._internal();

  Database._internal();

  Future<void> init() async {

    // FIX: Configure SQLite FFI driver bindings specifically for Linux testing
    if (Platform.isLinux || Platform.isWindows) {
      // Initialize FFI engine primitives
      enableFfi();
      
    }

    String path = p.join(Storage.instance.appDir, "pulse_library.db");

    await super.open(path);

    await clearExpiredCache('station', 7);
  }

  @override
  Future<void> onCreate(DB db, int version) async {

    // await dumpVersion(db);

    final bool fts5 = Platform.isLinux || Platform.isWindows || Platform.isMacOS;

    await _createTracks(db, version, fts5);
    await _createAlbums(db, version, fts5);
    await _createPlaylists(db, version, fts5);
    await _createStations(db, version, fts5);
  }

  @override
  Future<void> onUpgrade(DB db, int oldVersion, int version) async {
  }

  Future<List<Track>> getTracksForAlbum(int albumId) => query(Track.model(), where: { 'album_id': albumId });
  Future<TrackList> getTracksForPlaylist(int playlistId) => query(Track.model(), view: 'playlist_members', where: { 'playlist_id': playlistId });

  // Retrieve total row counts for the library summary banner
  Future<Map<String, int>> getLibraryCounts() async {

    final tracksCount = await count(Track.tableName);
    final albumsCount = await count(Album.tableName);
    final playlistsCount = await count(Playlist.tableName);

    return {
      'tracks': tracksCount,
      'albums': albumsCount,
      'playlists': playlistsCount,
    };
  }

  Future<void> incrementTrackPlaybackStats(int trackId) async {
    await database.rawUpdate('''
      UPDATE track 
      SET rating = rating + 1, 
          played_at = datetime('now', 'localtime')
      WHERE id = ?
    ''', [trackId]);
  }

  Future<void> linkTrackToPlaylist(int playlistId, int trackId) async {
    await database.insert(
      'playlist_member',
      {'playlist_id': playlistId, 'member_id': trackId},
      conflictAlgorithm: DatabaseBase.conflictIgnore,
    );
  }

  
  Future<void> insertStations(List<RadioStation> stations) async {
    final batch = database.batch();

    debugPrint('[DB] insert stations: ${stations.length}');

    for (final station in stations) {
      batch.insert(
        'stations',
        station.toMap(),
        conflictAlgorithm: DatabaseBase.conflictReplace,
      );
    }

    await batch.commit(
      noResult: true,
      continueOnError: false,
    );

    // OPTION 2
    // await db.transaction((txn) async {
    //   final batch = txn.batch();

    //   for (final station in stations) {
    //     batch.insert(
    //       'stations',
    //       station.toMap(),
    //       conflictAlgorithm: ConflictAlgorithm.replace,
    //     );
    //   }

    //   await batch.commit(noResult: true);
    // });

    // OPTION 3
    // const chunkSize = 500;

    // for (var i = 0; i < stations.length; i += chunkSize) {
    //   final chunk = stations.skip(i).take(chunkSize);

    //   final batch = db.batch();

    //   for (final station in chunk) {
    //     batch.insert(
    //       'stations',
    //       station.toMap(),
    //       conflictAlgorithm: ConflictAlgorithm.replace,
    //     );
    //   }

    //   await batch.commit(noResult: true);
    // }
  }

  Future<int> insertTrack(Track track, String localPath, String? localThumb, { bool replace = true, int ?albumId, int ?playlistId}) async {
    // final id = await db.insert(
    //   'tracks',
    //   {
    //     // 'id': track.id,
    //     'title': track.title,
    //     'artist': track.artist,
    //     'genre': track.genre,
    //     'type': track.type,
    //     'path': localPath,
    //     'duration': track.duration ?? 0,
    //     'rating': track.rating ?? 0,
    //     'tag': track.tag,
    //     'album_id': albumId,
    //     'thumb_path': localThumb
    //   },
    //   conflictAlgorithm: ConflictAlgorithm.ignore,
    // );

    final result = await database.rawQuery('''
      INSERT INTO track (
        hash,
        title,
        artist,
        genre,
        type,
        path,
        duration,
        rating,
        size,
        tag,
        album_id,
        thumb_path
      )
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(path) DO UPDATE SET
        album_id = COALESCE(excluded.album_id, track.album_id)
      RETURNING id
    ''', [
      track.hash,
      track.title,
      track.artist,
      track.genre,
      track.type,
      localPath,
      track.duration,
      track.rating,
      track.size,
      track.tag,
      albumId,
      localThumb,
    ]);

    final id = result.first['id'] as int;

    if (playlistId != null) {
      await database.insert('playlist_member', {
          'playlist_id': playlistId, 
          'member_id': id
        },
        conflictAlgorithm: DatabaseBase.conflictIgnore,
      );
    }

    

    // await db.rawInsert('''
    //   INSERT INTO albums (id, title, artist)
    //   VALUES (?, ?, ?)
    //   ON CONFLICT(id) DO UPDATE SET
    //     title = excluded.title,
    //     artist = excluded.artist
    // ''', [
    //   album.id,
    //   album.title,
    //   album.artist,
    // ]);

    return id;
  }


  Future<void> _createTracks(DB db, int version, bool fts5) async {
    // 1. Core relational table tracking download profiles and offline paths
    await db.execute('''
      CREATE TABLE track (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        hash TEXT UNIQUE,
        title TEXT,
        artist TEXT,
        genre TEXT,
        path TEXT UNIQUE,
        duration INTEGER DEFAULT 0,
        rating INTEGER DEFAULT 0,
        type TEXT CHECK( type IN ('audio', 'video') ) DEFAULT 'audio',
        thumb_path TEXT,
        size INTEGER,
        tag TEXT,
        album_id INTEGER,
        created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
        played_at DATETIME
      )
    ''');

    return fts5
      ? _createTracksFts5(db, version)
      : _createTracksFts4(db, version);
  }

  Future<void> _createTracksFts5(DB db, int version) async {
    await db.execute('''
      CREATE VIRTUAL TABLE track_fts USING fts5(
        title,
        artist,
        genre,
        content='track',
        content_rowid='id'
      )
    ''');


    // 3. Set up Database Triggers to keep FTS table in perfect sync automatically
    await db.execute('''
      CREATE TRIGGER track_ai AFTER INSERT ON track BEGIN
        INSERT INTO track_fts(rowid, title, artist, genre) 
        VALUES (new.id, new.title, new.artist, new.genre);
      END;
    ''');

    await db.execute('''
      CREATE TRIGGER track_ad AFTER DELETE ON track BEGIN
        INSERT INTO track_fts(track_fts, rowid, title, artist, genre) 
        VALUES('delete', old.id, old.title, old.artist, old.genre);
      END;
    ''');
  }

  Future<void> _createTracksFts4(DB db, int version) async {
    await db.execute('''
      CREATE VIRTUAL TABLE track_fts USING fts4(
        title,
        artist,
        genre,
        content='track'
      )
    ''');

    // 3. Set up Database Triggers to keep FTS table in perfect sync automatically
    await db.execute('''
      CREATE TRIGGER track_ai AFTER INSERT ON track BEGIN
        INSERT INTO track_fts(rowid, title, artist, genre) 
        VALUES (new.id, new.title, new.artist, new.genre);
      END
    ''');

    await db.execute('''
      CREATE TRIGGER track_ad AFTER DELETE ON track BEGIN
        DELETE FROM track_fts WHERE rowid = old.id;
      END
    ''');

    // await db.execute('''
    //   CREATE TRIGGER tracks_au AFTER UPDATE ON tracks BEGIN
    //     DELETE FROM tracks_fts WHERE rowid = old.id;
    //     INSERT INTO tracks_fts(rowid, title, artist, genre)
    //     VALUES (new.id, new.title, new.artist, new.genre);
    //   END
    // ''');
  }

  Future<void> _createAlbums(DB db, int version, bool fts5) async {
    // 2. Core Albums Table
    await db.execute('''
      CREATE TABLE album (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        artist TEXT,
	      genre TEXT,
        year INTEGER,
        cover_path TEXT,
        created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
	      played_at DATETIME,
	      UNIQUE(name, artist)
      )
    ''');

    await db.execute('''
      CREATE VIEW albums AS 
      SELECT 
        a.*,
        COUNT(t.id) as track_count, 
        IFNULL(SUM(t.rating), 0) as rating,
        IFNULL(SUM(t.duration), 0) as total_duration
      FROM album a 
      LEFT JOIN track t ON a.id = t.album_id
      GROUP BY a.id
    ''');

    await db.execute('''
      CREATE VIEW tracks AS
        SELECT 
          t.id,
          t.hash,
          t.title,
          t.artist,
          COALESCE(t.genre, a.genre) as genre,
          a.name AS album,
          a.year,
          t.album_id,
          t.rating,
          t.size,
          t.duration,
          t.type,
          t.created_at,
          t.played_at,
          t.path,
          COALESCE(t.thumb_path, a.cover_path) as thumb_path,
          t.tag
        FROM track t
        LEFT JOIN album a ON t.album_id=a.id
    ''');

    return fts5
      ? _createAlbumsFts5(db, version)
      : _createAlbumsFts4(db, version);
    
  }

  Future<void> _createAlbumsFts5(DB db, int version) async {
    await db.execute('''
      CREATE VIRTUAL TABLE album_fts USING fts5(
        name,
        artist,
        genre,
        content='album',
        content_rowid='id'
      )
    ''');

    // 3. Set up Database Triggers to keep FTS table in perfect sync automatically
    await db.execute('''
      CREATE TRIGGER album_ai AFTER INSERT ON album BEGIN
        INSERT INTO album_fts(rowid, name, artist, genre) 
        VALUES (new.id, new.name, new.artist, new.genre);
      END
    ''');

    await db.execute('''
      CREATE TRIGGER album_ad AFTER DELETE ON album BEGIN
        INSERT INTO album_fts(album_fts, rowid, name, artist, genre) 
        VALUES('delete', old.id, old.name, old.artist, old.genre);
      END
    ''');
  }

  Future<void> _createAlbumsFts4(DB db, int version) async {
    await db.execute('''
      CREATE VIRTUAL TABLE album_fts USING fts4(
        name,
        artist,
        genre,
        content='album'
      )
    ''');

    // 3. Set up Database Triggers to keep FTS table in perfect sync automatically
    await db.execute('''
      CREATE TRIGGER album_ai AFTER INSERT ON album BEGIN
        INSERT INTO album_fts(rowid, name, artist, genre) 
        VALUES (new.id, new.name, new.artist, new.genre);
      END
    ''');

    await db.execute('''
      CREATE TRIGGER album_ad AFTER DELETE ON album BEGIN
        DELETE FROM album_fts WHERE rowid = old.id;
      END
    ''');
  }

  Future<void> _createPlaylists(DB db, int version, bool fts5) async {
    // 3. Core Playlists Table
    await db.execute('''
      CREATE TABLE playlist (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        genre TEXT DEFAULT 'Various',
	      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
	      played_at DATETIME
      )
    ''');

    // 4. Playlist-to-Track Relational Junction Table
    await db.execute('''
      CREATE TABLE playlist_member (
        playlist_id INTEGER,
        member_id INTEGER,
        PRIMARY KEY (playlist_id, member_id),
        FOREIGN KEY (playlist_id) REFERENCES playlist(id) ON DELETE CASCADE,
	      FOREIGN KEY (member_id) REFERENCES track(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE VIEW playlist_stat AS
      SELECT 
        p.*, 
        COUNT(pt.member_id) as track_count, 
        IFNULL(SUM(t.rating), 0) as total_rating,
        IFNULL(SUM(t.duration), 0) as total_duration,
        MAX(t.played_at) as last_played_at
      FROM playlist p
      LEFT JOIN playlist_member pt ON p.id = pt.playlist_id
      LEFT JOIN track t ON pt.member_id = t.id
      GROUP BY p.id
    ''');

    await db.execute('''
      CREATE VIEW playlist_thumbs AS
      WITH RankedTracks AS (
        SELECT 
          pt.playlist_id,
          t.thumb_path AS thumb,
          ROW_NUMBER() OVER (
            PARTITION BY pt.playlist_id 
            ORDER BY 
              t.thumb_path IS NULL,
              t.rating DESC
          ) AS rank
          -- WHERE t.rating > 0 OR pt.position <= 50
        FROM playlist_member pt
        JOIN tracks t ON pt.member_id = t.id
      )
      SELECT 
        playlist_id AS id,
        GROUP_CONCAT(thumb, ',') AS thumbs
      FROM (
        SELECT playlist_id, thumb
        FROM RankedTracks
        WHERE rank <= 4
        ORDER BY playlist_id, rank
      )
      GROUP BY playlist_id
    ''');

    await db.execute('''
      CREATE VIEW playlists AS
      SELECT 
        p.*,
        ps.track_count,
        ps.total_rating AS rating,
        ps.total_duration,
        ps.last_played_at,
        pt.thumbs AS cover_path
      FROM playlist p
      LEFT JOIN playlist_stat ps ON p.id = ps.id
      LEFT JOIN playlist_thumbs pt ON p.id = pt.id
    ''');

    await db.execute('''
      CREATE VIEW playlist_members AS
      SELECT 
        pm.playlist_id,
        t.*
      FROM playlist_member pm
      LEFT JOIN tracks t ON pm.member_id = t.id
    ''');

    return fts5
      ? _createPlaylistsFts5(db, version)
      : _createPlaylistsFts4(db, version);
  
  }

  Future<void> _createPlaylistsFts5(DB db, int version) async {
    await db.execute('''
      CREATE VIRTUAL TABLE playlist_fts USING fts5(
        name,
        genre,
        content='playlist',
        content_rowid='id'
      )
    ''');

    // 3. Set up Database Triggers to keep FTS table in perfect sync automatically
    await db.execute('''
      CREATE TRIGGER playlist_ai AFTER INSERT ON playlist BEGIN
        INSERT INTO playlist_fts(rowid, name, genre) 
        VALUES (new.id, new.name, new.genre);
      END
    ''');

    await db.execute('''
      CREATE TRIGGER playlist_ad AFTER DELETE ON playlist BEGIN
        INSERT INTO playlist_fts(playlist_fts, rowid, name, genre) 
        VALUES('delete', old.id, old.name, old.genre);
      END
    ''');
  }

  Future<void> _createPlaylistsFts4(DB db, int version) async {
    await db.execute('''
      CREATE VIRTUAL TABLE playlist_fts USING fts4(
        name,
        genre,
        content='playlist'
      )
    ''');

    // 3. Set up Database Triggers to keep FTS table in perfect sync automatically
    await db.execute('''
      CREATE TRIGGER playlist_ai AFTER INSERT ON playlist BEGIN
        INSERT INTO playlist_fts(rowid, name, genre) 
        VALUES (new.id, new.name, new.genre);
      END
    ''');

    await db.execute('''
      CREATE TRIGGER playlist_ad AFTER DELETE ON playlist BEGIN
        DELETE FROM playlist_fts WHERE rowid = old.id;
      END
    ''');
  }

  Future<void> _createStations(DB db, int version, bool fts5) async {
    await db.execute('''
      CREATE TABLE station (
        id INTEGER PRIMARY KEY,
        changeid INTEGER,
        uuid TEXT UNIQUE,
        name TEXT,
        url TEXT,
        favicon TEXT,
        country TEXT,
        country_code TEXT,
        state TEXT,
        language TEXT,
        tags TEXT,
        favorite BOOLEAN DEFAULT 0,

        rating INTEGER DEFAULT 0,
        created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
        played_at DATETIME
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_station_changeid ON station(changeid)
    ''');

     await db.execute('''
      CREATE INDEX idx_station_uuid ON station(uuid)
    ''');

    await db.execute('''
      CREATE VIEW stations AS
      SELECT * FROM station
    ''');


    await db.execute('''
      CREATE VIEW favorites AS
      SELECT * FROM station
      WHERE favorite=1
    ''');

    await db.execute('''
      CREATE TABLE station_search_cache (
        query TEXT PRIMARY KEY,
        last_updated DATETIME DEFAULT CURRENT_TIMESTAMP,
        offset INTEGER DEFAULT 0,
        more BOOLEAN DEFAULT 1
      );
    ''');

    return fts5 
      ? _createStationsFts5(db, version)
      : _createStationsFts4(db, version);
   
  }

  Future<void> _createStationsFts5(DB db, int version) async {
    // 2. FTS5 Virtual Table for sub-millisecond local string searches
    await db.execute('''
      CREATE VIRTUAL TABLE station_fts USING fts5(
        name,
        country,
        country_code,
        state,
        content='station',
        content_rowid='id'
      )
    ''');

    // 3. Set up Database Triggers to keep FTS table in perfect sync automatically
    await db.execute('''
      CREATE TRIGGER station_ai AFTER INSERT ON station BEGIN
        INSERT INTO station_fts(rowid, name, country, country_code, state) 
        VALUES (new.rowid, new.name, new.country, new.country_code, new.state);
      END
    ''');

    await db.execute('''
      CREATE TRIGGER station_ad AFTER DELETE ON station BEGIN
        INSERT INTO station_fts(stations_fts, rowid, name, country, country_code, state) 
        VALUES('delete', old.rowid, old.name, old.country, old.country_code, old.state);
      END
    ''');

    /*
    CREATE TRIGGER stations_au AFTER UPDATE ON stations BEGIN
    INSERT INTO stations_fts(
        stations_fts,
        rowid,
        name,
        country,
        country_code,
        state
    )
    VALUES(
        'delete',
        old.id,
        old.name,
        old.country,
        old.country_code,
        old.state
    );

    INSERT INTO stations_fts(
        rowid,
        name,
        country,
        country_code,
        state
    )
    VALUES(
        new.id,
        new.name,
        new.country,
        new.country_code,
        new.state
    );
    END;
    */

    /*

    SELECT s.*
    FROM stations_fts f
    JOIN stations s USING(stationuuid)
    WHERE stations_fts MATCH 'rock';

    */
  }

  Future<void> _createStationsFts4(DB db, int version) async {
    // 2. FTS5 Virtual Table for sub-millisecond local string searches
    await db.execute('''
      CREATE VIRTUAL TABLE station_fts USING fts4(
        name,
        country,
        country_code,
        state,
        content='station'
      )
    ''');

    // 3. Set up Database Triggers to keep FTS table in perfect sync automatically
    await db.execute('''
      CREATE TRIGGER station_ai AFTER INSERT ON station BEGIN
        INSERT INTO station_fts(rowid, name, country, country_code, state) 
        VALUES (new.id, new.name, new.country, new.country_code, new.state);
      END
    ''');

    await db.execute('''
      CREATE TRIGGER station_ad AFTER DELETE ON station BEGIN
        DELETE FROM station_fts
        WHERE rowid = old.id;
      END
    ''');
  }

}


/*

abstract class Base {}

class Test extends Base {
  static const table = 'test';

  Test();

  factory Test.fromSql(Map<String, dynamic> row) {
    return Test();
  }
}

Future<List<T>> fetch<T extends Base>({
  required String table,
  required T Function(Map<String, dynamic>) fromSql,
}) async {
  final rows = await db.query(table);

  return rows.map(fromSql).toList();
}

final items = await fetch<Test>(
  table: Test.table,
  fromSql: Test.fromSql,
);

...

abstract class Model<T> {
  String get table;
  T fromSql(Map<String, dynamic> row);
}

class TestModel implements Model<Test> {
  @override
  String get table => 'test';

  @override
  Test fromSql(Map<String, dynamic> row) => Test.fromSql(row);
}

Future<List<T>> fetch<T>(Model<T> model) async {
  final rows = await db.query(model.table);
  return rows.map(model.fromSql).toList();
}

final tests = await fetch(TestModel());

...

class ModelInfo<T> {
  final String table;
  final T Function(Map<String, dynamic>) fromSql;

  const ModelInfo({
    required this.table,
    required this.fromSql,
  });
}

final registry = <Type, ModelInfo>{
  Test: ModelInfo<Test>(
    table: 'test',
    fromSql: Test.fromSql,
  ),
};

Future<List<T>> fetch<T>() async {
  final info = registry[T] as ModelInfo<T>;

  final rows = await db.query(info.table);
  return rows.map(info.fromSql).toList();
}

final tests = await fetch<Test>();

*/